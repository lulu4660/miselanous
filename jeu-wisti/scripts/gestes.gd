class_name Gestes
extends RefCounted
## Les petits gestes d'un chat, par-dessus sa posture : se lécher, se frotter l'oreille, bâiller,
## s'ébrouer, pencher la tête, reposer une patte. Rien n'est régulier : chaque fois est différente.

## Du plus près de la bouche au plus haut : la patte suit ce chemin sur son visage.
const CHEMIN := ["toilette", "frotte3", "frotte2", "frotte1"]
const PATTE := Corps.COTE  ## il se lave avec la patte avant droite

var gueule := 0.0  ## 0 fermée, 1 bien ouverte
var langue := 0.0  ## 0 rentrée, 1 sortie
var courbe := 0.0  ## langue : + le bout remonte, - il traîne derrière
var yeux := 0.0  ## paupières baissées par le geste
var oreille := 0.0  ## l'oreille droite, couchée par la patte
var queue_derriere := false  ## assis, la queue droite derrière lui plutôt qu'autour des pattes
var prevu := {}  ## un geste voulu, dès qu'il est installé : {quoi, dure, sens}
var ebroue := 0.0  ## les deux oreilles claquent quand il secoue la tête
var plus_bas := 0.0  ## de combien il se penche en plus sur celui qu'il lèche
var songe := 0.0  ## il rêve : ses oreilles et ses paupières tressaillent
var serre := 0.0  ## la gueule tient ou mordille quelque chose
var boit := false  ## au bol : il lape, sinon il croque

var _t := 0.0
var _nom := ""  ## le geste en cours
var _debut := 0.0
var _dure := 1.0
var _sens := 1.0
var _prochain := 4.0
var _lacher := -1.0  ## 1 -> 0 : il abandonne son geste en douceur, jamais d'un coup
var _voix := 0.0  ## temps qu'il reste à miauler
var _voix_dure := 0.5
var _pattes: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]  ## où il repose ses pattes avant
var _t_patte := 5.0
var _caractere := PackedFloat32Array([0, 0, 0, 0, 0, 0])  ## jamais deux fois assis pareil
var _soin := {}  ## toilette : ce qu'il fait en ce moment
var _endroit := Vector2.ZERO  ## soin de la cuisse : où il en est
var _hauteur := 0.0  ## toilette : 0 devant la bouche, 3 derrière l'oreille
var _bases: Array[Array] = []


## Une nouvelle posture commence : il la prend à sa façon.
func posture(_quelle: String) -> void:
	for i in _caractere.size():
		_caractere[i] = randf_range(-1.0, 1.0)
	_pattes = [Vector2.ZERO, Vector2.ZERO]
	_t_patte = randf_range(1.5, 4.0)
	_soin = {}
	_abandonne()
	_prochain = _t + randf_range(2.5, 6.0)


## Il passe à autre chose : le geste s'éteint en un tiers de seconde.
func _abandonne() -> void:
	if _nom not in ["", "ebroue"] and _lacher < 0.0:
		_lacher = 1.0


func fait(quoi: String, duree: float) -> void:
	_nom = quoi
	_lacher = -1.0
	_debut = _t
	_dure = duree
	_sens = 1.0 if randf() < 0.5 else -1.0


## Ce qu'il fait là s'arrête en douceur.
func arrete() -> void:
	prevu = {}
	_abandonne()


func miaule(duree: float) -> void:
	_voix = duree
	_voix_dure = duree


## Il frotte sa joue contre un meuble : il ne regarde plus rien.
func se_frotte() -> bool:
	return _nom == "joue"


func occupe() -> bool:
	return _nom != "" or _voix > 0.0


