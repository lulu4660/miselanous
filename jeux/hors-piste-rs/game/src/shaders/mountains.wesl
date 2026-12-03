// Distant mountains: baked vertex colours, hazed by hand (they sit beyond the scene fog); the
// feet sink into the haze, the crests stand out. uv.x = height above the foot.
import bevy_pbr::render::forward_io::VertexOutput;

struct Mtn {
    haze: vec4<f32>, // rgb haze colour, w: brightness scale
    amt: vec4<f32>,  // x: haze amount on the crests
}
@group(constants::MATERIAL_BIND_GROUP) @binding(0) var<uniform> mtn: Mtn;

@fragment
fn fragment(in: VertexOutput) -> @location(0) vec4<f32> {
    let a = mix(0.97, mtn.amt.x, smoothstep(0.0, 110.0, in.uv.x));
    return vec4<f32>(mix(in.color.rgb, mtn.haze.rgb, a) * mtn.haze.w, 1.0);
}
