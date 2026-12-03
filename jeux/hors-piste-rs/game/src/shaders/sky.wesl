// Late-afternoon sky (port of the JS game's sky.js): warm horizon to deep zenith, forward
// scattering on the sun side, high cirrus, a lit cumulus band, sun disc and glare, haze below.
import bevy_pbr::render::forward_io::VertexOutput;
import bevy_pbr::render::mesh_view_bindings::view;

struct Sky {
    sun: vec4<f32>,      // xyz: toward the sun, w: time (s)
    zenith: vec4<f32>,
    horizon: vec4<f32>,
    glow: vec4<f32>,
    sun_col: vec4<f32>,
    haze: vec4<f32>,
    cloud_lit: vec4<f32>,
    cloud_shade: vec4<f32>,
}
@group(constants::MATERIAL_BIND_GROUP) @binding(0) var<uniform> sky: Sky;
@group(constants::MATERIAL_BIND_GROUP) @binding(1) var noise_tex: texture_2d<f32>;
@group(constants::MATERIAL_BIND_GROUP) @binding(2) var noise_smp: sampler;

fn fbm(p: vec2<f32>) -> f32 {
    return textureSample(noise_tex, noise_smp, p).r * 0.5 + textureSample(noise_tex, noise_smp, p * 2.03 + vec2<f32>(0.31)).g * 0.3
        + textureSample(noise_tex, noise_smp, p * 4.1 + vec2<f32>(0.67)).b * 0.2;
}

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let d = normalize(in.world_position.xyz - view.world_position.xyz);
    let s = normalize(sky.sun.xyz);
    let t = sky.sun.w;
    let y = d.y;
    let sd = max(dot(d, s), 0.0);
    var col = mix(sky.horizon.rgb, sky.zenith.rgb, pow(smoothstep(-0.02, 0.95, y), 0.5));
    let low = 1.0 - smoothstep(0.0, 0.55, y);
    col = mix(col, col * 0.55 + sky.glow.rgb * 0.6, pow(sd, 5.0) * low * 0.7);
    // high thin cirrus
    let cq = d.xz / max(0.12, y + 0.25) * 0.08 + vec2<f32>(t * 0.0006, 0.0);
    let ci = smoothstep(0.52, 0.8, fbm(cq * vec2<f32>(1.0, 3.5))) * smoothstep(0.12, 0.35, y);
    col = mix(col, mix(sky.cloud_lit.rgb, sky.glow.rgb, 0.25), ci * 0.18);
    // cumulus band above the horizon, lit from the sun side, shaded underneath
    let cp = d.xz / max(0.07, y + 0.16) * 0.11 + vec2<f32>(t * 0.001, 0.0);
    let c = fbm(cp);
    let cm = smoothstep(0.56, 0.68, c) * smoothstep(0.015, 0.1, y) * (1.0 - smoothstep(0.25, 0.5, y));
    let to_sun = normalize(s.xz + vec2<f32>(1e-4)) * 0.02;
    let lit = clamp((c - fbm(cp + to_sun)) * 6.0 + 0.55, 0.0, 1.0);
    var cloud = mix(sky.cloud_shade.rgb, sky.cloud_lit.rgb, lit);
    cloud += sky.glow.rgb * pow(sd, 4.0) * 0.35 * (1.0 - cm * 0.5);
    col = mix(col, cloud, cm * 0.92);
    // sun disc and glare
    col += sky.sun_col.rgb * (pow(sd, 1800.0) * 9.0 + pow(sd, 90.0) * 0.6 + pow(sd, 10.0) * 0.12);
    col = mix(col, sky.haze.rgb, 1.0 - smoothstep(-0.12, 0.02, y));
    return vec4<f32>(col * sky.horizon.w, 1.0);
}
