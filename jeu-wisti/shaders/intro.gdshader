shader_type canvas_item;
// Une couche du paysage de l'intro : elle glisse, l'herbe ondule, et l'heure qu'il est la colore.
render_mode unshaded;
uniform float glisse = 0.0; // de combien elle a défilé, en largeurs de feuille
uniform float vent = 0.0; // de combien le haut penche
uniform vec3 teinte = vec3(1.0);
uniform vec3 brume : source_color = vec3(1.0);
uniform float loin = 0.0; // ce que l'air en cache
uniform float lueur = 0.0; // les lampes : ce qui est clair et chaud brille par lui-même

varying float cache; // COLOR contient déjà l'image, là où elle n'a pas glissé : on garde à part ce que l'on règle

void vertex() {
	cache = COLOR.a;
}

void fragment() {
	vec2 p = UV;
	float haut = 1.0 - UV.y;
	p.x += glisse + vent * haut * haut * (sin(TIME * 1.3 + UV.x * 9.0 + glisse * 20.0) + 0.4 * sin(TIME * 2.9 + UV.x * 31.0));
	p.y = clamp(p.y, TEXTURE_PIXEL_SIZE.y, 1.0 - TEXTURE_PIXEL_SIZE.y); // la couche se répète en largeur, jamais en hauteur
	vec4 c = texture(TEXTURE, p);
	vec3 vif = c.rgb * teinte;
	vif = mix(vif, c.rgb, lueur);
	COLOR = vec4(mix(vif, brume, loin), c.a * cache);
}
