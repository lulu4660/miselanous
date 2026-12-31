class_name PageAmenage
extends Page
## Aménager : en haut la pièce, ici tout ce qu'on peut y mettre. Quand on touche un meuble, ses
## couleurs et ce qu'on peut en faire prennent la place des rayons.

const ORDRE := [
	["reserve", "Chez toi"],
	["assises", "Fauteuils et canapés"],
	["tables", "Tables"],
	["rangements", "Rangements"],
	["lits", "Lits"],
	["chats", "Pour les chats"],
	["lumieres", "Lumières"],
	["plantes", "Plantes"],
	["decors", "Décorations"],
	["tapis", "Tapis"],
	["papiers", "Murs"],
	["sols", "Sols"],
	["rideaux", "Rideaux"],
	["ouvertures", "Fenêtres et portes"],
	["cuisine", "Cuisine"],
	["bain", "Salle de bain"],
	["du_jardin", "Du jardin"],
]
const DEHORS := [
	["reserve", "Chez toi"],
	["arbres", "Arbres et buissons"],
	["fleurs", "Fleurs"],
	["potager", "Potager"],
	["salon_jardin", "Meubles de jardin"],
	["eau", "Eau et bassins"],
	["jeux_dehors", "Pour les chats"],
	["lueurs", "Lumières du jardin"],
	["decors_jardin", "Décorations du jardin"],
	["clotures", "Clôtures"],
	["sols", "Herbe et sols"],
	["tapis", "Allées et massifs"],
	["papiers", "La façade"],
	["ouvertures", "Fenêtres et portes"],
	["assises", "Fauteuils et canapés"],
	["tables", "Tables"],
	["chats", "Arbres à chat, paniers"],
	["plantes", "Plantes en pot"],
	["decors", "Décorations"],
]
const REVETUS := ["papiers", "sols", "rideaux", "clotures"]
## Ce qui va aussi bien dans une pièce.
const DU_JARDIN := [
	"salon_jardin", "fleurs", "arbres", "lueurs", "decors_jardin", "jeux_dehors", "eau", "potager"
]
## Les couleurs qu'on peut donner à n'importe quoi, une par une.
const NUANCIER := [
	"#FBF6EA",
	"#F4EFE6",
	"#EBDCC0",
	"#D8C3A0",
	"#B9A88F",
	"#8B7B6B",
	"#5E4636",
	"#3A2A22",
	"#F9E3DA",
	"#F1BFAE",
	"#E58F77",
	"#DE6350",
	"#C2533F",
	"#A2503C",
	"#7E3328",
	"#4A1F1C",
	"#FBEFC9",
	"#F4D77E",
	"#EAB440",
	"#D9A441",
	"#E3873B",
	"#C9703A",
	"#9A6231",
	"#6E4433",
	"#EEF3DE",
	"#C9D9A6",
	"#A3B587",
	"#7E9A6A",
	"#5F8F6B",
	"#3E7F5C",
	"#2F5A50",
	"#1F3B35",
	"#E3F0EE",
	"#A9C9BE",
	"#7FA9A3",
	"#4F9296",
	"#2F7F86",
	"#2F6E78",
	"#365059",
	"#22343B",
	"#E4EDF4",
	"#A9CDE4",
	"#7FA6C9",
	"#5B7FB0",
	"#3F5C86",
	"#34436E",
	"#2A2F4F",
	"#1A1C2E",
	"#F0E6F3",
	"#D3BFE0",
	"#A08BB8",
	"#8A6FCB",
	"#5E4A70",
	"#F6DDE4",
	"#E2A9B2",
	"#C4607A",
	"#FFFFFF",
	"#D9D4CB",
	"#A7A9AD",
	"#6C7683",
	"#4C5259",
	"#33393F",
	"#1E1F24",
	"#7E1F3A",
]

static var _rayon := "assises"
static var _ici := ""  ## la pièce où on l'a ouverte la dernière fois
static var _la := {}  ## où l'on s'était arrêté, dans chaque rayon

var a: Amenage

