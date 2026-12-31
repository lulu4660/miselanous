class_name Defis
extends RefCounted
## Les défis de la maison : ce qu'on aime faire de toute façon, et une récompense au bout.
## Chacun : {id, mots, but, prix (des pièces) ou don (un meuble), mesure}

## Le sol qu'il y a au départ, là où ce n'est pas du parquet.
const NUS := {Foyer.JARDIN: "gazon", Foyer.LITIERE: "petits_carreaux"}

static var _l: Array[Dictionary] = []


static func tous() -> Array[Dictionary]:
	if _l.is_empty():
		_ecrit()
	return _l


static func ou_en_est(d: Dictionary, p: Partie) -> int:
	return mini(int(d.mesure.call(p)), d.but)


## Ceux qu'on a réussis sans avoir encore pris la récompense.
static func prets(p: Partie) -> int:
	var n := 0
	for d in tous():
		n += int(not p.foyer.faits.has(d.id) and ou_en_est(d, p) >= d.but)
	return n


static func _un(id: String, mots: String, but: int, gain: Variant, mesure: Callable) -> void:
	var d := {id = id, mots = mots, but = but, mesure = mesure}
	d["don" if gain is String else "prix"] = gain
	_l.append(d)


static func _ecrit() -> void:
	_un("un", "Pose ton premier meuble", 1, 60, _poses)
	_un("chat", "Installe un coin rien que pour les chats", 2, 80, _rayon.bind(["chats"]))
	_un("mur", "Change la couleur d'un mur", 1, 50, _murs)
	_un("sol", "Mets un autre sol", 1, 80, _sols)
	_un("rideaux", "Accroche des rideaux", 1, 60, _rideaux)
	_un("lumiere", "Allume cinq lampes", 5, "lampe_lune", _rayon.bind(["lumieres"]))
	_un("plantes", "Fais pousser cinq plantes", 5, "monstera", _rayon.bind(["plantes"]))
	_un("jardin", "Sors au jardin avec tes chats", 1, 60, _au_jardin)
	_un("tapis", "Déroule deux tapis", 2, 70, _tapis)
	_un("cadres", "Accroche cinq choses aux murs", 5, "horloge", _aux_murs)
	_un("dix", "Pose dix meubles différents", 10, 120, _differents)
	_un(
		"fleurs",
		"Plante six massifs ou touffes de fleurs",
		6,
		"vasque_hortensia",
		_rayon.bind(["fleurs"])
	)
	_un("cloture", "Change la clôture du jardin", 1, 60, _clotures)
	_un("griffes", "Trois griffoirs ou arbres à chat", 3, "arbre_cactus", _griffoirs)
	_un("sieste", "Six endroits où faire la sieste", 6, "nuages_muraux", _siestes)
	_un("confort1", "Atteins 100 de confort", 100, 120, _confort)
	_un("vingt_cinq", "Pose vingt-cinq meubles différents", 25, 250, _differents)
	_un("piece2", "Construis une deuxième pièce", 2, 200, _pieces)
	_un("eau", "De l'eau au jardin : un étang, une fontaine...", 1, 100, _rayon.bind(["eau"]))
	_un("arbres", "Cinq arbres ou buissons au jardin", 5, "cerisier", _rayon.bind(["arbres"]))
	_un("confort2", "Atteins 250 de confort", 250, "roue_chat", _confort)
	_un("jungle", "Une vraie jungle : douze plantes", 12, "palmier", _rayon.bind(["plantes"]))
	_un("cuisine", "Six choses pour la cuisine", 6, 150, _rayon.bind(["cuisine"]))
	_un("bain", "Cinq choses pour la salle de bain", 5, 150, _rayon.bind(["bain"]))
	_un("confort3", "Atteins 500 de confort", 500, "arbre_grand", _confort)
	_un("cinquante", "Pose cinquante meubles différents", 50, 500, _differents)
	_un("piece4", "Une maison de quatre pièces", 4, "cheminee", _pieces)
	_un("confort4", "Atteins 1000 de confort", 1000, "arbre_chateau", _confort)
	_un("piece7", "Construis toute la maison", 7, "piano", _pieces)
	_un("balade1", "Va te promener une fois", 1, 50, _balades)
	_un("balade5", "Cinq promenades", 5, 150, _balades)
	_un("balade20", "Vingt promenades", 20, "bateau", _balades)
	_un(
		"photo",
		"Prends trois photos",
		3,
		"chevalet",
		func(_p: Partie) -> int: return Album.liste().size()
	)
	_un("betises5", "Surprends cinq bêtises différentes", 5, 100, _betises)
	_un("betises12", "Douze bêtises différentes", 12, "coucou", _betises)
	_un("jours3", "Reviens trois jours", 3, 80, _jours)
	_un("jours10", "Reviens dix jours", 10, "enseigne_chat", _jours)
	_un("repas", "Sers dix repas", 10, 100, func(p: Partie) -> int: return p.repas)
	_un("cajole", "Cinq minutes de caresses", 5, 100, _caresses)


