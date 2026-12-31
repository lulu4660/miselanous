class_name Vie
extends Node
## Leur vie quand tu n'es pas là : ce qui s'est passé pendant ton absence, et les nouvelles
## qu'ils t'envoient.

const BONJOUR := 70.0  ## après tant de temps ensemble, on te propose les nouvelles (s)
const CHASSE := 60.0  ## après tant de temps dehors, il peut rapporter un trésor (s)
const RETROUVE := 900.0  ## parti moins longtemps que ça, on reprend où on en était (s)

var salon: Node3D
var partie: Partie
var histoires: Array[Dictionary] = []  ## à raconter
var aujourdhui: Aujourdhui
var surprises: Surprises
var _t := 0.0
var _dit := false  ## on t'a parlé des envies du jour
var _parti := {}  ## depuis quand chacun est de l'autre côté


func _init(s: Node3D) -> void:
	salon = s
	partie = s.partie
	name = "Vie"
	surprises = Surprises.new(s)
	add_child(surprises)


## Le jeu s'ouvre : ce qui s'est passé depuis la dernière fois.
func commence(connu: bool) -> void:
	aujourdhui = Aujourdhui.new(salon)
	salon.maison.allees.passe.connect(_passe)
	Nouvelles.efface()
	if connu:
		_vecu(partie.vu, salon.duo.chats.size() > 1)


## Tu t'en vas.
func au_revoir() -> void:
	Nouvelles.confie(partie, _a_deux())


## Le jeu était seulement en veille.
func reprend(depuis: float) -> void:
	Nouvelles.efface()
	aujourdhui.renouvelle()
	partie.passe(clampf(_la() - depuis, 0.0, 7e5), 0.12)
	if _la() - depuis < RETROUVE or salon.promenade or salon.maison.en_main():
		return
	_vecu(depuis, _a_deux())
	salon.maison.allees.retrouve_les(partie.dehors)


func _vecu(depuis: float, a_deux: bool) -> void:
	if depuis <= 0.0 or depuis > _la():  # l'horloge a changé
		return
	Litiere.en_ton_absence(partie, _la() - depuis)
	histoires = Chronique.new(partie, a_deux).au_retour(depuis, _la())


## Leur journal, s'il y a quelque chose à raconter.
func raconte() -> void:
	if histoires.is_empty() or not salon.ui.a_la_maison():
		return
	var l := partie.journal.slice(-histoires.size())
	histoires = []
	salon.ui.va(PageJournal.new.bind(salon.ui, l))


static func _la() -> float:
	return Time.get_unix_time_from_system()


func _a_deux() -> bool:
	return salon.maison.allees.tous.size() > 1


## Une seule fois, quand on est bien ensemble : veux-tu de leurs nouvelles ?
func _process(delta: float) -> void:
	_t += delta
	aujourdhui.suit(delta)
	_suit_les_visiteurs()
	if salon.maison.balou.la():  # Balou est là : le reste attendra
		return
	if not _dit and _t > 14.0 and salon.ui.a_la_maison() and not salon.ui.occupe():
		_dit = true
		_parle_des_envies()
	if _t < BONJOUR:
		return
	_t = BONJOUR - 8.0
	if partie.sait.has("nouvelles") or Nouvelles.module() == null:
		return
	if salon.ui.a_la_maison() and not salon.ui.occupe() and salon._calme > 3.0:
		partie.sait["nouvelles"] = true
		var eux := "Wisti et Bibou" if _a_deux() else "Wisti"
		salon.ui.demande(
			"%s peuvent t'envoyer de leurs nouvelles\nquand le jeu est fermé ?" % eux, accepte
		)


func accepte() -> void:
	partie.nouvelles = true
	if not Nouvelles.permises():
		Nouvelles.module().demande()
	salon.sauve()


# ---------------------------------------------------------------- les petits évènements


func _parle_des_envies() -> void:
	for e: Dictionary in partie.envies.get("l", []):
		if e.n < Aujourdhui.TOUTES[e.i].but:
			salon.ui.bulle("Aujourd'hui :\n%s" % Aujourdhui.mots(e), Duo.portrait_de(e.q), 4.0)
			return


## Il passe la chatière. S'il rentre de la pluie, il se secoue et laisse des traces ; et parfois,
## il te rapporte quelque chose.
func _passe(c: Chat, parti: bool) -> void:
	if parti:
		_parti[c.qui] = _t_total()
		return
	var absent: float = _t_total() - float(_parti.get(c.qui, _t_total()))
	if salon.maison.allees.au_jardin():
		return
	var ciel := Meteo.nombres() if Heure.sous_le_ciel() else Vector4.ZERO
	if ciel.y > 0.2 or ciel.z > 0.2 or ciel.w > 0.3:
		salon.piece.traces.trempe(c)
		c._plan.push_front({fais = "reste", dure = 1.0, ebroue = true})
	elif absent > CHASSE and randf() < 0.45:
		rapporte(c)


static func _t_total() -> float:
	return Time.get_ticks_msec() / 1000.0


## Il pose son trésor devant toi.
func rapporte(c: Chat) -> void:
	var l := Catalogue.TRESORS.keys()
	var quoi: String = l.pick_random()
	partie.tresors[quoi] = int(partie.tresors.get(quoi, 0)) + 1
	c.miaule(true)
	salon.ui.bulle(
		"%s te rapporte %s !" % [Duo.NOMS[c.qui], Chronique.un(quoi)], "objet_" + quoi, 3.6
	)
	salon.sauve()


## Le hérisson, l'écureuil : la première fois, on te le dit ; et les chats vont voir.
func _suit_les_visiteurs() -> void:
	var j: Jardin = salon.piece.salle.jardin
	if j == null or salon.promenade:
		return
	var v := j.passants.visiteurs
	if not v.arrive.is_connected(_visite):
		v.arrive.connect(_visite)
	if v.la == null:
		return
	for c: Chat in salon.duo.chats:  # ils ne le quittent pas des yeux
		if not (c == salon.chat and salon.ui.avec) and c.position.distance_to(v.la.position) < 4.5:
			c._regard_libre = v.a_voir()
			c._t_regard = 0.4


func _visite(qui: String) -> void:
	if salon.maison.en_main() or salon.ui.occupe():
		return
	var mots := {
		Visiteurs.HERISSON: "Chut… Un hérisson traverse le jardin !",
		Visiteurs.ECUREUIL: "Oh ! Un écureuil est descendu de la clôture !"
	}
	salon.ui.bulle(mots[qui], "vu_" + qui, 3.4)
	for c: Chat in salon.duo.chats:
		if c == salon.chat and salon.ui.avec or not salon.maison.allees._disponible(c):
			continue
		var v: Visiteurs = salon.piece.salle.jardin.passants.visiteurs
		c.oublie()
		if c.etat in Chat.PAR_COUCHE:
			c._plan.append(Envies.pose("couche", 1.0, 0.2))
		var la := v.a_voir()
		var recul := (c.position - la) * Vector3(1, 0, 1)
		var ou := c.lieux.accessible(la + recul.normalized() * 1.7)
		var cap := atan2(la.x - ou.x, la.z - ou.z)
		c._plan.append({fais = "va", vers = ou, allure = 0.6, cap = cap})
		c._plan.append(Envies.pose("assis", 1.0, 9.0))
		return  # un seul y va, l'autre regarde de loin
