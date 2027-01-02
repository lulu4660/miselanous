shader_type spatial;
// Les brins d'herbe juste devant nous, un par un. Ce sont toujours les mêmes : ceux qu'on laisse derrière soi repoussent devant.
// INSTANCE_CUSTOM = quatre hasards ; UV = (bord du brin, hauteur) ; UV2 = (son cap, son allure). Plus loin, les touffes de brins.gdshader prennent la suite.
render_mode cull_disabled, ambient_light_disabled, specular_disabled, world_vertex_coords, skip_vertex_transform;
#include "res://shaders/maison/gazon.gdshaderinc"
