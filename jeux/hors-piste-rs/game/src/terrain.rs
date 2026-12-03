//! Terrain: the world's height grid in tiles, painted in the shader (no textures to download):
//! snow / green hills / ochre canyons blended by region, strata on steep rock, and the roads drawn
//! from the baked road-distance field (asphalt with lines, dirt with ruts, packed snow).
//! Per-vertex data (the standard attributes carry it, so the stock PBR vertex shader works):
//!   COLOR = (snow weight, dirt weight, rock, ground flag: 0.5 sand, 1 ice)
//!   UV_0  = (distance to the road centre, road type)   UV_1 = (distance along the road, signed distance)
use bevy::{
    asset::{RenderAssetUsages, embedded_asset},
    image::{ImageAddressMode, ImageSampler, ImageSamplerDescriptor},
    mesh::{Indices, PrimitiveTopology},
    pbr::{ExtendedMaterial, MaterialExtension},
    prelude::*,
    render::render_resource::{AsBindGroup, Extent3d, TextureDimension, TextureFormat},
    shader::ShaderRef,
};
use hp_sim::world::{World, surf};

pub type TerrainMaterial = ExtendedMaterial<StandardMaterial, TerrainExt>;

#[derive(Asset, AsBindGroup, Reflect, Debug, Clone)]
pub struct TerrainExt {
    /// xyz: direction toward the sun, w: unused
    #[uniform(100)]
    pub sun: Vec4,
    #[texture(101)]
    #[sampler(102)]
    pub noise: Handle<Image>,
}

impl MaterialExtension for TerrainExt {
    fn fragment_shader() -> ShaderRef {
        "embedded://hors_piste/shaders/terrain.wesl".into()
    }
}

pub struct TerrainPlugin;
impl Plugin for TerrainPlugin {
    fn build(&self, app: &mut App) {
        embedded_asset!(app, "shaders/terrain.wesl");
        app.add_plugins(MaterialPlugin::<TerrainMaterial>::default());
    }
}

/// Tileable value noise, 4 independent channels (the shader samples it at several scales).
pub fn noise_texture(size: usize) -> Image {
    let mut px = vec![0u8; size * size * 4];
    for ch in 0..4u32 {
        let cells = [4usize, 8, 16, 32][ch as usize];
        let lattice: Vec<f32> = (0..cells * cells)
            .map(|i| {
                let mut h = (i as u32).wrapping_mul(0x9E37_79B9) ^ (ch.wrapping_mul(0x85EB_CA6B));
                h ^= h >> 15;
                h = h.wrapping_mul(0x2C1B_3C6D);
                h ^= h >> 12;
                (h & 0xffff) as f32 / 65535.0
            })
            .collect();
        for y in 0..size {
            for x in 0..size {
                // two octaves on the tileable lattice
                let mut v = 0.0;
                let mut amp = 0.65;
                for oct in 0..2 {
                    let c = cells << oct;
                    let fx = x as f32 * c as f32 / size as f32;
                    let fy = y as f32 * c as f32 / size as f32;
                    let (ix, iy) = (fx.floor() as usize, fy.floor() as usize);
                    let (u, w) = (fx.fract(), fy.fract());
                    let (u, w) = (u * u * (3.0 - 2.0 * u), w * w * (3.0 - 2.0 * w));
                    let g = |a: usize, b: usize| lattice[((b % c) % cells) * cells + (a % c) % cells] * 0.5 + lattice[((b * 7 + 3) % cells) * cells + (a * 5 + 1) % cells] * 0.5;
                    let n = (g(ix, iy) * (1.0 - u) + g(ix + 1, iy) * u) * (1.0 - w) + (g(ix, iy + 1) * (1.0 - u) + g(ix + 1, iy + 1) * u) * w;
                    v += n * amp;
                    amp = 0.35;
                }
                px[(y * size + x) * 4 + ch as usize] = (v.clamp(0.0, 1.0) * 255.0) as u8;
            }
        }
    }
    let mut img = Image::new(Extent3d { width: size as u32, height: size as u32, depth_or_array_layers: 1 }, TextureDimension::D2, px, TextureFormat::Rgba8Unorm, RenderAssetUsages::RENDER_WORLD);
    img.sampler = ImageSampler::Descriptor(ImageSamplerDescriptor {
        address_mode_u: ImageAddressMode::Repeat,
        address_mode_v: ImageAddressMode::Repeat,
        ..ImageSamplerDescriptor::linear()
    });
    img
}

