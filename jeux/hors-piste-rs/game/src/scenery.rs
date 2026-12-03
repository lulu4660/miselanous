//! Scenery: the licensed vegetation and rock models placed by `hp_sim::scenery` (exact port of
//! the JS placement). One entity per instance sharing its variant's mesh and its group's
//! material, so the renderer batches them; a distance limit per group (the JS `reach`).
use bevy::{
    asset::{RenderAssetUsages, embedded_asset},
    camera::visibility::VisibilityRange,
    light::NotShadowCaster,
    mesh::{Indices, PrimitiveTopology},
    pbr::{ExtendedMaterial, MaterialExtension},
    prelude::*,
    render::render_resource::AsBindGroup,
    shader::ShaderRef,
};
use hp_sim::scenery::{GroupKind, Scenery};
use serde::Deserialize;
use std::collections::HashMap;

const PROPS_JSON: &str = include_str!("../assets/props.json");
const PROPS_BIN: &[u8] = include_bytes!("../assets/props.bin");

pub type FoliageMaterial = ExtendedMaterial<StandardMaterial, FoliageExt>;

#[derive(Asset, AsBindGroup, Reflect, Debug, Clone)]
pub struct FoliageExt {
    /// x: snow on top, y: dark undersides, z: rosette normals
    #[uniform(100)]
    pub params: Vec4,
}
impl MaterialExtension for FoliageExt {
    fn fragment_shader() -> ShaderRef {
        "embedded://hors_piste/shaders/foliage.wesl".into()
    }
}

pub struct SceneryPlugin;
impl Plugin for SceneryPlugin {
    fn build(&self, app: &mut App) {
        embedded_asset!(app, "shaders/foliage.wesl");
        app.add_plugins(MaterialPlugin::<FoliageMaterial>::default());
    }
}

#[derive(Deserialize)]
struct PropDef {
    name: String,
    h: f32,
    n: usize,
    i32: bool,
    pos: [usize; 2],
    nrm: [usize; 2],
    col: [usize; 2],
    idx: [usize; 2],
}

#[derive(Clone, Copy, Default)]
struct MeshOpts {
    /// replace colours by their luminance, rescaled so the model's mean is this (then tinted)
    grey: f32,
    /// normals pointing up and out from the base centre (clumps of single-plane leaves)
    dome: bool,
    /// faceted (outcrops, like the cliffs)
    flat: bool,
}

fn bytes(r: [usize; 2]) -> &'static [u8] {
    &PROPS_BIN[r[0]..r[0] + r[1]]
}

fn build_mesh(p: &PropDef, o: MeshOpts) -> Mesh {
    let pos: Vec<[f32; 3]> = bytes(p.pos).chunks_exact(12).map(|b| [0, 4, 8].map(|k| f32::from_le_bytes(b[k..k + 4].try_into().unwrap()))).collect();
    assert_eq!(pos.len(), p.n);
    let nrm: Vec<[f32; 3]> = if o.dome {
        pos.iter().map(|v| Vec3::new(v[0], p.h, v[2]).normalize().to_array()).collect()
    } else {
        bytes(p.nrm).chunks_exact(3).map(|b| Vec3::new(b[0] as i8 as f32, b[1] as i8 as f32, b[2] as i8 as f32).normalize_or(Vec3::Y).to_array()).collect()
    };
    // sqrt-encoded linear colours
    let mut col: Vec<[f32; 4]> = bytes(p.col).chunks_exact(3).map(|b| { let f = |x: u8| { let v = x as f32 / 255.0; v * v }; [f(b[0]), f(b[1]), f(b[2]), 1.0] }).collect();
    if o.grey > 0.0 {
        let lum = |c: &[f32; 4]| c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722;
        let mean = col.iter().map(lum).sum::<f32>() / col.len() as f32;
        let k = o.grey / mean.max(1e-4);
        for c in &mut col {
            let l = (lum(c) * k).min(1.0);
            *c = [l, l, l, 1.0];
        }
    }
    let idx = if p.i32 {
        Indices::U32(bytes(p.idx).chunks_exact(4).map(|b| u32::from_le_bytes(b.try_into().unwrap())).collect())
    } else {
        Indices::U16(bytes(p.idx).chunks_exact(2).map(|b| u16::from_le_bytes(b.try_into().unwrap())).collect())
    };
    let mut m = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
    m.insert_attribute(Mesh::ATTRIBUTE_POSITION, pos);
    m.insert_attribute(Mesh::ATTRIBUTE_NORMAL, nrm);
    m.insert_attribute(Mesh::ATTRIBUTE_COLOR, col);
    m.insert_indices(idx);
    if o.flat {
        m.duplicate_vertices();
        m.compute_flat_normals();
    }
    m
}

