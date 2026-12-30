class_name Rideau
extends Control
## Le changement de décor : tout s'éteint autour d'une petite tête de chat, on déménage dans le
## noir, et l'image se rouvre. En attendant, Wisti passe devant la lune (trotteur.gd, à l'atelier).

const LUNE := 300.0
const PAS := Vector2i(260, 195)  ## une image de sa marche ; il y en a douze
const CADENCE := 15.0

var ferme := false  ## vrai tant qu'on ne peut rien toucher

var _nuit: ColorRect
var _lune: TextureRect
var _marche := AtlasTexture.new()
var _mots: Label
var _t := 0.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_nuit = ColorRect.new()
	_nuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nuit.material = ShaderMaterial.new()
	_nuit.material.shader = load("res://shaders/rideau.gdshader")
	_nuit.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_nuit)
	_lune = Ui.image(self, "lune", Rect2(0, 0, LUNE, LUNE))
	_marche.atlas = Ui.image_de("trotteur")
	var ici := Rect2((LUNE - PAS.x) * 0.5, (LUNE - PAS.y) * 0.5 + 13.0, PAS.x, PAS.y)
	Ui.image(_lune, "trotteur", ici).texture = _marche
	_avance()
	_mots = Ui.texte(self, "", Rect2(0, 0, 1000, 90), 60, Color("fdf3dc"))


## pret : on attend qu'il réponde vrai (décor chargé) ; fais : on change tout, bien caché.
func change(mots: String, pret: Callable, fais: Callable) -> void:
	if ferme:
		return
	ferme = true
	visible = true
	_mots.text = mots
	_mots.position = Vector2((size.x - 1000.0) * 0.5, size.y * 0.5 + 170.0)
	_nuit.material.set_shader_parameter("taille", size)
	_ouvre(1.0)
	_pose_les_mots(0.0)
	var t := create_tween()
	t.tween_method(_ouvre, 1.0, 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_method(_pose_les_mots, 0.0, 1.0, 0.2)
	await t.finished
	while pret.is_valid() and not pret.call():
		await get_tree().process_frame
	fais.call()
	for i in 8:  # les premières images sont lentes : elles se dessinent dans le noir
		await get_tree().process_frame
	t = create_tween()
	t.tween_interval(0.35)
	t.tween_method(_pose_les_mots, 1.0, 0.0, 0.2)
	t.tween_method(_ouvre, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await t.finished
	visible = false
	ferme = false


## Rien ne se touche encore : l'intro est devant.
func attend() -> void:
	ferme = true
	visible = false


## Au lancement : le noir s'ouvre sur la pièce, une fois les premières images dessinées (froid) ;
## après l'intro, elles le sont déjà.
func leve(ensuite: Callable, froid := true, pret := Callable()) -> void:
	ferme = true
	visible = true
	_mots.text = ""
	_nuit.material.set_shader_parameter("taille", size)
	_ouvre(0.0)
	_pose_les_mots(1.0 if froid else 0.0)
	for i in 12 if froid else 2:
		await get_tree().process_frame
	for i in 90:  # la lumière de la pièce finit de se calculer : après, plus rien n'accroche
		if not pret.is_valid() or pret.call():
			break
		await get_tree().process_frame
	var t := create_tween()
	if froid:
		t.tween_interval(0.25)
		t.tween_method(_pose_les_mots, 1.0, 0.0, 0.2)
	t.tween_method(_ouvre, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(ensuite)
	await t.finished
	visible = false
	ferme = false


func _ouvre(k: float) -> void:
	_nuit.material.set_shader_parameter("ouvert", k)


func _pose_les_mots(k: float) -> void:
	_mots.modulate.a = k
	_lune.modulate.a = k


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_lune.position = (size - Vector2.ONE * LUNE) * 0.5
	_avance()


## L'image suivante de son pas.
func _avance() -> void:
	var k := int(_t * CADENCE) % 12
	_marche.region = Rect2(Vector2(k % 4, k / 4) * Vector2(PAS), PAS)


func _gui_input(_e: InputEvent) -> void:
	accept_event()
