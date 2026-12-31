# gdlint: disable=max-public-methods
class_name Foyer
extends RefCounted
## Ta maison : ses pièces, ce que chacune contient, et ce qui attend dans la réserve. Rien que des
## nombres et des noms, faciles à garder (partie.gd) ; c'est Salle qui les montre.
##
## Une pièce : {genre, nom, bornes, haut, sol, plafond, boiserie, papiers (4), trous, objets}
## Un trou dans un mur : {i, m, u, bas?, c, r?} (quelle fenêtre ou porte, quel mur, où, ses rideaux)
## Un objet : {i, c, x, y, z, a, m?}, ou un tapis {t, c, x, z, a, g?} (m : le mur où il est
## accroché)
## Le jardin est une pièce comme une autre, avec trois clôtures {i, c} au lieu de murs ; le
## quatrième (devant) est la façade.

## Les pièces qu'on peut avoir : leur taille (m), leur prix, et le confort qu'il faut déjà chez toi.
const PIECES := {
	salon = {nom = "Salon", taille = Vector2(6.6, 6.0), prix = 0, confort = 0},
	chambre = {nom = "Chambre", taille = Vector2(5.6, 5.2), prix = 900, confort = 60},
	cuisine = {nom = "Cuisine", taille = Vector2(6.0, 5.2), prix = 1200, confort = 140},
	bain = {nom = "Salle de bain", taille = Vector2(4.8, 4.4), prix = 1000, confort = 220},
	jeux = {nom = "Salle de jeux", taille = Vector2(7.2, 6.4), prix = 1800, confort = 320},
	bureau = {nom = "Bureau", taille = Vector2(5.4, 5.0), prix = 1300, confort = 420},
	veranda = {nom = "Véranda", taille = Vector2(7.0, 5.6), prix = 2400, confort = 560},
	jardin = {nom = "Jardin", taille = Vector2(9.6, 7.8), prix = 0, confort = 0},
	litiere = {nom = "Coin des chats", taille = Vector2(4.2, 3.8), prix = 0, confort = 0},
}
const JARDIN := "jardin"  ## derrière la maison : il est là dès le début
const LITIERE := "litiere"  ## leur coin à eux, avec leur bac : là dès le début, et déjà meublé
const BAC := "bac_litiere"
const PORTE := "porte_chatiere"
const CHATIERE := "chatiere"
const PEINTURE := "#F4EFE6"
## Ce que tout le monde a dès le début : on repeint et on change le sol autant de fois qu'on veut.
const OFFERTS := ["sols/chevrons", "papiers/uni", "sols/gazon", "clotures/piquets"]
const PLEIN := 99  ## pas plus de meubles que ça dans une pièce

static var depart := {}  ## pour les essais : une pièce déjà meublée, au lieu de la pièce vide

var pieces: Array[Dictionary] = []
var ou := 0  ## la pièce où l'on est
var dernier := 0  ## celle d'où l'on est sorti au jardin
var reserve := {}  ## ce qu'on a et qui n'est posé nulle part : nom -> combien
var faits := {}  ## les défis réussis
var acquis := {}  ## les sols, papiers et rideaux qu'on a : on s'en sert autant qu'on veut


func _init() -> void:
	pieces = [piece_vide() if depart.is_empty() else depart.duplicate(true)]
	_ouvre_le_reste()


## Ce que tout le monde a, même ceux qui jouaient déjà avant : à la suite de leurs pièces.
func _ouvre_le_reste() -> void:
	for genre: String in [JARDIN, LITIERE]:
		if not a_la_piece(genre):
			pieces.append(piece_vide(genre))


## Son rang parmi les pièces ; -1 : on ne l'a pas.
func rang(genre: String) -> int:
	for i in pieces.size():
		if pieces[i].genre == genre:
			return i
	return -1


## La pièce où l'on est.
func ici() -> Dictionary:
	return pieces[ou]


func a_la_piece(genre: String) -> bool:
	return pieces.any(func(p: Dictionary) -> bool: return p.genre == genre)


