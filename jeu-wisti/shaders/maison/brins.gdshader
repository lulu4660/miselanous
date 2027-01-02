shader_type spatial;
// La pelouse vivante : des touffes d'herbe et des fleurs des prés, à la couleur du gazon choisi. Le vent les couche, les chats aussi.
// INSTANCE_CUSTOM = (case de verdure.png, hasard, hauteur, 1 si c'est une fleur).
render_mode cull_disabled, ambient_light_disabled, specular_disabled, world_vertex_coords, alpha_to_coverage;
#include "res://shaders/dehors/dehors.gdshaderinc"
#include "res://shaders/rayons/lecture.gdshaderinc"
#include "res://shaders/maison/vert.gdshaderinc"
#include "res://shaders/dehors/terrain.gdshaderinc"
uniform sampler2D image : filter_linear_mipmap, repeat_disable;
uniform vec3 couleurs[4] : source_color; // celles du sol : l'herbe claire, la foncée, puis deux fleurs
uniform float portee = 14.0;
varying mediump vec3 v_vert;
varying mediump vec3 v_fleur;
varying mediump vec3 v_clarte;
varying mediump float v_soleil;
varying float v_h;
varying float v_loin;
varying vec2 v_pied;

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	float h = VERTEX.y - pied.y;
	float tout = INSTANCE_CUSTOM.z;
	float d = distance(pied, CAMERA_POSITION_WORLD);
	float reste = 1.0 - smoothstep(portee * 0.62, portee, d + INSTANCE_CUSTOM.y * 1.5) * (1.0 - INSTANCE_CUSTOM.w);
	vec4 ici = terrain(pied.xz);
	// de près, l'herbe rase est faite de vrais brins (gazon.gdshader) : ces touffes-là leur laissent la place
	reste *= INSTANCE_CUSTOM.x < 0.5 && ici.r > 0.5 ? smoothstep(0.0, 0.25, d - 2.5 - 1.2 * fract(INSTANCE_CUSTOM.y * 5.7)) : 1.0;
	reste *= 1.0 - eau_ici(ici.g, vec2(0.5));
	float ampleur = 1.0 + 0.16 * clamp(d - 3.5, 0.0, 8.0) * (1.0 - INSTANCE_CUSTOM.w); // au loin, moins de touffes mais plus larges
	vec3 p = pied + (VERTEX - pied) * vec3(ampleur, 1.0, ampleur) * vec3(1.0, 1.0 - 0.35 * temps.w, 1.0) * step(temps.w * 0.86, fract(INSTANCE_CUSTOM.y * 13.7)) * reste * smoothstep(0.10, 0.28, d);
	vec2 w = vent(pied, TIME + INSTANCE_CUSTOM.y);
	v_h = h / max(tout, 0.01);
	p.xz += (w * 0.055 + (vec2(INSTANCE_CUSTOM.y, fract(INSTANCE_CUSTOM.y * 7.0)) - 0.5) * 0.30) * v_h * v_h * tout;
	vec3 ecart = couche(p.xz, corps_1, ombre_1.z); // leur corps couche l'herbe
	vec3 autre = couche(p.xz, corps_2, ombre_2.z);
	if (autre.z > ecart.z) ecart = autre;
	float force = ecart.z * smoothstep(0.0, 0.05, h);
	p.xz += ecart.xy * force * 0.055;
	p.y -= force * h * 0.6;
	VERTEX = p;
	float k = floor(INSTANCE_CUSTOM.x + 0.5);
	UV = vec2((mod(k, 8.0) + 0.03 + 0.94 * UV.x) / 8.0, (1.0 + floor(k / 8.0) + 0.012 + 0.98 * UV.y) * 0.25);
	mediump float tache = textureLod(coup, pied.xz * 0.075, 1.0).b;
	v_vert = mix(couleurs[1], couleurs[0], 0.35 + 0.65 * tache) * mix(vec3(0.74, 0.82, 0.78), vec3(0.96, 0.88, 0.78), INSTANCE_CUSTOM.y);
	v_fleur = INSTANCE_CUSTOM.y > 0.5 ? couleurs[2] : couleurs[3];
	vec2 dedans = clamp(pied.xz, salle_ici.xy + 0.05, salle_ici.zw - 0.05);
	v_clarte = lit_doux(ou_sol(vec3(dedans.x, 0.0, dedans.y), salle_ici)) * REBONDS * (1.0 + 0.45 * temps.x); // sous les nuages, la lumière vient de partout, jusqu'au pied
	vec3 vue = normalize(p - CAMERA_POSITION_WORLD);
	v_soleil = vers_soleil.y * 0.95 + 0.55 * pow(clamp(dot(vue, vers_soleil), 0.0, 1.0), 2.0) * v_h;
	v_loin = d;
	v_pied = pied.xz;
}

void fragment() {
	mediump vec4 t = texture(image, UV);
	// au loin, l'image se brouille : des brins de hasard, en hauteur, lui rendent son grain
	mediump float loin = smoothstep(3.0, 6.0, v_loin) * (1.0 - smoothstep(0.1, 0.4, t.g));
	mediump float brin = texture(coup, vec2(UV.x * 5.0 + v_pied.x * 3.7, UV.y * 0.35 + v_pied.y)).g - 0.5;
	t.r = clamp(t.r + 2.2 * brin * loin, 0.0, 1.0);
	mediump float dents = smoothstep(1.6, 3.0, v_loin) * (1.0 - smoothstep(0.1, 0.4, t.g)); // plus près déjà, le haut des touffes s'effiloche
	t.a -= dents * v_h * clamp(0.55 * v_h - 3.0 * brin, 0.0, 1.0);
	mediump vec3 c = mix(vert_peint(v_vert, 0.22 + 0.62 * t.r), mix(v_fleur, vec3(0.90, 0.55, 0.08), t.b) * (0.5 + 0.7 * t.r), smoothstep(0.3, 0.7, t.g));
	c *= mix(vec3(0.70, 0.78, 0.76), vec3(1.0), smoothstep(0.3, 0.7, t.g));
	c = givree(c, smoothstep(0.35, 0.0, v_h), 0.7);
	if (temps.w > 0.0) c = mix(c, vec3(0.66, 0.72, 0.84), temps.w * max(smoothstep(0.75, 0.05, v_h) * 0.95, 0.45 * loin)); // seules les pointes dépassent
	mediump float creuse = mix(0.80, 1.06, smoothstep(0.0, 0.8, v_h)); // au pied, on se confond avec le sol
	mediump float voile = voile_d_air(v_loin);
	ALBEDO = c * creuse * (1.0 - voile);
	EMISSION = mix(c * creuse * v_clarte, air_dehors.rgb, voile);
	ALPHA = clamp((t.a - 0.40) / max(fwidth(t.a), 0.05) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.2;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += or_soleil * 2.9 * v_soleil * ATTENUATION;
}
