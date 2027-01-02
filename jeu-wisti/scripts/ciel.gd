class_name Ciel
extends Node
## Le ciel de la maison, en vie : il va chercher le vrai temps qu'il fait, souffle le vent par
## rafales, et quand l'orage est là, fait luire les éclairs et rouler le tonnerre.

const PAS := 1.5  ## on règle le vent de temps en temps (s) ; les rafales montent et retombent
const ECLAIR := 0.55  ## ce que dure la lueur (s)

var releve: Releve

var _salon: Node3D
var _t := 0.0
var _vent := 0.3
var _t_eclair := 6.0
var _lueur := -1.0
var _t_gronde := -1.0
var _pres := 0.0
var _eau := -1.0
var _dit := Vector4(-1, 0, 0, 0)


func _init(s: Node3D) -> void:
	name = "Ciel"
	_salon = s
	if Releve.permis():
		releve = Releve.new()
		releve.su.connect(_on_sait)
		add_child(releve)


func reveille() -> void:
	if releve:
		releve.reveille()


func _on_sait() -> void:
	_t = 0.0
	if _salon.piece:
		_salon.piece._t_heure = 0.0
	_salon.ui.outils.rafraichit()


## Le ciel qu'il fait se voit-il ? Sous une lumière choisie, il fait toujours beau.
static func de_maintenant() -> Vector4:
	return Meteo.air() if Heure.sous_le_ciel() else Vector4(0.0, 0.3, 0.0, 0.0)


func _process(delta: float) -> void:
	_t -= delta
	var air := _dit
	if _t <= 0.0:
		_t = PAS
		air = de_maintenant()
		var s := Time.get_ticks_msec() / 1000.0
		var rafale := maxf(sin(s * 0.31) + sin(s * 0.173 + 2.0) - 0.7, 0.0)
		_vent = clampf(air.y * (1.0 + 0.35 * rafale), 0.0, 1.0)
		air.y = snappedf(_vent, 0.0625)
		_mouille()
	air.z = 0.0
	_gronde(delta)
	if _lueur >= 0.0:
		_lueur += delta / ECLAIR
		# deux battements de lumière, puis elle s'éteint doucement
		var k := exp(-_lueur * 5.0) + 0.7 * exp(-absf(_lueur - 0.32) * 11.0)
		air.z = snappedf(clampf(k * (0.35 + 0.65 * _pres), 0.0, 1.0), 0.02)
		if _lueur >= 1.0:
			_lueur = -1.0
			air.z = 0.0
	if air != _dit:
		_dit = air
		RenderingServer.global_shader_parameter_set("air_du_temps", air)


## L'eau par terre, au jardin comme en balade. Sous une lumière choisie, il fait toujours sec.
func _mouille() -> void:
	var eau := snappedf(Meteo.flaques(), 0.02) if Heure.sous_le_ciel() else 0.0
	if eau != _eau:
		_eau = eau
		RenderingServer.global_shader_parameter_set("flaque", eau)


## Un éclair, puis, le temps que le bruit arrive, le tonnerre. Plus il est près, plus il est fort.
func _gronde(delta: float) -> void:
	if _t_gronde > 0.0:
		_t_gronde -= delta
		if _t_gronde <= 0.0:
			_tonne()
	if not Heure.sous_le_ciel() or Meteo.ici().orage < 0.5:
		return
	_t_eclair -= delta
	if _t_eclair <= 0.0:
		_t_eclair = randf_range(14.0, 45.0)
		eclair(randf())


func eclair(pres: float) -> void:
	_pres = pres
	_lueur = 0.0
	_t_gronde = lerpf(4.5, 0.7, pres)


func _tonne() -> void:
	var dedans := 0.7 if not (Lieux.au_jardin() or _salon.promenade) else 1.0
	var nom := "tonnerre%d" % (0 if _pres > 0.55 else 1)
	Bruitages.joue(nom, lerpf(0.35, 0.95, _pres) * dedans, randf_range(0.9, 1.06))
	if _pres < 0.35 or _salon.promenade:
		return
	for c: Chat in _salon.duo.chats:  # ils n'aiment pas ça du tout
		var ou := (
			c.position + Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * 2.0
		)
		Attention.bruit(ou, lerpf(0.3, 0.9, _pres), "tonnerre")
