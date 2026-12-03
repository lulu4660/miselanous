// Vegetation and rocks (vertex-coloured licensed models). params:
//  x: snow on the faces looking up (snow-region firs), y: darken and grey the undersides (firs),
//  z: 1 = rosettes: the normal is used as baked (soft dome), not flipped for back faces.
import bevy_pbr::render::{
    pbr_fragment::pbr_input_from_standard_material,
    forward_io::{VertexOutput, FragmentOutput},
    pbr_functions::{apply_pbr_lighting, main_pass_post_lighting_processing},
};

struct Foliage { params: vec4<f32> }
@group(constants::MATERIAL_BIND_GROUP) @binding(100) var<uniform> foliage: Foliage;

@fragment
fn fragment(in: VertexOutput, @builtin(front_facing) is_front: bool) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);
    if (foliage.params.z > 0.5) {
        pbr_input.N = normalize(in.world_normal);
        pbr_input.world_normal = pbr_input.N;
    }
    // the bough planes are double-sided: the side facing up decides (world normal, flipped on back faces)
    let up = pbr_input.world_normal.y;
    var c = pbr_input.material.base_color.rgb;
    let under = smoothstep(0.0, 0.5, -up) * foliage.params.y;
    let lum = dot(c, vec3<f32>(0.3, 0.59, 0.11));
    c = mix(c, lum * vec3<f32>(0.62, 0.8, 0.78), under * 0.55) * (1.0 - under * 0.3);
    c = mix(c, vec3<f32>(0.9, 0.93, 0.98), smoothstep(0.5, 0.85, up) * 0.92 * foliage.params.x);
    pbr_input.material.base_color = vec4<f32>(c, pbr_input.material.base_color.a);
    var out: FragmentOutput;
    out.color = apply_pbr_lighting(pbr_input);
    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
    return out;
}
