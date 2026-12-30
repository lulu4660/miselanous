shader_type spatial;
// Un meuble peint à la main : une image dit ses couleurs, et ce qui peut en changer (meuble.gdshaderinc).
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
#define IMAGE
#include "res://shaders/maison/meuble.gdshaderinc"
