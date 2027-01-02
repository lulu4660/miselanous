//! Fabrique `marcheur.bin` : une foulée complète d'un personnage habillé, 32 images en boucle.
//!
//! Les vêtements viennent du solveur `SkinnedClothWorld` de symplect3d, qui garantit que rien ne
//! se traverse. Il est trop lent pour le direct, donc l'application relit ce fichier.
//!
//! Deux étapes, car la première est longue :
//!   personnage simuler SUITE [foulées]   simule et écrit chaque image à la suite
//!   personnage boucler SUITE SORTIE      choisit la foulée qui se referme le mieux
//!
//! Et sans toucher aux vêtements simulés :
//!   personnage redessiner FICHIER        refait le corps, la tête, les mains et le reste
//!   personnage controler FICHIER         cherche des traversées pour toutes les silhouettes

use std::f32::consts::PI;
use std::fs::File;
use std::io::{BufWriter, Write};
use std::time::Instant;

use personnage::formes::Mensurations;
use personnage::maillage::Shape;
use personnage::marche::*;
use personnage::{
    corps, ecrire, Personnage, Piece, Tenue, AJUSTE, COL, CORPS, JUPE, MAINS, PAN as PAN_LIBRE,
    TETE_VUE, TISSUS,
};
use symplect3d::backend::CpuRayonBackend;
use symplect3d::cloth::{
    BodyCollider, ClothLayer, Fabric, LayeredClothConfig, SkinFollow, SkinnedClothWorld,
    SkinnedLayer, DENIM,
};
use symplect3d::glam::{Vec2, Vec3};
use symplect3d::math::smoothstep;
use symplect3d::skinning::{SkinSurface, SkinWeights, TransferOptions};

/// Pas de calcul par image à 30 images par seconde.
const PAS: usize = 2;
/// Images fondues entre deux foulées pour fermer la boucle : durées essayées.
const FONDUS: [usize; 4] = [4, 6, 8, 12];

/// Tenu jusqu'au bord qui porte le vêtement, puis de moins en moins sur quelques centimètres.
fn tenue(du_bord: f32) -> SkinFollow {
    let force = 160.0 * (-34.0 * du_bord).exp();
    if du_bord <= 0.0 {
        SkinFollow::Fixed
    } else if force > 10.0 {
        SkinFollow::Pulled(force)
    } else {
        SkinFollow::Free
    }
}

fn surface<'a>(forme: &'a Shape, normales: &'a [Vec3]) -> SkinSurface<'a> {
    SkinSurface {
        positions: &forme.positions,
        normals: normales,
        triangles: &forme.triangles,
    }
}

/// Le pan de l'écharpe qui pend dans le dos : il sort du col, courbé autour du cou, puis
/// s'écarte de la veste. Ses longueurs sont celles du tissu à plat.
fn pan(uv: Vec2) -> Vec3 {
    let sortie = uv.y.min(0.1);
    let rayon = 0.085 / (1.0 - 9.0 * sortie);
    let angle = (uv.x - 0.5 * PAN_TAILLE.x) / rayon;
    Vec3::new(
        0.022 + rayon * angle.sin(),
        1.482 - 0.792 * sortie - (uv.y - sortie),
        -0.080 - 0.61 * sortie + rayon * (1.0 - angle.cos()),
    )
}
const PAN: [usize; 2] = [8, 32];
const PAN_TAILLE: Vec2 = Vec2::new(0.105, 0.46);

/// Tout ce qui n'est pas simulé, plus fin que le corps de la simulation.
fn dessinees() -> [(usize, Shape); 5] {
    let cadre = [Vec3::new(-0.26, -0.03, -0.2), Vec3::new(0.26, 1.52, 0.24)];
    let visible = Shape::new(corps::corps_visible, corps::corps_cache, cadre, 0.0105);
    let cadre = [Vec3::new(-0.12, 1.40, -0.15), Vec3::new(0.12, 1.81, 0.14)];
    let tete = Shape::new(corps::tete, |p| 1.445 - p.y, cadre, 0.0055);
    let cadre = [Vec3::new(-0.15, 1.38, -0.15), Vec3::new(0.15, 1.57, 0.17)];
    let col = Shape::new(corps::col, |_| -1.0, cadre, 0.0065);
    let cadre = [Vec3::new(0.25, 0.68, -0.07), Vec3::new(0.43, 1.06, 0.10)];
    let mut mains = Shape::new(corps::main_gauche, corps::main_cachee, cadre, 0.0036);
    // La main droite est le reflet de la gauche, avec des triangles retournés.
    let n = mains.positions.len() as u32;
    let reflet: Vec<Vec3> = mains.positions.iter().map(|p| miroir(*p, -1.0)).collect();
    let retournes: Vec<_> = mains
        .triangles
        .iter()
        .map(|t| [t[0] + n, t[2] + n, t[1] + n])
        .collect();
    mains.positions.extend(reflet);
    mains.triangles.extend(retournes);
    let cadre = [Vec3::new(-0.42, -0.03, -0.22), Vec3::new(0.42, 1.52, 0.24)];
    let ajuste = Shape::new(corps::ajuste, |p| p.y - 1.455, cadre, 0.0088);
    [
        (CORPS, visible),
        (TETE_VUE, tete),
        (COL, col),
        (MAINS, mains),
        (AJUSTE, ajuste),
    ]
}