## Une pièce nue : quatre murs blancs, un parquet, une ampoule.
static func piece_vide(genre := "salon") -> Dictionary:
	match genre:
		JARDIN:
			return _jardin_neuf()
		LITIERE:
			return _litiere_neuve()
	var ce: Dictionary = PIECES[genre]
	var t: Vector2 = ce.taille
	var trous := []
	match genre:
		"salon":
			trous = [
				{i = "porte_fenetre", c = 0, m = 0, u = -0.88},
				{i = CHATIERE, c = 0, m = 0, u = 0.26},
				{i = "fenetre_campagne", c = 0, m = 0, u = 1.7},
				{i = "fenetre_campagne", c = 0, m = 1, u = 1.0},
				{i = PORTE, c = 0, m = 2, u = -0.9, vers = LITIERE},
			]
		"veranda":
			trous = [
				{i = "porte_fenetre", c = 0, m = 0, u = -1.9},
				{i = "porte_fenetre", c = 0, m = 0, u = 1.9},
				{i = "porte_fenetre", c = 0, m = 1, u = 0.2},
				{i = "porte_fenetre", c = 0, m = 2, u = 0.2},
			]
		_:
			trous = [{i = "fenetre_campagne", c = 0, m = 0, u = -t.x * 0.5 + 1.35}]
			if t.x > 5.5:
				trous.append({i = "porte_fenetre", c = 0, m = 0, u = t.x * 0.5 - 1.35})
	var papiers := []
	for k in 4:
		papiers.append({i = "uni", c = 2})
	return {
		genre = genre,
		nom = ce.nom,
		bornes = [-t.x * 0.5, -2.0, t.x * 0.5, t.y - 2.0],
		haut = 2.6,
		sol = {i = "chevrons", c = 0},
		plafond = "#F6F0E4",
		boiserie = PEINTURE,
		papiers = papiers,
		trous = trous,
		objets = [{i = "ampoule", c = 0, x = 0.0, y = 2.6, z = t.y * 0.5 - 2.0, a = 0.0}],
	}


## De l'herbe, des piquets blancs, un pommier, et quelques planches devant la porte.
static func _jardin_neuf() -> Dictionary:
	var t: Vector2 = PIECES[JARDIN].taille
	var papiers := []
	var clotures := []
	for k in 4:
		papiers.append({i = "uni", c = 1})
		if k < 3:
			clotures.append({i = "piquets", c = 0})
	return {
		genre = JARDIN,
		nom = PIECES[JARDIN].nom,
		bornes = [-t.x * 0.5, -2.8, t.x * 0.5, t.y - 2.8],
		haut = 2.7,
		sol = {i = "gazon", c = 0},
		plafond = "#F6F0E4",
		boiserie = PEINTURE,
		papiers = papiers,
		clotures = clotures,
		trous =
		[
			{i = "fenetre_campagne", c = 0, m = 3, u = -3.2},
			{i = "porte_fenetre", c = 0, m = 3, u = -0.88},
			{i = CHATIERE, c = 0, m = 3, u = 0.26},
			{i = "fenetre_campagne", c = 0, m = 3, u = 1.7},
		],
		objets =
		[
			{t = "terrasse_bois", c = 0, x = -0.5, z = t.y - 2.8 - 0.82, a = 0.0, g = 1.0},
			{i = "pommier", c = 0, x = -2.9, y = 0.0, z = -1.3, a = 0.4},
		],
	}


## Le coin des chats : leur bac sous la fenêtre, le sac et la pelle, la machine, un panier. Ce qu'on
## y trouve est offert : ça ne compte ni dans le confort, ni dans les défis.
static func _litiere_neuve() -> Dictionary:
	var t: Vector2 = PIECES[LITIERE].taille
	var g := -t.x * 0.5
	var d := t.x * 0.5
	var objets := [
		{t = "minous", c = 0, x = 0.1, z = 0.15, a = 0.0, g = 1.0},
		{i = "suspension_osier", c = 0, x = 0.0, y = 2.6, z = -0.1, a = 0.0},
		{i = BAC, c = 0, x = 0.30, y = 0.0, z = -1.52, a = 0.0},
		{i = "sac_litiere", c = 0, x = 0.92, y = 0.0, z = -1.78, a = -0.22},
		{i = "crochets_litiere", c = 0, x = 1.32, y = 1.05, z = -2.0, a = 0.0, m = 0},
		{i = "lave_linge", c = 0, x = g + 0.42, y = 0.0, z = -1.66, a = 0.0},
		{i = "panier_linge", c = 0, x = g + 1.05, y = 0.0, z = -1.72, a = 0.0},
		{i = "etagere_murale", c = 0, x = g + 0.62, y = 1.42, z = -2.0, a = 0.0, m = 0},
		{i = "pilea", c = 0, x = g + 0.42, y = 1.42, z = -1.88, a = 0.3},
		{i = "savons", c = 0, x = g + 0.86, y = 1.42, z = -1.88, a = 0.0},
		{i = "panier_chat", c = 0, x = g + 0.42, y = 0.0, z = -0.55, a = 0.9},
		{i = "tableau_chats", c = 0, x = g, y = 1.5, z = -0.62, a = PI * 0.5, m = 1},
		{i = "griffoir_poteau", c = 0, x = d - 0.36, y = 0.0, z = -1.62, a = 0.0},
	]
	for o: Dictionary in objets:
		o.offert = true
	var lambris := {i = "lambris", c = 0}
	return {
		genre = LITIERE,
		nom = PIECES[LITIERE].nom,
		bornes = [g, -2.0, d, t.y - 2.0],
		haut = 2.6,
		sol = {i = "petits_carreaux", c = 0},
		plafond = "#F6F0E4",
		boiserie = PEINTURE,
		papiers = [{i = "minois", c = 0}, lambris, lambris.duplicate(), lambris.duplicate()],
		trous =
		[
			{i = "fenetre_simple", c = 0, m = 0, u = 0.30},
			{i = "fenetre_campagne", c = 0, m = 1, u = 0.78},
			{i = PORTE, c = 0, m = 2, u = -0.35, vers = "salon"},
		],
		objets = objets,
	}


