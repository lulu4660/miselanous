//! Un personnage habillé qui marche dans une colonnade.
//!
//! Ses vêtements ont été simulés d'avance par `../personnage` ; tout le reste est calculé à
//! chaque image. Le repère avance avec le personnage, et le décor défile à sa vitesse.

use std::io;
use std::sync::{Arc, Mutex, OnceLock};

use personnage::formes::Mensurations;
use personnage::marche::{FOULEE_M, FOULEE_S};
use personnage::{
    corps, Instant, Personnage, Tenue, AJUSTE, COL, CORPS, JUPE, MAINS, PAN, TETE_VUE, VESTE,
};
use symplect3d::bvh::TriangleBvh;
use symplect3d::camera::Camera;
use symplect3d::glam::{Quat, Vec2, Vec3};
use symplect3d::material::{LightingRig, Material};
use symplect3d::math::{fbm2, smoothstep, value_noise2, Ray};
use symplect3d::render::{RenderConfig, Scene, SceneFrame};
use symplect3d::sdf::Hit;

const VITESSE: f32 = FOULEE_M / FOULEE_S;
/// La scène entière se répète après 30 foulées, 32 secondes et un tour de caméra.
const TOUR_S: f32 = 30.0 * FOULEE_S;
const TOUR_M: f32 = 30.0 * FOULEE_M;
/// Poses calculées par seconde : chaque image à 30 par seconde tombe juste, et le flou de
/// mouvement d'une image partage 8 poses au plus.
const POSES: f32 = 480.0;

const SOL: u16 = 100;
const PIERRE: u16 = 101;
/// Les colonnes : distance à l'allée, écart entre deux, rayon, hauteur.
const COTE: f32 = 5.2;
const ECART: f32 = TOUR_M / 9.0;
const RAYON: f32 = 0.27;
const HAUTEUR: f32 = 3.9;
/// Colonnes dessinées devant et derrière. La brume cache la fin.
const RANGS: i32 = 20;

fn lumiere() -> LightingRig {
    LightingRig {
        sun_dir: Vec3::new(-0.50, 0.66, 0.56).normalize(),
        sun_color: Vec3::new(3.5, 2.95, 2.25),
        sky_zenith: Vec3::new(0.25, 0.38, 0.62),
        sky_horizon: Vec3::new(0.66, 0.68, 0.70),
        ground_bounce: Vec3::new(0.30, 0.25, 0.19),
        fog_density: 0.02,
    }
}

/// Le personnage et, pour chaque pièce, un arbre de triangles fait une fois pour toutes.
struct Modele {
    qui: Personnage,
    arbres: Vec<TriangleBvh>,
}

fn modele() -> io::Result<&'static Modele> {
    static LU: OnceLock<Result<Modele, String>> = OnceLock::new();
    let lire = || -> Result<Modele, Box<dyn std::error::Error>> {
        let qui = Personnage::lire(include_bytes!("marcheur.bin"))?;
        let instant = qui.instant(0.0, &Mensurations::default())?;
        let arbres = qui.pieces.iter().enumerate();
        let arbres = arbres
            .map(|(i, piece)| TriangleBvh::new(&qui.points(i, &instant), &piece.triangles))
            .collect::<io::Result<_>>()?;
        Ok(Modele { qui, arbres })
    };
    LU.get_or_init(|| lire().map_err(|e| e.to_string()))
        .as_ref()
        .map_err(|e| io::Error::other(e.as_str()))
}

/// Ce que l'on choisit dans l'application.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Allure {
    pub mensurations: Mensurations,
    pub tenue: Tenue,
    /// Tour de caméra ajouté à celui de la scène, en radians.
    pub angle: f32,
}

impl Allure {
    /// Tenue (0 ou 1), angle en degrés, puis les mensurations de -1 à 1.
    pub fn depuis(v: &[f32]) -> Self {
        let angle = v.get(1).copied().filter(|a| a.is_finite());
        Self {
            mensurations: Mensurations::depuis(v.get(2..).unwrap_or_default()),
            tenue: match v.first() {
                Some(1.0) => Tenue::PullEtPantalon,
                _ => Tenue::JupeEtVeste,
            },
            angle: angle.unwrap_or(0.0).to_radians(),
        }
    }
}