var _contenu: Control
var _etagere: Etagere
var _onglets: Etagere
var _annule: Touche
var _palette := false  ## on choisit les couleurs une par une
var _zone := 0
var _reste := ""  ## on peint le plafond, ou les boiseries


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	a = ui.salon.maison.amenage
	if _ici != a.salle.plan.genre:  # ailleurs : ses rayons, depuis le début
		if a.salle.a_ciel_ouvert() or _ici == Foyer.JARDIN:
			_rayon = _ordre()[1][0]
			_la.erase("onglets")
		_ici = a.salle.plan.genre
	bandeau("corail", "Aménager", Color("b5472f"), false)
	Ui.touche(corps, "fini", Ui.r(3, 1, 27, 27), ui.salon.maison.finit).bruit = "ouvre"
	_annule = Ui.touche(corps, "annuler", Ui.r(36, 2, 25, 25), a.annule)
	_annule.bruit = ""
	Ui.touche(corps, "plan", Ui.r(67, 2, 25, 25), _ailleurs.bind(PagePlan)).bruit = "ouvre"
	var d := Ui.touche(corps, "defis", Ui.r(98, 2, 25, 25), _ailleurs.bind(PageDefis))
	d.bruit = "ouvre"
	pastille(d, Defis.prets(partie))
	a.change.connect(_remplit)
	_remplit()


## Les rayons d'ici : ceux de la maison, ou ceux du jardin.
## Une autre partie, une autre maison : on y rouvre le catalogue au début.
static func oublie() -> void:
	_ici = ""
	_rayon = "assises"
	_la.clear()


func _ordre() -> Array:
	return DEHORS if a.salle.a_ciel_ouvert() else ORDRE


func _ailleurs(page: GDScript) -> void:
	a.laisse()
	ui.va(page.new.bind(ui))


func _remplit() -> void:
	if not is_instance_valid(a):
		return
	if _etagere and is_instance_valid(_etagere):
		_la[_rayon] = _etagere.de
	if _contenu:
		_contenu.queue_free()
	_etagere = null
	_contenu = Control.new()
	_contenu.size = corps.size
	_contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_contenu)
	_annule.modulate.a = 1.0 if a.peut_annuler() else 0.35
	a.surface = _rayon if _rayon in ["papiers", "clotures"] else ""
	if not a.o.is_empty() and not (_rayon == "rideaux" and a.o.has("u")):
		_son_panneau()
	else:
		_palette = _palette and _rayon in REVETUS
		_les_rayons()
	Ui.bourse(_contenu, partie.pieces)
	var c := "Confort %d" % partie.foyer.confort_total()
	Ui.image(_contenu, "coeur", Ui.r(170, 176.5, 14, 14))
	Ui.texte(_contenu, c, Ui.r(186, 175.5, 68, 16), 42, Ui.GRIS, Ui.ROND, 0)


# ---------------------------------------------------------------- les rayons


func _les_rayons() -> void:
	var l: Array[Dictionary] = []
	for q: Array in _ordre():
		l.append({quoi = q[0], prix = 0, n = 0, image = _image_du_rayon(q[0])})
	_onglets = Etagere.new(Ui.r(0, 31, 256, 26), 1, true)
	_contenu.add_child(_onglets)
	_onglets.marque = _rayon
	_onglets.montre(l, _la.get("onglets", 0.0))
	_onglets.choisi.connect(_change_de_rayon)
	var nom := ""
	for q: Array in _ordre():
		if q[0] == _rayon:
			nom = q[1]
	if _reste != "":
		nom = "Le plafond" if _reste == "plafond" else "Les boiseries"
	Ui.texte(_contenu, nom, Ui.r(8, 58, 160, 12), 40, Ui.BRUN, Ui.ROND, 0)
	if _rayon in REVETUS:
		_les_revetements()
		return
	_etagere = Etagere.new(Ui.r(0, 71, 256, 103))
	_contenu.add_child(_etagere)
	_etagere.montre(_choses(), _la.get(_rayon, 0.0))
	_etagere.choisi.connect(_prend)
	if _rayon == "reserve":
		_la_reserve()


func _change_de_rayon(quoi: String) -> void:
	Bruits.joue("clic")
	_la["onglets"] = _onglets.de
	if _etagere:
		_la[_rayon] = _etagere.de
	_etagere = null
	_rayon = quoi
	_palette = false
	_reste = ""
	a.mur = -1
	if a.salle.a_ciel_ouvert() and quoi in ["papiers", "ouvertures"]:
		a.regarde_le_mur(Jardin.FACADE)
	_remplit()


