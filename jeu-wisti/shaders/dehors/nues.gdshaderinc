// Le ciel qu'on voit dans une direction : peint selon l'heure, couvert de nuages ou de brouillard selon le temps.
mediump vec3 sous_les_nues(mediump vec3 c, vec3 d, vec2 uv) {
	if (temps.x > 0.0) { // un plafond de nuages, plus clair vers l'horizon, qui passe lentement
		vec2 p = d.xz / (max(d.y, 0.0) + 0.24);
		mediump float n = textureLod(coup, p * 0.045 + vec2(TIME * 0.0011, 0.0), 0.0).b * 0.6 + textureLod(coup, p * 0.11 - vec2(0.0, TIME * 0.0016), 0.0).r * 0.4;
		mediump vec3 gris = mix(vec3(0.46, 0.50, 0.57), vec3(0.74, 0.77, 0.82), smoothstep(0.30, 0.70, n + 0.22 * (1.0 - clamp(d.y * 1.6, 0.0, 1.0))));
		// au ras de l'horizon, les collines peintes restent
		mediump float haut = smoothstep(0.02, 0.16, d.y);
		c = mix(c, mix(mix(c, dot(c, vec3(0.3, 0.55, 0.15)) * vec3(0.92, 0.98, 1.08), 0.72) * 0.88, gris * jour_dehors * 0.62, haut), temps.x);
	}
	if (air_du_temps.x > 0.0) { // le brouillard monte du sol, et passe par nappes
		mediump float nappe = textureLod(coup, vec2(uv.x * 3.0 + TIME * 0.004, d.y * 0.7), 0.0).b;
		c = mix(c, air_dehors.rgb, min(air_du_temps.x * 1.5, 1.0) * smoothstep(0.95, 0.10, d.y - 0.45 * air_du_temps.x - 0.22 * (nappe - 0.5)) * 0.985);
	}
	return c + air_du_temps.z * vec3(0.55, 0.62, 0.85) * (0.35 + 0.65 * smoothstep(0.0, 0.5, d.y));
}
