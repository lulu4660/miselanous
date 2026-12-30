shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D image : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D image2 : source_color, filter_linear_mipmap, repeat_disable;
global uniform float melange;
global uniform vec4 temps; // ciel couvert, pluie, neige qui tombe, neige par terre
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
	ALBEDO = c * eclat;
}