/// Une pièce à un instant. Réajuster son arbre va bien plus vite que le reconstruire, ce que
/// ferait un `TriangleMesh` du moteur.
struct Maille {
    piece: usize,
    points: Vec<Vec3>,
    normales: Vec<Vec3>,
    triangles: &'static [[u32; 3]],
    arbre: TriangleBvh,
}

/// Où un rayon touche le personnage.
struct Touche {
    t: f32,
    coins: [u32; 3],
    poids: [f32; 3],
}

impl Maille {
    fn nouvelle(modele: &'static Modele, i: usize, instant: &Instant) -> io::Result<Self> {
        let points = modele.qui.points(i, instant);
        let triangles = &modele.qui.pieces[i].triangles[..];
        let mut arbre = modele.arbres[i].clone();
        arbre.refit(&points, triangles)?;
        let mut normales = vec![Vec3::ZERO; points.len()];
        for coins in triangles {
            let [a, b, c] = coins.map(|k| points[k as usize]);
            for k in coins {
                normales[*k as usize] += (b - a).cross(c - a);
            }
        }
        for n in &mut normales {
            *n = n.normalize_or_zero();
        }
        Ok(Self {
            piece: i,
            points,
            normales,
            triangles,
            arbre,
        })
    }

    fn croiser(&self, r: &Ray, max: f32) -> Option<Touche> {
        let (t, i, (u, v)) = self.arbre.closest(r, max)?;
        Some(Touche {
            t,
            coins: self.triangles[i as usize],
            poids: [1.0 - u - v, u, v],
        })
    }

    /// Le triangle est-il vu de dos ?
    fn de_dos(&self, touche: &Touche, r: &Ray) -> bool {
        let [a, b, c] = touche.coins.map(|k| self.points[k as usize]);
        (b - a).cross(c - a).dot(r.dir) > 0.0
    }
}

impl Touche {
    /// Mélange une valeur donnée à chaque sommet.
    fn melanger(&self, valeurs: &[Vec3]) -> Vec3 {
        let [a, b, c] = self.coins.map(|k| valeurs[k as usize]);
        a * self.poids[0] + b * self.poids[1] + c * self.poids[2]
    }
}

/// Le personnage à un instant.
struct Silhouette {
    pieces: Vec<Maille>,
    /// Coin bas et coin haut d'une boîte autour de tout.
    boite: [Vec3; 2],
    pieds: [Vec2; 2],
}

impl Silhouette {
    fn nouvelle(temps: f32, allure: &Allure) -> io::Result<Self> {
        let modele = modele()?;
        let instant = modele.qui.instant(temps, &allure.mensurations);
        let instant = &instant.map_err(|e| io::Error::other(e.to_string()))?;
        // Les pièces ne dépendent pas les unes des autres.
        let pieces = std::thread::scope(|s| {
            let fils: Vec<_> = allure
                .tenue
                .pieces()
                .iter()
                .map(|&i| s.spawn(move || Maille::nouvelle(modele, i, instant)))
                .collect();
            let fini = |f: std::thread::ScopedJoinHandle<_>| {
                f.join()
                    .unwrap_or_else(|_| Err(io::Error::other("maillage abandonné")))
            };
            fils.into_iter().map(fini).collect::<io::Result<Vec<_>>>()
        })?;
        let tous = pieces.iter().flat_map(|m| &m.points);
        let boite = tous.fold([Vec3::INFINITY, Vec3::NEG_INFINITY], |[a, b], p| {
            [a.min(*p), b.max(*p)]
        });
        // Le centre de chaque semelle, pour l'ombre douce au sol. Le corps vient en premier.
        let corps = &pieces[0];
        let pieds = [1.0, -1.0].map(|cote| {
            let (mut somme, mut n) = (Vec3::ZERO, 0.0);
            let repos = &modele.qui.pieces[corps.piece].repos;
            for (repos, p) in repos.iter().zip(&corps.points) {
                if repos.x * cote > 0.0 && repos.y < 0.03 {
                    (somme, n) = (somme + *p, n + 1.0);
                }
            }
            Vec2::new(somme.x, somme.z) / f32::max(n, 1.0)
        });
        Ok(Self {
            pieces,
            boite,
            pieds,
        })
    }