fn redessiner(pieces: &mut Vec<Piece>) {
    let vide = Piece {
        repos: Vec::new(),
        triangles: Vec::new(),
        images: Vec::new(),
    };
    pieces.resize(AJUSTE + 1, vide);
    for (i, forme) in dessinees() {
        println!("partie {i} : {} points", forme.positions.len());
        (pieces[i].repos, pieces[i].triangles) = (forme.positions, forme.triangles);
    }
}

fn main() -> Res<()> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["simuler", suite] => simuler(suite, 6),
        ["simuler", suite, foulees] => simuler(suite, foulees.parse()?),
        ["boucler", suite, sortie] => boucler(suite, sortie),
        ["redessiner", fichier] => {
            let mut pieces = Personnage::lire(&std::fs::read(fichier)?)?.pieces;
            redessiner(&mut pieces);
            Ok(std::fs::write(fichier, ecrire(&pieces)?)?)
        }
        ["controler", fichier] => controler(fichier),
        _ => Err(
            "usage : personnage simuler SUITE [foulées] | boucler SUITE SORTIE \
                  | redessiner FICHIER | controler FICHIER"
                .into(),
        ),
    }
}

/// Fait marcher le personnage habillé et écrit les vêtements à chaque image, dès l'image 0.
fn simuler(fichier: &str, foulees: usize) -> Res<()> {
    let debut = Instant::now();
    let (os, marche) = (squelette()?, Marche::new()?);

    // Le corps simple qui repousse les vêtements.
    let cadre = [Vec3::new(-0.5, -0.05, -0.2), Vec3::new(0.5, 1.82, 0.24)];
    let corps = Shape::new(corps::corps, |_| -1.0, cadre, 0.018);
    let poids = corps::poids(&os, &corps.positions, 0.04)?;
    let normales = corps.normals();
    let peau = surface(&corps, &normales);
    let transfert = |forme: &Shape| -> Res<SkinWeights> {
        let n = forme.normals();
        let options = TransferOptions {
            max_angle: 0.5 * PI,
            ..Default::default()
        };
        Ok(poids
            .transfer(&peau, &surface(forme, &n), &options)?
            .weights)
    };

    // Les vêtements.
    let cadre = [Vec3::new(-0.45, 0.42, -0.42), Vec3::new(0.45, 1.12, 0.42)];
    let jupe = Shape::new(corps::jupe, corps::jupe_ouverte, cadre, 0.018);
    let cadre = [Vec3::new(-0.5, 0.8, -0.2), Vec3::new(0.5, 1.52, 0.2)];
    let veste = Shape::new(corps::veste, corps::veste_ouverte, cadre, 0.016);
    let pan = ClothLayer::grid(PAN[0], PAN[1], PAN_TAILLE, Fabric::WOOL, pan)?;
    let (pan_triangles, n_pan) = (pan.triangles().to_vec(), pan.vertices());
    println!(
        "corps {}, jupe {}, veste {}, pan {} points ; bassin abaissé de {:.3} m",
        corps.positions.len(),
        jupe.positions.len(),
        veste.positions.len(),
        n_pan,
        marche.baisse()
    );
    let couche = |forme: &Shape, tissu: Fabric, bord: &dyn Fn(Vec3) -> f32| -> Res<SkinnedLayer> {
        let p = &forme.positions;
        Ok(SkinnedLayer {
            cloth: ClothLayer::from_mesh(p, p, forme.triangles.clone(), tissu)?,
            weights: transfert(forme)?,
            follow: p.iter().map(|&p| tenue(bord(p))).collect(),
        })
    };
    let couches = vec![
        couche(&jupe, Fabric::COTTON, &|p| 1.03 - p.y)?,
        couche(&veste, DENIM, &|p| p.distance(Vec3::Y * 1.42) - 0.1)?,
        SkinnedLayer {
            cloth: pan,
            weights: SkinWeights::normalize(&os, vec![vec![(BUSTE, 1.0)]; n_pan], 1)?,
            follow: (0..n_pan)
                .map(|i| match i / PAN[0] {
                    0 | 1 => SkinFollow::Fixed,
                    rang @ 2..=4 => SkinFollow::Pulled(60.0 / rang as f32),
                    _ => SkinFollow::Free,
                })
                .collect(),
        },
    ];
    let reglages = LayeredClothConfig {
        substeps: 4,
        iterations: 10,
        // Le personnage avance dans un air calme : il le reçoit de face.
        air_velocity: Vec3::new(-0.25, 0.0, -FOULEE_M / FOULEE_S - 0.5),
        ..Default::default()
    };
    let obstacle = BodyCollider::new(&corps.positions, corps.triangles.clone())?;
    let mut monde = SkinnedClothWorld::new(reglages, os.clone(), obstacle, poids.clone(), couches)?;

    // Seules les formes des tissus comptent ici ; `boucler` ajoute les autres.
    let a_plat = (0..n_pan)
        .map(|i| {
            let [c, r] = [i % PAN[0], i / PAN[0]].map(|n| n as f32);
            let uv = Vec2::new(c / (PAN[0] - 1) as f32, r / (PAN[1] - 1) as f32);
            (uv * PAN_TAILLE).extend(0.0) + Vec3::Y * 0.9
        })
        .collect();
    let rien = || (Vec::new(), Vec::new());
    let pieces: Vec<Piece> = [
        rien(),
        rien(),
        rien(),
        (jupe.positions.clone(), jupe.triangles.clone()),
        (veste.positions.clone(), veste.triangles.clone()),
        (a_plat, pan_triangles),
    ]
    .into_iter()
    .map(|(repos, triangles)| Piece {
        repos,
        triangles,
        images: Vec::new(),
    })
    .collect();
    println!("formes prêtes en {:.1} s", debut.elapsed().as_secs_f32());

    // Les formes au repos en tête, puis les points des vêtements image par image.
    let entete = ecrire(&pieces)?;
    let mut suite = BufWriter::new(File::create(fichier)?);
    suite.write_all(&(entete.len() as u64).to_le_bytes())?;
    suite.write_all(&entete)?;
    let foulee = IMAGES * PAS;
    for pas in 0..=foulees * foulee {
        if pas > 0 {
            // Le personnage se met en marche pendant les trois premiers quarts de foulée.
            let part = smoothstep(0.0, 0.75 * foulee as f32, pas as f32);
            let pose = marche.pose(&os, pas as f32 / foulee as f32, part)?;
            monde.step(&CpuRayonBackend::new(), 1.0 / (30.0 * PAS as f32), &pose)?;
        }
        if pas % PAS == 0 {
            for couche in 0..3 {
                for p in monde.world().positions(couche) {
                    for v in p.as_vec3().to_array() {
                        suite.write_all(&v.to_le_bytes())?;
                    }
                }
            }
            suite.flush()?;
        }
        if pas % 16 == 0 {
            let s = debut.elapsed().as_secs_f32();
            println!("pas {pas}/{}, {s:.0} s", foulees * foulee);
        }
    }
    let m = monde.world();
    let croisements =
        [(0, 0), (1, 1), (2, 2), (0, 1), (1, 2)].map(|(a, b)| m.count_layer_intersections(a, b));
    println!(
        "traversées : corps {}, tissus {croisements:?}",
        m.count_body_penetrations()
    );
    Ok(())
}

