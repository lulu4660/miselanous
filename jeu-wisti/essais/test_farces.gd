extends "res://essais/test_folies.gd"
## Test automatique de la lumière selon l'heure et des bêtises qui vont avec.
## godot --headless --fixed-fps 60 --path . res://essais/test_farces.tscn -- rouleau
## parties : rouleau lumiere rideau papillon ecran heures reglage minuit

const SERRE := 0.031  ## de ses coussinets au milieu du gobelet : plus près, il le traverse (m)
const NEZ_LOIN := 0.03  ## le papillon posé ne quitte pas sa truffe (m)

var _gobelet_a := 9.0


func _pas() -> void:
	super()
	if salon.gobelet.etat != Gobelet.RANGE:
		return
	for b: String in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		var o := chat._pres(b, Toucher.PATTE)
		var g: Vector3 = salon.gobelet.ou()
		if absf(o.y - g.y) < 0.05:
			_gobelet_a = minf(_gobelet_a, Vector2(o.x - g.x, o.z - g.z).length())


## Il est monté sur le buffet et en redescend : ses pattes contournent le gobelet.
func _redescend(quand: String) -> void:
	chat.oublie()
	chat.va_vers("tapis")
	_attend_que(func() -> bool: return chat.etage == Lieux.SOL and chat.etat != "saut", 15.0)
	var bien := _gobelet_a > SERRE
	_verifie("%s, il ne traverse pas le gobelet (%.3f m)" % [quand, _gobelet_a], bien)
	_gobelet_a = 9.0


## Il a l'idée de cette bêtise ; on suit jusqu'à ce qu'elle soit racontée.
func _fait(quoi: String, dure: float) -> bool:
	_repart()
	_raconte.clear()
	if not salon.farces.raconte.is_connected(_dit):
		salon.farces.raconte.connect(_dit)
	chat.oublie()
	chat._plan = salon.farces.plan(chat, quoi, 0.5)
	return _attend_que(func() -> bool: return quoi in _raconte, dure)


func _dit(quoi: String) -> void:
	_raconte.append(quoi)


func _ses_pattes_tiennent(quand: String) -> void:
	_verifie("ses articulations tiennent %s (%.0f mm)" % [quand, _ecart], _ecart < ECART)
	_verifie("rien ne se plie à l'envers %s (%.0f degrés)" % [quand, _tordu], _tordu < TORDU)
	_verifie("rien ne passe sous le sol %s" % quand, _sous > -0.03)


func _rouleau() -> void:
	var r: Rouleau = salon.farces.rouleau
	_verifie("il pousse le rouleau du buffet", _fait("rouleau", 45.0))
	_verifie("le papier file par terre", _attend_que(func() -> bool: return r.ou().y < 0.08, 4.0))
	_attend_que(func() -> bool: return r._pts.size() > 30, 25.0)
	_verifie("il se déroule (%d points)" % r._pts.size(), r._pts.size() > 30)
	var bas := 9.0
	var saut := 0.0
	for i in r._pts.size():
		bas = minf(bas, r._pts[i].y)
		if i > 0:
			saut = maxf(saut, r._pts[i].distance_to(r._pts[i - 1]))
	_verifie("le ruban reste sur le sol (%.3f)" % bas, bas > -0.005)
	_verifie("le ruban ne s'étire pas (%.3f)" % saut, saut < Rouleau.PAS * 1.6)
	_laisse(20.0)
	_redescend("après le rouleau")
	_verifie("après, il passe à autre chose", not salon.farces._court_apres and _debout())
	var vu: Vector2 = salon.camera.unproject_position(r.ou())
	if r.etat == Rouleau.LIBRE and not salon.camera.is_position_behind(r.ou()):
		_verifie("on touche le papier", salon.farces.touche(vu))
		var rembobine := _attend_que(func() -> bool: return r.etat == Rouleau.RANGE, 12.0)
		_verifie("il se rembobine et revient sur le buffet", rembobine)