## La posture visée : le caractère du moment, et les pattes qu'il replace de temps en temps.
func installe(nom: String, f: PackedFloat32Array, v: PackedVector3Array) -> void:
	var c := _caractere
	match nom:
		"assis":
			f[Corps.SP + 2] += 2.5 * c[0]
			f[Corps.SP + 3] += 2.0 * c[0]
			f[Corps.COU] += 4.0 * c[1]
			f[Corps.COUY] += 3.0 * c[2]
			v[Corps.BP].x += 0.004 * c[3]
			for k in 2:
				var ici := _pattes[k]
				v[Corps.COTE * k + Corps.PAUME] += Vector3(ici.x, 0, ici.y)
		"couche", "pain", "allonge":
			f[Corps.SP + 1] += 2.0 * c[0]
			f[Corps.COU] += 5.0 * c[1]
			f[Corps.BR] += 2.5 * c[2]
			f[Corps.COUY] += 5.0 * c[3]
		"debout", "campe":
			f[Corps.COU] += 4.0 * c[1]
			f[Corps.SY + 1] += 2.0 * c[2]


## Après le mélange des postures : ce que le geste ajoute.
func vit(nom: String, calme: bool, f: PackedFloat32Array, v: PackedVector3Array, dt: float) -> void:
	_t += dt
	if nom not in ["toilette", "soin", "mange"]:
		gueule = move_toward(gueule, 0.0, dt * 6.0)
		langue = move_toward(langue, 0.0, dt * 6.0)
		yeux = move_toward(yeux, 0.0, dt * 3.0)
		oreille = move_toward(oreille, 0.0, dt * 4.0)
	ebroue = 0.0
	songe = move_toward(songe, 0.0, dt * 3.0)
	if calme:
		_repose_une_patte(nom, dt)
		_au_hasard(nom)
	else:
		_abandonne()
	if _lacher >= 0.0:
		_eteint(f, v, dt)
	elif _nom != "":
		_joue_geste(f, v)
	if _voix > 0.0:
		_miaule(f, dt)
	gueule = maxf(gueule, serre)
	_bouge_la_queue(nom, v)


func _repose_une_patte(nom: String, dt: float) -> void:
	_t_patte -= dt
	if _t_patte > 0.0 or nom != "assis":
		return
	_t_patte = randf_range(5.0, 14.0)
	var k := randi() % 2
	var s := 1.0 - 2.0 * k
	_pattes[k] = Vector2(s * randf_range(-0.010, 0.008), randf_range(-0.012, 0.022))


func _au_hasard(nom: String) -> void:
	if not prevu.is_empty() and _voix <= 0.0:
		fait(prevu.quoi, prevu.dure)
		_sens = prevu.sens
		prevu = {}
	if _nom != "" or _voix > 0.0 or _t < _prochain:
		return
	_prochain = _t + randf_range(4.0, 11.0)
	var r := randf()
	match nom:
		"assis", "debout", "campe":
			if r < 0.34:
				fait("penche", randf_range(1.2, 2.6))
			elif r < 0.62:
				fait("hume", randf_range(1.1, 2.0))
			elif r < 0.70:
				fait("ebroue", randf_range(0.55, 0.8))
			elif r < 0.78:
				fait("babines", 0.75)
		"couche", "pain", "allonge", "pacha":
			if r < 0.20:
				fait("baille", randf_range(1.9, 2.6))
			elif r < 0.45:
				fait("penche", randf_range(1.2, 2.6))
			elif r < 0.60:
				fait("babines", 0.75)
		"rond", "etale":  # il rêve : ses pattes, ses oreilles et ses moustaches tressaillent
			_prochain = _t + randf_range(9.0, 20.0)
			if r < 0.65:
				fait("reve", randf_range(3.0, 7.0))


func _eteint(f: PackedFloat32Array, v: PackedVector3Array, dt: float) -> void:
	_lacher -= dt / 0.35
	if _lacher <= 0.0:
		_nom = ""
		_lacher = -1.0
		return
	var f0 := f.duplicate()
	var v0 := v.duplicate()
	_joue_geste(f, v)
	var k := smoothstep(0.0, 1.0, _lacher)
	for i in f.size():
		f[i] = lerpf(f0[i], f[i], k)
	for i in v.size():
		v[i] = v0[i].lerp(v[i], k)