static func _image_du_rayon(quoi: String) -> String:
	if quoi == "reserve":
		return "res://textures/ui/reserve.png"
	var enseigne := {
		assises = "doux_2",
		tapis = "tapis_soleil",
		papiers = "papiers_feuillage",
		sols = "sols_damier",
		rideaux = "rideaux_velours",
		arbres = "pommier",
		fleurs = "m_champetre",
		potager = "carre_tomates",
		salon_jardin = "banc_jardin",
		eau = "etang",
		lueurs = "reverbere",
		decors_jardin = "brouette_fleurie",
		clotures = "cloture_piquets",
		du_jardin = "vasque_tulipes",
	}
	var n: String = enseigne.get(quoi, "")
	if n == "" or not ResourceLoader.exists("res://maison/vignettes/%s.webp" % n):
		var tout := Meubles.tout()
		for i: String in tout:
			if tout[i].rayon == quoi and (not tout.has(n) or tout[i].prix > tout[n].prix):
				n = i
	return "res://maison/vignettes/%s.webp" % n


static func vignette(quoi: String) -> String:
	if quoi == "portrait_roi":
		return "res://prive/vignette_roi.webp"
	return (
		"res://maison/vignettes/%s.webp" % quoi.replace("/", "_").replace("clotures_", "cloture_")
	)


## Ce que montre ce rayon : ce qu'on a d'abord, puis du moins cher au plus cher.
func _choses() -> Array[Dictionary]:
	var f := partie.foyer
	var dehors := a.salle.a_ciel_ouvert()
	var noms: Array[String] = []
	if _rayon == "reserve":
		for quoi: String in f.reserve:
			noms.append(quoi)
	elif _rayon == "rideaux":
		for i: String in Rideaux.MODELES:
			noms.append("rideaux/" + i)
	elif _rayon in ["papiers", "sols", "tapis"]:
		var tous := Meubles.revetements(_rayon)
		for i: String in tous:
			if _rayon == "papiers" or tous[i].get("dehors", false) == dehors:
				noms.append(_rayon + "/" + i)
	else:
		var tout := Meubles.tout()
		for i: String in tout:
			var r: String = tout[i].rayon
			if _rayon == "du_jardin" and r in DU_JARDIN and not tout[i].get("jardin", false):
				noms.append(i)
			elif r == _rayon and (dehors or not tout[i].get("jardin", false)):
				noms.append(i.replace("cloture_", "clotures/"))
	var l: Array[Dictionary] = []
	for quoi in noms:
		var prix := int(Foyer.fiche(quoi).get("prix", 0))
		var n := f.en_reserve(quoi)
		if Foyer.pour_toujours(quoi):
			prix = 0 if f.a(quoi) else prix
		l.append(
			{quoi = quoi, prix = prix, n = n, image = vignette(quoi), assez = prix <= partie.pieces}
		)
	l.sort_custom(
		func(x: Dictionary, y: Dictionary) -> bool:
			if (x.n > 0) != (y.n > 0):
				return x.n > 0
			return x.prix < y.prix if x.prix != y.prix else x.quoi < y.quoi
	)
	return l


func _prend(quoi: String) -> void:
	Bruits.joue("clic")
	a.sort(quoi)


func _la_reserve() -> void:
	if partie.foyer.reserve.is_empty():
		var mots := "Rien ici pour l'instant. Ce que tu gagnes et ce que tu ranges t'attend ici."
		Ui.recit(_contenu, mots, Ui.r(40, 96, 180, 50), 44)
	var x := 256.0
	if a.salle.plan.objets.size() > 1:
		x -= 62.0
		_petit("Tout ranger", Ui.r(x, 57, 58, 13), _tout_ranger)
	if partie.foyer.garde_l_ancien_salon() and not a.salle.a_ciel_ouvert():
		x -= 74.0
		_petit("Le salon d'avant", Ui.r(x, 57, 70, 13), a.remet_le_salon_d_avant)


func _petit(mots: String, place: Rect2, action: Callable, c := Color("6fa8c4")) -> Touche:
	var t := Ui.bouton(_contenu, mots, place, c, action)
	(t.get_child(1) as Label).add_theme_font_size_override("font_size", 34)
	return t


func _tout_ranger() -> void:
	var la := "Le jardin" if a.salle.a_ciel_ouvert() else "La pièce"
	ui.demande("Tout ranger dans la réserve ?\n%s sera vide." % la, a.vide_tout)


# ---------------------------------------------------------------- murs, sols, rideaux