    fn touche(&self, r: &Ray, max: f32) -> bool {
        let (a, b) = (
            (self.boite[0] - r.origin) / r.dir,
            (self.boite[1] - r.origin) / r.dir,
        );
        let (de, a_) = (a.min(b).max_element(), a.max(b).min_element());
        de <= a_ && a_ > 0.0 && de < max
    }

    fn croiser(&self, r: &Ray, max: f32) -> Option<(&Maille, Touche)> {
        if !self.touche(r, max) {
            return None;
        }
        self.pieces.iter().fold(None, |pres, piece| {
            let max = pres.as_ref().map_or(max, |p: &(_, Touche)| p.1.t);
            piece.croiser(r, max).map(|t| (piece, t)).or(pres)
        })
    }

    fn cache(&self, r: &Ray, max: f32) -> bool {
        self.touche(r, max) && self.pieces.iter().any(|p| p.arbre.any(r, max))
    }
}

/// Décalage des colonnes à cet instant, entre 0 et `ECART`.
fn defile(temps: f32) -> f32 {
    (VITESSE * temps).rem_euclid(ECART)
}

fn dans_boite(r: &Ray, bas: Vec3, haut: Vec3) -> Option<(f32, Vec3)> {
    let (a, b) = ((bas - r.origin) / r.dir, (haut - r.origin) / r.dir);
    let (pres, loin) = (a.min(b), a.max(b));
    let t = pres.max_element();
    if t <= 1e-3 || t > loin.min_element() {
        return None;
    }
    let axe = [Vec3::X, Vec3::Y, Vec3::Z][if pres.x == t {
        0
    } else if pres.y == t {
        1
    } else {
        2
    }];
    Some((t, -axe * axe.dot(r.dir).signum()))
}

fn dans_colonne(r: &Ray, centre: Vec2) -> Option<(f32, Vec3)> {
    let o = Vec2::new(r.origin.x, r.origin.z) - centre;
    let d = Vec2::new(r.dir.x, r.dir.z);
    let (a, b, c) = (
        d.length_squared(),
        o.dot(d),
        o.length_squared() - RAYON * RAYON,
    );
    let delta = b * b - a * c;
    if a < 1e-9 || delta < 0.0 {
        return None;
    }
    let t = (-b - delta.sqrt()) / a;
    let y = r.origin.y + t * r.dir.y;
    let n = (o + d * t) / RAYON;
    (t > 1e-3 && (0.0..HAUTEUR).contains(&y)).then_some((t, Vec3::new(n.x, 0.0, n.y)))
}

/// La colonnade : fûts, socles, chapiteaux et poutre.
fn architecture(r: &Ray, defile: f32, max: f32) -> Option<(f32, Vec3)> {
    let mut pres: Option<(f32, Vec3)> = None;
    let mut garder = |h: Option<(f32, Vec3)>| {
        if let Some(h) = h.filter(|h| h.0 < pres.map_or(max, |p| p.0)) {
            pres = Some(h);
        }
    };
    let long = ECART * (RANGS as f32 + 1.5);
    for x in [-COTE, COTE] {
        // Rien à chercher si le rayon évite la boîte de toute la rangée.
        let (bas, haut) = (
            Vec3::new(x - 0.45, 0.0, -long),
            Vec3::new(x + 0.45, HAUTEUR + 0.6, long),
        );
        let (a, b) = ((bas - r.origin) / r.dir, (haut - r.origin) / r.dir);
        let (entre, sort) = (a.min(b).max_element().max(0.0), a.max(b).min_element());
        if entre > sort.min(max) {
            continue;
        }
        let poutre = Vec3::new(0.36, 0.0, long);
        garder(dans_boite(
            r,
            Vec3::new(x, HAUTEUR, 0.0) - poutre,
            Vec3::new(x, HAUTEUR + 0.55, 0.0) + poutre,
        ));
        // Seules comptent les colonnes que longe le rayon dans cette boîte.
        let [de, vers] = [entre, sort].map(|t| (r.at(t).z + defile) / ECART);
        let premier = (de.min(vers) - 0.15).ceil() as i32;
        let dernier = (de.max(vers) + 0.15).floor() as i32;
        for i in premier.max(-RANGS)..=dernier.min(RANGS) {
            let c = Vec3::new(x, 0.0, i as f32 * ECART - defile);
            garder(dans_colonne(r, Vec2::new(c.x, c.z)));
            let (l, l2) = (Vec3::new(0.38, 0.0, 0.38), Vec3::new(0.36, 0.0, 0.36));
            garder(dans_boite(r, c - l, c + l + Vec3::Y * 0.16));
            let haut = c + Vec3::Y * (HAUTEUR - 0.14);
            garder(dans_boite(r, haut - l2, haut + l2 + Vec3::Y * 0.14));
        }
    }
    pres
}

