class_name ClairDeLune
extends Node
## Les vrais soirs de pleine lune, elle se lève au-dessus des clôtures. Les deux chats s'assoient
## devant et lui chantent sa chanson : le premier couplet à une voix, le second à deux.

const NOIRE := 0.46  ## comme dans atelier/ecrans/chant.py
const AIR := [1, 1, 1, 1, 2, 2, 1, 1, 1, 1, 4]  ## la durée des notes, en noires
const COUPLET := 7.9
const REPRISE := 8.3  ## le second couplet commence
const FIN := 17.6
const LOIN := 48.0  ## où est la lune (m)
const HAUTEUR := 0.158  ## et sa hauteur dans le ciel (radians)
const GROSSE := 0.062  ## la moitié de sa taille (radians)
const RECUL := 2.25
const ECART := 0.30
const ANGLES := [0.0, 0.2, -0.2, 0.4, -0.4, 0.6, -0.6, 0.85, -0.85]

var en_cours := false
var lune: MeshInstance3D
var _s: Surprises
var _t := 3.0
var _vers := Vector3.FORWARD  ## vers où elle est, à plat
var _places := {}
var _axe := Vector3.RIGHT
var _u := -1.0
var _k := 0
var _attente := 0.0
var _recul := -1.0
var _voix: Array[AudioStreamPlayer] = []
var _dit := false


func _init(s: Surprises) -> void:
	_s = s
	name = "ClairDeLune"
	for i in 2:
		var v := AudioStreamPlayer.new()
		v.bus = &"Vie"
		_voix.append(v)
		add_child(v)


## Est-ce ce soir, et la voit-on ?
static func ce_soir() -> bool:
	var n := Meteo.nombres()
	return Fetes.pleine_lune() and Heure.nuit() > 0.6 and n.y < 0.05 and n.z < 0.3


