extends Node
## La lumière d'une pièce doit être juste même si la mémoire de la carte graphique est pleine de
## n'importe quoi au départ. Une image jamais dessinée contient des restes, parfois des nombres
## impossibles, et un seul relu par un rebond brûle toute la pièce, pour toujours.
##   xvfb-run -a godot --path . --rendering-method mobile res://essais/test_rayons.tscn

const POISON := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float zero = 0.0;
void fragment() {
	float p = mod(floor(FRAGCOORD.x / 9.0) + floor(FRAGCOORD.y / 9.0), 2.0);
	COLOR = p > 0.5 ? vec4(zero / zero) : vec4(60000.0);
}"""

var echecs := 0


func _ready() -> void:
	Partie.efface()
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	var rayons: Rayons = salon.piece.rayons
	await rayons.finie
	# le jeu s'arrête, pas les rayons : sinon l'heure change la lumière pendant l'essai
	salon.process_mode = Node.PROCESS_MODE_DISABLED
	rayons.process_mode = Node.PROCESS_MODE_ALWAYS
	var propre := await _refait(rayons)
	_verifie("la pièce est éclairée", _moyenne(propre) > 0.02 and _moyenne(propre) < 5.0)
	var encore := await _refait(rayons)
	_verifie(
		"deux fois de suite, la même (%.4f)" % _ecart(propre, encore),
		_ecart(propre, encore) < 0.002
	)
	var poison := ShaderMaterial.new()
	var ombreur := Shader.new()
	ombreur.code = POISON  # le texte d'abord : une matière garde le genre d'ombreur qu'on lui donne
	poison.shader = ombreur
	for v: SubViewport in rayons._vues:
		var c := ColorRect.new()
		c.size = Rayons.TAILLE
		c.material = poison
		v.add_child(c)
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 10:
		await RenderingServer.frame_post_draw
	var sale := await _image(rayons)
	_verifie("(le poison est bien là : %d)" % _mauvais(sale), _mauvais(sale) > 100000)
	for v: SubViewport in rayons._vues:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.get_child(-1).free()
	var apres := await _refait(rayons)
	_verifie("plus un seul nombre impossible (%d)" % _mauvais(apres), _mauvais(apres) == 0)
	_verifie(
		"la même lumière qu'avant (%.4f)" % _ecart(propre, apres), _ecart(propre, apres) < 0.002
	)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


## Tout recommencer de zéro, avec les mêmes rayons.
func _refait(r: Rayons) -> PackedFloat32Array:
	r._numero = 0
	r.relance(false)
	await r.finie
	return await _image(r)


func _ecart(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := 0.0
	for i in a.size():
		s += minf(absf(a[i] - b[i]), 20.0) if is_finite(b[i]) else 20.0
	return s / a.size()


func _verifie(quoi: String, ok: bool) -> void:
	print("OK     " if ok else "ECHEC  ", quoi)
	if not ok:
		echecs += 1


func _image(r: Rayons) -> PackedFloat32Array:
	await RenderingServer.frame_post_draw
	var im := r.image().get_image()
	im.convert(Image.FORMAT_RGBAF)
	return im.get_data().to_float32_array()


func _mauvais(l: PackedFloat32Array) -> int:
	var n := 0
	for x in l:
		if not is_finite(x) or absf(x) > 1000.0:
			n += 1
	return n


func _moyenne(l: PackedFloat32Array) -> float:
	var s := 0.0
	for x in l:
		s += x
	return s / l.size()
