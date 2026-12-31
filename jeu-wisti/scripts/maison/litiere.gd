class_name Litiere
extends Node
## La vie du bac : ils y vont quand ils en ont envie, il se remplit même sans toi, et c'est toi
## qui le nettoies (Nettoyage).

const PREMIERES: Array[float] = [35.0, 80.0]  ## les toutes premières fois viennent vite (s)
const ENTRE := Vector2(520.0, 820.0)  ## puis, en jouant (s)
const SANS_TOI := 3.6 * 3600.0  ## et le jeu fermé : environ toutes les tant d'heures
const SALE := 3  ## à partir de là, un petit coup de pelle ferait du bien
const TROP := 7  ## et là, ils boudent
const GESTE := 0.24  ## d'un coup de patte à l'autre (s)

var maison: Maisonnee
var salon: Node3D
var jeu: Nettoyage  ## le petit jeu, quand on nettoie

var _qui: Chat  ## celui qui y va, ou qui y est
var _bac: Bac
var _fait := false
var _t_patte := 0.0
var _patte := 1.0
var _soin := 0.5  ## à quel point il la cache : ça dépend des jours
var _t_jour := 0.0


func _init(m: Maisonnee) -> void:
	name = "Litiere"
	maison = m
	salon = m.salon


# ---------------------------------------------------------------- ce qu'on en sait


## Tous les bacs de la maison, tels qu'ils sont notés.
static func bacs(foyer: Foyer) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for p in foyer.pieces:
		for o: Dictionary in p.objets:
			if Meubles.fiche(str(o.get("i", ""))).has("bac"):
				l.append(o)
	return l


static func combien(foyer: Foyer) -> int:
	var n := 0
	for o in bacs(foyer):
		n += Bac.mottes_de(o).size()
	return n


## Il y va, ou il y est : on le laisse tranquille.
static func occupe(c: Chat) -> bool:
	return (
		c._etape.has("litiere")
		or c._plan.any(func(e: Dictionary) -> bool: return e.has("litiere"))
		or Lieux.litiere(c.etage)
	)


## Un bac dans la pièce où l'on est ; le plus sale s'il y en a plusieurs.
func ici() -> Bac:
	var mieux: Bac = null
	for m: Meuble in salon.piece.salle.meubles:
		if m.bac and (mieux == null or m.bac.combien() > mieux.combien()):
			mieux = m.bac
	return mieux


func _memoire() -> Dictionary:
	var d: Dictionary = salon.partie.litiere
	d.get_or_add("t", PREMIERES[0])
	d.get_or_add("fois", 0)
	d.get_or_add("propre", 0)
	return d


# ---------------------------------------------------------------- le temps


## Tu n'étais pas là : ils y sont allés quand même.
static func en_ton_absence(p: Partie, dure: float) -> void:
	var l := bacs(p.foyer)
	if l.is_empty():
		return
	var n := int(dure / SANS_TOI + randf())
	for i in n:
		var o: Dictionary = l.pick_random()
		if Bac.mottes_de(o).size() < Bac.PLEIN - 1:
			Bac.ajoute(o)


func _process(delta: float) -> void:
	if _qui:
		_suit(delta)
	if jeu or salon.promenade or maison.amenage or not salon.ui.en_jeu() or salon.refuge:
		return
	_t_jour -= delta
	if _t_jour < 0.0:
		_t_jour = 1.0
		if ici():
			ici().a_jour()
	var d := _memoire()
	d.t -= delta
	if d.t <= 0.0 and _qui == null:
		_quelqu_un()


func _quelqu_un() -> void:
	var d := _memoire()
	var b := ici()
	if b == null:  # tu es ailleurs : ça se passe sans témoin
		var l := bacs(maison.foyer)
		l = l.filter(func(o: Dictionary) -> bool: return Bac.mottes_de(o).size() < Bac.PLEIN)
		if not l.is_empty():
			Bac.ajoute(l.pick_random())
		_une_de_plus()
		return
	var eux: Array[Chat] = []
	for c: Chat in salon.duo.chats:
		if maison.allees._disponible(c) and not (c == salon.chat and salon.ui.avec):
			eux.append(c)
	if eux.is_empty() or not _visite(eux.pick_random(), b):
		d.t = 4.0


