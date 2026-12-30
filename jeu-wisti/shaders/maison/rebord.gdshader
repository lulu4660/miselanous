shader_type spatial;
// Vus d'en haut, les murs sont coupés : une tranche claire, comme du carton plume.
render_mode unshaded, cull_disabled, shadows_disabled;
global uniform sampler2D coup : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() { ALBEDO = vec3(0.86, 0.80, 0.72) * (0.92 + 0.16 * texture(coup, UV * 1.7).b); }