## Le salon de Wisti, comme il était avant qu'on puisse tout changer : ses meubles, à leur place.
static func salon_d_avant() -> Dictionary:
	var p := piece_vide()
	p.bornes = [-2.4, -2.0, 2.4, 2.6]
	p.trous.remove_at(2)
	p.objets.clear()
	for k in 4:
		p.papiers[k] = {i = "uni", c = 0}
	p.trous[0].r = {i = "lin", c = 0}
	p.objets = [{t = "bancs", c = 0, x = 0.0, z = -0.02, a = 0.0, g = 0.73}]
	var tout := Meubles.tout()
	for i: String in tout:
		if not tout[i].has("avant"):
			continue
		var o := {i = i, c = 0}
		o.merge(tout[i].avant)
		if tout[i].pose == "mur":
			o.m = 0
		p.objets.append(o)
	# la chatière, là où ses meubles laissent la place de passer
	p.trous = p.trous.filter(func(t: Dictionary) -> bool: return t.i != CHATIERE)
	var t := _ou_percer(p, [0, 1, 2, 3])
	if not t.is_empty():
		p.trous.append(t)
	return p


## Ceux qui avaient déjà leur maison : on perce une chatière dans un coin libre, à côté de la porte
## d'abord. Faux : il n'y a de place nulle part, elle attend dans la réserve.
func perce_la_chatiere() -> bool:
	var bien := true
	for genre: String in ["salon", JARDIN]:
		var i := rang(genre)
		if i < 0 or not Sorties.la_chatiere(pieces[i]).is_empty():
			continue
		var t := _ou_percer(pieces[i], [3] if genre == JARDIN else [0, 1, 2, 3])
		if t.is_empty():
			recoit(CHATIERE)
			bien = false
		else:
			pieces[i].trous.append(t)
	return bien


static func _ou_percer(p: Dictionary, murs: Array) -> Dictionary:
	var large: float = Meubles.fiche(CHATIERE).large
	for m: int in murs:
		var d := 0.0
		for t: Dictionary in p.trous:
			if int(t.m) == m and Sorties.s_ouvre(t):
				d = t.u
		var bouts := (
			Vector2(p.bornes[0], p.bornes[2]) if m in [0, 3] else Vector2(p.bornes[1], p.bornes[3])
		)
		for n in 160:  # de plus en plus loin de la porte, d'un côté puis de l'autre
			var u := d + (n / 2) * 0.08 * (1.0 if n % 2 else -1.0)
			if u < bouts.x + large + 0.15 or u > bouts.y - large - 0.15:
				continue
			if _libre(p, m, u, large):
				return {i = CHATIERE, c = 0, m = m, u = u}
	return {}


## Rien sur ce bout de mur, ni par terre devant.
static func _libre(p: Dictionary, m: int, u: float, large: float) -> bool:
	for t: Dictionary in p.trous:
		if int(t.m) == m and absf(t.u - u) < (Meubles.fiche(t.i).large + large) * 0.5 + 0.20:
			return false
	var b: Array = p.bornes
	var devant := Rect2(u - 0.24, b[1], 0.48, 0.80)
	match m:
		1:
			devant = Rect2(b[0], u - 0.24, 0.80, 0.48)
		2:
			devant = Rect2(b[2] - 0.80, u - 0.24, 0.80, 0.48)
		3:
			devant = Rect2(u - 0.24, b[3] - 0.80, 0.48, 0.80)
	for o: Dictionary in p.objets:
		if o.has("t") or (o.get("y", 0.0) as float) > 0.6:
			continue
		if Poser.entoure(o).intersects(devant):
			return false
	return true