func _joue_geste(f: PackedFloat32Array, v: PackedVector3Array) -> void:
	var x := (_t - _debut) / _dure
	if x >= 1.0:
		_nom = ""
		return
	var env := smoothstep(0.0, 0.2, x) * (1.0 - smoothstep(0.72, 1.0, x))
	match _nom:
		"penche":  # intrigué, il incline la tête d'un coup, puis la redresse sans se presser
			env = smoothstep(0.0, 0.14, x) * (1.0 - smoothstep(0.66, 1.0, x))
			f[Corps.TETE + 2] += _sens * 15.0 * env
			f[Corps.COUY] += _sens * 5.0 * env
		"hume":  # le nez levé, il prend l'air par petits coups
			f[Corps.TETE] += (9.0 + 1.5 * sin(TAU * 4.2 * (_t - _debut))) * env
			f[Corps.COU] += 5.0 * env
			f[Corps.COU + 1] += 4.0 * env
			yeux = maxf(yeux, 0.22 * env)
		"ebroue":  # il secoue la tête : les oreilles claquent
			env = smoothstep(0.0, 0.18, x) * (1.0 - smoothstep(0.6, 1.0, x))
			var o := sin(TAU * 5.6 * (_t - _debut))
			f[Corps.TETE + 2] += 24.0 * o * env
			f[Corps.TETE + 1] += 7.0 * cos(TAU * 5.6 * (_t - _debut)) * env
			f[Corps.COU + 1] -= 6.0 * env
			f[Corps.SR + 3] += 3.0 * o * env
			ebroue = o * env
			yeux = maxf(yeux, 0.75 * env)
		"sourit":  # ses yeux se ferment tout doucement, restent un instant, et se rouvrent
			env = smoothstep(0.0, 0.30, x) * (1.0 - smoothstep(0.58, 1.0, x))
			f[Corps.TETE] -= 2.0 * env
			yeux = maxf(yeux, 0.97 * env)
		"sursaut":  # tout le corps se ramasse d'un coup, puis se déplie lentement
			env = smoothstep(0.0, 0.19, x) * (1.0 - smoothstep(0.30, 1.0, x))
			v[Corps.BP] += Vector3(0, -0.020, -0.012) * env
			f[Corps.COU] -= 13.0 * env
			f[Corps.COU + 1] -= 5.0 * env
			f[Corps.TETE] += 9.0 * env
			for i in 3:
				f[Corps.SP + i] -= 3.5 * env
		"caquette":  # l'oiseau derrière la vitre : sa mâchoire tremble, par petites rafales
			var rafale := smoothstep(-0.25, 0.05, sin(TAU * 0.75 * (_t - _debut))) * env
			gueule = maxf(gueule, (0.36 + 0.20 * sin(TAU * 8.5 * (_t - _debut))) * rafale)
			f[Corps.TETE] += (3.0 + 0.9 * sin(TAU * 8.5 * (_t - _debut))) * env
			f[Corps.COU] += 6.0 * env
			v[Corps.BP] += Vector3(0, 0.004, 0.010) * env
			yeux = 0.0
		"petrit":
			_petrit(x, f, v)
		"leche":  # il lèche l'autre : la langue sort, la tête remonte, à chaque coup
			env = smoothstep(0.0, 0.06, x) * (1.0 - smoothstep(0.95, 1.0, x))
			var o := fposmod((_t - _debut) * Lechage.COUPS, 1.0)
			var pause := smoothstep(-0.55, -0.35, Foulee.hasard((_t - _debut) * 0.5, 31.0))
			var coup := smoothstep(0.0, 0.18, o) * (1.0 - smoothstep(0.50, 0.75, o)) * env * pause
			gueule = maxf(gueule, 0.34 * coup)
			langue = maxf(langue, 1.25 * coup)
			courbe = 1.2
			var monte := sin(TAU * (o - 0.12)) * env * pause
			f[Corps.TETE] += 6.5 * monte
			f[Corps.COU + 1] += 3.5 * monte
			f[Corps.TETE + 2] += 9.0 * Foulee.hasard((_t - _debut) * 0.35, 32.0) * env
			f[Corps.COU] -= 26.0 * plus_bas * env
			f[Corps.COU + 1] -= 14.0 * plus_bas * env
			f[Corps.SP + 3] -= 7.0 * plus_bas * env
			f[Corps.SP + 2] -= 5.0 * plus_bas * env
			yeux = maxf(yeux, 0.72 * env)
		"reve":
			_reve(env, f, v)
		"joue":  # il appuie sa joue, avance en la faisant glisser jusqu'à l'oreille, et recommence
			_joue(x, f, v)
		"babines":  # un coup de langue sur le nez
			var l := smoothstep(0.05, 0.3, x) * (1.0 - smoothstep(0.6, 0.95, x))
			gueule = maxf(gueule, 0.30 * l)
			langue = maxf(langue, 1.35 * l)
			courbe = lerpf(1.6, 3.3, smoothstep(0.15, 0.6, x))
			f[Corps.TETE] += 3.0 * l
		"baille":  # la gueule s'ouvre lentement, tient, puis se referme vite
			var g := smoothstep(0.0, 0.42, x) * (1.0 - smoothstep(0.74, 0.92, x))
			gueule = maxf(gueule, 1.45 * g)
			langue = maxf(langue, 0.10 * g)
			courbe = 0.6 * g
			f[Corps.TETE] += 13.0 * g
			f[Corps.COU] += 7.0 * g
			f[Corps.COU + 1] += 7.0 * g
			f[Corps.OREILLE] -= 10.0 * g
			f[Corps.OREILLE + 1] += 12.0 * g
			v[Corps.BP].y += 0.002 * g
			yeux = maxf(yeux, 0.92 * smoothstep(0.1, 0.4, x) * (1.0 - smoothstep(0.8, 1.0, x)))