func _les_revetements() -> void:
	if _reste != "":
		_nuancier()
		return
	var r := a.revetement(_rayon)
	var ce := {} if r.is_empty() else Foyer.fiche(_rayon + "/" + str(r.i))
	if _palette and not r.is_empty():
		_la_palette(ce, r.c, 72.0, a.repeint.bind(_rayon))
		return
	_etagere = Etagere.new(Ui.r(0, 71, 256, 54), 1)
	_contenu.add_child(_etagere)
	if not r.is_empty():
		_etagere.marque = _rayon + "/" + str(r.i)
	_etagere.montre(_choses(), _la.get(_rayon, 0.0))
	_etagere.choisi.connect(_prend)
	if _rayon == "clotures":
		var mots := "Tout autour" if a.mur < 0 else "Ce côté seulement"
		Ui.texte(_contenu, mots, Ui.r(60, 58, 90, 12), 34, Ui.OR, Ui.ROND, 0)
	elif _rayon == "papiers" and not a.salle.a_ciel_ouvert():
		var mots := "Tous les murs" if a.mur < 0 else "Ce mur seulement"
		Ui.texte(_contenu, mots, Ui.r(60, 58, 60, 12), 34, Ui.OR, Ui.ROND, 0)
		_petit("Plafond", Ui.r(150, 57, 46, 13), _peint_le_reste.bind("plafond"))
		_petit("Boiseries", Ui.r(200, 57, 52, 13), _peint_le_reste.bind("boiserie"))
	elif _rayon == "rideaux" and not r.is_empty():
		_petit("Sans rideaux", Ui.r(190, 57, 62, 13), a.sans_rideaux)
	if not r.is_empty():
		_les_couleurs(ce, r.c, 127.0, a.repeint.bind(_rayon))


## Le plafond ou les boiseries : une couleur, tout de suite.
func _peint_le_reste(quoi: String) -> void:
	_reste = quoi
	_remplit()


func _nuancier() -> void:
	Ui.touche(_contenu, "retour", Ui.r(232, 56, 16, 16), _peint_le_reste.bind("")).bruit = "retour"
	var l: Array[PackedColorArray] = []
	for c: String in NUANCIER:
		l.append(PackedColorArray([Color.html(c)]))
	var p := Pastilles.new(Ui.r(4, 74, 248, 98), l, NUANCIER.find(a.salle.plan[_reste]), 4)
	_contenu.add_child(p)
	p.choisie.connect(func(i: int) -> void: a.peint_le_reste(_reste, NUANCIER[i]))


# ---------------------------------------------------------------- les couleurs


## Les jeux de couleurs de ce modèle. fais(c) : ce qu'il faut repeindre.
func _les_couleurs(ce: Dictionary, c: Variant, y: float, fais: Callable) -> void:
	var jeux: Array = ce.get("couleurs", [])
	if jeux.is_empty():
		return
	Ui.touche(_contenu, "palette", Ui.r(3, y + 6, 26, 26), _ouvre_la_palette)
	var l: Array[PackedColorArray] = []
	for j: Array in jeux:
		l.append(PackedColorArray(Meubles.couleurs(ce, j)))
	var p := Pastilles.new(Ui.r(33, y + 6, 221, 25.5), l, -1 if c is Array else int(c))
	_contenu.add_child(p)
	p.choisie.connect(fais)


## Chaque couleur choisie à la main : d'abord quelle partie, puis laquelle.
func _la_palette(ce: Dictionary, c: Variant, y: float, fais: Callable) -> void:
	var lui := Meubles.couleurs(ce, c)
	_zone = mini(_zone, lui.size() - 1)
	var parts: Array[PackedColorArray] = []
	for k in lui:
		parts.append(PackedColorArray([k]))
	Ui.touche(_contenu, "fini", Ui.r(3, y, 22, 22), _ouvre_la_palette)
	var haut := Pastilles.new(Ui.r(30, y - 1, 224, 24), parts, _zone)
	_contenu.add_child(haut)
	haut.choisie.connect(
		func(i: int) -> void:
			Bruits.joue("clic")
			_zone = i
			_remplit()
	)
	var l: Array[PackedColorArray] = []
	for q: String in NUANCIER:
		l.append(PackedColorArray([Color.html(q)]))
	var la := NUANCIER.find("#" + lui[_zone].to_html(false).to_upper())
	var bas := Pastilles.new(Ui.r(2, y + 25, 252, 172 - y - 25), l, la, 4 if y < 75.0 else 3)
	_contenu.add_child(bas)
	bas.choisie.connect(
		func(i: int) -> void:
			var neuf := lui.map(func(k: Color) -> String: return "#" + k.to_html(false))
			neuf[_zone] = NUANCIER[i]
			fais.call(neuf)
	)