pub struct Promenade {
    allure: Allure,
    /// Le flou de mouvement demande plusieurs instants, et chaque bande les redemande.
    faits: Mutex<Vec<(u32, Arc<Silhouette>)>>,
}

impl Promenade {
    pub fn new(allure: Allure) -> Self {
        Self {
            allure,
            faits: Mutex::new(Vec::new()),
        }
    }

    fn a(&self, temps: f32) -> io::Result<Arc<Silhouette>> {
        let temps = (temps * POSES).round() / POSES;
        let mut faits = self.faits.lock().unwrap_or_else(|e| e.into_inner());
        if let Some((_, s)) = faits.iter().find(|f| f.0 == temps.to_bits()) {
            return Ok(s.clone());
        }
        let s = Arc::new(Silhouette::nouvelle(temps, &self.allure)?);
        if faits.len() >= 16 {
            faits.remove(0);
        }
        faits.push((temps.to_bits(), s.clone()));
        Ok(s)
    }
}

struct Moment {
    qui: Arc<Silhouette>,
    temps: f32,
    lumiere: LightingRig,
}

fn melange(a: Vec3, b: Vec3, t: f32) -> Vec3 {
    a.lerp(b, t.clamp(0.0, 1.0))
}

/// Couleur et rugosité du corps, du visage et des tissus, d'après le point au repos.
fn matiere(piece: usize, p: Vec3) -> Material {
    let peau = Vec3::new(0.56, 0.34, 0.235);
    let grain = |q: Vec2| value_noise2(q) - 0.5;
    match piece {
        MAINS => Material::matte(peau, 0.55),
        AJUSTE => ajuste(p),
        CORPS if p.y > 0.95 => Material::matte(Vec3::new(0.66, 0.60, 0.50), 0.85),
        CORPS if p.y > 0.252 => Material::matte(Vec3::new(0.035, 0.040, 0.055), 0.75),
        CORPS => cuir(p),
        TETE_VUE => visage(p, peau),
        COL | PAN => {
            // Le pan est à plat au repos, le col est enroulé.
            let (u, v) = if piece == PAN {
                (p.x, p.y)
            } else {
                (p.y, 0.09 * f32::atan2(p.x, p.z))
            };
            let raie = (v / 0.046).rem_euclid(1.0);
            let fond = Vec3::new(0.66, 0.33, 0.055);
            let clair = Vec3::new(0.74, 0.62, 0.42);
            let maille = 0.94 + 0.12 * (u * 1100.0).sin() * (v * 1100.0).sin();
            let raie = smoothstep(0.60, 0.64, raie) * (1.0 - smoothstep(0.90, 0.94, raie));
            Material::matte(melange(fond, clair, raie) * maille, 0.95)
        }
        JUPE => {
            let tour = f32::atan2(p.x, p.z) / std::f32::consts::TAU;
            let bande = |x: f32, l: f32| {
                let x = (x.rem_euclid(1.0) - 0.5).abs();
                1.0 - smoothstep(l, l + 0.03, x)
            };
            let (a, b) = (tour * 16.0, p.y / 0.085);
            let fond = Vec3::new(0.030, 0.105, 0.115);
            let large = 0.5 * (bande(a, 0.16) + bande(b, 0.16));
            let fin = bande(a + 0.5, 0.025).max(bande(b + 0.5, 0.025));
            let c = melange(fond, Vec3::new(0.10, 0.235, 0.235), large);
            let ourlet = smoothstep(0.486, 0.490, p.y);
            Material::matte(
                melange(c, Vec3::new(0.62, 0.42, 0.16), 0.55 * fin) * (0.65 + 0.35 * ourlet),
                0.88,
            )
        }
        _ => {
            // Le jean de la veste, plus clair sur les coutures.
            let bras = p.x.abs() > 0.2;
            let q = Vec2::new(p.x + p.z, p.y);
            let usure = fbm2(q * 9.0, 3) - 0.5;
            let fil = grain(Vec2::new(q.x * 900.0, q.y * 260.0));
            let base = Vec3::new(0.075, 0.135, 0.265) * (1.0 + 0.35 * usure + 0.30 * fil);
            let couture = |d: f32| 1.0 - smoothstep(0.0012, 0.0024, d.abs());
            let mut c = base;
            if !bras {
                let devant = p.z > 0.0;
                let bord = if devant {
                    couture(p.x.abs() - 0.026)
                } else {
                    0.0
                };
                let ligne = couture(p.y - 1.088).max(couture(p.y - 1.30)).max(bord);
                c = melange(c, Vec3::new(0.60, 0.36, 0.13), 0.8 * ligne);
            }
            Material::matte(c, 0.85)
        }
    }
}