## Il pétrit : une patte s'enfonce, doigts ouverts, pendant que l'autre se lève ; son corps se
## balance de l'une à l'autre, les yeux mi-clos.
func _petrit(x: float, f: PackedFloat32Array, v: PackedVector3Array) -> void:
	var t := _t - _debut
	var env := smoothstep(0.0, 0.08, x) * (1.0 - smoothstep(0.92, 1.0, x))
	var balance := 0.0
	for k in 2:
		var c := Corps.COTE * k
		var s := 1.0 - 2.0 * k
		var p := fposmod(t / 1.15 + 0.5 * k, 1.0)
		var leve := sin(PI * smoothstep(0.0, 0.40, p)) * env
		var pousse := smoothstep(0.36, 0.55, p) * (1.0 - smoothstep(0.80, 1.0, p)) * env
		var devant := smoothstep(0.05, 0.38, p) * (1.0 - smoothstep(0.42, 1.0, p))
		f[Corps.APPUI + k] *= 1.0 - smoothstep(0.0, 0.25, leve)
		v[c + Corps.PAUME] += Vector3(0.004 * s, 0.044 * leve, (0.040 * devant - 0.008) * env)
		v[c + Corps.MAIN] += Vector3(0, -0.55, -0.15) * leve
		v[c + Corps.DOIGT] += Vector3(0, -0.45 * leve + 0.10 * pousse, 0)
		balance += s * pousse
		f[Corps.OMO + 2 * k] += 4.0 * pousse
	v[Corps.BP] += Vector3(0.011 * balance, -0.012 * env - 0.005 * absf(balance), 0.010 * env)
	f[Corps.BR] += 3.4 * balance
	f[Corps.SR + 3] -= 2.6 * balance
	f[Corps.COU] -= 17.0 * env
	f[Corps.COU + 1] -= 9.0 * env
	f[Corps.TETE] -= 5.0 * env
	yeux = maxf(yeux, (0.62 + 0.12 * sin(t * 0.9)) * env)


## De petites secousses, par bouffées : rien ne bouge longtemps.
func _reve(env: float, f: PackedFloat32Array, v: PackedVector3Array) -> void:
	var t := _t - _debut
	for k in 2:
		var c := Corps.COTE * k
		var bouffee := smoothstep(0.10, 0.45, Foulee.hasard(t * 1.3, 71.0 + 9.0 * k)) * env
		var coup := bouffee * sin(TAU * 6.5 * t + 2.0 * k)
		v[c + Corps.DOIGT] += Vector3(0, 0.22 * coup, 0)
		v[c + Corps.MAIN] += Vector3(0, 0.12 * coup, 0)
		v[c + Corps.PAUME].y += 0.003 * absf(coup)
		v[c + Corps.ORTEIL] += Vector3(0, 0.16 * coup, 0)
	songe = maxf(songe, smoothstep(0.0, 0.4, Foulee.hasard(t * 0.9, 77.0)) * env)
	f[Corps.TETE] += 1.6 * songe * sin(TAU * 3.0 * t)
	var bout := smoothstep(0.15, 0.5, Foulee.hasard(t * 1.1, 78.0)) * env
	for i in range(4, 7):
		v[Corps.QUEUE + i] += Vector3(0.30, 0.10, 0) * bout * sin(TAU * 2.2 * t) * (i - 3) / 3.0