static func _objets(p: Partie) -> Array:
	var l := []
	for q in p.foyer.pieces:
		for o: Dictionary in q.objets:
			if not o.has("offert") and (o.has("t") or o.i != "ampoule"):
				l.append(o)
	return l


static func _poses(p: Partie) -> int:
	return _objets(p).size()


static func _differents(p: Partie) -> int:
	var vus := {}
	for o: Dictionary in _objets(p):
		vus[Foyer.nom_de(o)] = true
	return vus.size()


static func _compte(p: Partie, garde: Callable) -> int:
	return (
		_objets(p)
		. filter(func(o: Dictionary) -> bool: return not o.has("t") and garde.call(o))
		. size()
	)


static func _rayon(p: Partie, r: Array) -> int:
	return _compte(p, func(o: Dictionary) -> bool: return Meubles.fiche(o.i).rayon in r)


static func _au_jardin(p: Partie) -> int:
	return int(p.sait.get("dehors", false))


static func _clotures(p: Partie) -> int:
	for q in p.foyer.pieces:
		for c: Dictionary in q.get("clotures", []):
			if c.i != "piquets" or c.c is Array or int(c.c) != 0:
				return 1
	return 0


static func _aux_murs(p: Partie) -> int:
	return _compte(p, func(o: Dictionary) -> bool: return Meubles.fiche(o.i).pose == "mur")


static func _griffoirs(p: Partie) -> int:
	return _compte(
		p,
		func(o: Dictionary) -> bool:
			var i: String = o.i
			return i.begins_with("griffoir") or i.begins_with("arbre")
	)


static func _siestes(p: Partie) -> int:
	return _compte(p, func(o: Dictionary) -> bool: return not Meubles.fiche(o.i).places.is_empty())


static func _tapis(p: Partie) -> int:
	return _objets(p).filter(func(o: Dictionary) -> bool: return o.has("t")).size()


static func _murs(p: Partie) -> int:
	var n := 0
	for q in p.foyer.pieces:
		if q.genre in [Foyer.JARDIN, Foyer.LITIERE]:
			continue
		for x: Dictionary in q.papiers:
			n += int(x.i != "uni" or x.c is Array or int(x.c) != 2)
	return n


static func _sols(p: Partie) -> int:
	var n := 0
	for q in p.foyer.pieces:
		var nu: String = NUS.get(q.genre, "chevrons")
		n += int(q.sol.i != nu or q.sol.c is Array or int(q.sol.c) != 0)
	return n


static func _rideaux(p: Partie) -> int:
	var n := 0
	for q in p.foyer.pieces:
		for t: Dictionary in q.trous:
			n += int(t.has("r"))
	return n


static func _confort(p: Partie) -> int:
	return p.foyer.confort_total()


static func _pieces(p: Partie) -> int:
	return p.foyer.pieces.size() - 2  # le jardin et le coin des chats étaient déjà là


static func _balades(p: Partie) -> int:
	return p.balades


static func _betises(p: Partie) -> int:
	return p.betises.size()


static func _jours(p: Partie) -> int:
	return p.jours


static func _caresses(p: Partie) -> int:
	return int(p.temps_cajole / 60.0)
