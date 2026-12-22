shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : filter_linear_mipmap, repeat_disable;
uniform float moitie = 0.0;
void fragment() { ALBEDO = decode(texture(image, vec2(UV.x, (UV.y + moitie) * 0.5)).rgb); }
