//! Dessine des images de la promenade sur un ordinateur :
//! cargo run --release --example promenade -- LARGEUR HAUTEUR ÉCHANTILLONS DOSSIER IMAGE...
use pont::promenade::Promenade;
use symplect3d::backend::CpuRayonBackend;
use symplect3d::render::{try_render_dual, RenderConfig};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [l, h, s, dossier, images @ ..] = &args[..] else {
        return Err("LARGEUR HAUTEUR ÉCHANTILLONS DOSSIER IMAGE...".into());
    };
    std::fs::create_dir_all(dossier)?;
    let scene = Promenade::new();
    for image in images {
        let debut = std::time::Instant::now();
        let cfg = RenderConfig {
            width: l.parse()?,
            height: h.parse()?,
            frame: image.parse()?,
            fps: 30,
            samples: s.parse()?,
        };
        let paire = try_render_dual(&scene, &CpuRayonBackend::new(), cfg)?;
        paire
            .beauty
            .save_png(format!("{dossier}/beauty_{:04}.png", cfg.frame))?;
        paire
            .clay
            .save_png(format!("{dossier}/clay_{:04}.png", cfg.frame))?;
        println!(
            "image {image} en {:.0} ms",
            debut.elapsed().as_secs_f32() * 1000.0
        );
    }
    Ok(())
}