/// Le cuir et la semelle des bottes.
fn cuir(p: Vec3) -> Material {
    if p.y < 0.016 {
        Material::matte(Vec3::splat(0.03), 0.9)
    } else {
        Material::matte(Vec3::new(0.115, 0.050, 0.026), 0.42)
    }
}

/// Le pull côtelé, le pantalon et les bottines.
fn ajuste(p: Vec3) -> Material {
    let (pull, pantalon) = (corps::pull(p), corps::pantalon(p));
    if corps::bottines(p) < pull.min(pantalon) {
        return cuir(p);
    }
    let fil = |x: f32| 0.5 + 0.5 * x.sin();
    if pull <= pantalon {
        // Des mailles fines, et des côtes plus larges à l'ourlet et aux poignets.
        let tour = 0.14 * f32::atan2(p.x, p.z);
        let bras = p.x.abs() > 0.2;
        let u = if bras { p.z } else { tour };
        let cotes = if bras {
            p.y < 0.92
        } else {
            p.y < corps::OURLET + 0.033
        };
        let maille = if cotes {
            0.72 + 0.34 * fil(u * 900.0)
        } else {
            0.90 + 0.14 * fil(u * 1500.0) * fil(p.y * 1300.0)
        };
        return Material::matte(Vec3::new(0.27, 0.040, 0.050) * maille, 0.95);
    }
    let q = Vec2::new(p.x + p.z, p.y);
    let usure = fbm2(q * 8.0, 3) - 0.5;
    let fil = value_noise2(Vec2::new(q.x * 900.0, q.y * 260.0)) - 0.5;
    let couture = 1.0 - smoothstep(0.0012, 0.0024, p.z.abs());
    let c = Vec3::new(0.050, 0.072, 0.125) * (1.0 + 0.5 * usure + 0.25 * fil);
    Material::matte(c * (1.0 - 0.35 * couture), 0.85)
}