func _process(delta: float) -> void:
	if en_cours:
		_chantent(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 2.0
	var dehors: bool = _s.chez_nous() and _s.salon.piece.salle.a_ciel_ouvert()
	if not (_s.chez_nous() and ce_soir()):
		if not en_cours:
			_cache()
		return
	if not dehors:
		_cache()
		if not _dit and _s.libre() and not _s.scene() and _s.salon._calme > 4.0:
			_dit = true
			_s.salon.ui.bulle("C'est la pleine lune, ce soir.\nVa donc voir au jardin.")
		return
	_dit = true
	_leve()
	if en_cours or not _s.libre() or _s.scene():
		return
	if _s.salon.maison.allees.absent():
		_s.appelle_l_absent()
	elif _s.salon.duo.chats.all(Duo.dispo):
		_t = randf_range(150.0, 260.0) if commence() else 8.0


# ---------------------------------------------------------------- la lune


## Elle se lève là où aucun arbre ne la cache.
func _leve() -> void:
	if lune:
		return
	var c: Camera3D = _s.salon.camera
	var devant := (-c.global_basis.z * Vector3(1, 0, 1)).normalized()
	var de := Vector3(Lieux.centre().x, 0.7, Lieux.centre().z)
	var mieux := INF
	for a: float in ANGLES:
		var v := devant.rotated(Vector3.UP, a)
		var g := _cachee(de - v * 1.6, v) + absf(a) * 0.05
		if g < mieux:
			mieux = g
			_vers = v
	lune = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0 * LOIN * tan(GROSSE) * 2.6
	lune.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/surprises/lune.gdshader")
	m.set_shader_parameter("image", load("res://textures/ui/lune.png"))
	lune.material_override = m
	lune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_s.salon.piece.salle.add_child(lune)
	var ou := de + _vers * LOIN + Vector3.UP * LOIN * tan(HAUTEUR)
	lune.look_at_from_position(ou, de, Vector3.UP, true)


## De combien les arbres la cachent, vue de là (radians).
func _cachee(de: Vector3, v: Vector3) -> float:
	var salle: Salle = _s.salon.piece.salle
	var l: Array = salle.meubles + salle.jardin.get_children().filter(_est_un_meuble)
	var pire := 0.0
	for m: Meuble in l:
		var h := m.houppe()
		var d := (m.position - de) * Vector3(1, 0, 1)
		var haut := m.position.y + h.end.y * m.scale.y - de.y
		if not h.has_volume() or d.dot(v) < 0.3 or haut / d.length() < HAUTEUR - GROSSE:
			continue
		var large := atan2(maxf(h.size.x, h.size.z) * 0.5 * m.scale.x, d.length())
		pire = maxf(pire, large + GROSSE * 1.2 - absf(d.signed_angle_to(v, Vector3.UP)))
	return pire


static func _est_un_meuble(n: Node) -> bool:
	return n is Meuble


func _cache() -> void:
	if is_instance_valid(lune):
		lune.queue_free()
	lune = null


# ---------------------------------------------------------------- la chanson


func commence() -> bool:
	_leve()
	var a: Chat = _s.salon.duo.chats[0]
	var b: Chat = a.compagnon
	if b == null:
		return false
	var droite := _vers.cross(Vector3.UP)
	var l := TapeLa.face_a_face(a, b, droite, ECART, Lieux.centre())
	if l.is_empty():
		return false
	_places = l.places
	_axe = l.axe
	en_cours = true
	_u = -1.0
	_k = 0
	_attente = 0.0
	_recul = _s.salon._recul_voulu
	for c: Chat in _places:
		c.oublie()
		if c.etat in Chat.PAR_COUCHE:
			c._plan.append(Envies.pose("couche", 0.5, 0.1))
		c._plan.append_array(Envies.descend(c.etage))
		var la: Dictionary = _places[c]
		var vers := atan2(_vers.x, _vers.z)  # de trois quarts, vers elle
		la.cap = la.cap + angle_difference(la.cap, vers) * 0.12
		c._plan.append({fais = "va", vers = la.ou, allure = 0.6, cap = la.cap, nez = true})
		c._plan.append(Envies.pose("assis", 0.9, 0.1))
		c._plan.append({fais = "scene", de = _chante.bind(c), objet = self})
	return true


func _chantent(delta: float) -> void:
	_attente += delta
	var eux: Array = _places.keys()
	var y_sont := eux.all(
		func(c: Chat) -> bool: return c._etape.get("objet", null) == self and not c.porter.actif
	)
	var partis := eux.any(
		func(c: Chat) -> bool:
			return ([c._etape] + c._plan).all(
				func(e: Dictionary) -> bool: return e.get("objet", null) != self
			)
	)
	if partis or _attente > 60.0 or not _s.chez_nous() or lune == null:
		_arrete()
		return
	var milieu: Vector3 = (eux[0].position + eux[1].position) * 0.5
	_s.montre(milieu + Vector3(0, 0.62, 0))
	if _s.salon._calme > 0.6:
		_s.salon._t_vue = 0.0
		var k := 1.0 - exp(-delta * 1.8)
		var vers := atan2(-_vers.x, -_vers.z)
		_s.salon._lacet_voulu = lerp_angle(_s.salon._lacet_voulu, vers, k)
		_s.salon._tangage_voulu = lerpf(_s.salon._tangage_voulu, 0.0, k)
		_s.salon._recul_voulu = lerpf(_s.salon._recul_voulu, RECUL, k)
	if _u < 0.0:
		if y_sont and eux.all(func(c: Chat) -> bool: return c._t_etape > 0.8):
			_u = 0.0
			_entonne()
		return
	var avant := _u
	_u += delta
	if avant < REPRISE and _u >= REPRISE:
		for v in _voix:
			v.play()
		_s.salon.ui.bulle("♪ Mon ami Bibou… ♪", "", 5.0)
	_note()
	if _u > FIN:
		_s.trouve("lune")
		_arrete()


func _entonne() -> void:
	var a_lui := "res://prive/chant_wisti.wav"
	var haut := a_lui if ResourceLoader.exists(a_lui) else "res://sons/v_chant_haut.wav"
	_voix[0].stream = load(haut)
	_voix[1].stream = load("res://sons/v_chant_bas.wav")
	_voix[1].volume_db = -2.5
	_voix[0].play()
	_s.salon.ui.bulle("♪ Miaou clair de la lune… ♪", "", 5.0)


## Chaque note leur ouvre la bouche, et s'envole.
func _note() -> void:
	var eux: Array = _places.keys()
	while _k < AIR.size() * 2:
		var couplet := _k / AIR.size()
		var t := couplet * REPRISE
		for i in _k % AIR.size():
			t += AIR[i] * NOIRE
		if _u < t:
			return
		var dure: float = AIR[_k % AIR.size()] * NOIRE
		_k += 1
		for i in 1 + couplet:
			var c: Chat = eux[i]
			c.allure.gestes.miaule(dure * 1.05)
			_s_envole(c, (_k * 7 + i * 3) % 5)


func _s_envole(c: Chat, sorte: int) -> void:
	var n := Sprite3D.new()
	n.texture = load("res://textures/ui/note.png")
	n.pixel_size = 0.00085
	n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.modulate = Color(1, 1, 1, 0)
	_s.salon.piece.salle.add_child(n)
	var de := c.visage() + c.global_basis.z * 0.06 * c.taille
	n.position = de
	var vers := de + Vector3(0, 0.34 + 0.03 * sorte, 0) + _axe * 0.05 * (sorte - 2.0)
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "position", vers, 1.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "modulate:a", 0.95, 0.25)
	t.tween_property(n, "modulate:a", 0.0, 0.6).set_delay(1.1)
	t.chain().tween_callback(n.queue_free)


## L'un d'eux, le museau levé vers la lune.
func _chante(delta: float, c: Chat) -> bool:
	if not en_cours:
		c._plan.append(Envies.pose("assis", 0.6, 5.0))
		return true
	var la: Dictionary = _places[c]
	if c.etat != "assis":
		c.va("assis", 0.6)
	c.allure.s_ajuste(la.ou, la.cap, delta)
	var finit := _u > FIN - 1.6
	var lui := c.compagnon.visage()
	var cote := (lui - c.visage()).normalized()
	var elle := c.visage() + _vers * 0.35 + cote * 0.65 + Vector3(0, 0.62, 0)
	c._regard_libre = lui if finit else elle
	c._t_regard = 0.5
	c.excitation = move_toward(c.excitation, 0.0, delta * 0.2)
	return false


func _arrete() -> void:
	en_cours = false
	for v in _voix:
		v.stop()
	if _recul > 0.0 and absf(_s.salon._recul_voulu - RECUL) < 0.3:
		_s.salon._recul_voulu = _recul
