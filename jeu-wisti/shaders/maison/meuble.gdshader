shader_type spatial;
// Un meuble dessiné par atelier/maison/ : chaque point sait sa zone (laquelle des couleurs), son creux et son arête. La matière de chaque zone
// (bois, tissu, osier, métal...) est posée ici, à la gouache ; la lumière vient des sondes de la pièce, le soleil des vitres.
render_mode cull_back, ambient_light_disabled, specular_disabled;
#include "res://shaders/maison/meuble.gdshaderinc"
