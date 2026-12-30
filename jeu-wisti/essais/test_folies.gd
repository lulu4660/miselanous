extends Node
## Test automatique de tout ce qui pèse, tombe, roule et s'envole : son corps quand on le porte ou
## quand il se rate, le carton, le gobelet, le miroir, les bulles, l'herbe, le carnet et l'album.
## godot --headless --fixed-fps 60 --path . res://essais/test_folies.tscn -- chutes
## parties : plis porte lache chutes folie jouets carton gobelet souvenirs souris balle partout

const PARTIES := [
	"plis",
	"porte",
	"lache",
	"chutes",
	"folie",
	"jouets",
	"carton",
	"gobelet",
	"souvenirs",
	"souris",
	"balle",
	"partout",
]
const DT := 1.0 / 60
## Au-delà, on verrait une patte se décoller (mm), ou se plier à l'envers (degrés).
const ECART := 45.0
const TORDU := 28.0  ## une articulation trop pliée, un instant (degrés)
const BOUTS := ["doigts.L", "doigts.R", "pied.L", "pied.R", "main.L", "main.R", "tete"]

var salon: Node3D
var chat: Chat
var echecs := 0
var _doigt := Vector2(0.5, 0.5)
var _pose := false
var _ecart := 0.0
var _tordu := 0.0
var _force := 0  ## depuis combien d'images ses articulations forcent, et le pire
var _force_max := 0
var _penche := 0.0  ## de combien son corps s'écarte de la position où on le tient
var _sous := 0.0
var _vite := 0.0
var _pese := 0  ## combien d'images la physique a tenu son corps
var _raconte: Array[String] = []
var _au_nez := 0.0  ## du papillon à sa truffe (m)


func _ready() -> void:
	Partie.efface()
	Meteo.forcee = "soleil"
	load("res://essais/test_mains.gd").ecran_du_telephone(get_window())
	Foyer.depart = Foyer.salon_d_avant()
	if OS.has_environment("PLAN"):  # une autre pièce : un fichier .json
		Foyer.depart = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("PLAN")))
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	if salon.duo.deux():  # un seul chat ici ; QUI=bibou : l'autre
		if OS.get_environment("QUI") == "bibou":
			salon.duo.prend(salon.duo.autre())
		salon.duo.garde_la_maison(true)
	chat = salon.chat
	# c'est nous qui avançons le temps : rien ne dépend de la vitesse de la machine
	for n: Node in [chat, salon, salon.objets, salon.betises, salon.gobelet, salon.carton]:
		n.set_process(false)
	for n: Node in [salon.farces, salon.farces.rouleau, salon.farces.papillon]:
		n.set_process(false)
	salon.partie.sait = Partie._tout_su()
	salon.ui._mots.passe()
	chat.oublie()
	chat._attendu = false
	chat.folie.raconte.connect(func(q: String) -> void: _raconte.append(q))
	salon.ui.avec_wisti()
	for i in 40:
		await get_tree().process_frame
	var quoi := OS.get_cmdline_user_args()
	for q: String in PARTIES if quoi.is_empty() else quoi:
		seed(q.hash() + int(OS.get_environment("GRAINE")))
		_repart()
		await call("_" + q)
	print("ECHECS ", echecs)
	get_tree().quit(echecs)


# ---------------------------------------------------------------- les outils


func _verifie(nom: String, ok: bool) -> void:
	print("OK    " if ok else "ECHEC ", nom)
	if not ok:
		echecs += 1


## Il est là, debout, et n'a rien d'autre en tête. Il ne viendra pas toquer tout seul.
func _repart(ou := Vector3(-0.3, 0, 0.1)) -> void:
	salon.farces.range_tout()
	salon.farces._t_toque = 9999.0
	salon.farces._repos = 9999.0
	if _pose:
		_touche(_doigt, false)
	chat.cascade.arrete()
	chat.oublie()
	chat.etage = Lieux.SOL
	chat.va("debout", -1)
	chat.place(ou, 0.6)
	chat._plan.append({fais = "reste", dure = 1.0})
	salon._t_vue = 9.0
	salon._place_camera(1.0)  # on l'a déplacé d'un coup : la vue aussi
	_laisse(0.5)
	_ecart = 0.0
	_tordu = 0.0
	_sous = 0.0
	_vite = 0.0
	_pese = 0