/// Builds the terrain tiles (`per` cells a side each).
pub fn spawn_terrain(commands: &mut Commands, world: &World, meshes: &mut Assets<Mesh>, material: Handle<TerrainMaterial>, per: usize) {
    let (v, n, cell, half) = (world.v, world.n, world.cell as f32, world.half as f32);
    let h = |i: isize, j: isize| world.heights[(j.clamp(0, v as isize - 1) as usize) * v + i.clamp(0, v as isize - 1) as usize];
    // per-vertex data over the whole grid
    let mut normals = vec![[0.0f32; 3]; v * v];
    let mut col = vec![[0.0f32; 4]; v * v];
    let mut uv0 = vec![[0.0f32; 2]; v * v];
    let mut uv1 = vec![[0.0f32; 2]; v * v];
    for j in 0..v {
        for i in 0..v {
            let k = j * v + i;
            let (ii, jj) = (i as isize, j as isize);
            let dx = (h(ii + 1, jj) - h(ii - 1, jj)) / (2.0 * cell);
            let dz = (h(ii, jj + 1) - h(ii, jj - 1)) / (2.0 * cell);
            let l = (dx * dx + 1.0 + dz * dz).sqrt();
            normals[k] = [-dx / l, 1.0 / l, -dz / l];
            let ny = 1.0 / l;
            let rd = world.road_dist[k];
            let steep = ((0.82 - ny) / 0.2).clamp(0.0, 1.0);
            let rock = if rd > 6.0 { steep } else { 0.0 };
            let flag = match world.ground[k] { g if g == surf::SAND => 0.5, g if g == surf::ICE => 1.0, _ => 0.0 };
            col[k] = [world.bsnow[k], world.bdirt[k], rock, flag];
            uv0[k] = [rd.min(40.0), world.road_type[k] as f32];
            // distance along the road and signed distance (the unsigned one has a V-shaped minimum
            // the 2.5 m mesh cannot resolve; the sign flips where the nearest segment changes)
            let ri = world.road_idx[k];
            if ri >= 0 && rd < 8.0 {
                let road = &world.roads[(ri / 100_000) as usize];
                let si = (ri % 100_000) as usize;
                let (a, b) = (&road.pts[si], &road.pts[(si + 1) % road.pts.len()]);
                let (x, z) = (-world.half + i as f64 * world.cell, -world.half + j as f64 * world.cell);
                let (ex, ez) = (b.x - a.x, b.z - a.z);
                let l2 = (ex * ex + ez * ez).max(1e-9);
                let t = (((x - a.x) * ex + (z - a.z) * ez) / l2).clamp(0.0, 1.0);
                let side = if ex * (z - a.z) - ez * (x - a.x) < 0.0 { -1.0 } else { 1.0 };
                uv1[k] = [(a.s + t * l2.sqrt()) as f32, side * rd.min(40.0)];
            }
        }
    }
    let tiles = n / per;
    for tj in 0..tiles {
        for ti in 0..tiles {
            let vi = per + 1;
            let mut pos = Vec::with_capacity(vi * vi);
            let (mut nor, mut c, mut a, mut b) = (Vec::with_capacity(vi * vi), Vec::with_capacity(vi * vi), Vec::with_capacity(vi * vi), Vec::with_capacity(vi * vi));
            for j in 0..vi {
                for i in 0..vi {
                    let (gi, gj) = (ti * per + i, tj * per + j);
                    let k = gj * v + gi;
                    pos.push([-half + gi as f32 * cell, world.heights[k], -half + gj as f32 * cell]);
                    nor.push(normals[k]);
                    c.push(col[k]);
                    a.push(uv0[k]);
                    b.push(uv1[k]);
                }
            }
            let mut idx = Vec::with_capacity(per * per * 6);
            for j in 0..per {
                for i in 0..per {
                    let p = (j * vi + i) as u32;
                    let (q, r, s) = (p + 1, p + vi as u32, p + vi as u32 + 1);
                    // same diagonal as the physics heightfield and World::height_at: (i,j)->(i+1,j+1)
                    idx.extend_from_slice(&[p, s, q, p, r, s]);
                }
            }
            let mut m = Mesh::new(PrimitiveTopology::TriangleList, RenderAssetUsages::RENDER_WORLD);
            m.insert_attribute(Mesh::ATTRIBUTE_POSITION, pos);
            m.insert_attribute(Mesh::ATTRIBUTE_NORMAL, nor);
            m.insert_attribute(Mesh::ATTRIBUTE_COLOR, c);
            m.insert_attribute(Mesh::ATTRIBUTE_UV_0, a);
            m.insert_attribute(Mesh::ATTRIBUTE_UV_1, b);
            m.insert_indices(Indices::U32(idx));
            commands.spawn((Mesh3d(meshes.add(m)), MeshMaterial3d(material.clone())));
        }
    }
}
