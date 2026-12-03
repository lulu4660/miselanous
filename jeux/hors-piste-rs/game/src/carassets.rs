//! Car models (licensed CC BY, see assets/credits.json): decoded once from the embedded blob
//! (tools/export-assets.mjs), then each car instance gets its own paint (livery colour, stripes,
//! dirt) and brake-light materials; geometry and the other materials are shared.
use crate::paint::{PaintExt, PaintMaterial};
use bevy::{
    asset::RenderAssetUsages,
    image::{CompressedImageFormats, ImageSampler, ImageType},
    mesh::{Indices, PrimitiveTopology},
    prelude::*,
};
use serde::Deserialize;
use std::collections::HashMap;

const CARS_JSON: &str = include_str!("../assets/cars.json");
const CARS_BIN: &[u8] = include_bytes!("../assets/cars.bin");
const TEXTURES: [(&[u8], &str); 9] = [
    (include_bytes!("../assets/tex/0.jpg"), "jpg"),
    (include_bytes!("../assets/tex/1.jpg"), "jpg"),
    (include_bytes!("../assets/tex/2.jpg"), "jpg"),
    (include_bytes!("../assets/tex/3.png"), "png"),
    (include_bytes!("../assets/tex/4.jpg"), "jpg"),
    (include_bytes!("../assets/tex/5.png"), "png"),
    (include_bytes!("../assets/tex/6.jpg"), "jpg"),
    (include_bytes!("../assets/tex/7.jpg"), "jpg"),
    (include_bytes!("../assets/tex/8.jpg"), "jpg"),
];

#[derive(Deserialize)]
struct Manifest {
    textures: Vec<String>,
    cars: HashMap<String, CarDef>,
}
#[derive(Deserialize, Clone)]
pub struct MatDef {
    pub name: String,
    pub role: String,
    pub color: [f32; 3],
    pub opacity: f32,
    pub tex: i32,
    pub metal: f32,
    pub rough: f32,
    pub alpha: String,
    pub cutoff: f32,
}
#[derive(Deserialize, Clone, Copy)]
pub struct WheelDef {
    pub x: f32,
    pub y: f32,
    pub z: f32,
    pub r: f32,
}
#[derive(Deserialize, Clone, Copy)]
pub struct Bounds {
    pub min: [f32; 3],
    pub max: [f32; 3],
}
#[derive(Deserialize)]
struct PartDef {
    slot: Option<String>,
    mat: usize,
    n: usize,
    i32: bool,
    pos: [usize; 2],
    nrm: [usize; 2],
    uv: [usize; 2],
    idx: [usize; 2],
}
#[derive(Deserialize)]
struct CarDef {
    mats: Vec<MatDef>,
    parts: Vec<PartDef>,
    wheels: HashMap<String, WheelDef>,
    bounds: Bounds,
}

pub struct CarPart {
    pub slot: Option<usize>,
    pub mat: usize,
    pub mesh: Handle<Mesh>,
}
pub struct CarModel {
    pub mats: Vec<MatDef>,
    /// Shared materials (None for paint and brake, made per instance).
    pub shared: Vec<Option<Handle<StandardMaterial>>>,
    pub parts: Vec<CarPart>,
    /// FL, FR, RL, RR
    pub wheels: [WheelDef; 4],
    pub bounds: Bounds,
    pub textures: Vec<Option<Handle<Image>>>,
}

#[derive(Resource, Default)]
pub struct CarModels(pub HashMap<String, CarModel>);

pub const SLOTS: [&str; 4] = ["FL", "FR", "RL", "RR"];

fn slice<T: Copy>(r: [usize; 2], read: impl Fn(&[u8]) -> T, size: usize) -> Vec<T> {
    CARS_BIN[r[0]..r[0] + r[1]].chunks_exact(size).map(read).collect()
}