## Une image de jeu, puis on regarde si son corps tient.
func _pas() -> void:
	salon.objets._process(DT)
	salon.betises._process(DT)
	salon.gobelet._process(DT)
	salon.carton._process(DT)
	salon.farces._process(DT)
	salon.farces.rouleau._process(DT)
	salon.farces.papillon._process(DT)
	chat._process(DT)
	_tete()
	var tout_juste := not chat.allure.pantin.actif
	salon._process(DT)  # le doigt peut le prendre à cet instant : il pèsera à l'image suivante
	var p := chat.allure.pantin
	if not p.actif or tout_juste:
		return
	var ecart := 0.0
	var tordu := 0.0
	for i in range(1, Pantin.N):
		var q := p._porte[i]
		ecart = maxf(ecart, (p._de(i, p._bas[i]) - p._de(q, p._haut[i])).length() * 1000.0)
		tordu = maxf(tordu, _depasse(p, i, p.tour[q].inverse() * p.tour[i]))
	_ecart = maxf(_ecart, ecart)
	_tordu = maxf(_tordu, tordu)
	_force = _force + 1 if ecart > 0.5 * ECART or tordu > 0.7 * TORDU else 0
	_force_max = maxi(_force_max, _force)
	for i: int in [Pantin.BASSIN, Pantin.VENTRE, Pantin.POITRINE]:
		_penche = maxf(_penche, rad_to_deg(p.tour[i].angle_to(p._droit[i])))
	_vite = maxf(_vite, p.vitesse().length())
	_pese += 1
	for b: String in BOUTS:
		_sous = minf(_sous, chat._os(b).y)


## Sa tête et ses yeux, comme le fait le moteur : ensuite, ses os reprennent leur place.
func _tete() -> void:
	var q := chat.squelette
	var garde: Array[Transform3D] = []
	for i in q.get_bone_count():
		garde.append(q.get_bone_pose(i))
	chat.vivant._process_modification_with_delta(DT)
	salon.objets._suit_sa_gueule(salon.chat)
	salon.farces.papillon._colle()
	_au_nez = salon.farces.papillon.ou().distance_to(chat._pres("tete", Papillon.NEZ_OU))
	for i in q.get_bone_count():
		q.set_bone_pose(i, garde[i])


## De combien de degrés cette articulation plie plus loin que chez un vrai chat.
func _depasse(p: Pantin, i: int, tour: Quaternion) -> float:
	var r := Pantin._angle(tour)
	return rad_to_deg((r.clamp(p._mini_ici[i], p._maxi_ici[i]) - r).length())


func _laisse(dure: float) -> void:
	for i in int(dure / DT):
		_pas()


## Laisse passer le temps jusqu'à ce que ce soit vrai ; faux si ça n'arrive pas.
func _attend_que(vrai: Callable, dure: float) -> bool:
	for i in int(dure / DT):
		if vrai.call():
			return true
		_pas()
	return vrai.call()


func _debout() -> bool:
	return not chat.cascade.actif() and not chat.allure.porte and not chat.porter.actif


## Le doigt, en parts de l'image de la pièce.
func _touche(p: Vector2, presse := true) -> void:
	var ou: Vector2 = salon.ui.depuis_piece(p * salon.ui.cadre.size)
	if presse and _pose:
		var d := InputEventScreenDrag.new()
		d.position = ou
		d.relative = ou - salon.ui.depuis_piece(_doigt * salon.ui.cadre.size)
		salon._unhandled_input(d)
	elif presse != _pose:
		var e := InputEventScreenTouch.new()
		e.position = ou
		e.pressed = presse
		salon._unhandled_input(e)
	_pose = presse
	_doigt = p


func _promene(vers: Vector2, dure: float) -> void:
	var de := _doigt
	var n := int(dure / DT)
	for i in n:
		_touche(de.lerp(vers, smoothstep(0.0, 1.0, float(i) / n)))
		_pas()


## Où un point de la pièce tombe dans l'image.
func _vu(p: Vector3) -> Vector2:
	return salon.camera.unproject_position(p) / salon.ui.cadre.size


