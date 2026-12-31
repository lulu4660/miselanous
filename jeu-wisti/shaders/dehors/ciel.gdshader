shader_type spatial;
// Le ciel peint, tout autour.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/dehors/dehors.gdshaderinc"
uniform float clair = 1.55;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_d;
void vertex() { v_d = VERTEX; }
void fragment() {
	vec3 d = normalize(v_d);
	vec2 uv = place_ciel(d);
	vec2 dx = dFdx(uv);
	dx.x -= round(dx.x); // pas de couture au sud
	vec2 dy = dFdy(uv);
	dy.x -= round(dy.x);
	mediump vec3 c = textureGrad(image, uv, dx, dy).rgb;
	float s = max(dot(d, vers_soleil), 0.0);
	c *= clair;
	if (temps.x > 0.0) { // un plafond de nuages, plus clair vers l'horizon, qui passe lentement
		vec2 p = d.xz / (max(d.y, 0.0) + 0.24);
		mediump float n = texture(coup, p * 0.045 + vec2(TIME * 0.0011, 0.0)).b * 0.6 + texture(coup, p * 0.11 - vec2(0.0, TIME * 0.0016)).r * 0.4;
		mediump vec3 gris = mix(vec3(0.46, 0.50, 0.57), vec3(0.74, 0.77, 0.82), smoothstep(0.30, 0.70, n + 0.22 * (1.0 - clamp(d.y * 1.6, 0.0, 1.0))));
		// au ras de l'horizon, les collines peintes restent
		mediump float haut = smoothstep(0.02, 0.16, d.y);
		c = mix(c, mix(mix(c, dot(c, vec3(0.3, 0.55, 0.15)) * vec3(0.92, 0.98, 1.08), 0.72) * 0.88, gris * jour_dehors * 0.62, haut), temps.x);
	}
	if (air_du_temps.x > 0.0) { // le brouillard monte du sol, et passe par nappes
		mediump float nappe = texture(coup, vec2(uv.x * 3.0 + TIME * 0.004, d.y * 0.7)).b;
		c = mix(c, air_dehors.rgb, min(air_du_temps.x * 1.5, 1.0) * smoothstep(0.95, 0.10, d.y - 0.45 * air_du_temps.x - 0.22 * (nappe - 0.5)) * 0.985);
	}
	c += air_du_temps.z * vec3(0.55, 0.62, 0.85) * (0.35 + 0.65 * smoothstep(0.0, 0.5, d.y));
	ALBEDO = c + or_dehors * (1.0 - temps.x) * (1.0 - 0.8 * reverberes) * (pow(s, 40.0) * 0.60 + pow(s, 900.0) * 3.2);
}