func _lumiere() -> void:
	Heure.choix = "nuit"
	salon.piece.reprend()
	_verifie("la nuit, les lampes sont allumées", not salon.piece.eteint and Piece.il_fait_nuit())
	_verifie("il éteint la lampe d'une patte", _fait("lumiere", 45.0))
	_verifie("il fait noir", salon.piece.eteint and salon.piece._lumieres.maintenant.de == "noire")
	_laisse(1.0)
	_verifie("ses yeux s'habituent", absf(chat.penombre - Heure.PUPILLES.noire) < 0.01)
	_attend_que(func() -> bool: return chat._etape.get("fais", "") != "farce", 6.0)
	_redescend("après la lampe")
	salon.partie.betises.erase("lumiere")
	salon.betises.note("lumiere")
	salon.betises._t_dit = 0.0
	_laisse(0.1)
	_verifie("on dit que c'est nouveau", salon.betises._astuce == "lumiere")
	_attend_que(func() -> bool: return salon.betises._astuce == "", 8.0)
	_verifie("puis comment rallumer", salon.betises._t_dit > 5.0)
	# on la rallume du bout du doigt
	salon.ui.avec_wisti()
	var c: Camera3D = salon.camera
	var cadre: Vector2 = salon.ui.cadre.size
	var globe: Vector3 = Lieux.tire("lampe").la
	c.look_at_from_position(Vector3(0.4, 0.9, 0.2), globe)
	_verifie("on touche la lampe", salon.farces.touche(c.unproject_position(globe)))
	_verifie("elle se rallume", not salon.piece.eteint)
	_verifie("on ne touche rien d'autre", not salon.farces.touche(Vector2(cadre.x * 0.5, 4.0)))
	salon.farces.clic(false)
	_attend_que(func() -> bool: return not salon.piece.eteint, Farces.DORT + 5.0)
	_verifie("il finit par rallumer tout seul", not salon.piece.eteint)
	salon.farces.clic(false)
	Heure.choix = "or"
	salon.piece.regarde_l_heure()
	_attend_que(func() -> bool: return salon.piece._lumieres.maintenant.de == "or", 20.0)
	_verifie("le jour revient, lampes comprises", not salon.piece.eteint)
	_verifie("le jour, il n'y a rien à éteindre", not salon.farces.peut("lumiere"))


func _rideau() -> void:
	for n in 3:
		seed(700 + n)
		_verifie("il saute au rideau (%d)" % n, _fait("rideau", 30.0))
		_laisse(0.9)
		var haut := chat._os("tete").y
		_verifie("ses griffes le tiennent (%.2f m)" % haut, haut > 0.55 * chat.taille)
		var fini := _attend_que(_debout, 12.0)
		_verifie("il redescend et se relève (%d)" % n, fini)
		_ses_pattes_tiennent("au rideau %d" % n)
		_laisse(1.0)
		_verifie("le rideau retombe", not salon.farces._au_rideau)
	chat.oublie()
	chat._plan = salon.farces.plan(chat, "rideau", 0.5)
	_attend_que(func() -> bool: return chat.cascade.actif(), 30.0)
	_laisse(0.5)
	chat.cascade.arrete()
	chat.oublie()
	chat.va("debout", -1)
	_laisse(1.0)
	_verifie("interrompu, le rideau est lâché", not salon.farces._au_rideau)


func _papillon() -> void:
	for h: String in ["or", "nuit"]:
		Heure.choix = h
		salon.piece.reprend()
		var p: Papillon = salon.farces.papillon
		_verifie("%s : un papillon entre et finit sur son nez" % h, _fait("papillon", 45.0))
		var loin := 0.0
		for i in 60:
			_pas()
			if p.etat == Papillon.NEZ:
				loin = maxf(loin, _au_nez)
		_verifie("%s : il y reste (%.3f m)" % [h, loin], loin < NEZ_LOIN)
		_attend_que(func() -> bool: return not p.la(), 12.0)
		_verifie("%s : puis il s'en va" % h, not p.la() and not chat.plumeau.is_finite())
	Heure.choix = "or"
	salon.piece.reprend()
	# un jouet sort : le papillon laisse la place
	chat.oublie()
	chat._plan = salon.farces.plan(chat, "papillon", 0.5)
	_laisse(3.0)
	salon.objets.sort("balle")
	_attend_que(func() -> bool: return not salon.farces.papillon.la(), 6.0)
	_verifie("un jouet sort, il s'en va", not salon.farces.papillon.la())