/// The models' number plates use a real-world plate atlas: replace it with plain warm-grey plates
/// (the atlas is alpha-blended: transparent everywhere but the two plate backgrounds).
fn plain_plates() -> Image {
    let (w, h) = (256usize, 256usize);
    let mut px = vec![0u8; w * h * 4];
    for y in 191..255 {
        for x in 0..w {
            let x0 = x % 128;
            let rim = !(5..123).contains(&x0) || !(196..251).contains(&y);
            let c: [u8; 4] = if x0 == 0 || x0 == 127 { [0, 0, 0, 0] } else if rim { [58, 52, 64, 255] } else { [207, 195, 173, 255] };
            px[(y * w + x) * 4..(y * w + x) * 4 + 4].copy_from_slice(&c);
        }
    }
    Image::new(
        bevy::render::render_resource::Extent3d { width: w as u32, height: h as u32, depth_or_array_layers: 1 },
        bevy::render::render_resource::TextureDimension::D2,
        px,
        bevy::render::render_resource::TextureFormat::Rgba8UnormSrgb,
        RenderAssetUsages::RENDER_WORLD,
    )
}

pub fn load_car_models(mut commands: Commands, mut meshes: ResMut<Assets<Mesh>>, mut images: ResMut<Assets<Image>>, mut mats: ResMut<Assets<StandardMaterial>>) {
    let man: Manifest = serde_json::from_str(CARS_JSON).expect("cars.json");
    assert_eq!(man.textures.len(), TEXTURES.len(), "embedded textures out of date: run tools/export-assets.mjs");
    let textures: Vec<Handle<Image>> = TEXTURES
        .iter()
        .map(|(bytes, ext)| {
            let img = Image::from_buffer(bytes, ImageType::Extension(ext), CompressedImageFormats::NONE, true, ImageSampler::Default, RenderAssetUsages::RENDER_WORLD)
                .expect("car texture");
            images.add(img)
        })
        .collect();
    let plates = images.add(plain_plates());
    let mut out = HashMap::new();
    for (id, def) in man.cars {
        let shared = def
            .mats
            .iter()
            .map(|m| {
                if m.role == "paint" || m.role == "brake" {
                    return None;
                }
                let tex = if m.name.to_lowercase().contains("numberplates") { Some(plates.clone()) } else if m.tex >= 0 { Some(textures[m.tex as usize].clone()) } else { None };
                let mut sm = StandardMaterial {
                    base_color: Color::srgb(m.color[0], m.color[1], m.color[2]),
                    base_color_texture: tex,
                    metallic: m.metal,
                    perceptual_roughness: m.rough.max(0.05),
                    double_sided: true,
                    cull_mode: None,
                    ..default()
                };
                if m.role == "glass" {
                    sm.base_color = sm.base_color.with_alpha(m.opacity.max(0.35));
                    sm.alpha_mode = AlphaMode::Blend;
                    sm.perceptual_roughness = 0.05;
                    sm.metallic = 0.25;
                } else if m.alpha == "BLEND" {
                    sm.base_color = sm.base_color.with_alpha(m.opacity);
                    sm.alpha_mode = AlphaMode::Blend;
                } else if m.alpha == "MASK" {
                    sm.alpha_mode = AlphaMode::Mask(m.cutoff);
                }
                Some(mats.add(sm))
            })
            .collect();
        let floor = def.bounds.min[1];
        let parts = def
            .parts
            .iter()
            .map(|p| {
                let pos: Vec<[f32; 3]> = slice(p.pos, |b| [f32::from_le_bytes(b[0..4].try_into().unwrap()), f32::from_le_bytes(b[4..8].try_into().unwrap()), f32::from_le_bytes(b[8..12].try_into().unwrap())], 12);
                let nrm: Vec<[f32; 3]> = slice(p.nrm, |b| {
                    let v = Vec3::new(b[0] as i8 as f32, b[1] as i8 as f32, b[2] as i8 as f32) / 127.0;
                    v.normalize_or(Vec3::Y).to_array()
                }, 3);
                let uv: Vec<[f32; 2]> = slice(p.uv, |b| [f32::from_le_bytes(b[0..4].try_into().unwrap()), f32::from_le_bytes(b[4..8].try_into().unwrap())], 8);
                // uv_b: (lateral x, height above the body's floor), for the stripes and the dirt line
                let uv_b: Vec<[f32; 2]> = pos.iter().map(|p| [p[0], p[1] - floor]).collect();
                assert_eq!(pos.len(), p.n);
                let idx = if p.i32 {
                    Indices::U32(slice(p.idx, |b| u32::from_le_bytes(b[0..4].try_into().unwrap()), 4))
                } else {
                    Indices::U16(slice(p.idx, |b| u16::from_le_bytes(b[0..2].try_into().unwrap()), 2))
                };
                let mut mesh = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
                mesh.insert_attribute(Mesh::ATTRIBUTE_POSITION, pos);
                mesh.insert_attribute(Mesh::ATTRIBUTE_NORMAL, nrm);
                mesh.insert_attribute(Mesh::ATTRIBUTE_UV_0, uv);
                mesh.insert_attribute(Mesh::ATTRIBUTE_UV_1, uv_b);
                mesh.insert_indices(idx);
                CarPart { slot: p.slot.as_deref().and_then(|s| SLOTS.iter().position(|x| *x == s)), mat: p.mat, mesh: meshes.add(mesh) }
            })
            .collect();
        let wheels = SLOTS.map(|s| def.wheels[s]);
        out.insert(id, CarModel { mats: def.mats, shared, parts, wheels, bounds: def.bounds, textures: textures.iter().cloned().map(Some).collect() });
    }
    commands.insert_resource(CarModels(out));
}