fn visage(p: Vec3, peau: Vec3) -> Material {
    let g = Vec3::new(p.x.abs(), p.y, p.z);
    if corps::cheveux(p) < corps::crane(p) {
        let meche = value_noise2(Vec2::new(f32::atan2(p.x, p.z + 0.02) * 42.0, p.y * 9.0));
        let c = Vec3::new(0.060, 0.030, 0.017) * (0.7 + 0.7 * meche);
        return Material::matte(c, 0.48);
    }
    let dans = |x: f32, y: f32, l: f32, h: f32| Vec2::new((g.x - x) / l, (p.y - y) / h).length();
    let devant = p.z > 0.04;
    let oeil = dans(0.0285, 1.6452, 0.0135, 0.0056);
    if devant && oeil < 1.0 {
        let iris = dans(0.0285, 1.6462, 0.0060, 0.0060);
        let c = if iris < 0.48 {
            Vec3::splat(0.01)
        } else if iris < 1.0 {
            Vec3::new(0.10, 0.055, 0.025)
        } else {
            Vec3::splat(0.72)
        };
        return Material::matte(c, 0.25);
    }
    let mut c = peau;
    if devant {
        // Le trait des cils, les sourcils, les lèvres et un peu de rose aux joues.
        let cils = (1.0 - smoothstep(1.0, 1.22, oeil)) * smoothstep(1.6445, 1.6475, p.y);
        c = melange(c, Vec3::splat(0.02), cils);
        let arc = 1.664 - 9.0 * (g.x - 0.028).powi(2);
        let sourcil = (1.0 - smoothstep(0.0018, 0.0030, (p.y - arc).abs()))
            * smoothstep(0.012, 0.016, g.x)
            * (1.0 - smoothstep(0.042, 0.047, g.x));
        c = melange(c, Vec3::new(0.060, 0.030, 0.017), 0.85 * sourcil);
        // Les coins de la bouche remontent à peine.
        let sourire = 1.5895 + 5.0 * g.x * g.x;
        let levres = 1.0 - smoothstep(0.85, 1.05, dans(0.0, sourire, 0.0215, 0.0068));
        c = melange(c, Vec3::new(0.42, 0.125, 0.11), 0.85 * levres);
        let bouche = 1.0 - smoothstep(0.0005, 0.0011, (p.y - sourire - 0.0004).abs());
        c = melange(c, Vec3::new(0.16, 0.045, 0.04), bouche * levres);
        let joue = 1.0 - smoothstep(0.2, 1.0, dans(0.040, 1.617, 0.020, 0.016));
        c = melange(c, Vec3::new(0.62, 0.27, 0.20), 0.35 * joue);
    }
    Material::matte(c, 0.52)
}

/// Les dalles de l'allée, en coordonnées du décor.
fn dalle(p: Vec2) -> Material {
    const PAS: f32 = TOUR_M / 36.0;
    let rang = (p.y / PAS).floor();
    let x = p.x / PAS + 0.5 * rang.rem_euclid(2.0);
    let (case, place) = (
        Vec2::new(x.floor(), rang),
        Vec2::new(x - x.floor(), p.y / PAS - rang),
    );
    let bord = place.min(Vec2::ONE - place).min_element() * PAS;
    let ton = value_noise2(case * 7.31 + 0.5) - 0.5;
    let veine = fbm2(p * 3.1, 4) - 0.5;
    let c = Vec3::new(0.43, 0.385, 0.325) * (1.0 + 0.32 * ton + 0.28 * veine);
    Material::matte(c * (0.45 + 0.55 * smoothstep(0.006, 0.014, bord)), 0.72)
}

impl Moment {
    fn defile(&self) -> f32 {
        defile(self.temps)
    }

    fn couleur(&self, r: &Ray, hit: &Hit) -> Material {
        let avance = VITESSE * self.temps;
        match hit.surface_id {
            SOL => dalle(Vec2::new(
                hit.position.x,
                (hit.position.z + avance).rem_euclid(TOUR_M),
            )),
            PIERRE => {
                let mut p = hit.position;
                p.z = (p.z + avance).rem_euclid(TOUR_M);
                let n = fbm2(Vec2::new(p.x + p.z, p.y) * 2.3, 4) - 0.5;
                Material::matte(Vec3::new(0.56, 0.50, 0.41) * (1.0 + 0.35 * n), 0.85)
            }
            i => {
                let i = i as usize;
                let maille = self.qui.pieces.iter().find(|m| m.piece == i);
                let touche = maille.and_then(|m| m.croiser(r, hit.t * 1.0001));
                let (Some(maille), Some(touche), Ok(modele)) = (maille, touche, modele()) else {
                    return Material::matte(Vec3::splat(0.5), 0.8);
                };
                let mut m = matiere(i, touche.melanger(&modele.qui.pieces[i].repos));
                // L'envers des tissus est plus terne.
                if (i == JUPE || i == VESTE) && maille.de_dos(&touche, r) {
                    m.albedo *= 0.6;
                }
                m
            }
        }
    }