func _tient_bon(quand: String) -> void:
	var dit := "%.0f mm, %.0f°, %.0f mm sous le sol" % [_ecart, _tordu, -_sous * 1000.0]
	_verifie(
		"son corps tient bon, %s (%s)" % [quand, dit],
		_pese > 10 and _ecart < ECART and _tordu < TORDU and _sous > -0.024 and _vite < 6.0
	)
	var ici := chat.position
	_verifie(
		"il reste dans la pièce",
		ici.is_finite() and Lieux.bornes().grow(-0.05).has_point(Vector2(ici.x, ici.z))
	)
	_ecart = 0.0
	_tordu = 0.0
	_sous = 0.0
	_vite = 0.0
	_pese = 0


# ---------------------------------------------------------------- son corps


## Ses articulations physiques laissent passer les postures par lesquelles il tombe et se relève ;
## et pris dans n'importe laquelle, même roulé en boule, il se déplie sans claquer.
func _plis() -> void:
	var a := chat.allure
	var c := a.corps
	var p := a.pantin
	var pire := 0.0
	var ou := ""
	for nom: String in ["debout", "campe", "tapi", "assis", "pendu", "blotti", "couche", "ventre"]:
		a.pose_net(nom)
		for i in 20:
			a.maj(DT)
		for i in range(1, Pantin.N):
			var de := c.tour[p._os[p._porte[i]]].get_rotation_quaternion()
			var vers := c.tour[p._os[i]].get_rotation_quaternion()
			var d := _depasse(p, i, de.inverse() * vers)
			if d > pire:
				pire = d
				ou = "%s, %s" % [nom, Corps.NOMS[p._os[i]][0]]
	_verifie("ses postures sont permises (%.1f°, %s)" % [pire, ou], pire < 8.0)
	pire = 0.0
	for nom: String in Poses.TOUTES:
		if nom == "soin":
			continue
		_repart()
		chat.oublie()
		chat.va(nom, -1)
		chat._plan.append(Envies.pose(nom, 0.1, 50.0))
		_laisse(0.5)
		chat.porter.prend()
		for i in 14:
			var avant := c.tour.duplicate()
			_pas()
			for k in p._os:
				var de: Basis = avant[k]
				var d := rad_to_deg(
					de.get_rotation_quaternion().angle_to(c.tour[k].get_rotation_quaternion())
				)
				if d > pire:
					pire = d
					ou = "%s, %s, image %d" % [nom, Corps.NOMS[k][0], i]
		chat.porter.pose()
		_attend_que(_debout, 4.0)
	_verifie("il se déplie sans claquer (%.0f° par image, %s)" % [pire, ou], pire < 60.0)


## Porté par le doigt, secoué, puis tenu par les hanches.
func _porte() -> void:
	for os: String in ["dos3", "bassin"]:
		_repart()
		_touche(_vu(chat._os(os)))
		_verifie(
			"on le prend (%s)" % os, await _attend_vrai(func() -> bool: return chat.porter.actif)
		)
		_promene(Vector2(0.5, 0.45), 0.8)
		_laisse(0.6)
		var dresse := chat._os("tete").y - chat._os("bassin").y
		_verifie("il est tenu bien droit (%.2f m)" % dresse, dresse > 0.12)
		_penche = 0.0
		for i in 5:
			_promene(Vector2(0.24 if i % 2 == 0 else 0.76, 0.42), 0.32)
		_verifie("secoué, il ne se balance pas (%.0f°)" % _penche, _penche < 15.0)
		_tient_bon("secoué, pris par « %s »" % os)
		_promene(Vector2(0.5, 0.5), 0.5)
		_laisse(1.4)
		var haut := chat._os("tete").y
		var bas := minf(chat._os("doigts.L").y, chat._os("doigts.R").y)
		_verifie("il a la tête en haut (%.2f > %.2f)" % [haut, bas], haut > bas - 0.05)
		_touche(_doigt, false)
		_verifie("reposé, il est debout", _attend_que(_debout, 3.0))
		_tient_bon("reposé")


func _attend_vrai(vrai: Callable) -> bool:
	return _attend_que(vrai, 2.0)


