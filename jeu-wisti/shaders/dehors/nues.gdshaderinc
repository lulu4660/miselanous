global uniform sampler2D nues : filter_linear, repeat_enable;
// Le ciel qu'on voit dans une direction : peint selon l'heure, couvert de nuages ou de brouillard selon le temps.
mediump vec3 sous_les_nues(mediump vec3 c, vec3 d, vec2 uv) {
	if (temps.x > 0.0) { // un plafond de nuages, plus clair vers l'horizon, qui passe lentement
		float haut_du_ciel = asin(clamp(d.y, 0.0, 1.0)) / 1.309; // de vrais nuages, photographiés : 0 à 75° de haut
		mediump float n = textureLod(nues, vec2(uv.x + TIME * 0.0005, clamp(1.0 - haut_du_ciel, 0.004, 0.996)), 0.0).r;
		mediump vec3 gris = mix(vec3(0.34, 0.38, 0.44), vec3(0.98, 1.00, 1.04), n * 0.86 + 0.14 * (1.0 - haut_du_ciel));
		// au ras de l'horizon, les collines restent, sans soleil
		mediump float haut = smoothstep(0.02, 0.16, d.y);
		c = mix(c, mix(mix(c, dot(c, vec3(0.3, 0.55, 0.15)) * vec3(0.90, 0.98, 1.06), 0.45) * 0.50 / (1.0 + 1.6 * c.g), gris * jour_dehors * 0.62, haut), temps.x);
	}
	if (air_du_temps.x > 0.0) { // le brouillard monte du sol, et passe par nappes
		mediump float nappe = textureLod(coup, vec2(uv.x * 3.0 + TIME * 0.004, d.y * 0.7), 0.0).b;
		c = mix(c, air_dehors.rgb, min(air_du_temps.x * 1.5, 1.0) * smoothstep(0.95, 0.10, d.y - 0.45 * air_du_temps.x - 0.22 * (nappe - 0.5)) * 0.985);
	}
	return c + air_du_temps.z * vec3(0.55, 0.62, 0.85) * (0.35 + 0.65 * smoothstep(0.0, 0.5, d.y));
}