## Contre un coin de meuble, du côté _sens (1 : sa gauche).
func _joue(x: float, f: PackedFloat32Array, v: PackedVector3Array) -> void:
	var t := _t - _debut
	var env := smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.88, 1.0, x))
	var p := fposmod(t / 1.25, 1.0)
	# il pousse lentement vers l'avant, puis revient vite prendre un nouvel appui
	var glisse := smoothstep(0.0, 0.70, p) * (1.0 - smoothstep(0.72, 1.0, p))
	var appuie := smoothstep(0.0, 0.18, p) * (1.0 - smoothstep(0.66, 0.92, p))
	v[Corps.BP].z += (0.030 * glisse - 0.008) * env
	v[Corps.BP].x += _sens * (0.006 + 0.010 * appuie) * env
	f[Corps.BR] += _sens * 3.0 * appuie * env
	f[Corps.SY + 3] += _sens * 5.0 * env
	f[Corps.COUY] += _sens * lerpf(15.0, 8.0, glisse) * env
	f[Corps.COUY + 1] += _sens * lerpf(12.0, 2.0, glisse) * env
	f[Corps.TETE + 1] += _sens * lerpf(20.0, -16.0, glisse) * env
	f[Corps.TETE + 2] += _sens * -26.0 * appuie * env
	f[Corps.TETE] += lerpf(-4.0, 12.0, glisse) * env
	f[Corps.COU] -= 6.0 * env
	yeux = maxf(yeux, (0.55 + 0.40 * appuie) * env)


func _miaule(f: PackedFloat32Array, dt: float) -> void:
	var x := 1.0 - _voix / _voix_dure
	_voix = maxf(_voix - dt, 0.0)
	var g := smoothstep(0.0, 0.22, x) * (1.0 - smoothstep(0.55, 1.0, x))
	gueule = maxf(gueule, 0.62 * g)
	courbe = 0.5
	f[Corps.TETE] += 6.0 * g
	f[Corps.COU] += 3.0 * g
	f[Corps.COU + 1] += 2.0 * g


## Assis ou couché, seul le bout de sa queue vit : de longs calmes, puis un petit coup sec.
func _bouge_la_queue(nom: String, v: PackedVector3Array) -> void:
	if nom in Allure.DEBOUTS or nom in ["ventre", "rond"]:
		return
	var calme := smoothstep(0.05, 0.45, Foulee.hasard(_t * 0.22, 61.0))
	var coup := Foulee.hasard(_t * 1.7, 62.0) * calme
	for i in range(4, 7):
		var p := (i - 3) / 3.0
		v[Corps.QUEUE + i] += Vector3(0.75 * coup, 0.42 * absf(coup) + 0.10 * calme, 0) * p


# ---------------------------------------------------------------- toilette