/// Which model set, mesh options and look each scenery group uses.
fn group_look(kind: GroupKind) -> Option<(&'static str, MeshOpts, Vec4, f32)> {
    // (props.json kind, mesh options, foliage params, roughness)
    Some(match kind {
        GroupKind::FirSnow => ("pine", MeshOpts::default(), Vec4::new(1.0, 1.0, 0.0, 0.0), 0.95),
        GroupKind::FirGreen => ("pine", MeshOpts::default(), Vec4::new(0.0, 1.0, 0.0, 0.0), 0.95),
        GroupKind::Tree => ("tree", MeshOpts::default(), Vec4::ZERO, 0.95),
        GroupKind::Fern => ("bush", MeshOpts { dome: true, ..default() }, Vec4::new(0.0, 0.0, 1.0, 0.0), 0.9),
        GroupKind::Agave => ("bush", MeshOpts { dome: true, grey: 0.5, ..default() }, Vec4::new(0.0, 0.0, 1.0, 0.0), 0.9),
        GroupKind::Rock => ("rock", MeshOpts { grey: 0.8, ..default() }, Vec4::ZERO, 1.0),
        GroupKind::Outcrop => ("mesa", MeshOpts { flat: true, ..default() }, Vec4::ZERO, 1.0),
        GroupKind::Cactus => ("cactus", MeshOpts::default(), Vec4::ZERO, 0.8),
        _ => return None, // grass, flowers, posts: procedural in the JS game, not ported yet
    })
}

pub fn spawn_scenery(commands: &mut Commands, scenery: &Scenery, far: f32, meshes: &mut Assets<Mesh>, mats: &mut Assets<FoliageMaterial>) {
    let defs: HashMap<String, Vec<PropDef>> = serde_json::from_str(PROPS_JSON).expect("props.json");
    let mut mesh_cache: HashMap<(String, String, u8), Handle<Mesh>> = HashMap::new();
    let mut mat_cache: HashMap<(u8, [u32; 3], bool), Handle<FoliageMaterial>> = HashMap::new();
    let mut count = 0usize;
    for g in &scenery.groups {
        let Some((set, opts, params, rough)) = group_look(g.kind) else { continue };
        let Some(def) = defs.get(set).and_then(|l| l.iter().find(|p| p.name == g.variant)) else {
            warn!("scenery: no model {set}/{}", g.variant);
            continue;
        };
        let okey = (opts.grey > 0.0) as u8 | (opts.dome as u8) << 1 | (opts.flat as u8) << 2;
        let mesh = mesh_cache.entry((set.to_string(), g.variant.to_string(), okey)).or_insert_with(|| meshes.add(build_mesh(def, opts))).clone();
        let double = !matches!(g.kind, GroupKind::Rock | GroupKind::Outcrop | GroupKind::Cactus);
        let range = VisibilityRange::abrupt(0.0, far * g.reach);
        for inst in &g.instances {
            let tint = inst.color.unwrap_or([1.0, 1.0, 1.0]);
            let mkey = (g.kind as u8, tint.map(f32::to_bits), double);
            let mat = mat_cache
                .entry(mkey)
                .or_insert_with(|| {
                    mats.add(FoliageMaterial {
                        base: StandardMaterial {
                            base_color: Color::LinearRgba(LinearRgba::rgb(tint[0], tint[1], tint[2])),
                            perceptual_roughness: rough,
                            reflectance: 0.2,
                            double_sided: double,
                            cull_mode: if double { None } else { Some(bevy::render::render_resource::Face::Back) },
                            ..default()
                        },
                        extension: FoliageExt { params },
                    })
                })
                .clone();
            let t = Transform::from_matrix(Mat4::from_cols_array(&inst.matrix()));
            let mut e = commands.spawn((Mesh3d(mesh.clone()), MeshMaterial3d(mat), t, range.clone()));
            if !g.cast {
                e.insert(NotShadowCaster);
            }
            count += 1;
        }
    }
    info!("scenery: {count} instances");
}
