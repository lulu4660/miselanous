class_name Rideau
extends Control
## Le changement de décor : tout s'éteint autour d'une petite tête de chat, on déménage dans le
## noir, et l'image se rouvre. Wisti trottine en attendant.

var ferme := false  ## vrai tant qu'on ne peut rien toucher

var _nuit: ColorRect
var _marcheur: TextureRect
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
	_marcheur = Ui.image(self, "marcheur", Rect2(0, 0, 230, 230))
	_marcheur.pivot_offset = Vector2(115, 200)
	_mots = Ui.texte(self, "", Rect2(0, 0, 1000, 90), 60, Color("fdf3dc"))


## pret : on attend qu'il réponde vrai (décor chargé) ; fais : on change tout, bien caché.
func change(mots: String, pret: Callable, fais: Callable) -> void:
	if ferme:
		return
	ferme = true
	visible = true
	_mots.text = mots
	_mots.position = Vector2((size.x - 1000.0) * 0.5, size.y * 0.5 + 130.0)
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


func _ouvre(k: float) -> void:
	_nuit.material.set_shader_parameter("ouvert", k)


func _pose_les_mots(k: float) -> void:
	_mots.modulate.a = k
	_marcheur.modulate.a = k


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_marcheur.position = Vector2(
		size.x * 0.5 - 115.0, size.y * 0.5 - 130.0 - absf(sin(_t * 8.0)) * 9.0
	)
	_marcheur.rotation = sin(_t * 8.0) * 0.05


func _gui_input(_e: InputEvent) -> void:
	accept_event()