## Pris n'importe où, même contre un meuble ou un mur, et mené n'importe où par un doigt pressé :
## les bras ne le tirent jamais à travers un meuble.
func _partout() -> void:
	var pris := 0
	var pire := [0.0, 0.0]
	_force_max = 0
	for i in 24:
		var au_bord := Vector3(randf_range(-2.0, 2.0), 0, randf_range(-1.8, 0.9))
		var la := chat.lieux.accessible(au_bord)
		var cap := 0.0
		for essai in 40:  # il ne se tient jamais le nez dans un meuble
			cap = randf() * TAU
			var nez := la + Vector3(sin(cap), 0, cos(cap)) * 0.34
			if Lieux.air(Vector2(nez.x, nez.z)) > 0.05:
				break
		_repart(la)
		chat.place(la, cap)
		_laisse(1.2)
		_touche(_vu(chat._os("bassin" if i % 4 == 3 else "dos3")))
		_attend_vrai(func() -> bool: return chat.porter.actif)
		for k in 5:
			var vers := Vector2(randf_range(0.03, 0.97), randf_range(0.15, 0.9))
			_promene(vers, randf_range(0.25, 0.9))
			_laisse(randf_range(0.0, 0.5))
		pris += int(chat.porter.actif)
		_touche(_doigt, false)
		_attend_que(_debout, 3.0)
		if _ecart > ECART or _tordu > TORDU:
			print(
				(
					"      pris en %s : %.0f mm, %.0f°"
					% [au_bord.snapped(Vector3.ONE * 0.1), _ecart, _tordu]
				)
			)
		pire = [maxf(pire[0], _ecart), maxf(pire[1], _tordu)]
	_verifie("on le mène partout (%d fois sur 24)" % pris, pris == 24)
	# coincé derrière un meuble puis arraché : ça force un instant, jamais plus
	_verifie(
		(
			"son corps tient bon, mené partout (%.0f mm, %.0f°, %.2f s au plus)"
			% [pire[0], pire[1], _force_max * DT]
		),
		pire[0] < 1.6 * ECART and pire[1] < 1.8 * TORDU and _force_max * DT < 0.15
	)


## Lâché de haut, lancé, ou lâché au-dessus d'un meuble : il se retourne et se reçoit.
func _lache() -> void:
	for but: Array in [
		["de haut", Vector3(-0.2, 1.15, 0.2), ""],
		["au-dessus du fauteuil", Vector3(1.44, 0.95, -0.02), "fauteuil"],
		["au-dessus du buffet", Vector3(1.30, 1.05, -1.68), "buffet"],
	]:
		_repart()
		_touche(_vu(chat._os("dos3")))
		_attend_vrai(func() -> bool: return chat.porter.actif)
		for i in 170:
			_touche(_doigt.lerp(_vu(but[1]), 0.06))
			_pas()
		_touche(_doigt, false)
		_verifie("lâché %s, il se relève" % but[0], _attend_que(_debout, 3.5))
		_verifie(
			"là où il faut (%d, %s)" % [chat.etage, chat.position.snappedf(0.01)],
			Lieux.nom_de(chat.etage) == but[2]
		)
		_laisse(0.4)
		var h: float = Lieux.hauteur(chat.etage, chat.position)
		_verifie("posé à la bonne hauteur", absf(chat.position.y - h) < 0.03)
		_tient_bon("lâché")
	_repart()
	_touche(_vu(chat._os("dos3")))
	_attend_vrai(func() -> bool: return chat.porter.actif)
	_promene(Vector2(0.3, 0.5), 0.5)
	_promene(Vector2(0.8, 0.35), 0.16)
	_touche(_doigt, false)
	_verifie("lancé, il se relève aussi", _attend_que(_debout, 4.0))
	_tient_bon("lancé")


func _court_vers(ou: Vector3, rate: String) -> void:
	_repart(Vector3(-1.3, 0, 0.7))
	chat.oublie()
	chat._plan.append({fais = "va", vers = ou, allure = Folie.COURSE, fou = true, rate = rate})


