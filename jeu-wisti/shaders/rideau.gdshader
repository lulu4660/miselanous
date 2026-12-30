shader_type canvas_item;
// Une ouverture en forme de tête de chat, qui se referme et se rouvre.
render_mode unshaded;
uniform vec2 taille = vec2(1080.0, 2400.0);
uniform float ouvert = 1.0;
uniform vec2 centre = vec2(0.5, 0.52);
uniform vec4 nuit : source_color = vec4(0.086, 0.078, 0.102, 1.0);
float coin(vec2 p, vec2 a, vec2 b, vec2 c) { // un triangle
	vec2 e0 = b - a, e1 = c - b, e2 = a - c, v0 = p - a, v1 = p - b, v2 = p - c;
	vec2 q0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 q1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 q2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))), vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x)));
	return -sqrt(d.x) * sign(d.y);
}
void fragment() {
	float r = ouvert * length(taille) * 0.62;
	vec2 p = (UV - centre) * taille;
	p.x = abs(p.x);
	float tete = length(p * vec2(0.94, 1.0)) - r;
	float oreille = coin(p, vec2(0.20, -0.86) * r, vec2(0.94, -0.42) * r, vec2(0.80, -1.42) * r) - 0.05 * r;
	COLOR = vec4(nuit.rgb, smoothstep(-1.5, 1.5, min(tete, oreille)) * step(0.0, 1.0 - ouvert + 1e-4));
	if (ouvert <= 0.001) COLOR = nuit;
}