    /// La part de ciel visible, avec deux courts rayons et une ombre de contact au sol.
    fn ciel(&self, p: Vec3, n: Vec3, sur_lui: bool) -> f32 {
        if sur_lui {
            let depart = p + n * 2e-3;
            let haut = Ray::new(depart, (n + Vec3::Y * 0.9).normalize_or(Vec3::Y));
            let devant = Ray::new(depart, n);
            let ferme = |r: &Ray, d: f32| f32::from(u8::from(self.qui.cache(r, d)));
            return 1.0 - 0.38 * ferme(&haut, 0.35) - 0.27 * ferme(&devant, 0.12);
        }
        let p = Vec2::new(p.x, p.z);
        let pres = self.qui.pieds.iter().fold(1.0_f32, |ao, pied| {
            let d = (p - *pied) / Vec2::new(0.10, 0.17);
            ao.min(1.0 - 0.55 * (-d.length_squared()).exp())
        });
        pres * (1.0 - 0.22 * (-p.length_squared() / 0.16).exp())
    }
}

impl SceneFrame for Moment {
    fn trace_primary(&self, r: &Ray) -> Option<Hit> {
        let t = -r.origin.y / r.dir.y;
        let mut pres = (r.dir.y < 0.0 && t < 400.0).then(|| Hit {
            t,
            position: r.at(t),
            normal: Vec3::Y,
            surface_id: SOL,
        });
        let max = pres.map_or(f32::INFINITY, |h| h.t);
        if let Some((maille, h)) = self.qui.croiser(r, max) {
            let normale = h.melanger(&maille.normales).normalize_or(-r.dir);
            return Some(Hit {
                t: h.t,
                position: r.at(h.t),
                normal: if maille.de_dos(&h, r) {
                    -normale
                } else {
                    normale
                },
                surface_id: maille.piece as u16,
            });
        }
        if let Some((t, normal)) = architecture(r, self.defile(), max) {
            pres = Some(Hit {
                t,
                position: r.at(t),
                normal,
                surface_id: PIERRE,
            });
        }
        pres
    }

    fn shade_pair(&self, r: &Ray, hit: Option<&Hit>) -> (Vec3, f32) {
        let l = &self.lumiere;
        let Some(hit) = hit else {
            return (l.sample_sky(r.dir), 0.55);
        };
        let sur_lui = hit.surface_id < SOL;
        let m = self.couleur(r, hit);
        let eclaire = hit.normal.dot(l.sun_dir) > 0.0 && {
            let vers = Ray::new(hit.position + hit.normal * 2.5e-3, l.sun_dir);
            !self.qui.cache(&vers, 10.0)
                && architecture(&vers, self.defile(), f32::INFINITY).is_none()
        };
        let ombre = if eclaire { 1.0 } else { 0.0 };
        let ao = self.ciel(hit.position, hit.normal, sur_lui);
        let beauty = l.shade_beauty(&m, hit.normal, -r.dir, ombre, ao);
        let clay = l.shade_clay(hit.normal, -r.dir, ombre, ao);
        // La brume efface la fin de la colonnade, dans les deux images.
        let brume = 1.0 - (-(hit.t / 36.0).powi(2)).exp();
        let fond = l.sample_sky(Vec3::new(r.dir.x, r.dir.y.max(0.0), r.dir.z));
        (beauty.lerp(fond, brume), clay + (0.55 - clay) * brume)
    }

    fn albedo(&self, r: &Ray, hit: &Hit, _: symplect3d::render::SampleId) -> Option<Vec3> {
        Some(self.couleur(r, hit).albedo)
    }
}