func _une_de_plus() -> void:
	var d := _memoire()
	d.fois = int(d.fois) + 1
	var n: int = d.fois
	d.t = PREMIERES[n] if n < PREMIERES.size() else randf_range(ENTRE.x, ENTRE.y)


# ---------------------------------------------------------------- il y va


## Il entre, il gratte, il se tourne… et il recouvre. Faux s'il ne peut pas y aller.
func _visite(c: Chat, b: Bac) -> bool:
	var etage := etage_de(b)
	if etage < 0 or not ASaTaille.atteint(c, {etage = etage}):
		return false
	var l := Lieux.la_haut(etage)
	var devant := b.global_basis.z
	var face := atan2(devant.x, devant.z)
	_qui = c
	_bac = b
	_fait = false
	_soin = [0.3, 0.45, 0.9].pick_random()
	c.oublie()
	if c.etat in Chat.PAR_COUCHE:
		c._plan.append(Envies.pose("couche", 1.1, 0.3))
	c._dernier = ""
	var va: Array = Envies.monte(c, etage, "litiere", l, 0.75)
	if b.combien() >= TROP:
		_boude(c, va)
		return true
	c._plan.append_array(va)
	var sent := Envies.pose("renifle", 0.6, randf_range(1.0, 1.8))
	var creuse := Envies.pose("gratte", 0.6, randf_range(2.2, 3.2))
	creuse.litiere = "creuse"
	var fait := Envies.pose("assis", 1.1, randf_range(5.0, 7.0))
	fait.litiere = "fait"
	var recouvre := Envies.pose("gratte", 0.7, randf_range(2.8, 4.0))
	recouvre.litiere = "recouvre"
	(
		c
		. _plan
		. append_array(
			[
				sent,
				creuse,
				{fais = "tourne", cap = face, litiere = "tourne"},
				fait,
				Envies.pose("debout", 0.9, 0.3),
				{fais = "tourne", cap = face + PI, litiere = "tourne"},
				Envies.pose("renifle", 0.5, 0.8),
				recouvre,
			]
		)
	)
	c._plan.append_array(Envies.descend(etage))
	var ou: Vector3 = c.lieux.accessible(b.global_position + devant * randf_range(0.9, 1.3))
	c._plan.append({fais = "va", vers = Vector3(ou.x, 0, ou.z), allure = 0.6})
	if randf() < 0.4 and c.energie > 0.3:  # soulagé : il file comme une fusée
		c._plan.append({fais = "reste", dure = 0.2, ratages = 0, cause = ""})
	else:
		c._plan.append({fais = "reste", dure = 0.9, ebroue = true})
	return true


## Trop sale : il s'arrête au bord, te regarde, et te le dit.
func _boude(c: Chat, va: Array) -> void:
	va.pop_back()
	c._plan.append_array(va)
	c._plan.append(Envies.pose("renifle", 0.6, 1.6))
	var dit := Envies.pose("assis", 1.2, 5.0)
	dit.voix = "claire"
	dit.litiere = "boude"
	c._plan.append(dit)


## Le numéro de ce bac, parmi ce sur quoi ils peuvent monter ; -1 : aucun.
static func etage_de(b: Bac) -> int:
	for id: int in Lieux.perches:
		if Lieux.perches[id].m == b.get_parent():
			return id
	return -1


func _suit(delta: float) -> void:
	var c := _qui
	if not is_instance_valid(_bac) or not is_instance_valid(c):
		_qui = null
		return
	var e := c._etape
	if not occupe(c):
		_qui = null
		if _fait:
			_une_de_plus()
		else:  # on l'a dérangé
			_memoire().t = 25.0
		return
	if c.etage != etage_de(_bac) and e.get("litiere", "") != "boude":
		return
	match e.get("litiere", ""):
		"creuse", "recouvre":
			if c.allure.progres > 0.7:
				_gratte(c, delta, e.litiere == "recouvre")
		"fait":
			_y_est(c, e)
		"boude":
			if not _fait:
				_fait = true
				var mots := "%s fait la moue…\nLa litière aurait besoin d'un coup de pelle !"
				salon.ui.bulle(mots % Duo.NOMS[c.qui], "litiere", 4.0)


