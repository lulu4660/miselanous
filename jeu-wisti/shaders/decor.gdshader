shader_type spatial;
// Murs, meubles et plantes : lumière déjà cuite dans la couleur des points, rien à calculer sur le téléphone.
render_mode unshaded, cull_back;
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float echelle = 1.0;
varying vec3 v_lum;
void vertex() { v_lum = decode(COLOR.rgb); }
void fragment() { ALBEDO = texture(image, UV * echelle).rgb * v_lum; }
