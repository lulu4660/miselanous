//! Le rendu par bandes : progression, annulation, et les mêmes bits qu'un rendu d'un seul tenant.

use std::io;
use std::num::NonZeroU32;
use std::sync::atomic::{AtomicI32, AtomicU32, Ordering};
use std::sync::Mutex;

use symplect3d::backend::CpuRayonBackend;
use symplect3d::gpu::Gpu;
use symplect3d::qa::QaReport;
use symplect3d::render::Scene;
use symplect3d::render::{
    hash_geometry, try_render_with, DualRenderOutput, ImageBuffer, Region, RenderConfig,
    RenderOptions,
};
use symplect3d::scenes::BuiltinScene;

use crate::promenade::{Allure, Promenade};

/// Avancement du rendu en cours, en millièmes.
pub static PROGRES: AtomicU32 = AtomicU32::new(0);
/// Tous les rendus dont le numéro ne dépasse pas celui-ci sont annulés.
pub static ANNULE: AtomicI32 = AtomicI32::new(0);
/// Ouvert une seule fois : l'ouverture compile un noyau et vérifie les bits de la puce.
static GPU: Mutex<Option<Gpu>> = Mutex::new(None);

/// Un téléphone coupe un calcul graphique trop long : chaque envoi reste donc petit.
const PIXELS_PAR_ENVOI: u32 = 1 << 18;
/// Une annulation attend la fin de la bande : elle doit rester courte.
const RAYONS_PAR_BANDE: u32 = 1 << 21;

#[derive(Clone, Copy, PartialEq)]
pub enum Decor {
    /// Une scène fournie avec le moteur.
    Moteur(BuiltinScene),
    /// Le personnage qui marche, propre à cette application. Processeur seulement.
    Promenade(Allure),
}

impl Decor {
    /// Dans l'ordre des numéros que connaît l'application. L'allure ne sert qu'au personnage.
    pub fn numero(i: usize, allure: Allure) -> Option<Self> {
        let moteur = BuiltinScene::all();
        match moteur.get(i) {
            Some(&scene) => Some(Self::Moteur(scene)),
            None => (i == moteur.len()).then_some(Self::Promenade(allure)),
        }
    }

    pub fn construire(self) -> Box<dyn Scene> {
        match self {
            Self::Moteur(scene) => scene.build(),
            Self::Promenade(allure) => Box::new(Promenade::new(allure)),
        }
    }
}

pub struct Demande {
    pub numero: i32,
    pub scene: Decor,
    pub gpu: bool,
    pub cfg: RenderConfig,
    /// 0 : pas de flou ; 2 : obturateur de 180 degrés.
    pub obturateur: u32,
}

fn avec_gpu<T>(action: impl FnOnce(&Gpu) -> io::Result<T>) -> io::Result<T> {
    // Une panique passée n'abîme que la carte ouverte : on repart alors de zéro.
    let mut place = GPU.lock().unwrap_or_else(|e| {
        let mut place = e.into_inner();
        *place = None;
        place
    });
    if place.is_none() {
        let gpu = Gpu::open().or_else(|_| Gpu::open_where(|_| true))?;
        *place = Some(gpu);
    }
    let resultat = action(place.as_ref().expect("ouvert juste avant"));
    if resultat.is_err() {
        *place = None;
    }
    resultat
}

/// Le nom de la puce, son pilote, et si elle calcule comme le processeur.
pub fn decrire_gpu() -> io::Result<String> {
    avec_gpu(|gpu| {
        let calcul = if gpu.native() { "natif" } else { "exact" };
        Ok(format!(
            "{}\n{} {}\n{calcul}",
            gpu.info(),
            gpu.driver(),
            gpu.driver_info()
        ))
    })
}

/// Rend l'image et confie chaque bande finie à `bande(première ligne, beauty, clay)`.
/// `None` si le rendu a été annulé.
pub fn rendre(
    demande: &Demande,
    mut bande: impl FnMut(u32, &ImageBuffer, &ImageBuffer) -> io::Result<()>,
) -> io::Result<Option<QaReport>> {
    let cfg = demande.cfg;
    PROGRES.store(0, Ordering::Relaxed);
    cfg.validate()?;
    let arriere = CpuRayonBackend::new();
    let scene = demande.scene.construire();
    let scene_gpu = match demande.scene {
        _ if !demande.gpu => None,
        Decor::Moteur(scene) => Some(scene.build_gpu()),
        Decor::Promenade(_) => {
            return Err(io::Error::other("cette scène se calcule sur le processeur"));
        }
    };
    let hauteur = if scene_gpu.is_some() {
        (PIXELS_PAR_ENVOI / cfg.width).max(8)
    } else {
        let lignes = RAYONS_PAR_BANDE / cfg.width.saturating_mul(cfg.samples).max(1);
        lignes.min(cfg.height / 24).max(16)
    };
    let mut tout = DualRenderOutput {
        beauty: ImageBuffer::try_new(cfg.width, cfg.height)?,
        clay: ImageBuffer::try_new(cfg.width, cfg.height)?,
        geometry: Vec::with_capacity(cfg.width as usize * cfg.height as usize),
        geometry_hash: 0,
    };
    let mut y = 0;
    while y < cfg.height {
        if ANNULE.load(Ordering::Relaxed) >= demande.numero {
            return Ok(None);
        }
        let region = Region {
            x: 0,
            y,
            width: cfg.width,
            height: hauteur.min(cfg.height - y),
        };
        let mut options = RenderOptions::default().region(region);
        if let Some(part) = NonZeroU32::new(demande.obturateur) {
            options = options.shutter(part);
        }
        let morceau = if let Some(scene) = &scene_gpu {
            avec_gpu(|gpu| gpu.render(scene.as_ref(), &arriere, cfg, options))?
        } else {
            try_render_with(scene.as_ref(), &arriere, cfg, options)?
        };
        let debut = (y * cfg.width) as usize * 3;
        let fin = debut + morceau.beauty.rgb.len();
        tout.beauty.rgb[debut..fin].copy_from_slice(&morceau.beauty.rgb);
        tout.clay.rgb[debut..fin].copy_from_slice(&morceau.clay.rgb);
        tout.geometry.extend_from_slice(&morceau.geometry);
        bande(y, &morceau.beauty, &morceau.clay)?;
        y += region.height;
        PROGRES.store(y * 1000 / cfg.height, Ordering::Relaxed);
    }
    tout.geometry_hash = hash_geometry(&tout.geometry);
    Ok(Some(QaReport::evaluate(scene.name(), cfg.frame, &tout)))
}

