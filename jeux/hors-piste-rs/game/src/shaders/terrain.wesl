// Terrain painting (see terrain.rs for the per-vertex data layout). Colours follow the JS game:
// region colours in sRGB (converted), road and rock colours in linear.
import bevy_pbr::render::{
    pbr_fragment::pbr_input_from_standard_material,
    forward_io::{VertexOutput, FragmentOutput},
    pbr_functions::{apply_pbr_lighting, main_pass_post_lighting_processing},
};
import bevy_pbr::render::mesh_view_bindings::view;

struct Terrain {
    sun: vec4<f32>,
}

@group(constants::MATERIAL_BIND_GROUP) @binding(100) var<uniform> terrain: Terrain;
@group(constants::MATERIAL_BIND_GROUP) @binding(101) var noise_tex: texture_2d<f32>;
@group(constants::MATERIAL_BIND_GROUP) @binding(102) var noise_smp: sampler;

fn srgb(c: vec3<f32>) -> vec3<f32> { return pow(c, vec3<f32>(2.2)); }
fn nz(p: vec2<f32>) -> vec4<f32> { return textureSample(noise_tex, noise_smp, p / 256.0 * 4.0); }

@fragment
fn fragment(in: VertexOutput, @builtin(front_facing) is_front: bool) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);
    let wp = in.world_position.xyz;
    let w_snow = in.color.r;
    let w_dirt = in.color.g;
    let rock = in.color.b;
    let flag = in.color.a;
    let w_asph = clamp(1.0 - w_snow - w_dirt, 0.0, 1.0);
    let road_d = in.uv.x;
    let road_type = in.uv.y;
    let road_s = in.uv_b.x;
    let road_ds = in.uv_b.y;

    // --- region colours with large tone patches
    let n1 = nz(wp.xz * 0.02).r;
    let n2 = nz(wp.xz * 0.09 + vec2<f32>(5.0, 0.0)).g;
    let snow = mix(srgb(vec3<f32>(0.933, 0.953, 0.984)), srgb(vec3<f32>(0.839, 0.878, 0.949)), n2 * 0.6);
    var grass = mix(srgb(vec3<f32>(0.525, 0.706, 0.361)), srgb(vec3<f32>(0.659, 0.714, 0.369)), n1);
    grass = mix(grass, srgb(vec3<f32>(0.373, 0.604, 0.306)), n2 * 0.4);
    // slopes facing the low sun go yellow-green, the shaded ones cool blue-green
    let ndl = dot(normalize(in.world_normal), normalize(terrain.sun.xyz));
    let tint = select(srgb(vec3<f32>(0.31, 0.549, 0.431)), srgb(vec3<f32>(0.706, 0.769, 0.353)), ndl > 0.55);
    grass = mix(grass, tint, min(1.0, abs(ndl - 0.55) * 1.6) * 0.5);
    // sand patches: the per-vertex flag is coarse (2.5 m grid), so break its edge with noise
    let edge_n = (nz(wp.xz * 0.35).b - 0.5) * 0.5;
    let sandy = smoothstep(0.15, 0.4, flag + edge_n) * (1.0 - smoothstep(0.7, 0.85, flag));
    var dirt = mix(srgb(vec3<f32>(0.725, 0.502, 0.333)), srgb(vec3<f32>(0.878, 0.659, 0.416)), sandy);
    dirt = mix(dirt, srgb(vec3<f32>(0.812, 0.506, 0.322)), n1 * 0.6);
    var col = snow * w_snow + grass * w_asph + dirt * w_dirt;
    col = mix(col, srgb(vec3<f32>(0.749, 0.890, 0.949)), smoothstep(0.78, 0.92, flag)); // frozen lake

    // --- ground detail: grass patches, gravel specks on dirt, snow glitter
    let nA = nz(wp.xz * 0.045).g;
    let nB = nz(wp.xz * 0.6).b;
    let nC = nz(wp.xz * 2.3 + vec2<f32>(0.37)).a;
    col *= 1.0 + w_asph * ((nA - 0.5) * 0.22 + (nB - 0.5) * 0.08);
    col *= 1.0 + w_dirt * ((smoothstep(0.62, 0.74, nC) - smoothstep(0.2, 0.32, nC)) * 0.12 + (nA - 0.5) * 0.1);
    let cam = view.world_position.xz;
    let gl = nz(wp.xz * 3.7 + cam * 0.06).a * nz(wp.zx * 2.9 - cam * 0.05).r;
    let spark = smoothstep(0.5, 0.62, gl) * w_snow * (1.0 - rock) * 0.9;

    // --- rock faces: granite in the snow, mossy stone in the hills, sandstone strata in the canyons
    if (rock > 0.02) {
        let nn = nz(wp.xz * 0.015).r;
        let yy = wp.y * 0.42 + nn * 1.1;
        let id = floor(yy + 0.35 * sin(yy * 2.7 + nn * 4.0));
        let m5 = id - 4.0 * floor(id / 4.0);
        var sand = vec3<f32>(0.93, 0.78, 0.6);
        if (m5 < 1.0) { sand = vec3<f32>(0.78, 0.41, 0.25); } else if (m5 < 2.0) { sand = vec3<f32>(0.89, 0.62, 0.42); } else if (m5 < 3.0) { sand = vec3<f32>(0.66, 0.31, 0.23); }
        let granite = vec3<f32>(0.56, 0.57, 0.64) * (0.85 + 0.25 * nn);
        let moss = vec3<f32>(0.58, 0.6, 0.5) * (0.85 + 0.25 * nn);
        let rc = granite * w_snow + moss * w_asph + sand * w_dirt;
        col = mix(col, rc, smoothstep(0.15, 0.7, rock));
        // faceted look on steep faces
        var fN = normalize(cross(dpdy(wp), dpdx(wp)));
        if (dot(fN, pbr_input.N) < 0.0) { fN = -fN; }
        pbr_input.N = normalize(mix(pbr_input.N, fN, smoothstep(0.35, 0.8, rock) * 0.5));
    }

    // --- roads from the distance field (carriageway edge at 4.2 m)
    if (road_d < 5.6) {
        let aa = fwidth(road_d) * 1.2 + 0.03;
        let on_road = 1.0 - smoothstep(4.2 - aa, 4.2 + aa, road_d);
        let shoulder = (1.0 - smoothstep(4.2, 5.6, road_d)) * (1.0 - on_road);
        let grain = nz(wp.xz * 0.9).a;
        // the three road paints, blended by the (interpolated) road type: a junction fades from
        // one to the other instead of switching along a triangle edge
        let wd = smoothstep(1.25, 1.75, road_type) * (1.0 - smoothstep(2.25, 2.75, road_type));
        let ws = smoothstep(2.25, 2.75, road_type);
        let wa = 1.0 - wd - ws;
        // asphalt with edge lines, dashed centre line, worn lanes, repair patches
        var ra = vec3<f32>(0.34, 0.32, 0.33) * (0.9 + 0.16 * grain);
        let edge = smoothstep(3.55 - aa, 3.55, road_d) * (1.0 - smoothstep(3.8, 3.8 + aa, road_d));
        ra = mix(ra, vec3<f32>(0.93, 0.92, 0.88), edge);
        let aw = fwidth(road_ds) * 1.2 + 0.02;
        let dash = (1.0 - smoothstep(0.11, 0.11 + aw, abs(road_ds))) * step(fract(road_s / 9.0), 0.42) * (1.0 - step(0.9, road_d));
        ra = mix(ra, vec3<f32>(0.95, 0.9, 0.72), dash * 0.9);
        let lane = max(1.0 - smoothstep(0.3, 0.7, abs(road_d - 1.3)), 1.0 - smoothstep(0.3, 0.7, abs(road_d - 2.9)));
        ra *= 1.0 - 0.07 * lane;
        let patch_n = nz(wp.xz * 0.07).b;
        ra *= 1.0 - 0.06 * smoothstep(0.66, 0.7, patch_n);
        // dirt track with two darker ruts per lane
        var rd = vec3<f32>(0.62, 0.42, 0.28) * (0.9 + 0.2 * grain);
        let rut_d = max(1.0 - smoothstep(0.25, 0.6, abs(road_d - 1.0)), 1.0 - smoothstep(0.25, 0.6, abs(road_d - 3.0)));
        rd *= 1.0 - 0.18 * rut_d;
        // packed snow with icy wheel tracks
        var rs = vec3<f32>(0.8, 0.84, 0.92) * (0.95 + 0.08 * grain);
        let rut_s = max(1.0 - smoothstep(0.2, 0.55, abs(road_d - 1.0)), 1.0 - smoothstep(0.2, 0.55, abs(road_d - 3.0)));
        rs = mix(rs, vec3<f32>(0.62, 0.69, 0.82), rut_s * 0.7);
        let rc = ra * wa + rd * wd + rs * ws;
        // shoulders: gravel by the tarmac, spilled dirt, ploughed snow banks
        col = mix(col, vec3<f32>(0.55, 0.52, 0.47), shoulder * 0.7 * wa);
        col = mix(col, rd * 1.08, shoulder * 0.6 * wd);
        col = mix(col, vec3<f32>(0.97, 0.98, 1.0), shoulder * 0.8 * ws);
        col = mix(col, rc, on_road);
        // tarmac a little glossier than the fields
        pbr_input.material.perceptual_roughness = mix(pbr_input.material.perceptual_roughness, 0.7, on_road * wa);
    }

    pbr_input.material.base_color = vec4<f32>(col, 1.0);
    pbr_input.material.emissive = vec4<f32>(pbr_input.material.emissive.rgb + vec3<f32>(0.95, 0.97, 1.0) * spark * 2000.0, 1.0);
    var out: FragmentOutput;
    out.color = apply_pbr_lighting(pbr_input);
    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
    return out;
}