## Chaque façon de se rater : ça arrive, son corps tient, et il se remet debout.
func _chutes() -> void:
	var tombe := func() -> bool: return chat.cascade.actif()
	for rate: String in ["glissade", "culbute"]:
		_court_vers(Vector3(0.75, 0, -0.35), rate)
		_verifie("il part en %s" % rate, _attend_que(tombe, 6.0))
		_verifie("et se relève", _attend_que(_debout, 5.0))
		_tient_bon(rate)
	_repart()
	chat.oublie()
	chat._plan.append_array(chat.folie.manque())
	_verifie("il rate le buffet", _attend_que(tombe, 9.0))
	_verifie("et se relève", _attend_que(_debout, 6.0))
	_verifie("par terre", chat.etage == Lieux.SOL)
	_tient_bon("saut manqué")
	_repart()
	chat.oublie()
	chat._plan.append({fais = "queue", tours = 2.6, ou = chat.position})
	_verifie("il court après sa queue jusqu'à en tomber", _attend_que(tombe, 12.0))
	_verifie("et se relève", _attend_que(_debout, 6.0))
	_tient_bon("tournis")
	for sorte: String in ["voltige", "tombe_du_lit"]:
		_repart()
		if sorte == "tombe_du_lit":
			var f := Lieux.tire("fauteuil")
			chat.etage = f.etage
			chat.endroit = "fauteuil"
			chat.va("rond", -1)
			chat.place(f.ou, f.cap)
			_laisse(0.3)
		chat.folie.call(sorte)
		_verifie("%s : il tombe" % sorte, chat.cascade.actif())
		_verifie("et se relève", _attend_que(_debout, 6.0))
		print(
			"T ",
			sorte,
			" etage ",
			chat.etage,
			" ",
			Lieux.nom_de(chat.etage),
			" ou ",
			chat.position,
			" ",
			chat.etat,
			" ",
			chat._etape,
			" ",
			chat._plan.size()
		)
		_verifie("par terre", chat.etage == Lieux.SOL)
		_tient_bon(sorte)
	# rattrapé au vol
	_repart()
	_touche(_vu(chat._os("dos3")))
	_attend_vrai(func() -> bool: return chat.porter.actif)
	_promene(Vector2(0.5, 0.25), 1.0)
	_touche(_doigt, false)
	_laisse(0.12)
	_touche(_vu(chat._os("dos3")))
	_verifie("on le rattrape au vol", chat.porter.actif)
	_verifie("c'est noté", int(salon.partie.betises.get("rattrape", 0)) == 1)
	_laisse(1.0)
	_tient_bon("rattrapé")
	_touche(_doigt, false)
	_verifie("puis il se pose", _attend_que(_debout, 3.5))


## Trois quarts d'heure de folie de suite : il se rate, et retombe toujours sur ses pattes.
func _folie() -> void:
	var chutes := 0
	for n in 3:
		_repart()
		chat.oublie()
		chat.folie.commence(2)
		var avant := false
		var fini := false
		for i in 60 * 45:
			_pas()
			var tombe := chat.cascade.actif()
			chutes += int(tombe and not avant)
			avant = tombe
			if chat._plan.is_empty() and chat._etape.is_empty() and not tombe:
				fini = true
				break
			if not chat.folie.actif() and not tombe and i > 60 * 31:
				fini = true
				break
		_verifie("la folie %d finit" % (n + 1), fini and _attend_que(_debout, 5.0))
		_tient_bon("après la folie %d" % (n + 1))
	_verifie("il s'est raté %d fois" % chutes, chutes >= 2 and chutes <= 9)


# ---------------------------------------------------------------- les nouveaux jouets


func _jouets() -> void:
	var o: Objets = salon.objets
	salon.sort_objet("reflet")
	_doigt = Vector2(0.6, 0.6)
	var vus := {}
	for i in 60 * 22:
		var p := Vector2(0.5 + 0.28 * sin(i * 0.011), 0.70 + 0.05 * sin(i * 0.037))
		_touche(p)
		_pas()
		vus[chat.jeu.fait] = true
	_verifie(
		"il chasse le reflet %s" % [vus.keys()],
		vus.has("tape") or vus.has("saisit") or vus.has("bond")
	)
	_verifie("mais ne le tient jamais", o.dans == "" and not vus.has("tient"))
	_touche(_doigt, false)
	salon.range_objet()
	_repart()
	salon.sort_objet("bulles")
	var creve := [0]
	o.bulle_eclatee.connect(func(par_lui: bool) -> void: creve[0] += int(par_lui))
	_laisse(1.0)  # la vue le rejoint ; puis on souffle à côté de lui, pas sur lui
	var lui := _vu(chat._os("dos3"))
	var cote := 0.34 if lui.x < 0.5 else -0.34
	_doigt = Vector2(lui.x + cote, 0.45)
	_promene(Vector2(lui.x + cote * 0.8, 0.42), 1.8)
	_touche(_doigt, false)
	_laisse(14.0)
	_verifie("il crève %d bulles" % creve[0], creve[0] >= 1)
	salon.range_objet()
	_repart()
	salon.partie.affaires["herbe"] = 1
	salon.sort_objet("herbe")
	var roule := func() -> bool: return chat.etat == "ventre"
	_verifie("il se roule dans l'herbe à chat", _attend_que(roule, 25.0))
	_verifie("puis il devient fou", _attend_que(chat.folie.actif, 25.0))
	_verifie("la poignée est utilisée", salon.partie.a("herbe") == 0)