## Il lèche sa patte à grands coups, puis la passe derrière son oreille et la ramène sur sa joue.
func toilette(t: float, f: PackedFloat32Array, v: PackedVector3Array, dt: float) -> void:
	if _bases.is_empty():
		for n: String in CHEMIN:
			_bases.append(Allure._base(n))
	if _soin.is_empty():
		_soin = {quoi = "monte", de = t, dure = 0.62, reste = 0}
	var x: float = (t - _soin.de) / _soin.dure
	if x >= 1.0:
		_suite_du_soin(t)
		x = 0.0
	var ecarte := 0.0
	var l := 0.0
	var tete := 0.0
	var ouvre := 0.0
	match _soin.quoi:
		"leche":
			# la langue part du bas de la patte et la tête remonte en la tirant ; le retour est vif
			var p := 0.5 * x / 0.62 if x < 0.62 else 0.5 + 0.5 * (x - 0.62) / 0.38
			tete = -cos(TAU * p) * _soin.force
			l = smoothstep(0.0, 0.14, x) * (1.0 - smoothstep(0.60, 0.76, x))
			ouvre = smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.66, 0.90, x))
			courbe = lerpf(0.6, -1.7, smoothstep(0.10, 0.62, x))
			_hauteur = lerpf(_hauteur, 0.0, 1.0 - exp(-dt * 9.0))
		"frotte":
			var monte := smoothstep(0.0, 0.48, x)
			var descend := smoothstep(0.50, 1.0, x)
			_hauteur = lerpf(_soin.depart, _soin.haut, monte)
			if x >= 0.49:
				_hauteur = lerpf(_soin.haut, 0.55, descend)
			ecarte = sin(PI * clampf(x / 0.50, 0.0, 1.0))
			tete = -0.35 * descend
	_hauteur = clampf(_hauteur, 0.0, 3.0)
	var i := mini(int(_hauteur), 2)
	var part := _hauteur - i
	var a := _bases[i]
	var b := _bases[i + 1]
	for n in Corps.NF:
		f[n] = lerpf(a[0][n], b[0][n], part)
	for n in Corps.NV:
		v[n] = a[1][n].lerp(b[1][n], part)
		if n > 0 and n % Corps.COTE not in [Corps.PAUME, Corps.JARRET, Corps.PIED] or n >= 25:
			v[n] = v[n].normalized()
	for p: int in [Corps.MAIN, Corps.DOIGT]:  # main et doigts tournent d'un mouvement régulier
		var de := Allure._oriente(a[1][PATTE + p], a[1][PATTE + p + 1])
		var q := de.slerp(Allure._oriente(b[1][PATTE + p], b[1][PATTE + p + 1]), part)
		v[PATTE + p] = q * Vector3.RIGHT
		v[PATTE + p + 1] = q * Vector3.UP
	# pour monter, la patte s'écarte du visage ; en descendant, elle appuie
	v[PATTE + Corps.PAUME] += Vector3(-0.020, 0.004, 0.022) * ecarte
	v[PATTE + Corps.PAUME] += Vector3(0.0, 0.0035 * tete, 0.0)
	v[PATTE + Corps.PAUME] += (
		Vector3(Foulee.hasard(_t * 0.8, 71.0), Foulee.hasard(_t * 0.7, 72.0), 0.0) * 0.003
	)
	v[PATTE + Corps.MAIN] += Vector3(0.22 * Foulee.hasard(_t * 0.55, 73.0), 0.0, 0.0)
	f[Corps.TETE] += 8.5 * tete
	f[Corps.COU + 1] += 4.0 * tete
	f[Corps.COU] += 2.5 * tete
	f[Corps.TETE + 2] += 3.0 * Foulee.hasard(_t * 0.6, 74.0)
	f[Corps.TETE + 1] += 3.0 * Foulee.hasard(_t * 0.5, 75.0)
	var vite := 1.0 - exp(-dt * 40.0)
	langue = lerpf(langue, l, vite)
	gueule = lerpf(gueule, 0.40 * ouvre, vite)
	var sur_oreille := smoothstep(1.7, 2.7, _hauteur) * (1.0 - 0.8 * ecarte)
	oreille = lerpf(oreille, sur_oreille, 1.0 - exp(-dt * 16.0))
	var ferme := 0.95 if _hauteur > 0.9 and ecarte < 0.5 else 0.50 + 0.12 * tete
	yeux = lerpf(yeux, ferme, 1.0 - exp(-dt * 9.0))