func _ouvre_la_palette() -> void:
	_palette = not _palette
	_remplit()


# ---------------------------------------------------------------- ce qui est choisi


func _son_panneau() -> void:
	var quoi := Foyer.nom_de(a.o)
	var ce := Foyer.fiche(quoi)
	var v := Ui.plaque(_contenu, Ui.r(5, 34, 38, 38), Ui.boite(Color.WHITE, 26, Color("e2dccd"), 3))
	var im := Ui.image(v, "piece", Rect2(4, 4, v.size.x - 8, v.size.y - 8))
	if ResourceLoader.exists(vignette(quoi)):
		im.texture = load(vignette(quoi))
	Ui.texte(_contenu, ce.nom, Ui.r(48, 34, 178, 16), 52, Ui.BRUN, Ui.GRAS, 0, true)
	if a.essai:
		Ui.image(_contenu, "piece", Ui.r(48, 53, 16, 16))
		Ui.texte(_contenu, str(int(ce.prix)), Ui.r(66, 53, 60, 16), 50, Ui.BRUN, Ui.ROND, 0)
	else:
		var mots := "À toi" + ("" if a.vaut() == 0 else ", se revend %d pièces" % a.vaut())
		Ui.texte(_contenu, mots, Ui.r(48, 53, 190, 15), 40, Ui.OR, Ui.ROND, 0)
	Ui.touche(_contenu, "retour", Ui.r(229, 34, 24, 24), a.laisse).bruit = "retour"
	if a.o.has("t"):
		_petit("Plus petit", Ui.r(150, 58, 48, 14), a.agrandit.bind(-0.1))
		_petit("Plus grand", Ui.r(202, 58, 50, 14), a.agrandit.bind(0.1))
	if _palette and not ce.get("couleurs", []).is_empty():
		_la_palette(ce, a.o.get("c", 0), 76.0, a.colore)
		return
	_les_couleurs(ce, a.o.get("c", 0), 78.0, a.colore)
	if a.essai:
		_l_essai(ce)
		return
	var l := []
	if not a.o.has("m"):
		l = [["tourner", "Tourner", a.tourne.bind(PI * 0.25)]]
	elif a.o.has("u") and not ce.get("porte", false):
		l = [["palette", "Rideaux", _ses_rideaux]]
	l.append(["jumeau", "Un autre", a.jumeau])
	l.append(["reserve", "Ranger", a.range_le])
	if a.vaut() > 0:
		l.append(["vendre", "Vendre", a.vend])
	_les_actions(l)


func _les_actions(l: Array) -> void:
	var pas := 250.0 / l.size()
	for i in l.size():
		var x := 3.0 + pas * i + (pas - 44.0) * 0.5
		var t := Ui.touche(_contenu, "", Ui.r(x, 129, 44, 45), l[i][2])
		t.bruit = "clic" if l[i][0] == "palette" else ""
		Ui.image(t, l[i][0], Ui.r(6, 0, 32, 32))
		Ui.texte(t, l[i][1], Ui.r(-6, 32, 56, 12), 38, Ui.GRIS)


func _ses_rideaux() -> void:
	_rayon = "rideaux"
	_remplit()


## On l'essaie : il faut dire oui, ou le rendre.
func _l_essai(ce: Dictionary) -> void:
	var assez := partie.pieces >= int(ce.prix)
	Ui.touche(_contenu, "tourner", Ui.r(6, 134, 34, 34), a.tourne.bind(PI * 0.25)).bruit = ""
	Ui.bouton(_contenu, "Non merci", Ui.r(48, 137, 82, 28), Color("b9ab97"), a.renonce).bruit = ""
	var c := Color("6cb33f") if assez else Color("c9bfae")
	var mots := "Acheter" if assez else "Il manque %d" % (int(ce.prix) - partie.pieces)
	Ui.bouton(_contenu, mots, Ui.r(136, 137, 114, 28), c, a.achete).bruit = ""
