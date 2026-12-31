class_name Maisonnee
extends Node
## Ta maison : entrer et sortir du mode « Aménager », passer d'une pièce à l'autre, en construire,
## les agrandir, et ce qu'on y reçoit.

const PAS := 0.6  ## ce qu'on gagne en poussant un mur (m)
const GRAND := 9.0  ## pas plus loin que ça
const IMMENSE := 13.2  ## et le jardin
const BOURSE := 600  ## pour commencer
const ETRENNES := 300  ## pour ceux qui étaient déjà là
const BIENVENUE := ["panier_chat", "griffoir_poteau", "pothos", "boule_papier", "tapis/simple"]
const CADEAU := 60  ## un cadeau du jour vaut au plus ça, puis davantage quand la maison est belle
const JOUR := 30

var salon: Node3D
var foyer: Foyer
var amenage: Amenage
var sorties: Sorties
var allees: Allees
var balou: Balou
var litiere: Litiere


func _init(s: Node3D) -> void:
	name = "Maisonnee"
	salon = s
	foyer = s.partie.foyer
	sorties = Sorties.new(self)
	add_child(sorties)
	allees = Allees.new(self)
	add_child(allees)
	balou = Balou.new(self)
	add_child(balou)
	litiere = Litiere.new(self)
	add_child(litiere)


## Ce qui prend la main sur la vue et sur les doigts : l'aménagement, ou la pelle.
func en_main() -> Node3D:
	return amenage if amenage else litiere.jeu


# ---------------------------------------------------------------- aménager


## Les chats sortent un moment ; la pièce se montre d'en haut.
func commence() -> void:
	if en_main() or salon.ui.occupe():
		return
	balou.efface()
	salon.range_objet()
	salon.farces.range_tout()
	salon.gros_plan(false)
	salon._oublie_les_doigts()
	_les_chats(false)
	salon.vie.surprises.laisse_la_place(true)
	amenage = Amenage.new(salon)
	add_child(amenage)
	regarde_au_loin()
	salon.ui.guide.fait("amenager")
	salon.ui.en_amenagement(true)
	if not salon.partie.sait.has("poser"):
		salon.partie.sait["poser"] = true
		var ou := "le jardin" if amenage.salle.a_ciel_ouvert() else "la pièce"
		var mots := "Choisis en bas, puis fais glisser dans %s." % ou
		salon.ui.bulle(mots, "amenager", 6.0)


## Une fenêtre qu'on essaie est déjà dans le mur : on la rend avant de tout noter.
func avant_de_garder() -> void:
	if amenage and amenage.essai:
		amenage.renonce()


func finit() -> void:
	if amenage == null:
		return
	amenage.finit()
	amenage.queue_free()
	amenage = null
	regarde_au_loin()
	salon.vie.surprises.laisse_la_place(false)
	salon.piece.refait_la_lumiere()
	salon.piece.amenagee()
	_les_chats(true)
	salon.ui.en_amenagement(false)
	salon._place_camera(1.0)
	salon.sauve()


## Jusqu'où l'on voit : dehors, l'horizon.
func regarde_au_loin() -> void:
	var au_jardin: bool = salon.piece.salle.a_ciel_ouvert()
	salon.camera.far = 130.0 if au_jardin else 40.0 if amenage else 14.0


func _les_chats(oui: bool) -> void:
	var l: Array[Node] = []
	l.append_array(salon.duo.chats)
	l.append_array([salon.carton, salon.gobelet, salon.farces, salon.betises, salon.objets])
	for n: Node in l:
		if oui:
			n.set("visible", n.get_meta("visible", true))
		else:
			n.set_meta("visible", n.get("visible"))
			n.set("visible", false)
		n.process_mode = PROCESS_MODE_INHERIT if oui else PROCESS_MODE_DISABLED
	if oui:
		_reviennent()
	else:
		salon.piece.sans_personne()


## Ils rentrent découvrir ce qui a changé.
func _reviennent(par_la_porte := false) -> void:
	var c: Chat = salon.chat
	var t := Sorties.la_porte(foyer.ici()) if par_la_porte else {}
	if not t.is_empty():
		_entrent(t)
		return
	Duo.met(c, "debout", c.lieux.accessible(Lieux.centre()), 0.45)
	c.energie = maxf(c.energie, 0.6)
	var l: Chat = salon.duo.autre()
	if l:
		Duo.met(l, "debout", l.lieux.accessible(Lieux.autour(Vector3(0.6, 0, -0.5))), -0.35)
		l.energie = maxf(l.energie, 0.6)
	salon.duo.commence()