impl Scene for Promenade {
    fn name(&self) -> &'static str {
        "promenade"
    }

    fn description(&self) -> &'static str {
        "un personnage habillé marche dans une colonnade"
    }

    fn camera(&self, temps: f32) -> Camera {
        // De trois quarts devant au départ, puis un tour complet.
        let angle = 0.55 + self.allure.angle + temps / TOUR_S * std::f32::consts::TAU;
        let cible = Vec3::new(0.0, 0.88, 0.0);
        let recul = Quat::from_rotation_y(angle) * Vec3::new(0.0, 0.10, 4.3);
        Camera::look_at(cible + recul, cible, Vec3::Y, 27.0)
    }

    fn prepare_frame(&self, cfg: RenderConfig) -> io::Result<Box<dyn SceneFrame + '_>> {
        let temps = cfg.time_sec();
        Ok(Box::new(Moment {
            qui: self.a(temps)?,
            temps,
            lumiere: lumiere(),
        }))
    }

    fn trace_primary(&self, r: &Ray, temps: f32) -> Option<Hit> {
        let qui = self.a(temps).ok()?;
        Moment {
            qui,
            temps,
            lumiere: lumiere(),
        }
        .trace_primary(r)
    }

    fn shade_beauty(&self, r: &Ray, hit: Option<&Hit>, temps: f32) -> Vec3 {
        self.shade_pair(r, hit, temps).0
    }

    fn shade_clay(&self, r: &Ray, hit: Option<&Hit>, temps: f32) -> f32 {
        self.shade_pair(r, hit, temps).1
    }

    fn shade_pair(&self, r: &Ray, hit: Option<&Hit>, temps: f32) -> (Vec3, f32) {
        match self.a(temps) {
            Ok(qui) => Moment {
                qui,
                temps,
                lumiere: lumiere(),
            }
            .shade_pair(r, hit),
            Err(_) => (Vec3::ZERO, 0.0),
        }
    }
}

#[cfg(test)]
mod essais {
    use super::*;
    use symplect3d::backend::CpuRayonBackend;
    use symplect3d::render::try_render_dual;

    fn image(numero: u32) -> Vec<u8> {
        let cfg = RenderConfig {
            width: 240,
            height: 135,
            frame: numero,
            fps: 30,
            samples: 1,
        };
        try_render_dual(
            &Promenade::new(Allure::default()),
            &CpuRayonBackend::new(),
            cfg,
        )
        .unwrap()
        .beauty
        .rgb
    }

    #[test]
    fn la_scene_bouge_et_sa_boucle_se_referme() {
        let loin =
            |a: &[u8], b: &[u8]| a.iter().zip(b).filter(|(a, b)| a.abs_diff(**b) > 3).count();
        let (debut, suite) = (image(0), image(960));
        assert!(loin(&debut, &suite) * 200 < debut.len(), "la boucle saute");
        assert!(loin(&debut, &image(8)) * 20 > debut.len(), "rien ne bouge");
    }

    /// Le bas et le haut du personnage restent dans le cadre pendant tout le tour.
    #[test]
    fn le_personnage_reste_entier_dans_l_image() {
        let rond = [1.0, 90.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0];
        for allure in [Allure::default(), Allure::depuis(&rond)] {
            let scene = Promenade::new(allure);
            for i in 0..24 {
                let temps = TOUR_S * i as f32 / 24.0;
                let (camera, qui) = (scene.camera(temps), scene.a(temps).unwrap());
                for p in qui.pieces.iter().flat_map(|m| &m.points) {
                    let v = *p - camera.position;
                    let haut = v.dot(camera.up) / v.dot(camera.forward) / camera.tan_half_fov;
                    assert!(haut.abs() < 0.98, "{p} sort du cadre à {temps} s");
                }
            }
        }
    }

    #[test]
    fn chaque_reglage_change_la_silhouette() {
        let corps = |allure: [f32; 10]| {
            let scene = Promenade::new(Allure::depuis(&allure));
            let qui = scene.a(0.4).unwrap();
            qui.pieces[0].points.clone()
        };
        let base = corps([1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]);
        for i in 2..10 {
            for v in [-1.0, 1.0] {
                let mut allure = [0.0; 10];
                (allure[0], allure[i]) = (1.0, v);
                let ecarts = corps(allure);
                let ecarts = ecarts.iter().zip(&base).map(|(a, b)| a.distance(*b));
                let plus = ecarts.fold(0.0, f32::max);
                assert!((0.004..0.1).contains(&plus), "réglage {i} à {v} : {plus} m");
            }
        }
        // Un tableau trop court ou absurde ne fait rien planter.
        assert_eq!(Allure::depuis(&[]), Allure::default());
        assert_eq!(
            Allure::depuis(&[0.0, f32::NAN, f32::NAN]),
            Allure::default()
        );
    }
}
