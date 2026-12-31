class_name Rayons
extends Node
## La lumière d'une pièce, lancée par rayons en direct sur la carte graphique du téléphone : le ciel
## par chaque vitre, le soleil, les lampes, et tout ce qui rebondit entre les murs, le sol et les
## meubles. Rien n'est calculé d'avance : on déplace un canapé, et la pièce s'éclaire autrement.
##
## Deux images se répondent : chacune relit l'autre et y ajoute quelques rayons. Au bout de quelques
## dizaines de passes la lumière est juste, et l'on s'arrête : plus rien ne se calcule.

signal finie

const TAILLE := Vector2i(512, 288)  ## shaders/rayons/atlas.gdshaderinc
const PASSES := 72  ## après, on ne verrait plus la différence
const BOITES := 96
const VITRES := 8
const LAMPES := 16
const TAPIS := 8
const MURS := 4
## Ce que chaque ombreur remplit dans l'image.
const PLACES := {
	"surfaces": [Rect2(0, 0, 149, 149), Rect2(150, 0, 300, 110), Rect2(450, 0, 40, 40)],
	"sondes": [Rect2(260, 112, 200, 60)],
	"tour": [Rect2(0, 150, 258, 130), Rect2(262, 174, 34, 34), Rect2(298, 174, 66, 34)],
}

var faites := 0  ## les passes déjà faites
var marche := false
var par_image := 2  ## combien de passes à chaque image : 1 sur un téléphone modeste
var lente := false  ## le jour qui passe : rien ne presse, une passe de temps en temps

var _vues: Array[SubViewport] = []
var _matieres: Array[Array] = [[], []]
var _tour := 0
var _numero := 0


func _init() -> void:
	name = "Rayons"
	for i in 2:
		var v := SubViewport.new()
		v.size = TAILLE
		v.disable_3d = true
		v.use_hdr_2d = true
		v.transparent_bg = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_vues.append(v)
	# la seconde est dans la première : le moteur la dessine alors toujours avant elle
	add_child(_vues[0])
	_vues[0].add_child(_vues[1])


func _ready() -> void:
	for i in 2:
		for nom: String in PLACES:
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/rayons/%s.gdshader" % nom)
			m.set_shader_parameter("avant", _vues[1 - i].get_texture())
			_matieres[i].append(m)
			for r: Rect2 in PLACES[nom]:
				var c := ColorRect.new()
				c.position = r.position
				c.size = r.size
				c.material = m
				_vues[i].add_child(c)


## L'image à lire : toujours la même, celle qui se dessine en dernier.
func image() -> ViewportTexture:
	return _vues[0].get_texture()


## Décrit la pièce. Voir shaders/rayons/scene.gdshaderinc pour chaque nom.
func decrit(ce: Dictionary) -> void:
	for l: Array in _matieres:
		for m: ShaderMaterial in l:
			for nom: String in ce:
				m.set_shader_parameter(nom, ce[nom])


## La pièce a changé. doux : on part de la lumière qu'on voit, et elle glisse vers la nouvelle.
## sans_hate : c'est seulement l'heure qui tourne ; on étale le travail, l'image reste fluide.
func relance(doux := true, sans_hate := false) -> void:
	lente = doux and sans_hate and (lente or not marche)
	faites = mini(faites, 16 if lente else 6) if doux else 0
	marche = true


func arrete() -> void:
	marche = false
	for v in _vues:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(_delta: float) -> void:
	if not marche:
		return
	if faites >= PASSES:
		arrete()
		finie.emit()
		return
	if lente:
		if Engine.get_process_frames() % 3 == 0:
			_tour = 1 - _tour
			_passe(_tour)
	elif par_image >= 2:
		_passe(1)
		_passe(0)
	else:
		_tour = 1 - _tour
		_passe(_tour)


func _passe(i: int) -> void:
	faites += 1
	_numero += 1
	for m: ShaderMaterial in _matieres[i]:
		m.set_shader_parameter("part", 1.0 / faites)
		m.set_shader_parameter("passe", _numero % 1024)
	_vues[i].render_target_update_mode = SubViewport.UPDATE_ONCE