# ---------------------------------------------------------------- ce qu'on a


## Le nom d'un objet posé, tel qu'il est noté dans la réserve.
static func nom_de(o: Dictionary) -> String:
	return "tapis/" + str(o.t) if o.has("t") else str(o.i)


## Sa fiche au catalogue, meuble, tapis, sol, papier ou rideau : « canape » ou « tapis/bancs ».
static func fiche(quoi: String) -> Dictionary:
	if "/" not in quoi:
		return Meubles.fiche(quoi)
	var q := quoi.split("/")
	if q[0] == "clotures":
		return Meubles.fiche("cloture_" + q[1])
	if q[0] == "rideaux":
		return Rideaux.fiche(q[1]) if Rideaux.MODELES.has(q[1]) else {}
	return Meubles.revetement(q[0], q[1])


## Ce qu'on achète une fois pour toutes : un sol, un papier peint, des rideaux.
static func pour_toujours(quoi: String) -> bool:
	return quoi.get_slice("/", 0) in ["sols", "papiers", "rideaux", "clotures"]


func en_reserve(quoi: String) -> int:
	return reserve.get(quoi, 0)


func a(quoi: String) -> bool:
	if pour_toujours(quoi):
		return quoi in OFFERTS or acquis.has(quoi)
	return en_reserve(quoi) > 0


func recoit(quoi: String, n := 1) -> void:
	if pour_toujours(quoi):
		acquis[quoi] = 1
	else:
		reserve[quoi] = en_reserve(quoi) + n


## Il sort de la réserve. Faux s'il n'y en a pas.
func prend(quoi: String) -> bool:
	if en_reserve(quoi) < 1:
		return false
	reserve[quoi] -= 1
	if reserve[quoi] < 1:
		reserve.erase(quoi)
	return true


## Combien il y en a dans la maison, posés ou non.
func combien(quoi: String) -> int:
	var n := en_reserve(quoi)
	for p in pieces:
		for o: Dictionary in p.objets:
			n += int(nom_de(o) == quoi)
		for t: Dictionary in p.trous:
			n += int(t.i == quoi)
	return n


## Les meubles d'avant la maison, rangés dans la réserve : ils sont à lui.
func rend_l_ancien_salon() -> void:
	var p := salon_d_avant()
	for o: Dictionary in p.objets:
		recoit(nom_de(o))
	recoit("rideaux/lin")


## Vrai s'il reste en réserve de quoi refaire le salon d'avant.
func garde_l_ancien_salon() -> bool:
	return en_reserve("ancien_fauteuil") > 0 and en_reserve("tapis/bancs") > 0


## Remet l'ancien salon dans cette pièce, avec ce qu'on en a encore. Ce qui y était va en réserve.
func remet_l_ancien_salon() -> void:
	var p := ici()
	vide(p)
	var avant := salon_d_avant()
	p.papiers = avant.papiers
	p.sol = avant.sol
	for t: Dictionary in p.trous:
		if t.i == "porte_fenetre" and int(t.m) == 0 and a("rideaux/lin"):
			t.r = {i = "lin", c = 0}
	for o: Dictionary in avant.objets:
		if not prend(nom_de(o)):
			continue
		p.objets.append(o)
		if o.has("m"):  # une fenêtre à la place de ses tableaux : elle va en réserve
			for t: Dictionary in p.trous.duplicate():
				if int(t.m) == int(o.m) and absf(t.u - o.x) < _demi(t.i) + _demi(o.i):
					p.trous.erase(t)
					recoit(t.i)


static func _demi(quoi: String) -> float:
	return Meubles.fiche(quoi).taille[0] * 0.5


## Tout ce qui est posé dans cette pièce retourne dans la réserve.
func vide(p: Dictionary) -> void:
	var reste := []
	for o: Dictionary in p.objets:
		if p.genre == LITIERE and nom_de(o) == BAC and reste.is_empty():  # leur bac ne bouge pas
			reste.append(o)
		else:
			recoit(nom_de(o))
	p.objets = reste


