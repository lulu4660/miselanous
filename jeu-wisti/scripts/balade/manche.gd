class_name Manche
extends Control
## Guider Wisti du pouce : où que le doigt se pose, un rond apparaît dessous. On glisse dans le sens
## où il doit aller ; plus on s'écarte du milieu, plus il va vite. Le doigt posé sans glisser :
## il va vers ce que le doigt montre.

const R := 150.0  ## du milieu au bord du rond
const LOIN := 1.45  ## plus loin que ça, le rond suit le doigt
const REPOS := 0.16  ## en dessous, il s'arrête
const BOUTON := 56.0
const GLISSE := 16.0  ## avant ça, le doigt n'a pas vraiment bougé

var pousse := Vector2.ZERO  ## x : à droite, y : devant ; 1 au bord du rond
var tenu := false
var montre := 0.0  ## 1 : le doigt ne glisse pas, il montre un endroit
var _milieu := Vector2.ZERO
var _doigt := Vector2.ZERO
var _pose := Vector2.ZERO
var _t := 0.0
var _parti := false
var _vu := 0.0
var _lecon := -1.0  ## la première fois, le rond montre tout seul comment faire
var _appris := 0.0
var _mots: Panel
var _patte: Texture2D
var _main: Texture2D
var _fond: Texture2D
var _ombre: Texture2D
var _bord: Texture2D
var _bouton: Texture2D


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_patte = Ui.image_de("empreinte")
	_main = Ui.image_de("main")
	_fond = Ui.rond(R)
	_ombre = Ui.rond(R, 9.0)
	_bord = Ui.rond(R, 6.0)
	_bouton = Ui.rond(BOUTON)


func commence(p: Vector2) -> void:
	tenu = true
	_milieu = p
	_doigt = p
	_pose = p
	_t = 0.0
	_parti = false
	montre = 0.0


## Le doigt se pose sur Wisti : on retient d'où il part, sans rien montrer encore.
func prepare(p: Vector2) -> void:
	commence(p)
	tenu = false


func reprend() -> void:
	tenu = true


func glisse(p: Vector2) -> void:
	_doigt = p
	if not _parti and p.distance_to(_pose) > GLISSE:
		_parti = true
	var d := p - _milieu
	if d.length() > R * LOIN:
		_milieu = p - d.limit_length(R * LOIN)


func finit() -> void:
	tenu = false


func a_glisse() -> bool:
	return _parti


## vers : la direction de ce que le doigt montre, de même forme que « pousse ».
func maj(vers: Vector2, delta: float) -> void:
	_t += delta
	if not tenu:
		pousse = pousse.lerp(Vector2.ZERO, 1.0 - exp(-delta * 8.0))
	else:
		var d := (_doigt - _milieu) / R
		montre = move_toward(montre, 1.0 if not _parti and _t > 0.24 else 0.0, delta * 4.0)
		var but := Vector2(d.x, -d.y).lerp(vers, montre)
		pousse = pousse.lerp(but, 1.0 - exp(-delta * 18.0))
	_vu = move_toward(_vu, 1.0 if tenu and (_t > 0.10 or _parti) else 0.0, delta * 7.0)
	_enseigne(delta)
	if _vu > 0.0 or _lecon >= 0.0 or visible:
		visible = _vu > 0.0 or _lecon >= 0.0
		queue_redraw()


## Sa vitesse, en mètres par seconde ; 0 : il s'arrête.
func vite() -> float:
	var m := pousse.length()
	if m < REPOS:
		return 0.0
	var v := lerpf(0.42, 0.82, smoothstep(REPOS, 0.6, m))
	v = lerpf(v, 1.35, smoothstep(0.6, 1.02, m))
	return lerpf(v, 2.05, smoothstep(1.12, 1.42, m))


# ---------------------------------------------------------------- la première fois