func _gratte(c: Chat, delta: float, recouvre: bool) -> void:
	_t_patte -= delta
	if _t_patte > 0.0:
		return
	_t_patte = GESTE
	_patte = -_patte
	var devant := (
		_bac.to_local(c.global_position + c.global_basis.z) - _bac.to_local(c.global_position)
	)
	var d := Vector2(devant.x, devant.z).normalized()
	var ici := _bac.to_local(c.global_position)
	var ou := Vector2(ici.x, ici.z) + d * (0.12 + randf_range(-0.02, 0.03)) * c.taille
	ou = Bac.dedans(ou + Vector2(-d.y, d.x) * 0.026 * _patte, 0.03)
	_bac.gratte(ou, -d, 0.8 if recouvre else 1.0)
	if recouvre and _fait:
		_bac.recouvre(_soin)
	Bruitages.joue("creuse", 0.55, 1.0)
	salon.effets.poussiere(_bac.to_global(Vector3(ou.x, Bac.SABLE + 0.01, ou.y)), 0.18)


func _y_est(c: Chat, e: Dictionary) -> void:
	if _fait or c._t_etape < float(e.dure) * 0.45:
		return
	_fait = true
	var p := _bac.to_local(c.croupe())
	_bac.recoit(Vector2(p.x, p.z))
	if salon.ui.a_la_maison() and int(_memoire().fois) < 3:
		salon.ui.bulle("Un peu d'intimité,\ns'il te plaît…", Duo.portrait(c), 2.6)


# ---------------------------------------------------------------- on nettoie


## Le bouton : leur coin, d'un seul geste.
func y_va() -> void:
	maison.va_dans(maison.foyer.rang(Foyer.LITIERE))


func nettoie(b: Bac = null) -> void:
	if jeu or maison.amenage or salon.promenade or salon.ui.occupe():
		return
	b = b if b else ici()
	if b == null:
		return
	if b.combien() == 0:
		if _qui:
			salon.ui.bulle("Attends, %s y va justement !" % Duo.NOMS[_qui.qui], "litiere", 3.0)
		else:
			salon.ui.bulle("C'est déjà tout propre !\nÇa ne va pas durer…", "litiere", 3.0)
			_memoire().t = minf(_memoire().t, 5.0)
		return
	if salon.ui.avec:
		salon.ui.maison()
	maison.balou.efface()
	salon.range_objet()
	salon.gros_plan(false)
	salon._oublie_les_doigts()
	jeu = Nettoyage.new(salon, b)
	add_child(jeu)
	salon.ui.en_nettoyage(true)


func finit() -> void:
	if jeu == null:
		return
	var propre := jeu.phase == Nettoyage.FINI
	jeu.range_tout()
	jeu.queue_free()
	jeu = null
	var d := _memoire()
	for c: Chat in salon.duo.chats:
		c._t_regard = 0.0
		if not c._etape.has("litiere"):
			c.oublie()
	if propre:
		d.propre = int(d.propre) + 1
		d.t = 2.5  # évidemment : il fallait bien l'étrenner
	salon.ui.en_nettoyage(false)
	if propre:
		salon.ui.bulle(
			"Un bac tout propre ?\nIl y en a un qui veut déjà l'essayer…", "litiere", 3.6
		)
	salon.sauve()


## Ceux qui jouaient déjà découvrent leur coin.
func montre_le_coin() -> void:
	for o in bacs(maison.foyer):
		if Bac.mottes_de(o).is_empty():
			for i in 3:
				Bac.ajoute(o, Vector2.INF, [0.0, 0.3, 1.0][i])
	var mots := "Une nouvelle pièce dans votre maison :\nle Coin des chats, avec leur litière !"
	salon.ui.message(mots + "\nTouche « litière », en bas de l'image.")
