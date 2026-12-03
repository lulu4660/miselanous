import bevy_pbr::render::{
    pbr_fragment::pbr_input_from_standard_material,
    pbr_functions::alpha_discard,
    forward_io::{VertexOutput, FragmentOutput},
    pbr_functions::{apply_pbr_lighting, main_pass_post_lighting_processing},
};

struct Paint {
    stripe: vec4<f32>,
    dirt: vec4<f32>,
    params: vec4<f32>,
}

@group(constants::MATERIAL_BIND_GROUP) @binding(100)
var<uniform> paint: Paint;

fn hsh(p: vec2<f32>) -> f32 { return fract(sin(dot(p, vec2<f32>(127.1, 311.7))) * 43758.5453); }
fn vn(p: vec2<f32>) -> f32 {
    let i = floor(p);
    var f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hsh(i), hsh(i + vec2<f32>(1.0, 0.0)), f.x), mix(hsh(i + vec2<f32>(0.0, 1.0)), hsh(i + vec2<f32>(1.0, 1.0)), f.x), f.y);
}

@fragment
fn fragment(in: VertexOutput, @builtin(front_facing) is_front: bool) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);
    let lp = in.uv_b; // (lateral x, height above the floor)
    // twin stripes, anti-aliased
    let ax = abs(lp.x);
    let e = fwidth(ax) * 0.75 + 1e-4;
    let st = smoothstep(paint.params.x - e, paint.params.x + e, ax) * (1.0 - smoothstep(paint.params.y - e, paint.params.y + e, ax));
    pbr_input.material.base_color = vec4<f32>(mix(pbr_input.material.base_color.rgb, paint.stripe.rgb, st * paint.stripe.w), pbr_input.material.base_color.a);
    // dirt from the sills up, ragged edge
    let amount = paint.dirt.w;
    if (amount > 0.001) {
        let n = vn(vec2<f32>(lp.x * 6.0, lp.y * 3.0 + in.world_position.x * 0.0)) * 0.6 + vn(vec2<f32>(lp.x * 17.0, lp.y * 9.0)) * 0.4;
        let thr = 0.1 + amount * 0.7;
        var m = smoothstep(thr + (n - 0.5) * 0.3, thr - 0.16 + (n - 0.5) * 0.3, lp.y);
        m = m * smoothstep(0.0, 0.06, amount);
        pbr_input.material.base_color = vec4<f32>(mix(pbr_input.material.base_color.rgb, paint.dirt.rgb * (0.75 + 0.5 * n), m * 0.92), pbr_input.material.base_color.a);
        pbr_input.material.perceptual_roughness = mix(pbr_input.material.perceptual_roughness, 0.95, m);
        pbr_input.material.clearcoat = pbr_input.material.clearcoat * (1.0 - m);
    }
    pbr_input.material.base_color = alpha_discard(pbr_input.material.flags, pbr_input.material.alpha_cutoff, pbr_input.material.base_color);
    var out: FragmentOutput;
    out.color = apply_pbr_lighting(pbr_input);
    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
    return out;
}