#[cfg(test)]
mod essais {
    use super::*;
    use symplect3d::render::try_render_dual;

    fn demande(scene: Decor, numero: i32, obturateur: u32) -> Demande {
        let (width, height) = (160, 90);
        let cfg = RenderConfig {
            width,
            height,
            frame: 45,
            fps: 30,
            samples: 2,
        };
        Demande {
            numero,
            scene,
            gpu: false,
            cfg,
            obturateur,
        }
    }

    fn decors() -> Vec<Decor> {
        (0..)
            .map_while(|i| Decor::numero(i, Allure::default()))
            .collect()
    }

    #[test]
    fn les_bandes_donnent_les_bits_de_l_image_entiere() {
        assert_eq!(decors().len(), 3);
        for decor in decors() {
            let d = demande(decor, 10, 0);
            let scene = decor.construire();
            let entier = try_render_dual(scene.as_ref(), &CpuRayonBackend::new(), d.cfg).unwrap();
            let (mut beauty, mut clay) = (Vec::new(), Vec::new());
            let qa = rendre(&d, |y, b, c| {
                assert_eq!(beauty.len(), (y * d.cfg.width * 3) as usize);
                beauty.extend_from_slice(&b.rgb);
                clay.extend_from_slice(&c.rgb);
                Ok(())
            })
            .unwrap()
            .unwrap();
            assert!(qa.pass);
            assert!(beauty == entier.beauty.rgb && clay == entier.clay.rgb);
            let attendu = QaReport::evaluate(scene.name(), 45, &entier);
            assert_eq!(qa.geometry_hash_hex, attendu.geometry_hash_hex);
        }
    }

    #[test]
    fn annulation_et_demande_invalide() {
        ANNULE.store(5, Ordering::Relaxed);
        let scene = Decor::Moteur(BuiltinScene::SnowShoreMacro);
        assert!(rendre(&demande(scene, 5, 0), |_, _, _| Ok(()))
            .unwrap()
            .is_none());
        assert!(rendre(&demande(scene, 6, 2), |_, _, _| Ok(()))
            .unwrap()
            .is_some());
        let mut vide = demande(scene, 7, 0);
        vide.cfg.width = 0;
        assert!(rendre(&vide, |_, _, _| Ok(())).is_err());
        let mut sans_gpu = demande(Decor::Promenade(Allure::default()), 8, 0);
        sans_gpu.gpu = true;
        assert!(rendre(&sans_gpu, |_, _, _| Ok(())).is_err());
    }

    /// Sans carte ni pilote Vulkan, même logiciel, cet essai ne vérifie rien et le dit.
    #[test]
    fn le_gpu_par_bandes_reste_proche_du_processeur() {
        if let Err(e) = decrire_gpu() {
            return eprintln!("essai GPU sauté : {e}");
        }
        for &scene in BuiltinScene::all() {
            let image = |gpu| {
                let mut d = demande(Decor::Moteur(scene), 1000, 0);
                // Assez grand pour que le GPU reçoive plusieurs bandes.
                (d.gpu, d.cfg.width, d.cfg.height, d.cfg.samples) = (gpu, 960, 540, 1);
                let (mut rvb, mut bandes) = (Vec::new(), 0);
                let qa = rendre(&d, |_, b, _| {
                    bandes += 1;
                    rvb.extend_from_slice(&b.rgb);
                    Ok(())
                });
                assert!(bandes > 1 && qa.unwrap().unwrap().pass);
                rvb
            };
            let (cpu, gpu) = (image(false), image(true));
            let loin = cpu
                .iter()
                .zip(&gpu)
                .filter(|(a, b)| a.abs_diff(**b) > 2)
                .count();
            assert!(loin * 1000 < cpu.len(), "{loin} valeurs trop différentes");
        }
    }
}