func _carton() -> void:
	salon.sort_objet("carton")
	_verifie(
		"le carton arrive",
		_attend_que(func() -> bool: return salon.carton.ou_en_est == Carton.POSE, 6.0)
	)
	_repart()
	chat.oublie()
	chat._plan.append_array(Envies.vers(chat, "carton", 0.8))
	var dedans := func() -> bool: return chat.etage == Lieux.CARTON and chat.allure.saut <= 0.0
	_verifie("il saute dedans", _attend_que(dedans, 14.0))
	_laisse(1.0)
	var boite := Lieux.boite.grow(0.02)
	_verifie(
		"il est bien dans la boîte", boite.has_point(Vector2(chat.position.x, chat.position.z))
	)
	salon.sort_objet("plumeau")
	_doigt = Vector2(0.9, 0.30)
	for i in 60 * 14:
		_touche(Vector2(0.80 + 0.08 * sin(i * 0.02), 0.40))
		_pas()
		if chat.etage == Lieux.SOL and chat.allure.saut <= 0.0:
			break
	_verifie("un jouet le fait ressortir", chat.etage == Lieux.SOL)
	_touche(_doigt, false)
	salon.range_objet()
	_repart()
	# on l'y pose à la main
	_touche(_vu(chat._os("dos3")))
	_attend_vrai(func() -> bool: return chat.porter.actif)
	var c := Carton.centre()
	for i in 200:
		_touche(_doigt.lerp(_vu(Vector3(c.x, 0.55, c.z)), 0.06))
		_pas()
	_touche(_doigt, false)
	_verifie("posé dedans, il s'y tient", _attend_que(_debout, 3.5) and chat.etage == Lieux.CARTON)
	_laisse(1.0)
	_tient_bon("dans le carton")
	_touche(_vu(chat._os("dos3")))
	_attend_vrai(func() -> bool: return chat.porter.actif)
	_verifie("on l'en ressort", chat.porter.actif)
	_promene(Vector2(0.9, 0.5), 1.2)
	_touche(_doigt, false)
	_attend_que(_debout, 3.5)
	_tient_bon("sorti du carton")
	_verifie("il est à côté", chat.etage == Lieux.SOL)
	salon.sort_objet("carton")
	_laisse(2.0)
	_verifie("rangé, le chemin est libre", not Lieux.carton and not salon.carton.pose())


func _gobelet() -> void:
	var g: Gobelet = salon.gobelet
	for n in 3:
		_repart()
		chat.oublie()
		var b: Dictionary = Lieux.bords.gobelet
		chat.etage = b.id
		chat.endroit = "buffet"
		chat.va("assis", -1)
		chat.place(b.siege, b.cap)
		chat._plan.append({fais = "farce"})
		chat._plan.append(Envies.pose("assis", 0.1, 10.0))
		_verifie("il fait tomber le gobelet", _attend_que(g.par_terre, 16.0))
		_laisse(3.0)
		var la := g.ou()
		_verifie(
			"il s'arrête par terre %s" % la.snappedf(0.01),
			la.y > 0.0 and la.y < 0.07 and Lieux.air(Vector2(la.x, la.z)) > -0.02
		)
		_verifie("elle est notée", int(salon.partie.betises.get("gobelet", 0)) == n + 1)
		var p := _vu(la)
		if Rect2(0.02, 0.02, 0.96, 0.96).has_point(p) and n == 0:
			_touche(p)
			_laisse(0.08)
			_touche(p, false)
		else:
			g.ramasse()
		_laisse(1.5)
		_verifie("on le ramasse", not g.par_terre() and g.ou().y > 0.5)


# ---------------------------------------------------------------- les souvenirs


