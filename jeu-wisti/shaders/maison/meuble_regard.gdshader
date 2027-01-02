shader_type spatial;
// Un portrait dont les yeux bougent : l'image sans les iris, et les iris à part (scripts/surprises/toile.gd).
render_mode cull_back, ambient_light_disabled, specular_disabled;
#define IMAGE
#define REGARD
#include "res://shaders/maison/meuble.gdshaderinc"