func _ecran() -> void:
	_repart()
	_raconte.clear()
	salon.farces.raconte.connect(_dit)
	var recul: float = salon._recul_voulu
	salon._calme = Farces.PATIENCE + 1.0
	salon.farces._t_toque = -1.0
	var toque := _attend_que(func() -> bool: return "ecran" in _raconte, 25.0)
	_verifie("tu ne fais rien : il vient toquer", toque)
	_attend_que(func() -> bool: return salon.farces._touche >= Farces.TOC.size(), 5.0)
	_verifie("quatre coups de patte", salon.farces._touche == Farces.TOC.size())
	_verifie("ses traces restent sur la vitre", salon.ui.traces.get_child_count() >= 2)
	for t: Control in salon.ui.traces.get_children():
		var m := t.position + t.size * 0.5
		var bord: Vector2 = salon.ui.cadre.size
		var dedans := m.x > -20 and m.y > -20 and m.x < bord.x + 20 and m.y < bord.y + 20
		_verifie("la trace est dans l'image (%.0f, %.0f)" % [m.x, m.y], dedans)
	_laisse(3.0)
	_verifie("la vue reprend sa place", absf(salon._recul_voulu - recul) < 0.05)
	_verifie("il ne recommence pas tout de suite", salon.farces._t_toque > 60.0)
	# tu rentres : rien n'interrompt ses retrouvailles
	_repart()
	_raconte.clear()
	salon._calme = Farces.PATIENCE + 1.0
	salon.farces._t_toque = -1.0
	chat.retrouve(true)
	var emu := func() -> bool: return chat.etat == "campe" and chat.joie > 0.95
	_verifie("tu rentres : le dos rond d'abord", _attend_que(emu, 15.0) and _raconte.is_empty())


## Une journée entière : la bonne lumière au bon moment, sans jamais sauter d'un coup.
func _heures() -> void:
	var ete := Vector2(6.0, 21.8)
	var hiver := Vector2(8.6, 17.0)
	for s: Vector2 in [ete, hiver]:
		var avant := {}
		var vus: Array[String] = []
		for i in 24 * 60:
			var m := Heure.moment(i / 60.0, s) if Heure.choix == "" else {}
			if Heure.choix != "":
				Heure.choix = ""
				m = Heure.moment(i / 60.0, s)
			if not avant.is_empty() and m.de != avant.de:
				_verifie("%02d:%02d, %s suit %s" % [i / 60, i % 60, m.de, avant.de], true)
			if not m.de in vus:
				vus.append(m.de)
			avant = m
		_verifie("les cinq lumières passent dans la journée", vus.size() == 5)
		_verifie("à midi, plein jour", Heure.moment(13.0, s).de == "jour")
		_verifie("à minuit, la nuit", Heure.moment(0.0, s).de == "nuit")
	# et la pièce suit
	for e: Array in [["matin", 0.0], ["jour", 0.0], ["or", 0.0], ["soir", 0.55], ["nuit", 1.0]]:
		Heure.choix = e[0]
		salon.piece.reprend()
		_pas()
		_verifie("%s dans la pièce" % e[0], salon.piece._lumieres.maintenant.de == e[0])
		_verifie("%s : il fait nuit à %.2f" % e, is_equal_approx(Heure.nuit(), e[1]))
		_verifie(
			"%s : la bonne pupille" % e[0], is_equal_approx(chat.penombre, Heure.PUPILLES[e[0]])
		)
	Heure.choix = "or"
	salon.piece.reprend()


## Le joueur choisit la lumière : elle y glisse, et le choix est gardé.
func _reglage() -> void:
	var page := PageHeure.new(salon.ui)
	page._prend("nuit")
	var ks: Array[float] = []
	for i in 60 * 14:
		_pas()
		salon.piece._process(DT)
		if i % 4 == 0:
			await get_tree().process_frame
		var m: Dictionary = salon.piece._lumieres.maintenant
		if ks.is_empty() or ks[-1] != m.k:
			ks.append(m.k)
		if m.de == "nuit":
			break
	_verifie("la nuit tombe en glissant (%d paliers)" % ks.size(), ks.size() > 4)
	_verifie("et c'est la nuit", salon.piece._lumieres.maintenant.de == "nuit")
	_verifie("le choix est gardé", Partie.new().charge() != null and salon.partie.heure == "nuit")
	page._prend("")
	_verifie("la vraie heure, si on veut", Heure.choix == "" and salon.partie.heure == "")
	page.free()
	Heure.choix = "or"
	salon.piece.reprend()


func _minuit() -> void:
	Heure.choix = "nuit"
	salon.piece.reprend()
	_repart()
	_raconte.clear()
	chat.folie.commence(0)
	_verifie("une folie en pleine nuit", "minuit" in _raconte)
	Heure.choix = "or"
	salon.piece.reprend()
	_repart()
	_raconte.clear()
	chat.folie.commence(0)
	_verifie("le jour, ce n'est qu'une folie", "folie" in _raconte and not "minuit" in _raconte)
