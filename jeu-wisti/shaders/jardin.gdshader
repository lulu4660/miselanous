shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D image2 : source_color, filter_linear_mipmap, repeat_disable;
global uniform float melange;
global uniform vec4 temps; // ciel couvert, pluie, neige qui tombe, neige par terre
global uniform vec4 air_du_temps; // brouillard, vent, éclair, givre
uniform float moitie = 0.0;
uniform bool retourne = false; // vu dans l'autre sens, ce n'est plus le même jardin
uniform float eclat = 1.5; // dehors, il fait bien plus clair
void fragment() {
	// l'herbe et les arbres ondulent à peine
	vec2 uv = UV + vec2(sin(TIME * 0.8 + UV.y * 30.0 + UV.x * 9.0), 0.0) * 0.0011 * smoothstep(0.3, 0.7, UV.y);
	if (retourne) uv.x = 1.0 - uv.x;
	uv.y = (uv.y + moitie) * 0.5;
	vec3 c = texture(image, uv).rgb;
	if (melange > 0.0) c = mix(c, texture(image2, uv).rgb, melange);
	if (temps.x > 0.0) {
		vec2 p = UV;
		mediump float gris = dot(c, vec3(0.30, 0.55, 0.15));
		mediump float ciel = smoothstep(0.55, 0.15, uv.y * 2.0 - moitie);
		c = mix(c, mix(vec3(gris) * vec3(0.92, 0.98, 1.08), c, mix(0.42, 0.12, ciel)) * 0.92, temps.x);
		if (temps.w > 0.0) c = mix(c, vec3(0.62, 0.66, 0.74) * (0.72 + 0.7 * gris), temps.w * smoothstep(0.42, 0.62, uv.y * 2.0 - moitie) * smoothstep(0.05, 0.30, gris) * 0.86);
		for (int i = 0; i < 2 && temps.y + temps.z > 0.0; i++) { // ce qui tombe, derrière la vitre
			float k = float(i);
			bool neige = temps.z > temps.y;
			vec2 q = neige ? p * vec2(46.0, 30.0) * (1.0 + 0.5 * k) : p * vec2(120.0, 7.0) * (1.0 + 0.4 * k);
			q.x += neige ? 0.4 * sin(TIME * 0.7 + q.y * 0.5) : q.y * 0.5;
			float col = floor(q.x);
			float h = fract(sin(col * 12.9898 + k * 4.1) * 43758.5);
			q.y -= TIME * (neige ? 1.6 + h : 8.0 + 3.0 * h) * (1.0 + 0.3 * k);
			float g = fract(sin(col * 78.233 + floor(q.y + h * 7.0) * 37.7) * 43758.5);
			vec2 f = fract(vec2(q.x, q.y + h * 7.0)) - 0.5;
			mediump float a = neige ? smoothstep(0.22, 0.10, length(f + (g - 0.5) * 0.4)) * 0.9 : smoothstep(0.24, 0.0, abs(f.x)) * smoothstep(0.42, 0.1, abs(f.y)) * 0.30;
			c += vec3(0.50, 0.53, 0.56) * a * step(1.0 - 0.6 * max(temps.y, temps.z), g);
		}
	}
	if (air_du_temps.w > 0.0) c = mix(c, dot(c, vec3(0.30, 0.55, 0.15)) * vec3(0.90, 0.98, 1.10) + vec3(0.05, 0.06, 0.08), air_du_temps.w * 0.62 * smoothstep(0.20, 0.50, uv.y * 2.0 - moitie)); // il gèle : tout pâlit
	if (air_du_temps.x > 0.0) { // au loin on ne voit plus rien, au pied du mur on devine l'herbe
		mediump vec3 air = vec3(dot(textureLod(image, vec2(0.5, 0.25 + 0.5 * step(0.5, moitie)), 7.0).rgb, vec3(0.34, 0.50, 0.16))) * vec3(1.06, 1.10, 1.16);
		mediump float loin = smoothstep(1.05, 0.45, uv.y * 2.0 - moitie);
		c = mix(c, air, min(air_du_temps.x * 1.3, 1.0) * mix(0.62, 0.97, loin));
	}
	c += air_du_temps.z * vec3(0.30, 0.34, 0.46) * smoothstep(0.75, 0.2, uv.y * 2.0 - moitie);
	// la buée, dans les coins et en bas des carreaux, quand il fait froid ou humide dehors
	mediump float buee = max(max(temps.y * 0.55, temps.z * 0.8), max(temps.w * 0.7, air_du_temps.w));
	if (buee > 0.0) {
		vec2 b = abs(UV - 0.5) * 2.0;
		buee *= smoothstep(0.55, 1.15, max(b.x, UV.y * 1.05) + 0.25 * b.x * UV.y + 0.05 * sin(UV.x * 31.0) * sin(UV.y * 23.0));
	}
	if (temps.y > 0.0) { // des gouttes sur le carreau : chacune montre le jardin à l'envers
		vec2 q = UV * vec2(17.0, 13.0);
		vec2 id = floor(q);
		vec2 h = fract(sin(vec2(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)))) * 43758.5453);
		vec2 f = (fract(q) - 0.28 - 0.44 * h) * vec2(1.0, 0.82);
		float gros = 0.06 + 0.17 * h.x * h.y;
		mediump float a = smoothstep(gros, gros * 0.72, length(f)) * step(fract(h.x * 7.3 + h.y * 3.1), 0.25 + 0.5 * temps.y);
		// d'autres glissent, s'arrêtent, repartent, et laissent une trace claire derrière elles
		float col = floor(UV.x * 23.0);
		float hc = fract(sin(col * 12.9898) * 43758.5453);
		float y = UV.y * 4.5 - TIME * (0.13 + 0.14 * hc) - 0.10 * sin(TIME * 0.9 + hc * 40.0) + hc * 9.0;
		float hl = fract(sin(col * 78.233 + floor(y) * 37.7) * 43758.5453);
		vec2 g = vec2(fract(UV.x * 23.0) - 0.5 - 0.22 * sin(UV.y * 34.0 + hc * 30.0) * hl, (fract(y) - 0.72) * 3.07);
		float r = 0.11 + 0.11 * hl;
		mediump float la = step(hl, 0.20 + 0.55 * temps.y);
		mediump float coule = smoothstep(r, r * 0.7, length(g)) * la;
		mediump float trace = smoothstep(r * 0.75, r * 0.35, abs(g.x)) * smoothstep(-1.9, -0.1, g.y) * step(g.y, 0.0) * la;
		buee *= 1.0 - max(trace, coule);
		if (coule > a) {
			a = coule;
			f = g;
			gros = r;
		}
		c = mix(c, textureLod(image, uv, 5.0).rgb * 1.10 + 0.02, buee * 0.72);
		c = mix(c, texture(image, vec2(uv.x + g.x * 0.03, uv.y - 0.02)).rgb * 1.06, trace * 0.35 * (1.0 - a));
		c = mix(c, texture(image, vec2(uv.x, uv.y - f.y * 0.55)).rgb * (0.92 - f.y * 1.6), a * 0.75);
		c += a * vec3(0.55, 0.60, 0.64) * smoothstep(gros * 0.42, 0.0, length(f + gros * vec2(0.30, 0.38))) * 0.8;
	} else if (buee > 0.0) c = mix(c, textureLod(image, uv, 5.0).rgb * 1.10 + 0.02, buee * 0.72);
	ALBEDO = c * eclat;
}
