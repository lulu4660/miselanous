class_name Vie
extends Node
## Leur vie quand tu n'es pas là : ce qui s'est passé pendant ton absence, et les nouvelles
## qu'ils t'envoient.

const BONJOUR := 70.0  ## après tant de temps ensemble, on te propose les nouvelles (s)
const RETROUVE := 900.0  ## parti moins longtemps que ça, on reprend où on en était (s)

var salon: Node3D
var partie: Partie
var histoires: Array[Dictionary] = []  ## à raconter
var _t := 0.0


func _init(s: Node3D) -> void:
	salon = s
	partie = s.partie
	name = "Vie"


## Le jeu s'ouvre : ce qui s'est passé depuis la dernière fois.
func commence(connu: bool) -> void:
	Nouvelles.efface()
	if connu:
		_vecu(partie.vu, salon.duo.chats.size() > 1)


## Tu t'en vas.
func au_revoir() -> void:
	Nouvelles.confie(partie, _a_deux())


## Le jeu était seulement en veille.
func reprend(depuis: float) -> void:
	Nouvelles.efface()
	partie.passe(clampf(_la() - depuis, 0.0, 7e5), 0.12)
	if _la() - depuis < RETROUVE or salon.promenade or salon.maison.amenage:
		return
	_vecu(depuis, _a_deux())
	salon.maison.allees.retrouve_les(partie.dehors)


func _vecu(depuis: float, a_deux: bool) -> void:
	if depuis <= 0.0 or depuis > _la():  # l'horloge a changé
		return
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
	if _t < BONJOUR:
		return
	_t = BONJOUR - 8.0
	if partie.sait.has("nouvelles") or Nouvelles.module() == null:
		set_process(false)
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