/// Per-instance materials of a spawned car (dirt / brake glow are animated through them).
#[derive(Component)]
pub struct CarLook {
    pub paint: Handle<PaintMaterial>,
    pub brake: Vec<Handle<StandardMaterial>>,
    /// FL, FR, RL, RR wheel pivots (children of the model node), at the model's hubs.
    pub wheel_nodes: [Entity; 4],
    pub wheels: [WheelDef; 4],
    pub brake_glow: f32,
}

pub struct Livery {
    pub primary: Color,
    pub secondary: Option<Color>,
}

/// Spawns the visual car under `parent` (the body node the physics pose drives), model placed by
/// `offset` (hub alignment computed by the caller from the physics spec). Returns the look.
pub fn spawn_car_model(
    commands: &mut Commands,
    parent: Entity,
    model: &CarModel,
    livery: &Livery,
    offset: Vec3,
    paints: &mut Assets<PaintMaterial>,
    mats: &mut Assets<StandardMaterial>,
) -> CarLook {
    let paint = paints.add(PaintMaterial {
        base: StandardMaterial { base_color: livery.primary, perceptual_roughness: 0.34, metallic: 0.15, clearcoat: 0.8, clearcoat_perceptual_roughness: 0.1, double_sided: true, cull_mode: None, ..default() },
        extension: PaintExt::new(livery.secondary, model.bounds.min[1]),
    });
    let model_node = commands.spawn((Transform::from_translation(offset), Visibility::default())).id();
    commands.entity(parent).add_child(model_node);
    let wheel_nodes = model.wheels.map(|w| {
        let n = commands.spawn((Transform::from_xyz(w.x, w.y, w.z), Visibility::default())).id();
        commands.entity(model_node).add_child(n);
        n
    });
    let mut brake = Vec::new();
    for p in &model.parts {
        let m = &model.mats[p.mat];
        let target = p.slot.map(|s| wheel_nodes[s]).unwrap_or(model_node);
        let child = if m.role == "paint" {
            commands.spawn((Mesh3d(p.mesh.clone()), MeshMaterial3d(paint.clone()))).id()
        } else if m.role == "brake" {
            // the glow is not masked by the light atlas (on some models its lens area is near black)
            let h = mats.add(StandardMaterial {
                base_color: Color::srgb(m.color[0], m.color[1], m.color[2]),
                base_color_texture: if m.tex >= 0 { model.textures[m.tex as usize].clone() } else { None },
                emissive: LinearRgba::rgb(1.0, 0.16, 0.1) * 0.05,
                perceptual_roughness: 0.3,
                double_sided: true,
                cull_mode: None,
                ..default()
            });
            brake.push(h.clone());
            commands.spawn((Mesh3d(p.mesh.clone()), MeshMaterial3d(h))).id()
        } else {
            let h = model.shared[p.mat].clone().expect("shared material");
            commands.spawn((Mesh3d(p.mesh.clone()), MeshMaterial3d(h))).id()
        };
        commands.entity(target).add_child(child);
    }
    CarLook { paint, brake, wheel_nodes, wheels: model.wheels, brake_glow: 0.0 }
}