/// Cherche la foulée dont la fin ressemble le plus au début, fond les deux sur quelques
/// images et refuse tout raccord où un tissu traverserait quelque chose.
fn boucler(suite: &str, sortie: &str) -> Res<()> {
    let brut = std::fs::read(suite)?;
    let (n, brut) = brut.split_at_checked(8).ok_or("suite vide")?;
    let n = u64::from_le_bytes(n.try_into()?) as usize;
    let (entete, brut) = brut.split_at_checked(n).ok_or("suite tronquée")?;
    let mut formes = Personnage::lire(entete)?.pieces;
    redessiner(&mut formes);
    let tailles: Vec<usize> = TISSUS.map(|i| formes[i].repos.len()).collect();
    let par_image = tailles.iter().sum::<usize>();
    let points: Vec<Vec3> = brut
        .chunks_exact(12)
        .map(|c| {
            Vec3::from([0, 4, 8].map(|i| f32::from_le_bytes([c[i], c[i + 1], c[i + 2], c[i + 3]])))
        })
        .collect();
    let images: Vec<&[Vec3]> = points.chunks_exact(par_image).collect();
    // Les images communes au début et à la fin, mêlées sans à-coup.
    let fondre = |debut: usize, duree: usize| -> Vec<Vec<Vec3>> {
        (0..IMAGES)
            .map(|i| {
                let ici = images[debut + i];
                if i >= duree {
                    return ici.to_vec();
                }
                let t = smoothstep(0.0, 1.0, (i + 1) as f32 / (duree + 1) as f32);
                let apres = images[debut + IMAGES + i];
                apres.iter().zip(ici).map(|(a, b)| a.lerp(*b, t)).collect()
            })
            .collect()
    };
    // Après une foulée et demie, la mise en marche est oubliée.
    let mut essais = Vec::new();
    for duree in FONDUS {
        for debut in IMAGES * 3 / 2..images.len().saturating_sub(IMAGES + duree) {
            let ecart = (0..duree)
                .flat_map(|i| images[debut + i].iter().zip(images[debut + IMAGES + i]))
                .fold(0.0_f32, |e, (a, b)| e.max(a.distance(*b)));
            essais.push((ecart / (duree + 1) as f32, ecart, debut, duree));
        }
    }
    essais.sort_by(|a, b| a.0.total_cmp(&b.0));
    for (_, ecart, debut, duree) in essais {
        let boucle = fondre(debut, duree);
        let mut pieces = formes.clone();
        let mut place = 0;
        for (piece, taille) in pieces[JUPE..=PAN_LIBRE].iter_mut().zip(&tailles) {
            piece.images = vec![Vec::new(); IMAGES];
            for (i, image) in boucle.iter().enumerate() {
                piece.images[(debut + i) % IMAGES] = image[place..place + taille].to_vec();
            }
            place += taille;
        }
        let octets = ecrire(&pieces)?;
        let qui = Personnage::lire(&octets)?;
        // Le raccord d'abord, puis le reste de la foulée, qui ne devrait rien avoir.
        let mut bilan = Vec::new();
        for i in 0..IMAGES {
            let image = (debut + i) % IMAGES;
            bilan = qui.traversees(image, &Mensurations::default(), Tenue::JupeEtVeste)?;
            if !bilan.is_empty() {
                break;
            }
        }
        println!(
            "image {debut}, fondu de {duree} : écart de {:.1} mm, traversées {bilan:?}",
            ecart * 1000.0
        );
        if !bilan.is_empty() {
            continue;
        }
        std::fs::write(sortie, &octets)?;
        println!("{sortie} : {:.1} Mo", octets.len() as f32 / 1e6);
        return Ok(());
    }
    Err("aucun raccord sans traversée : simuler plus de foulées".into())
}