func _souvenirs() -> void:
	for n in Album.liste():
		Album.jette(n)
	var im := Image.create_empty(540, 800, false, Image.FORMAT_RGB8)
	im.fill(Color(0.8, 0.6, 0.4))
	for i in 3:
		_verifie("photo %d gardée" % (i + 1), Album.garde(im, Album.legende(chat)))
	var liste := Album.liste()
	_verifie("trois photos dans l'album", liste.size() == 3)
	_verifie(
		"avec leur légende", Album.dit(liste[0]).quoi != "" and Album.dit(liste[0]).quand != ""
	)
	_verifie("on peut les revoir", Album.image(liste[0]) != null)
	Album.jette(liste[1])
	_verifie("et en jeter une", Album.liste().size() == 2 and not Album.liste().has(liste[1]))
	_court_vers(Vector3(0.75, 0, -0.35), "culbute")
	_attend_que(func() -> bool: return chat.cascade.actif(), 6.0)
	_attend_que(_debout, 5.0)
	chat.oublie()  # encore tout fou, il pourrait retomber aussitôt
	chat._plan.append({fais = "reste", dure = 9.0})
	_laisse(1.5)
	_verifie("la chute est dans le carnet", int(salon.partie.betises.get("culbute", 0)) == 1)
	_verifie("on peut la revoir", salon.betises.revoir > 0.0)
	var avant := chat.position
	salon.betises.rejoue()
	_verifie("le ralenti tourne", chat.ralenti.actif)
	_laisse(1.0)
	var fini := func() -> bool: return not chat.ralenti.actif
	_verifie("il finit", _attend_que(fini, 16.0))
	_verifie("et Wisti est resté où il était", chat.position.distance_to(avant) < 0.05)
	salon.ui.maison()
	for page: Callable in [
		PageAlbum.new.bind(salon.ui),
		PagePhoto.new.bind(salon.ui, liste[0]),
		PageBetises.new.bind(salon.ui),
		PageListe.new.bind(salon.ui, "livres"),
	]:
		salon.ui.va(page)
		await get_tree().process_frame
		await get_tree().process_frame
	for nom: String in Betises.TOUTES:
		(salon.ui._page as Page).ui.va(PageBetises.new.bind(salon.ui))
		await get_tree().process_frame
		(salon.ui._page as PageBetises)._ouvre(nom)
		await get_tree().process_frame
	_verifie("toutes les pages s'ouvrent", salon.ui._page is PageObjet)
	salon.partie.sauve()
	var p := Partie.new()
	p.charge()
	_verifie("les bêtises sont dans la sauvegarde", int(p.betises.get("culbute", 0)) == 1)


# ---------------------------------------------------------------- longtemps


func _souris() -> void:
	await _joue_longtemps("souris")


func _balle() -> void:
	await _joue_longtemps("balle")


## Trois minutes de jeu, le doigt qui va et vient, s'arrête, lâche et reprend : il court, bondit, se
## roule sur le dos avec sa proie... et n'est jamais en l'air plus longtemps qu'un saut.
func _joue_longtemps(quoi: String) -> void:
	chat.oublie()
	salon.objets.sort(quoi)
	var but := Vector2(0.5, 0.6)
	var encore := 0.0
	var vol := 0.0
	var pire := 0.0
	var ou := "nulle part"
	for i in int(180.0 / DT):
		encore -= DT
		if encore < 0.0:
			encore = randf_range(0.4, 3.0)
			but = Vector2(randf_range(0.15, 0.85), randf_range(0.45, 0.85))
			var envie := randf()
			if envie < 0.25 and _pose:
				_touche(_doigt, false)
			elif not _pose and envie < 0.75:
				_touche(but)
		if _pose:
			_touche(_doigt.lerp(but, 0.12))
		_pas()
		var tenu := chat.porter.actif or chat.allure.porte or chat.etage != Lieux.SOL
		vol = 0.0 if tenu or _plus_bas() < 0.06 else vol + DT
		if vol > pire:
			pire = vol
			ou = "à %.0f s, %s" % [i * DT, chat.etat]
	_verifie("il a vraiment joué (%d prises)" % chat.jeu.prises, chat.jeu.prises > 0)
	_verifie("jamais resté en l'air (%.2f s, %s)" % [pire, ou], pire < 0.8)
	_pese = maxi(_pese, 11)
	_tient_bon("après le jeu")


## Le point le plus bas de son corps.
func _plus_bas() -> float:
	var bas := INF
	for p: Array in Chat.CONTACTS:
		var os := chat.squelette.get_bone_global_pose(chat.squelette.find_bone(p[0]))
		bas = minf(bas, (chat.squelette.global_transform * (os * p[1])).y)
	for b: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		bas = minf(bas, chat._os(b).y - 0.012)
	return bas