## Ils passent le seuil l'un après l'autre, et font quelques pas.
func _entrent(t: Dictionary) -> void:
	var s: Salle = salon.piece.salle
	var n: Vector3 = Salle.VERS[int(t.m)]
	var cote := n.rotated(Vector3.UP, PI * 0.5)
	var l: Array = salon.duo.chats
	for i in l.size():
		var c: Chat = l[i]
		var premier: bool = c == salon.chat
		var de := (
			Sorties.devant(s, t, 0.75 if premier else 0.42) + cote * (0.0 if premier else 0.30)
		)
		Duo.met(c, "debout", c.lieux.accessible(de), atan2(n.x, n.z))
		c.energie = maxf(c.energie, 0.6)
		c.appelle(Lieux.SOL, de + n * (1.5 if premier else 1.0) + cote * (0.0 if premier else 0.5))
	salon.duo.commence()


# ---------------------------------------------------------------- les pièces


## On passe dans une autre pièce : le rideau cache le voyage.
func va_dans(i: int, par_la_porte := false) -> void:
	if i == foyer.ou or i < 0 or i >= foyer.pieces.size():
		return
	if amenage:
		amenage.laisse()
	else:
		salon.range_objet()
		salon.farces.range_tout()
	salon.ui.rideau.change(foyer.pieces[i].nom, Callable(), _y_va.bind(i, par_la_porte))


func _y_va(i: int, par_la_porte := false) -> void:
	if foyer.ici().genre != Foyer.JARDIN:
		foyer.dernier = foyer.ou
	foyer.ou = i
	if foyer.ici().genre == Foyer.JARDIN:
		salon.partie.sait["dehors"] = true
	salon._oublie_les_doigts()
	salon.piece.habite(foyer.ici())
	regarde_au_loin()
	if amenage:
		amenage.entre()
	else:
		salon.piece.sans_personne()
		var deja := allees.change_de_cote()
		_reviennent(par_la_porte)
		if deja:
			allees.installe(deja)
		balou.change_de_piece()
		salon.vie.surprises.change_de_piece()
		salon._place_camera(1.0)
	salon.ui.arrive_dans_la_piece()
	salon.sauve()


## Peut-on la construire ? Vide si oui, sinon ce qui manque.
func manque(genre: String) -> String:
	var ce: Dictionary = Foyer.PIECES[genre]
	var bien := foyer.confort_total()
	if bien < ce.confort:
		return "Il faut %d de confort." % ce.confort
	if salon.partie.pieces < ce.prix:
		return "Il te manque %d pièces." % (ce.prix - salon.partie.pieces)
	return ""


func construit(genre: String) -> void:
	if foyer.a_la_piece(genre) or manque(genre) != "":
		return
	salon.partie.pieces -= int(Foyer.PIECES[genre].prix)
	foyer.pieces.append(Foyer.piece_vide(genre))
	Bruits.joue("achete")
	va_dans(foyer.pieces.size() - 1)


## Pousser un mur coûte un peu plus cher à chaque fois.
static func prix_du_mur(p: Dictionary) -> int:
	var t: Vector2 = Foyer.PIECES[p.genre].taille
	var plus: float = p.bornes[2] - p.bornes[0] - t.x + p.bornes[3] - p.bornes[1] - t.y
	return 200 + 100 * maxi(roundi(plus / PAS), 0)


static func peut_grandir(p: Dictionary, en_large: bool) -> bool:
	var i := 0 if en_large else 1
	var limite := IMMENSE if p.genre == Foyer.JARDIN else GRAND
	return p.bornes[i + 2] - p.bornes[i] + PAS < limite + 0.01


## Le mur de droite, ou celui de devant, recule ; ce qui le touchait le suit.
func agrandit(en_large: bool) -> void:
	var p := foyer.ici()
	var cout := prix_du_mur(p)
	if salon.partie.pieces < cout or not peut_grandir(p, en_large):
		Bruits.joue("refuse")
		return
	if amenage:
		amenage.laisse()
	salon.partie.pieces -= cout
	pousse_le_mur(p, en_large)
	Bruits.joue("achete")
	salon.piece.habite(p)
	if amenage:
		amenage.entre()
	else:
		salon.piece.sans_personne()
		_reviennent()
	salon.sauve()


