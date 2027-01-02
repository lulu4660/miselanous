shader_type spatial;
// Les brins d'herbe au bord des chemins, un par un, sous la lumière du quartier.
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords, skip_vertex_transform;
#define RUE
#include "res://shaders/maison/gazon.gdshaderinc"
