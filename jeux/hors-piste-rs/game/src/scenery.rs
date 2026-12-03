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

/// A model's vertex data in its own frame (colours linear, normals unit), triangle indices.
struct Model {
    pos: Vec<Vec3>,
    nrm: Vec<Vec3>,
    col: Vec<[f32; 3]>,
    idx: Vec<u32>,
    flat: bool,
}

fn load_model(p: &PropDef, o: MeshOpts) -> Model {
    let pos: Vec<Vec3> = bytes(p.pos).chunks_exact(12).map(|b| Vec3::from_array([0, 4, 8].map(|k| f32::from_le_bytes(b[k..k + 4].try_into().unwrap())))).collect();
    assert_eq!(pos.len(), p.n);
    let nrm: Vec<Vec3> = if o.dome {
        pos.iter().map(|v| Vec3::new(v.x, p.h, v.z).normalize()).collect()
    } else {
        bytes(p.nrm).chunks_exact(3).map(|b| Vec3::new(b[0] as i8 as f32, b[1] as i8 as f32, b[2] as i8 as f32).normalize_or(Vec3::Y)).collect()
    };
    // sqrt-encoded linear colours
    let mut col: Vec<[f32; 3]> = bytes(p.col).chunks_exact(3).map(|b| { let f = |x: u8| { let v = x as f32 / 255.0; v * v }; [f(b[0]), f(b[1]), f(b[2])] }).collect();
    if o.grey > 0.0 {
        let lum = |c: &[f32; 3]| c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722;
        let mean = col.iter().map(lum).sum::<f32>() / col.len() as f32;
        let k = o.grey / mean.max(1e-4);
        for c in &mut col {
            let l = (lum(c) * k).min(1.0);
            *c = [l, l, l];
        }
    }
    let idx: Vec<u32> = if p.i32 {
        bytes(p.idx).chunks_exact(4).map(|b| u32::from_le_bytes(b.try_into().unwrap())).collect()
    } else {
        bytes(p.idx).chunks_exact(2).map(|b| u16::from_le_bytes(b.try_into().unwrap()) as u32).collect()
    };
    Model { pos, nrm, col, idx, flat: o.flat }
}

/// Bakes every instance of a chunk into one mesh: one draw per chunk and model instead of one
/// entity per tree (the per-entity work, not the GPU, was what limited the frame rate).
fn merge(model: &Model, insts: &[&hp_sim::scenery::Instance]) -> Mesh {
    let (mut pos, mut nrm, mut col, mut idx) = (Vec::new(), Vec::new(), Vec::new(), Vec::new());
    for inst in insts {
        let m = Mat4::from_cols_array(&inst.matrix());
        let nm = Mat3::from_mat4(m).inverse().transpose();
        let tint = inst.color.unwrap_or([1.0, 1.0, 1.0]);
        if model.flat {
            // faceted: three vertices per triangle, the face normal after the transform
            for t in model.idx.chunks_exact(3) {
                let p: [Vec3; 3] = std::array::from_fn(|k| m.transform_point3(model.pos[t[k] as usize]));
                let n = (p[1] - p[0]).cross(p[2] - p[0]).normalize_or(Vec3::Y);
                for (k, &i) in t.iter().enumerate() {
                    idx.push(pos.len() as u32);
                    pos.push(p[k].to_array());
                    nrm.push(n.to_array());
                    let c = model.col[i as usize];
                    col.push([c[0] * tint[0], c[1] * tint[1], c[2] * tint[2], 1.0]);
                }
            }
            continue;
        }
        let base = pos.len() as u32;
        for i in 0..model.pos.len() {
            pos.push(m.transform_point3(model.pos[i]).to_array());
            nrm.push((nm * model.nrm[i]).normalize_or(Vec3::Y).to_array());
            let c = model.col[i];
            col.push([c[0] * tint[0], c[1] * tint[1], c[2] * tint[2], 1.0]);
        }
        idx.extend(model.idx.iter().map(|i| i + base));
    }
    let mut mesh = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
    mesh.insert_attribute(Mesh::ATTRIBUTE_POSITION, pos);
    mesh.insert_attribute(Mesh::ATTRIBUTE_NORMAL, nrm);
    mesh.insert_attribute(Mesh::ATTRIBUTE_COLOR, col);
    mesh.insert_indices(Indices::U32(idx));
    mesh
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

/// Returns the materials used (the warm-up draws each once).
pub fn spawn_scenery(commands: &mut Commands, scenery: &Scenery, far: f32, meshes: &mut Assets<Mesh>, mats: &mut Assets<FoliageMaterial>) -> Vec<Handle<FoliageMaterial>> {
    let defs: HashMap<String, Vec<PropDef>> = serde_json::from_str(PROPS_JSON).expect("props.json");
    let mut models: HashMap<(String, String, u8), Model> = HashMap::new();
    let mut mat_cache: HashMap<u8, Handle<FoliageMaterial>> = HashMap::new();
    let (mut chunks, mut verts) = (0usize, 0usize);
    for g in &scenery.groups {
        let Some((set, opts, params, rough)) = group_look(g.kind) else { continue };
        let Some(def) = defs.get(set).and_then(|l| l.iter().find(|p| p.name == g.variant)) else {
            warn!("scenery: no model {set}/{}", g.variant);
            continue;
        };
        let okey = (opts.grey > 0.0) as u8 | (opts.dome as u8) << 1 | (opts.flat as u8) << 2;
        let model = models.entry((set.to_string(), g.variant.to_string(), okey)).or_insert_with(|| load_model(def, opts));
        let double = !matches!(g.kind, GroupKind::Rock | GroupKind::Outcrop | GroupKind::Cactus);
        // tints are baked into the vertex colours: one material per kind
        let mat = mat_cache
            .entry(g.kind as u8)
            .or_insert_with(|| {
                mats.add(FoliageMaterial {
                    base: StandardMaterial {
                        base_color: Color::WHITE,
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
        let range = VisibilityRange { start_margin: 0.0..0.0, end_margin: far * g.reach..far * g.reach, use_aabb: true };
        for (_key, list) in g.buckets() {
            let insts: Vec<_> = list.iter().map(|&i| &g.instances[i]).collect();
            let mesh = merge(model, &insts);
            verts += mesh.count_vertices();
            let mut e = commands.spawn((Mesh3d(meshes.add(mesh)), MeshMaterial3d(mat.clone()), Transform::IDENTITY, range.clone()));
            if !g.cast {
                e.insert(NotShadowCaster);
            }
            chunks += 1;
        }
    }
    info!("scenery: {chunks} chunk meshes, {verts} vertices");
    mat_cache.into_values().collect()
}

/// A tiny triangle with the scenery meshes' vertex layout (position, normal, colour).
pub fn warm_mesh() -> Mesh {
    let mut m = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
    m.insert_attribute(Mesh::ATTRIBUTE_POSITION, vec![[0.0f32, 0.0, 0.0], [0.1, 0.0, 0.0], [0.0, 0.1, 0.0]]);
    m.insert_attribute(Mesh::ATTRIBUTE_NORMAL, vec![[0.0f32, 0.0, 1.0]; 3]);
    m.insert_attribute(Mesh::ATTRIBUTE_COLOR, vec![[1.0f32, 1.0, 1.0, 1.0]; 3]);
    m.insert_indices(Indices::U32(vec![0, 1, 2]));
    m
}