static func pousse_le_mur(p: Dictionary, en_large: bool) -> void:
	var i := 0 if en_large else 1
	var axe := "x" if en_large else "z"
	var mur := 2 if en_large else 3
	var bout: float = p.bornes[i + 2]
	var suivent: Array[Dictionary] = []
	for o: Dictionary in p.objets:
		if o.has("m"):
			if int(o.m) == mur:
				suivent.append(o)
		elif not o.has("t") and Meubles.fiche(o.i).pose == "sol":
			if Poser.entoure(o).end[i] > bout - 0.06:
				suivent.append(o)
	for o: Dictionary in p.objets:  # et ce qui est posé dessus
		if not o.has("m") and not o.has("t") and Meubles.fiche(o.i).pose == "dessus":
			for q in suivent:
				if q.has("m") or o in suivent:
					continue
				if o.y > 0.05 and Poser.entoure(q).has_point(Vector2(o.x, o.z)):
					suivent.append(o)
					break
	for o in suivent:
		o[axe] += PAS
	p.bornes[i + 2] = bout + PAS


# ---------------------------------------------------------------- ce qu'on reçoit


## La toute première fois : quelques affaires pour ne pas dormir par terre.
func bienvenue(connu: bool) -> void:
	var p: Partie = salon.partie
	p.sait["maison"] = true
	if connu:
		p.pieces += ETRENNES
		return
	p.pieces = maxi(p.pieces, BOURSE)
	for quoi: String in BIENVENUE:
		foyer.recoit(quoi)


## Ceux qui jouaient déjà : la maison a un jardin, maintenant. Et de quoi y sortir.
func montre_le_jardin() -> void:
	salon.partie.sait["jardin"] = true
	var mots := "Votre maison a maintenant un jardin !\nTouche « Sortir », puis « Jardin »."
	if foyer.pieces.all(func(p: Dictionary) -> bool: return not Sorties.a_une_porte(p)):
		foyer.recoit("porte_fenetre")
		mots += "\nUne porte-fenêtre t'attend aussi dans ta réserve."
	salon.ui.message(mots)


func nouveau_jour(eux: String) -> void:
	salon.partie.pieces += JOUR
	var quoi := cadeau_du_jour()
	var mots := "Un nouveau jour avec %s !\nTu trouves %d pièces sous le coussin" % [eux, JOUR]
	if quoi == "":
		salon.ui.message(mots + ".")
		return
	salon.ui.message(
		mots + ", et un paquet devant la porte.", offre.bind(quoi, "Il y avait dans le paquet")
	)


## Le paquet du jour : un meuble qu'on n'a pas, de plus en plus beau à mesure que la maison l'est.
func cadeau_du_jour() -> String:
	var au_plus := CADEAU + mini(foyer.confort_total() / 4, 260)
	var tout := Meubles.tout()
	var l: Array[String] = []
	for quoi: String in tout:
		var ce: Dictionary = tout[quoi]
		if (
			ce.rayon in ["ouvertures", "clotures", "refuge"]
			or ce.prix < 10
			or ce.prix > au_plus
			or ce.prix < au_plus * 0.25
		):
			continue
		if foyer.combien(quoi) == 0:
			l.append(quoi)
	return l.pick_random() if not l.is_empty() else ""


func offre(quoi: String, mots: String) -> void:
	foyer.recoit(quoi)
	Bruits.joue("gagne")
	salon.ui.va(PageCadeau.new.bind(salon.ui, quoi, mots))


## « Le poser » : on entre dans le mode Aménager avec lui dans les mains.
func pose(quoi: String) -> void:
	var la := foyer.rang(Foyer.JARDIN)
	if Foyer.fiche(quoi).get("jardin", false) and foyer.ou != la:
		salon.ui.maison()
		var fais := func() -> void:
			_y_va(la)
			commence()
			amenage.sort(quoi)
		salon.ui.rideau.change(foyer.pieces[la].nom, Callable(), fais)
		return
	if amenage == null:
		salon.ui.maison()
		commence()
	if amenage:
		amenage.sort(quoi)