## Ce que vaut une pièce : combien elle est agréable. Des meubles variés, un sol, des murs, de la
## lumière, et ce qu'il faut pour un chat ; dix fois le même vase ne rapporte presque rien.
static func confort(p: Dictionary) -> int:
	var deja := {}
	var total := 0.0
	for o: Dictionary in p.objets:
		var quoi := nom_de(o)
		var ce := fiche(quoi)
		if ce.is_empty() or quoi == "ampoule" or o.has("offert"):
			continue
		var vaut := sqrt(maxf(ce.prix, 0.0)) * 0.7
		if ce.get("rayon", "") == "chats":
			vaut *= 1.5
		total += vaut * pow(0.45, deja.get(quoi, 0))
		deja[quoi] = deja.get(quoi, 0) + 1
	if p.genre == LITIERE:  # ses murs et son sol étaient déjà faits
		return roundi(total)
	for x: Dictionary in p.papiers:
		total += sqrt(fiche("papiers/" + str(x.i)).get("prix", 0.0)) * 0.3
	for x: Dictionary in p.get("clotures", []):
		total += sqrt(fiche("clotures/" + str(x.i)).get("prix", 0.0)) * 0.3
	total += sqrt(fiche("sols/" + str(p.sol.i)).get("prix", 0.0)) * 0.6
	for t: Dictionary in p.trous:
		if t.has("r"):
			total += sqrt(fiche("rideaux/" + str(t.r.i)).get("prix", 0.0)) * 0.5
	return roundi(total)


func confort_total() -> int:
	var n := 0
	for p in pieces:
		n += confort(p)
	return n


# ---------------------------------------------------------------- ce qu'on en garde


func ecrit() -> Dictionary:
	return {pieces = pieces, ou = ou, reserve = reserve, acquis = acquis, faits = faits}


## Relit ce qu'on avait gardé ; ce qui n'existe plus au catalogue est laissé de côté.
func lit(d: Dictionary) -> void:
	var l: Array[Dictionary] = []
	for p: Variant in _liste(d.get("pieces")):
		if p is Dictionary:
			var bon := _repare(p)
			if not bon.is_empty():
				l.append(bon)
	if l.is_empty():
		return
	pieces = l
	_ouvre_le_reste()
	ou = clampi(int(d.get("ou", 0)), 0, l.size() - 1)
	reserve = {}
	acquis = {}
	faits = _dico(d.get("faits")).duplicate()
	for quoi: Variant in _dico(d.get("reserve")):
		if quoi is String and not fiche(quoi).is_empty():
			reserve[quoi] = clampi(int(d.reserve[quoi]), 1, 999)
	for quoi: Variant in _dico(d.get("acquis")):
		if quoi is String and not fiche(quoi).is_empty():
			acquis[quoi] = 1


static func _liste(v: Variant) -> Array:
	return v if v is Array else []


static func _dico(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _nombre(d: Dictionary, quoi: String, defaut := 0.0) -> float:
	var v: Variant = d.get(quoi, defaut)
	return float(v) if (v is int or v is float) and is_finite(v) else defaut


## Une pièce relue : tout ce qui y manque, ou qui n'a pas de sens, est remis d'aplomb.
static func _repare(p: Dictionary) -> Dictionary:
	if not PIECES.has(p.get("genre", "")):
		return {}
	var bon := piece_vide(p.genre)
	if p.get("nom") is String:
		bon.nom = (p.nom as String).left(24)
	for quoi: String in ["plafond", "boiserie"]:
		if p.get(quoi) is String and Color.html_is_valid(p[quoi]):
			bon[quoi] = p[quoi]
	var sol := _dico(p.get("sol"))
	if not Meubles.revetement("sols", str(sol.get("i", ""))).is_empty():
		bon.sol = sol
	var papiers := _liste(p.get("papiers"))
	for k in mini(papiers.size(), 4):
		var x := _dico(papiers[k])
		if not Meubles.revetement("papiers", str(x.get("i", ""))).is_empty():
			bon.papiers[k] = x
	var clotures := _liste(p.get("clotures"))
	for k in mini(clotures.size(), _liste(bon.get("clotures")).size()):
		var x := _dico(clotures[k])
		if not fiche("clotures/" + str(x.get("i", ""))).is_empty():
			bon.clotures[k] = x
	if p.get("trous") is Array:
		bon.trous = []
		for t: Variant in p.trous:
			var ce := Meubles.fiche(str(_dico(t).get("i", "")))
			if ce.get("rayon", "") != "ouvertures":
				continue
			t.m = clampi(int(_nombre(t, "m")), 3 if p.genre == JARDIN else 0, 3)
			t.u = _nombre(t, "u")
			if t.has("r") and not Rideaux.MODELES.has(str(_dico(t.r).get("i", ""))):
				t.erase("r")
			bon.trous.append(t)
	bon.objets = []
	for o: Variant in _liste(p.get("objets")):
		if not o is Dictionary or not (o.has("i") or o.has("t")) or fiche(nom_de(o)).is_empty():
			continue
		for quoi: String in ["x", "y", "z", "a"]:
			if quoi != "y" or o.has("i"):
				o[quoi] = _nombre(o, quoi)
		bon.objets.append(o)
	return bon
