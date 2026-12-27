// Murs et meubles peints à la gouache : la couleur et la lumière sont deux peintures séparées.
#include "res://shaders/lumiere_piece.gdshaderinc"
uniform sampler2D image : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lumiere : filter_linear_mipmap, repeat_disable;
uniform sampler2D lumiere2 : filter_linear_mipmap, repeat_disable;
uniform vec2 metres = vec2(8.3); // taille de l'image dans la pièce
uniform vec3 eclat = vec3(1.0);
uniform float derive = 1.0; // moins sur les meubles, faits de petits morceaux
varying vec3 v_monde;

// Chaque coup de pinceau décale un peu ce qu'il recouvre : de près, les bords restent peints, jamais flous.
mediump vec3 couleur_peinte(vec2 uv, out mediump vec4 l) {
	mediump vec3 c = texture(coup, uv * metres * 2.2).rgb;
	vec2 d = (c.rg - 0.5) / metres;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	l = textureGrad(lumiere, uv + d * 0.020 * derive, dx, dy);
	if (melange > 0.0) l = entre_deux(l, textureGrad(lumiere2, uv + d * 0.020 * derive, dx, dy));
	return textureGrad(image, uv + d * 0.0075 * derive, dx, dy).rgb * (0.93 + 0.14 * c.b);
}