/// Chaque réglage seul aux deux bouts, tous ensemble, et les silhouettes toutes prêtes.
fn controler(fichier: &str) -> Res<()> {
    let qui = Personnage::lire(&std::fs::read(fichier)?)?;
    let mut essais = vec![[0.0; Mensurations::NOMBRE], [1.0; 8], [-1.0; 8]];
    for i in 0..Mensurations::NOMBRE {
        for v in [-1.0, 1.0] {
            let mut r = [0.0; Mensurations::NOMBRE];
            r[i] = v;
            essais.push(r);
        }
    }
    // Les silhouettes toutes prêtes de l'application (`Silhouette.modeles`).
    essais.extend([
        [-0.5, -0.2, -0.7, -0.8, -0.7, -0.6, -0.5, -0.8],
        [-0.3, 0.8, 0.5, -0.5, -0.8, -0.2, 0.3, 0.5],
        [0.6, 0.0, 0.1, -0.4, -0.1, 0.7, 0.6, 0.3],
        [0.7, 0.3, 1.0, 0.8, 0.7, 0.8, 0.7, 1.0],
    ]);
    let mut pire = 0;
    for r in essais {
        for tenue in [Tenue::JupeEtVeste, Tenue::PullEtPantalon] {
            let m = Mensurations::depuis(&r);
            let qui = &qui;
            // Une image sur quatre par fil.
            let bilans = std::thread::scope(|s| {
                let fils: Vec<_> = (0..4)
                    .map(|k| {
                        s.spawn(move || {
                            (k..IMAGES)
                                .step_by(4)
                                .map(|i| {
                                    Ok((
                                        i,
                                        qui.traversees(i, &m, tenue).map_err(|e| e.to_string())?,
                                    ))
                                })
                                .collect::<Result<Vec<_>, String>>()
                        })
                    })
                    .collect();
                fils.into_iter()
                    .map(|f| f.join().expect("un fil a paniqué"))
                    .collect::<Result<Vec<_>, String>>()
            })?;
            let mut detail: Vec<_> = bilans.into_iter().flatten().collect();
            detail.retain(|d| !d.1.is_empty());
            detail.sort();
            let total: usize = detail.iter().flat_map(|d| &d.1).map(|b| b.1).sum();
            if total > 0 {
                println!("{r:?} {tenue:?} : {total} {detail:?}");
            }
            pire = pire.max(total);
        }
    }
    println!("au plus {pire} paires de triangles croisées par silhouette");
    Ok(())
}