func enseigne() -> void:
	_lecon = 0.0
	_appris = 0.0
	if _mots:
		_mots.queue_free()
	var place := Rect2((size.x - 860) * 0.5, size.y - 132, 860, 92)
	_mots = Ui.plaque(self, place, Ui.boite(Color("fffdf6"), 46, Color("e0a83a"), 5))
	var mots := Duo.dit("Glisse ton doigt : Wisti va par là")
	Ui.texte(_mots, mots, Rect2(0, 0, 860, 88), 46, Ui.GRIS, Ui.GRAS, HORIZONTAL_ALIGNMENT_CENTER)


## Vrai quand on a compris.
func sait() -> bool:
	return _appris > 1.0


func _enseigne(delta: float) -> void:
	if _lecon < 0.0:
		return
	_lecon += delta
	if tenu and vite() > 0.0:
		_appris += delta
	_mots.modulate.a = clampf(_lecon * 2.0, 0.0, 1.0) * clampf(2.0 - _appris, 0.0, 1.0)
	if _appris > 2.0:
		_lecon = -1.0
		_mots.queue_free()


# ---------------------------------------------------------------- le dessin


func _draw() -> void:
	if _vu > 0.0:
		_rond(_milieu, _doigt, _vu, _patte)
	elif _lecon >= 0.0 and _appris < 1.0:
		# le doigt se pose, glisse vers l'avant, puis de côté, et se lève
		var t := fmod(_lecon, 3.8)
		var o := Vector2(size.x * 0.5, size.y - 300)
		var a := smoothstep(0.35, 1.0, t)
		var b := smoothstep(1.7, 2.4, t)
		var q := o + Vector2(0, -R * a).lerp(Vector2(R * 0.85, -R * 0.55), b)
		var k := smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(3.1, 3.4, t))
		_rond(o, q, k * clampf(_lecon, 0.0, 1.0), _patte)
		var haut := 1.0 - smoothstep(0.0, 0.3, t) + smoothstep(3.1, 3.4, t)
		var ou := Rect2(q + Vector2(-66, -18 + 34 * haut), Vector2(150, 150))
		draw_texture_rect(_main, ou, false, Color(1, 1, 1, k * clampf(_lecon, 0.0, 1.0)))


func _rond(o: Vector2, q: Vector2, k: float, image: Texture2D) -> void:
	var r := R * lerpf(0.82, 1.0, k)
	var d := (q - o) / R
	var fort := smoothstep(0.6, 1.35, d.length())
	var bord := Color("fffdf6").lerp(Color("ffc24a"), fort)
	_tampon(_fond, o, r + 2.0, Color(0.13, 0.11, 0.16, 0.16 * k))
	_tampon(_ombre, o + Vector2(0, 3), r + 6.5, Color(0.15, 0.12, 0.1, 0.22 * k))
	_tampon(_bord, o, r + 5.0, Color(bord, 0.82 * k))
	if d.length() > REPOS:  # une petite flèche au bord, du côté où il va
		var n := d.normalized()
		var c := o + n * (r + 26.0)
		var l := n.orthogonal() * 24.0
		var bouts := PackedVector2Array([c - l, c + n * 26.0, c + l])
		var teinte := Color(bord, 0.9 * k)
		draw_primitive(bouts, [teinte, teinte, teinte], PackedVector2Array())
	_tampon(_bouton, q + Vector2(0, 5), BOUTON + 2.0, Color(0.15, 0.12, 0.1, 0.25 * k))
	_tampon(_bouton, q, BOUTON + 2.0, Color(Color("fffdf6"), 0.94 * k))
	draw_texture_rect(
		image, Rect2(q - Vector2(38, 38), Vector2(76, 76)), false, Color(1, 1, 1, 0.95 * k)
	)


func _tampon(image: Texture2D, ou: Vector2, demi: float, teinte: Color) -> void:
	draw_texture_rect(
		image, Rect2(ou - Vector2.ONE * demi, Vector2.ONE * demi * 2.0), false, teinte
	)