## Assis, une patte arrière tendue devant lui : il lèche l'intérieur de sa cuisse et son ventre.
## Au bol. Il croque : la mâchoire travaille, la tête donne de petits coups, et il se redresse à
## peine pour mâcher. Il boit : trois coups de langue et demi par seconde, le bout replié dessous.
func mange(t: float, f: PackedFloat32Array, dt: float) -> void:
	var vite := 1.0 - exp(-dt * 40.0)
	if boit:
		var p := fposmod(t * 3.5, 1.0)
		langue = lerpf(langue, 0.85 * sin(PI * smoothstep(0.0, 0.75, p)), vite)
		gueule = lerpf(gueule, 0.24 + 0.14 * sin(PI * p), vite)
		courbe = -1.4
		f[Corps.TETE] += 1.4 * sin(TAU * p)
	else:
		# il prend une bouchée, puis mâche en relevant un peu la tête, penchée d'un côté
		var b := fposmod(t / 2.3, 1.0)
		var haut := smoothstep(0.26, 0.42, b) * (1.0 - smoothstep(0.84, 1.0, b))
		var mache := absf(sin(TAU * 1.45 * t))
		gueule = lerpf(gueule, lerpf(0.42, 0.26, haut) * mache, vite)
		langue = lerpf(langue, 0.35 * (1.0 - haut) * (1.0 - mache), vite)
		courbe = 0.4
		var cote := 1.0 if fposmod(t / 4.6, 1.0) < 0.5 else -1.0
		f[Corps.COU] += 6.0 * haut
		f[Corps.TETE] += 7.0 * haut + 3.0 * (1.0 - haut) * sin(TAU * 2.9 * t)
		f[Corps.TETE + 2] += cote * 9.0 * haut
		f[Corps.TETE + 1] += cote * 4.0 * haut
	yeux = move_toward(yeux, 0.42, dt)


func soin(t: float, f: PackedFloat32Array, dt: float) -> void:
	if _soin.is_empty():
		_soin = {de = t, dure = 1.0, reste = randi_range(4, 7), force = 0.0, ou = Vector2.ZERO}
	var x: float = (t - _soin.de) / _soin.dure
	if x >= 1.0:
		x = 0.0
		_soin.de = t
		_soin.reste -= 1
		_soin.dure = randf_range(0.44, 0.62)
		_soin.force = randf_range(0.75, 1.1)
		if _soin.reste < 0:  # un peu plus loin
			_soin.reste = randi_range(4, 9)
			_soin.ou = Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 1.0))
			_soin.dure = randf_range(0.45, 0.8)
			_soin.force = 0.0
	_endroit = _endroit.lerp(_soin.ou, 1.0 - exp(-dt * 5.0))
	var p := 0.5 * x / 0.62 if x < 0.62 else 0.5 + 0.5 * (x - 0.62) / 0.38
	var tete: float = -cos(TAU * p) * _soin.force
	var leche: float = minf(_soin.force * 2.0, 1.0)
	f[Corps.TETE] += 9.0 * tete
	f[Corps.COU + 1] += 4.0 * tete + 4.0 * _endroit.y
	f[Corps.COU] += 3.0 * tete + 4.0 * _endroit.y
	f[Corps.SP + 3] += 1.0 * tete
	f[Corps.COUY] += 6.0 * _endroit.x
	f[Corps.TETE + 1] += 7.0 * _endroit.x
	f[Corps.TETE + 2] += 4.0 * Foulee.hasard(_t * 0.5, 76.0)
	courbe = lerpf(0.6, -1.7, smoothstep(0.10, 0.62, x))
	var vite := 1.0 - exp(-dt * 40.0)
	var sortie := smoothstep(0.0, 0.14, x) * (1.0 - smoothstep(0.60, 0.76, x))
	var ouvre := smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.66, 0.90, x))
	langue = lerpf(langue, sortie * leche, vite)
	gueule = lerpf(gueule, 0.40 * ouvre * leche, vite)
	yeux = lerpf(yeux, 0.52 + 0.10 * tete, 1.0 - exp(-dt * 6.0))


func _suite_du_soin(t: float) -> void:
	var reste: int = _soin.reste - 1
	var quoi: String = _soin.quoi
	if reste < 0:
		quoi = "frotte" if quoi == "leche" else "leche"
		reste = randi_range(3, 6) if quoi == "leche" else randi_range(1, 2)
	_soin = {quoi = quoi, de = t, reste = reste}
	if quoi == "leche":
		_soin.dure = randf_range(0.52, 0.72)
		_soin.force = randf_range(0.75, 1.1)
	else:
		_soin.dure = randf_range(1.35, 1.75)
		_soin.depart = _hauteur
		_soin.haut = randf_range(2.35, 3.0)
