# gdlint: disable=max-file-lines, max-public-methods
class_name Allure
extends RefCounted
## Les mouvements de Wisti : marche, trot, galop, virages, sauts, changements de posture.
## Une patte posée ne bouge plus tant qu'elle ne s'est pas levée : rien ne glisse.
## Rythmes et longueurs de pas mesurés sur de vrais chats ; dos et pattes d'après Muybridge (1887).

signal arrive
signal retombe

enum { LIBRE, POSEE, LEVEE }

const G := 9.81
## Selon la vitesse (m/s) : longueur d'un pas complet (m), part du temps où la patte est au sol.
const PAS := [
	[0.0, 0.22, 0.74],
	[0.25, 0.33, 0.69],
	[0.6, 0.47, 0.62],
	[1.0, 0.57, 0.55],
	[1.5, 0.68, 0.46],
	[2.4, 0.95, 0.35],
	[3.2, 1.15, 0.30],
]
## À quel moment du changement de posture chaque partie bouge (début, fin) :
## bassin, dos, tête, avant gauche, avant droite, arrière gauche, arrière droite, queue, talons.
const TEMPS := {
	"":
	[
		[0.0, 1.0],
		[0.0, 1.0],
		[0.0, 0.75],
		[0.0, 0.8],
		[0.1, 0.9],
		[0.0, 0.8],
		[0.1, 0.9],
		[0.1, 1.0],
		[0.0, 0.8],
		[0.1, 0.9]
	],
	"assis":
	[
		[0.16, 1.0],
		[0.05, 0.95],
		[0.0, 0.8],
		[0.40, 0.9],
		[0.10, 0.65],
		[0.0, 0.55],
		[0.24, 0.8],
		[0.35, 1.0],
		[0.36, 0.96],
		[0.42, 1.0]
	],
	# il se penche en avant, pousse sur l'arrière, et la première patte part quand il est levé
	"leve":
	[
		[0.10, 0.86],
		[0.0, 0.80],
		[0.0, 0.60],
		[0.30, 0.9],
		[0.45, 1.0],
		[0.22, 0.88],
		[0.38, 1.0],
		[0.12, 1.0],
		[0.16, 0.80],
		[0.30, 0.94]
	],
	# assis, il part : une patte avant s'avance d'abord, l'arrière-train se lève en marchant,
	# la queue monte en dernier (relevé sur sa vidéo)
	"part":
	[
		[0.12, 0.92],
		[0.04, 0.86],
		[0.0, 0.62],
		[0.0, 0.55],
		[0.12, 0.72],
		[0.30, 0.95],
		[0.36, 1.0],
		[0.40, 1.0],
		[0.18, 0.82],
		[0.32, 0.96]
	],
	"couche":
	[
		[0.10, 0.9],
		[0.2, 1.0],
		[0.2, 1.0],
		[0.0, 0.7],
		[0.15, 0.85],
		[0.2, 0.9],
		[0.3, 1.0],
		[0.3, 1.0],
		[0.25, 0.95],
		[0.3, 1.0]
	],
	# il roule : le corps part le premier, les pattes suivent ; au retour, elles arrivent les premières
	"ventre":
	[
		[0.0, 0.84],
		[0.0, 0.90],
		[0.08, 1.0],
		[0.12, 0.88],
		[0.20, 1.0],
		[0.12, 0.90],
		[0.20, 1.0],
		[0.10, 1.0],
		[0.12, 0.90],
		[0.20, 1.0],
	],
	# la hanche bascule d'abord ; puis il allonge une patte avant, et l'autre vient la rejoindre
	"allonge":
	[
		[0.0, 0.80],
		[0.0, 0.90],
		[0.10, 1.0],
		[0.10, 0.72],
		[0.34, 1.0],
		[0.10, 0.80],
		[0.05, 0.74],
		[0.20, 1.0],
		[0.10, 0.80],
		[0.05, 0.74],
	],
	# il s'affaisse de tout son long, et pose le menton en dernier
	"etale":
	[
		[0.0, 0.80],
		[0.0, 0.86],
		[0.22, 1.0],
		[0.12, 0.80],
		[0.0, 0.62],
		[0.05, 0.76],
		[0.12, 0.86],
		[0.20, 1.0],
		[0.05, 0.76],
		[0.12, 0.86],
	],
	# une patte après l'autre
	"pain":
	[
		[0.05, 0.95],
		[0.05, 0.95],
		[0.05, 0.95],
		[0.0, 0.58],
		[0.4, 1.0],
		[0.0, 0.6],
		[0.1, 0.7],
		[0.0, 0.9],
		[0.0, 0.6],
		[0.1, 0.7],
	],
	"revient":
	[
		[0.16, 1.0],
		[0.10, 1.0],
		[0.0, 0.92],
		[0.12, 0.88],
		[0.0, 0.80],
		[0.10, 0.88],
		[0.0, 0.80],
		[0.0, 0.90],
		[0.10, 0.88],
		[0.0, 0.80],
	],
}
## Les postures où il bascule sur le côté, et la manière dont il en revient.
const ROULES := ["rond", "ventre", "allonge", "etale", "pacha"]
const RETOURS := {ventre = "revient", pain = "pain"}
const PETIT_PAS := 0.13  ## de combien les pattes avant reculent quand il s'assoit (m)
const GROUPE_F := [
	0,
	0,
	0,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	1,
	2,
	2,
	2,
	2,
	2,
	2,
	2,
	0,
	3,
	3,
	4,
	4,
	2,
	2,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	0,
	3,
	4,
	5,
	6,
	0,
	0,
	0,
	0
]
const GROUPE_V := [
	0,
	3,
	3,
	3,
	3,
	3,
	3,
	5,
	5,
	5,
	8,
	5,
	5,
	4,
	4,
	4,
	4,
	4,
	4,
	6,
	6,
	6,
	9,
	6,
	6,
	7,
	7,
	7,
	7,
	7,
	7,
	7,
	7,
	3,
	5,
	8,
	4,
	6,
	9
]
const QUEUE_HAUTE: Array[Vector3] = [
	Vector3(0, 0.35, -0.94),
	Vector3(0, 0.75, -0.66),
	Vector3(0, 0.96, -0.28),
	Vector3(0, 1.0, -0.05),
	Vector3(0, 0.99, 0.12),
	Vector3(0, 0.84, 0.54),
	Vector3(0, 0.38, 0.92),
]
## Quand il te retrouve : toute droite, puis le bout qui se plie vers l'avant.
const QUEUE_CROCHET: Array[Vector3] = [
	Vector3(0, 0.88, -0.47),
	Vector3(0, 0.98, -0.20),
	Vector3(0, 1.0, -0.04),
	Vector3(0, 0.99, 0.10),
	Vector3(0, 0.91, 0.41),
	Vector3(0, 0.60, 0.80),
	Vector3(0, 0.05, 1.0),
]
## Le gros dos, relevé sur sa vidéo : ce qui s'ajoute à sa posture (quel angle, combien de degrés).
const GROS_DOS: Array[Vector2] = [
	Vector2(Corps.B, -2.0),
	Vector2(Corps.SP, 3.0),
	Vector2(Corps.SP + 1, -3.0),
	Vector2(Corps.SP + 2, -9.0),
	Vector2(Corps.SP + 3, 7.0),
	Vector2(Corps.COU, 5.0),
]
## Assis, il la laisse souvent toute droite derrière lui, posée par terre, le bout qui se relève.
const QUEUE_DERRIERE: Array[Vector3] = [
	Vector3(0.02, -0.55, -0.83),
	Vector3(0.05, -0.16, -0.98),
	Vector3(0.0, -0.02, -1.0),
	Vector3(-0.05, 0.0, -1.0),
	Vector3(-0.08, 0.0, -1.0),
	Vector3(-0.06, 0.05, -1.0),
	Vector3(0.0, 0.30, -0.95),
]
const ASSISES := ["assis", "toilette", "patte", "soin"]
## Détendu, il la laisse pendre, le bout qui remonte.
const QUEUE_SOUPLE: Array[Vector3] = [
	Vector3(0, -0.40, -0.92),
	Vector3(0, -0.68, -0.73),
	Vector3(0, -0.80, -0.60),
	Vector3(0, -0.76, -0.65),
	Vector3(0, -0.56, -0.83),
	Vector3(0, -0.22, -0.97),
	Vector3(0, 0.20, -0.98),
]
## Direction et côté du dessus, qui tournent ensemble d'une posture à l'autre.
const PAIRES := [
	[Corps.MAIN, Corps.MAINP],
	[Corps.DOIGT, Corps.DOIGTP],
	[Corps.ORTEIL, Corps.ORTEILP],
	[Corps.COTE + Corps.MAIN, Corps.COTE + Corps.MAINP],
	[Corps.COTE + Corps.DOIGT, Corps.COTE + Corps.DOIGTP],
	[Corps.COTE + Corps.ORTEIL, Corps.COTE + Corps.ORTEILP],
	[Corps.LIGNE, Corps.COUDE],
	[Corps.LIGNE + 1, Corps.GENOU],
	[Corps.LIGNE + 2, Corps.METAP],
	[Corps.LIGNE + 3, Corps.COTE + Corps.COUDE],
	[Corps.LIGNE + 4, Corps.COTE + Corps.GENOU],
	[Corps.LIGNE + 5, Corps.COTE + Corps.METAP],
]
## Ces vecteurs-là sont des endroits ; les autres, des directions.
const LIEUX := [
	Corps.BP,
	Corps.PAUME,
	Corps.JARRET,
	Corps.PIED,
	Corps.COTE + Corps.PAUME,
	Corps.COTE + Corps.JARRET,
	Corps.COTE + Corps.PIED
]
const DEBOUTS := [
	"marche",
	"debout",
	"campe",
	"renifle",
	"mange",
	"tapi",
	"gratte",
	"etire",
	"vol",
	"joue",
	"dresse",
	"pendu",
	"blotti"
]
const PORTES := ["pendu", "blotti"]  ## dans tes mains
const DOIGTS := 0.018  ## de la paume au bout des doigts (m)
const ORTEILS := 0.022
const APPUIS := [Corps.PAUME, Corps.COTE + Corps.PAUME, Corps.PIED, Corps.COTE + Corps.PIED]

static var _bases := {}
static var _formes := {}

var corps: Corps
var articule: Articule  ## ses pattes quand il roule d'une position couchée à l'autre
## Son corps se calcule toujours à sa taille d'adulte. taille : ce qu'il mesure vraiment, encore
## petit (1 : adulte). Tout ce qui entre et sort d'ici est en mètres de la pièce, sauf vitesse.
var taille := 1.0:
	set = _change_de_taille
var place: Vector3:  ## milieu du corps, au niveau du sol sous lui
	get:
		return _ou * taille
	set(la):
		_ou = la / taille
var cap := 0.0
var vitesse := 0.0
var rotation := 0.0  ## radians par seconde
var nom := "debout"
var temps := 0.0  ## depuis le début de la posture
var progres := 1.0  ## 0 -> 1 pendant un changement de posture
var saut := 0.0  ## temps depuis le début du saut, 0 = pas de saut
var f := PackedFloat32Array()
var v := PackedVector3Array()
var phase := 0.0
var effort := 0.0  ## 0 calme, 1 il court
var _par := 0.0  ## de quel côté il tourne, quand l'autre est bouché
var _t_par := 0.0
var _t_recule := 0.0
var _t_sort := 0.0  ## depuis combien de temps il sort à reculons (s)
var _etait_la := Vector3.ZERO
var _cap_etait := 0.0
var _t_degage := 0.0  ## coincé, il recule encore un instant (s)
var _coince_la := Vector3.INF
var _pietine_la := Vector3.INF
var _pietine := 0.0  ## depuis combien de temps il va et vient au même endroit (s)
var _essais := 0  ## combien de fois il a été coincé là
var _autour := 0.0  ## depuis combien de temps il est tout près du but sans y arriver (s)
var _bloque := 0.0  ## depuis combien de temps il n'avance plus (s)
var _arriere := 0.0  ## à quelle vitesse il recule (m/s)
var _devie := Vector3.ZERO  ## en l'air, de combien il s'écarte de ce qu'il frôlerait (m)
var solide: Solide  ## il ne traverse rien
var passage := false  ## il se glisse dans un trou du mur : le mur ne le repousse plus
var affut := 0.0  ## 1 : il avance ventre à terre
var dos_rond := 0.0  ## 1 : tout content de te retrouver, il fait le gros dos
var queue_haute := 0.0  ## 1 : la queue dressée, le bout recourbé : il est content de te voir
var tout_droit := false  ## la voie est libre devant lui : assis, il peut partir comme ça
var perche := false  ## il est sur un meuble : plus de murs à éviter
var hauteur := func(_p: Vector3) -> float: return 0.0  ## hauteur du sol ou du meuble sous un point

var gestes := Gestes.new()
var prise := Prise.new()
var pantin: Pantin  ## son corps physique : porté, ou quand il tombe
var vif := 1.0  ## quand il joue, il démarre et freine plus sec
var atterrit := "tapi"  ## comment il se reçoit : « joue », les pattes plaquées sur sa proie
var porte := false  ## on le porte : c'est la main qui décide où il est
var tourne_en_rond := false  ## il court après sa queue
var libre := false  ## il tombe : la physique décide de tout, la posture n'est qu'une envie
var _ou := Vector3.ZERO  ## place, en mètres d'adulte
var _but_f := PackedFloat32Array()
var _but_v := PackedVector3Array()
var _ecart_f := PackedFloat32Array()  ## ce qu'il reste de la posture d'avant
var _ecart_v := PackedVector3Array()
var _elan_f := PackedFloat32Array()
var _elan_v := PackedVector3Array()
var _sorti_f := PackedFloat32Array()
var _sorti_v := PackedVector3Array()
var _hier_f := PackedFloat32Array()
var _hier_v := PackedVector3Array()
var _virages: Array = []  ## pour chaque paire : rotation à rattraper (axe, angle), élan
var _vire := 0.0  ## de combien il a tourné depuis le dernier point de son chemin
var _avant := ""  ## sa posture précédente
var _detour: Detour = null  ## la posture par laquelle il passe en chemin
var _queue_de := PackedVector3Array()  ## queue : écart de pli de chaque anneau
var _dt := 1.0 / 60.0
var _t_change := 9.0
var _d_change := 1.0
var _pivot := Vector2.ZERO  ## il tourne en se couchant : cap de départ, cap d'arrivée
var _glisse := PackedVector3Array()  ## et il se laisse tomber à côté : d'où, jusqu'où
var _d_en_bas := false  ## il part d'une posture assise ou couchée
var _part := false  ## assis, il se met en marche sans se lever d'abord
var _temps_groupes: Array = TEMPS[""]

var _etat := PackedInt32Array([POSEE, POSEE, POSEE, POSEE])
var _u := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## où en est chaque patte dans son pas
var _s := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## 0 -> 1 pendant qu'elle est en l'air
var _duree := PackedFloat32Array([0.25, 0.25, 0.25, 0.25])
var _sol := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _sol_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _de := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _de_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _vers := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _vers_cap := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _libre := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Angle ajouté à la main ou au pied (degrés).
var _pli := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _pli_de := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## le même, quand la patte s'est levée
var _doigt := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## angle ajouté aux doigts
var _doigt_de := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## 1 : grand pas ; moins : la patte se plie peu.
var _ample := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _hausse := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _en_marche := false
var _marche := 0.0  ## part des mouvements de marche dans le corps
var _courbe := 0.0
var _bosse := 0.0
var _tasse := 0.0  ## il se baisse un peu quand une patte est tendue à fond
var _relief := Vector2.ZERO  ## de combien le sol est plus haut sous ses pattes avant, et arrière
var _chemin := PackedVector3Array()
var _depuis := Vector3.ZERO  ## le début de la ligne qu'il suit
var _allure := 0.6
var _cap_final := INF
var _saut := {}
var _queue_haute := 0.0
var _elan := Vector2.ZERO  ## accélération : en avant, en tournant
var _vie := randf() * 100.0  ## l'horloge de ses petites irrégularités
var _porte := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## poids que chaque patte porte
var _recul := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])  ## -1 : patte devant, 1 : patte derrière
var _hanches := Vector4.ZERO  ## bassin : tourne, penche, monte ; et décalage du corps de côté
var _epaules := Vector4.ZERO
var _chair_de := PackedFloat32Array()  ## les formes de sa peau, quand la physique lui rend la main
var _t_chair := 9.0
var _d_chair := 0.0
var _queue_monde := PackedVector3Array()  ## bout de chaque anneau de la queue, dans la pièce
var _attache := Vector3.INF  ## et là où elle commence
var _colonne := 1.0  ## 1 : pattes avant bien droites vues de face ; 0 pendant un saut
var _souple := Souple.new()
var _halte := 0.0  ## il s'arrête un instant en chemin (s)
var _centre := 0.0  ## 1 : la place du corps est celle de son milieu
var _suspend := 0.0  ## 1 : une patte avant reste en l'air pendant la halte
var _laquelle := 0
var _avec_patte := false
var _tete := Vector3.ZERO  ## la tête suit le corps avec un temps de retard : tangue, tourne, penche
var _port_tete := 0.0  ## pressé, il porte la tête basse et en avant ; curieux, il la relève


func _init(s: Skeleton3D) -> void:
	corps = Corps.new(s)
	solide = Solide.new(corps)
	corps.solide = solide
	articule = Articule.new(s)
	pantin = Pantin.new(corps)
	for a: PackedFloat32Array in [f, _but_f, _ecart_f, _elan_f, _sorti_f, _hier_f]:
		a.resize(Corps.NF)
	for a: PackedVector3Array in [v, _but_v, _ecart_v, _elan_v, _sorti_v, _hier_v]:
		a.resize(Corps.NV)
	_queue_de.resize(7)
	for posture: String in Poses.TOUTES:
		corps.complete(_base(posture)[0], _base(posture)[1])
	corps.calcule(_base("assis")[0], _base("assis")[1])


func _change_de_taille(t: float) -> void:
	var la := place
	taille = t
	place = la
	prise.taille = t
	pantin.taille = t
	pose_net(nom, la, cap)


## La hauteur du sol sous un point, et la place libre autour (Lieux), en mètres d'adulte.
func _haut_sous(q: Vector3) -> float:
	return hauteur.call(q * taille) / taille


func _loin(de: Callable, p: Vector2) -> float:
	return de.call(p * taille) / taille


## Où est posée sa patte i, dans la pièce.
func patte(i: int) -> Vector3:
	return _sol[i] * taille


## Le met d'un coup dans une posture, à un endroit.
func pose_net(posture: String, ou := Vector3.ZERO, vers := 0.0) -> void:
	nom = posture
	_part = false
	_d_en_bas = false
	place = ou
	cap = vers
	temps = 0.0
	progres = 1.0
	vitesse = 0.0
	rotation = 0.0
	saut = 0.0
	_marche = 0.0
	_courbe = 0.0
	_en_marche = false
	_chemin.clear()
	_cap_final = INF
	_t_change = 9.0
	_vise(0.0)
	for i in Corps.NF:
		_ecart_f[i] = 0.0
		_elan_f[i] = 0.0
		_sorti_f[i] = _but_f[i]
		_hier_f[i] = _but_f[i]
	for i in Corps.NV:
		_ecart_v[i] = Vector3.ZERO
		_elan_v[i] = Vector3.ZERO
		_sorti_v[i] = _but_v[i]
		_hier_v[i] = _but_v[i]
	for i in 4:
		_etat[i] = POSEE
		_libre[i] = 1.0 - _but_f[Corps.APPUI + i]
		_sol[i] = _au_sol(_but_v[APPUIS[i]])
		_sol_cap[i] = cap
		_pli[i] = 0.0
		_doigt[i] = 0.0
		_porte[i] = 1.0
		_recul[i] = 0.0
	_elan = Vector2.ZERO
	_hanches = Vector4.ZERO
	_epaules = Vector4.ZERO
	_halte = 0.0
	_suspend = 0.0
	_centre = 0.0
	_tete = Vector3.ZERO
	_port_tete = 0.0
	_souple.remet()
	articule.fini(corps)
	articule.oublie()


## Change de posture. avance : de combien le corps se déplace pendant ce temps (m, vers l'avant).
func change(posture: String, duree: float) -> void:
	if posture == nom:
		return
	if posture == "assis" and nom in DEBOUTS:  # le temps de ramener ses pattes arrière sous lui
		duree = maxf(duree, 0.95)
	if posture != "marche":  # il ne glisse jamais sur sa lancée dans une posture où l'on ne marche pas
		_chemin.clear()
		_cap_final = INF
	var avance := _ancre(nom, posture)
	_avant = nom
	_d_en_bas = nom not in DEBOUTS
	_part = tout_droit and nom in ASSISES and posture == "marche"
	if _part:  # ses pattes arrière restent plantées : le corps passe par-dessus
		avance = _base(nom)[1][Corps.COTE + Corps.PIED].z
		avance -= _base(posture)[1][Corps.COTE + Corps.PIED].z
	if posture in ASSISES and nom not in ASSISES:
		gestes.queue_derriere = randf() < 0.55
	_pivot = Vector2.ZERO
	_glisse.clear()
	nom = posture
	temps = 0.0
	_t_change = 0.0
	_d_change = duree
	_temps_groupes = TEMPS.get(posture, TEMPS[""])
	if _d_en_bas and posture in ["marche", "debout", "campe"]:
		_temps_groupes = TEMPS["part" if _part else "leve"]
	elif _avant in RETOURS:
		_temps_groupes = TEMPS[RETOURS[_avant]]
	progres = 0.0
	gestes.posture(posture)
	# le repère du corps avance d'un coup, la posture recule d'autant : rien ne bouge à l'image
	var d := Vector3(0, 0, avance)
	_ou += Basis(Vector3.UP, cap) * d
	for i: int in LIEUX:
		_sorti_v[i] -= d
		_hier_v[i] -= d
	_vise(0.0)
	for i in Corps.NF:
		_ecart_f[i] = _sorti_f[i] - _but_f[i]
		_elan_f[i] = (_sorti_f[i] - _hier_f[i]) / _dt
	for i in Corps.NV:
		_ecart_v[i] = _sorti_v[i] - _but_v[i]
		_elan_v[i] = (_sorti_v[i] - _hier_v[i]) / _dt
	_virages.clear()
	for p: Array in PAIRES:
		var ici := _oriente(_sorti_v[p[0]], _sorti_v[p[1]])
		var reste_a_tourner := _arc(_oriente(_but_v[p[0]], _but_v[p[1]]), ici)
		_virages.append([reste_a_tourner, _arc(_oriente(_hier_v[p[0]], _hier_v[p[1]]), ici) / _dt])
	var ici := _plis(_sorti_v)
	var but := _plis(_but_v)
	for i in 7:
		_queue_de[i] = ici[i] - but[i]
	_detour = Detour.entre(_avant, posture, [_sorti_f, _sorti_v], [_but_f, _but_v])
	articule.part(corps, _avant, posture, [_but_f, _but_v], _dt)


## Couché, il se tourne en même temps qu'il change de posture : aucune patte n'est posée.
## la : il se laisse aussi tomber un peu à côté, contre un coussin.
func pivote(vers: float, la := Vector3.INF) -> void:
	_pivot = Vector2(cap, vers)
	if la.is_finite():
		_glisse = PackedVector3Array([_ou, la / taille])


static func _oriente(d: Vector3, dessus: Vector3) -> Quaternion:
	return Corps._repere(d, dessus).get_rotation_quaternion()


## La plus petite rotation de a vers b, écrite axe x angle.
static func _arc(a: Quaternion, b: Quaternion) -> Vector3:
	var q := b * a.inverse()
	if q.w < 0.0:
		q = -q
	return q.get_axis() * q.get_angle() if q.w < 0.9999999 else Vector3.ZERO


static func _tourne(arc: Vector3) -> Quaternion:
	var l := arc.length()
	return Quaternion(arc / l, l) if l > 1e-6 else Quaternion.IDENTITY


## Les plis de la queue, chaque anneau par rapport au précédent (axe x angle). Elle se déroule comme
## une vraie queue quand on les mélange.
static func _plis(a: PackedVector3Array) -> PackedVector3Array:
	var plis := PackedVector3Array()
	var r := Quaternion.IDENTITY
	for i in 7:
		var d := r.inverse() * a[Corps.QUEUE + i].normalized()
		var axe := Vector3.FORWARD.cross(d)
		var sinus := axe.length()
		var pli := axe / maxf(sinus, 1e-6) * atan2(sinus, Vector3.FORWARD.dot(d))
		plis.append(pli)
		r *= _tourne(pli)
	return plis


static func _deplie(plis: PackedVector3Array, a: PackedVector3Array) -> void:
	var r := Quaternion.IDENTITY
	for i in 7:
		r *= _tourne(plis[i])
		a[Corps.QUEUE + i] = r * Vector3.FORWARD


## En s'asseyant ou en se couchant, certaines pattes restent où elles sont : le corps vient à elles.
func _ancre(avant: String, apres: String) -> float:
	var a := _base(avant)
	var b := _base(apres)
	var avance: float = a[1][Corps.PAUME].z - b[1][Corps.PAUME].z
	# les pattes avant reculent d'un pas, les pattes arrière avancent d'un pas : il se tasse sur place
	if avant in ["debout", "marche", "campe"] and apres in ["assis", "toilette", "patte"]:
		return avance - PETIT_PAS
	if avant in ["assis", "toilette", "patte"] and apres in ["debout", "campe"]:
		return avance + PETIT_PAS
	if apres == "campe":  # les pattes avant restent là, l'arrière-train les rejoint
		return avance
	if apres == "marche":
		return 0.0
	if "dresse" in [avant, apres] or avant in PORTES:  # il pivote sur ses pattes arrière
		return a[1][Corps.PIED].z - b[1][Corps.PIED].z
	return a[1][Corps.BP].z - b[1][Corps.BP].z


static func _base(posture: String) -> Array:
	if not _bases.has(posture):
		var p: Array = Poses.TOUTES[posture]
		var vs := PackedVector3Array()
		for i in Corps.LIGNE:
			vs.append(Vector3(p[1][3 * i], p[1][3 * i + 1], p[1][3 * i + 2]))
		vs.resize(Corps.NV)
		_bases[posture] = [PackedFloat32Array(p[0]), vs]
	return _bases[posture]


# ---------------------------------------------------------------- consignes


## Suit un chemin (points au sol), à une vitesse en m/s, puis se tourne vers cap_final.
func suit(chemin: PackedVector3Array, allure: float, cap_final := INF) -> void:
	_chemin = chemin
	if taille != 1.0:
		for i in chemin.size():
			_chemin[i] = chemin[i] / taille
	_depuis = _ou
	_allure = allure
	_cap_final = cap_final
	_vire = 0.0


## En chemin, il s'arrête un instant, souvent une patte encore en l'air, et il écoute.
func halte(duree: float, avec_patte: bool) -> void:
	_halte = duree
	_avec_patte = avec_patte


func en_halte() -> bool:
	return _halte > 0.0


func stoppe() -> void:
	_essais = 0
	_pietine_la = Vector3.INF
	_halte = 0.0
	_chemin.clear()
	_cap_final = INF


func en_route() -> bool:
	return not _chemin.is_empty() or _cap_final != INF


func immobile() -> bool:
	return not _en_marche and saut <= 0.0 and not en_route()


func reste() -> float:
	return _reste() * taille


func _reste() -> float:
	var l := 0.0
	var p := _ou
	for q in _chemin:
		l += Vector2(q.x - p.x, q.z - p.z).length()
		p = q
	return l


## Le point du chemin un peu devant lui. S'il a débordé dans un virage, il revient sur sa ligne.
func _devant(avance: float) -> Vector3:
	var p := _ou
	if not _chemin.is_empty():
		var ligne := _chemin[0] - _depuis
		ligne.y = 0.0
		var long2 := ligne.length_squared()
		if long2 > 1e-4:
			p = _depuis + ligne * clampf((_ou - _depuis).dot(ligne) / long2, 0.0, 1.0)
	for q in _chemin:
		var l := Vector2(q.x - p.x, q.z - p.z).length()
		if l >= avance:
			return p.lerp(q, avance / maxf(l, 1e-5))
		avance -= l
		p = q
	return p


func regarde_devant() -> Vector3:
	if _chemin.is_empty():
		return (_ou + Basis(Vector3.UP, cap) * Vector3(0, 0.25, 0.8)) * taille
	return (_devant(0.7) + Vector3(0, 0.12, 0)) * taille


## De combien son ventre se balance (m).
func ballant() -> Vector3:
	return _souple.ballant


# ---------------------------------------------------------------- à chaque image


func maj(delta: float) -> void:
	_dt = maxf(delta, 0.001)
	temps += delta
	_t_chair += delta
	if libre:
		_tombe_vraiment(delta)
		return
	solide.vole = saut > 0.0
	if saut > 0.0:
		_devie = (_devie + solide.recul / taille).limit_length(0.16)
		_bondit(delta)
	elif not porte:
		_avance(delta)
		_ou += _bouscule(solide.recul) / taille
		_se_faufile(delta)
		var contre := -solide.recul.dot(Vector3(sin(cap), 0, cos(cap))) / _dt
		if contre > 0.02:  # le nez sur un obstacle, il n'avance plus : ses pattes non plus
			vitesse = maxf(vitesse - contre * minf(delta * 10.0, 1.0), minf(vitesse, 0.10))
		if progres < 1.0 and vitesse < 0.05 and not perche and nom not in ["marche", "pacha"]:
			_se_fait_de_la_place(delta)
	if _pivot != Vector2.ZERO and progres < 1.0:
		cap = lerp_angle(_pivot.x, _pivot.y, smoothstep(0.0, 1.0, progres))
		if _glisse:
			_ou = _glisse[0].lerp(_glisse[1], smoothstep(0.0, 1.0, progres))
	# elle monte en dernier : pas avant qu'il soit levé
	var dressee := queue_haute if nom in DEBOUTS and (progres > 0.6 or not _d_en_bas) else 0.0
	_queue_haute = lerpf(_queue_haute, dressee, 1.0 - exp(-delta * 2.5))
	_vie += delta
	_vise(temps)
	prise.libere(_but_f)
	_melange(delta)
	gestes.vit(nom, saut <= 0.0 and progres >= 1.0 and not _en_marche, f, v, delta)
	_pas(delta)
	if saut > 0.0:
		_corps_en_saut()
	else:
		_corps_en_marche(delta)
	_suit_le_relief(delta)
	_pattes(delta)
	prise.applique(self, delta)
	_encaisse()
	_souple.queue(v, cap, 1.0 if nom in DEBOUTS else 0.22, delta, _attache)
	corps.libres = _libre
	var bas := nom in ROULES or _avant in ROULES
	corps.rase = sqrt(maxf(sin(PI * progres), 0.0)) if bas and progres < 1.0 else 0.0
	if saut <= 0.0 and not porte:  # une patte occupée : le coude reste au-dessus du sol
		corps.rase = maxf(corps.rase, maxf(prise.force[0], prise.force[1]))
	corps.dessous = 0.0 if porte else _colonne
	var hisse := 1.0 if saut > 0.0 else 0.0
	if saut <= 0.0 and ("dresse" in [nom, _avant] or nom == "joue"):
		hisse = 1.0 - smoothstep(0.75, 1.0, progres)
	corps.vise_haut = -0.22 if saut > 0.0 else 0.45
	for k in 2:
		corps.garde[k] = 0.0 if porte else _libre[k] * (1.0 - prise.force[k]) * hisse
		corps.au_visage[k] = _libre[k] * (1.0 - prise.force[k])
	corps.garrot = -1.0
	if saut > 0.0 and saut > _saut.pret + _saut.te + _saut.vol - 0.08:
		corps.garrot = _saut.vers.y - _ou.y + _relief.x + 0.122
	if corps.bouts.size() == 7:  # le sol sous la queue, là où elle était à l'image d'avant
		var muret := 0.18 if nom in ROULES else 0.10  # couché, elle suit le bombé de l'assise
		for i in 7:
			var sol: float = _haut_sous(_queue_monde[i]) - _ou.y if _queue_monde else 0.0
			# un dossier ou un accoudoir n'est pas un sol ; et le sol ne monte jamais d'un coup
			sol = (-0.4 if saut > 0.0 else 0.0) if sol > muret else sol
			var vite := 2.0 if saut > 0.0 else 0.6
			corps.sol_queue[i] = move_toward(maxf(corps.sol_queue[i], -0.4), sol, delta * vite)
	corps.pas_de_temps = _dt
	_articule()
	solide.actif = not (porte or passage)
	solide.regarde(place, cap, taille, perche)
	corps.calcule(f, v)
	articule.note(corps)
	solide.releve(delta, vitesse if saut <= 0.0 else 1.5)
	if pantin.actif:
		pantin.avance(corps, _ou, cap, _dt)
	else:
		pantin.note(corps, _ou, cap, _dt)
	_suivi(delta)
	if saut <= 0.0:
		_tasse = lerpf(_tasse, 0.0, 1.0 - exp(-delta * 3.0))
		if corps.tension > 0.985 and _etat.count(LIBRE) == 0:
			# une patte tirée fort un instant ne le fait pas s'affaisser d'un coup
			_tasse = minf(_tasse + minf((corps.tension - 0.985) * 6.0, 0.10) * delta, 0.02)
	corps.applique()


## Une posture toute seule, sans sol ni élan : {tour, lieu, bouts, f}.
func forme(posture: String) -> Dictionary:
	if not _formes.has(posture):
		var b := _base(posture)
		var c := articule.essai()
		c.calcule(b[0], b[1])
		_formes[posture] = {
			tour = c.tour.duplicate(),
			lieu = c.lieu.duplicate(),
			bouts = c.bouts.duplicate(),
			f = b[0]
		}
	return _formes[posture]


## Plus d'appuis, plus de pas : son corps pèse, et ses muscles tirent vers une posture.
func _tombe_vraiment(delta: float) -> void:
	_vie += delta
	var e := forme(nom)
	var k := 1.0 - exp(-delta * 9.0)
	var veut: PackedFloat32Array = e.f
	for i in Corps.NF:
		f[i] = lerpf(f[i], veut[i], k)
	for i in 2:
		corps.glisse[i] = corps.glisse[i].lerp(Vector3.ZERO, k)
	corps.tour = (e.tour as Array[Basis]).duplicate()
	corps.lieu = (e.lieu as PackedVector3Array).duplicate()
	corps.bouts = (e.bouts as PackedVector3Array).duplicate()
	pantin.avance(corps, _ou, cap, _dt)
	solide.actif = false
	solide.regarde(place, cap, taille, true)
	solide.releve(delta)
	_suivi(delta)
	corps.applique()


## Ce qui se souvient de l'image d'avant : le bout de sa queue, le poids de son ventre.
func _suivi(delta: float) -> void:
	var b := Basis(Vector3.UP, cap)
	_queue_monde.resize(7)
	_attache = _ou + b * corps.lieu[9]
	for i in 7:
		_queue_monde[i] = _ou + b * corps.bouts[i]
	_souple.poids(_ou + b * corps.lieu[Corps.MILIEU], cap, delta)


## Un choc, dans la pièce (m/s) : ce que son corps en montre, ses pattes le prennent.
func choc(vite: Vector3) -> void:
	_souple.choc(Basis(Vector3.UP, -cap) * vite)


## Ses pattes plient quand il retombe ; poussé, il penche, puis il se redresse.
func _encaisse() -> void:
	if porte or libre:
		return
	var k := 1.0 if nom in DEBOUTS else 0.35
	v[Corps.BP].y += _souple.tasse * k
	f[Corps.BR] += _souple.roule * k
	f[Corps.SR + 3] -= _souple.roule * 0.5 * k


## D'une position couchée à l'autre, ses pattes suivent leurs articulations (voir articule.gd).
func _articule() -> void:
	if true not in articule.actives:
		return
	if articule.se_repose() and not porte:
		articule.rejoint(corps, f, v, _dt)
		return
	if (progres >= 1.0 and _t_change > 0.7) or porte or saut > 0.0:
		articule.fini(corps)
		return
	var gardes := []
	var libre := []
	for k in 4:
		var g: Array = _temps_groupes[GROUPE_V[Articule.GROUPES[k]]]
		var x := clampf((progres - g[0]) / (g[1] - g[0]), 0.0, 1.0)
		gardes.append(1.0 - x * x * x * (x * (x * 6.0 - 15.0) + 10.0))
		libre.append(k > 1 or prise.force[k] <= 0.0)
	var lance := _t_change * exp(-_t_change * 11.0)
	articule.vit(corps, [_but_f, _but_v], gardes, lance, libre)


## Sur un siège ou une bosse, son corps prend la pente que ses pattes ont trouvée.
func _suit_le_relief(delta: float) -> void:
	var but := Vector2.ZERO
	if not porte and (nom in DEBOUTS or nom == "tapi"):
		for i in 4:
			if _etat[i] != LIBRE and (_libre[i] < 0.5 or saut > 0.0):
				but[i >> 1] += clampf(_sol[i].y - _ou.y, -0.09, 0.09) * 0.5
	_relief = _relief.lerp(but, 1.0 - exp(-delta * 14.0))
	if _relief.length() > 0.001:
		v[Corps.BP].y += _relief.y
		f[Corps.B] += rad_to_deg(atan2(_relief.x - _relief.y, 0.42))


## Les formes de peau à montrer. Entre debout et assis, une troisième, « mi_assis » : à mi-chemin,
## ni l'une ni l'autre ne donne une cuisse et un ventre justes.
func chair() -> PackedFloat32Array:
	var w := f.slice(Corps.CHAIR, Corps.CHAIR + 10)
	var reste := 1.0
	for i in 10:
		reste -= w[i]
	for i in range(Corps.FACONS, Corps.NF):
		reste -= f[i]
	var campe := w[8]
	var debout := maxf(reste, 0.0) + campe
	var milieu := minf(w[0], debout)
	w[0] -= milieu
	w[8] = campe * (1.0 - milieu / maxf(debout, 1e-4))
	w.append(2.0 * milieu)
	w.append_array(f.slice(Corps.FACONS, Corps.NF))
	if _t_chair < _d_chair:
		var k := smoothstep(0.0, 1.0, _t_chair / _d_chair)
		for i in w.size():
			w[i] = lerpf(_chair_de[i], w[i], k)
	return w


## Sa posture change d'un coup sous la physique : sa peau, elle, prend l'autre forme en douceur.
func garde_sa_chair(duree: float) -> void:
	_chair_de = chair()
	_d_chair = duree
	_t_chair = 0.0


## Avance le long du chemin comme un animal : il accélère, tourne en avançant, freine.
func _avance(delta: float) -> void:
	var veut := 0.0
	var ecart := 0.0
	if not _chemin.is_empty():
		# il ne revient jamais sur un point raté : dès que le suivant est plus près, il coupe
		while _chemin.size() > 1 and (_depasse(_chemin[0]) or _coupe(_chemin[0], _chemin[1])):
			_depuis = _chemin[0]
			_chemin.remove_at(0)
			_vire = 0.0
		_vire += rotation * delta
		var l := _reste()
		var d := _devant(0.13 + 0.16 * vitesse) - _ou
		ecart = angle_difference(cap, atan2(d.x, d.z))
		if absf(ecart) < 0.35:  # il marche droit devant lui : le demi-tour est oublié
			_vire = move_toward(_vire, 0.0, delta * 2.0)
		veut = minf(_allure, sqrt(2.0 * (1.0 + _allure) * vif * maxf(l - 0.015, 0.0)) + 0.05)
		# demi-tour : il ralentit, mais il tourne en avançant, le corps plié en arc
		veut *= lerpf(1.0, 0.46, smoothstep(0.5, 1.5, absf(ecart)))
		veut = minf(veut, 2.6 / maxf(absf(ecart) * 4.0, 0.4) + 0.15)
		# c'est à une longueur de patte, mais sur le côté : il pivote sur place, puis il y va
		if _chemin.size() == 1 and absf(ecart) > 0.6 and vitesse < 0.5 and not tourne_en_rond:
			veut *= lerpf(0.25, 1.0, smoothstep(0.16, 0.42, l))
		# trop près du but pour l'atteindre sans tourner autour : plus doucement, donc plus court
		if absf(_vire) > 3.4 and not tourne_en_rond:
			veut = minf(veut, 0.14)
		# un meuble juste devant pendant qu'il tourne : il ralentit et tourne plus court
		if not (perche or passage or solide.niche) and _ou.y < 0.05 and absf(ecart) > 0.15:
			var nez := _ou + Vector3(sin(cap), 0, cos(cap)) * (0.10 + 0.25 * vitesse)
			veut *= lerpf(
				0.25, 1.0, smoothstep(0.10, 0.28, _loin(Lieux.air, Vector2(nez.x, nez.z)))
			)
		if not passage:
			var voie := solide.voie(vitesse)
			veut *= lerpf(0.22, 1.0, voie)
			if voie < 0.4 and absf(ecart) > 0.5 and not perche:  # le nez dessus : il recule
				_t_recule = 0.6
		# sans endroit précis où se poser, frôler le but suffit
		var frole := 0.10 if _cap_final != INF else 0.24
		if l < 0.035 or (l < frole and absf(ecart) > 1.2):
			_chemin.clear()
			veut = 0.0
			ecart = 0.0
			if _cap_final == INF:
				arrive.emit()
	elif _cap_final != INF:
		ecart = angle_difference(cap, _cap_final)
		if absf(ecart) < 0.05 and absf(rotation) < 0.3:
			_cap_final = INF
			ecart = 0.0
			arrive.emit()
	if _a_reculons(ecart, delta):  # la croupe vers la sortie
		ecart = clampf(wrapf(ecart - PI, -PI, PI), -0.5, 0.5)
	else:
		ecart = _par_ou_tourner(ecart, delta)
	if _recule(delta):
		veut = 0.0
	if _halte > 0.0:
		_halte -= delta
		veut = 0.0
		ecart = 0.0
	_suspend_une_patte(delta)
	# il ne démarre que lorsque son corps est prêt : levé, tourné vers le départ
	if nom not in ["marche", "debout"]:
		veut = 0.0
		ecart = 0.0
	elif nom == "marche" and progres < 1.0:
		var debut := (0.34 if _part else 0.4) if _d_en_bas else 0.05
		veut *= smoothstep(debut, debut + 0.55, progres)
		ecart *= smoothstep(debut, debut + 0.45, progres)
	var force := (0.95 + 2.9 * maxf(_allure - 0.6, 0.0)) * vif
	# il ne marche jamais exactement à la même vitesse, et l'effort monte et retombe en douceur
	veut *= 1.0 + 0.08 * Foulee.hasard(_vie * 0.9, 1.0) + 0.10 * Foulee.hasard(_vie * 0.31, 3.0)
	var pousse := clampf((veut - vitesse) * 9.0, -force * 1.4, force)
	_elan.x = lerpf(_elan.x, pousse, 1.0 - exp(-delta * 14.0))
	vitesse = maxf(vitesse + _elan.x * delta, 0.0)
	if veut <= 0.0 and vitesse < 0.03:
		vitesse = 0.0
		_elan.x = 0.0
	var max_tour := 7.0 if tourne_en_rond else minf(2.5, 3.2 / maxf(vitesse, 0.5))
	var vire := clampf(ecart * 4.2, -max_tour, max_tour)
	var brusque := 10.0 if vitesse < 1.0 else 14.0
	_elan.y = lerpf(
		_elan.y, clampf((vire - rotation) * 12.0, -brusque, brusque), 1.0 - exp(-delta * 18.0)
	)
	rotation += _elan.y * delta
	if rotation * solide.couple < 0.0:  # sa tête bute : il ne tourne pas à travers
		rotation *= 1.0 - absf(solide.couple) * minf(delta * 20.0, 1.0)
	var milieu := cap + rotation * delta * 0.5
	cap = wrapf(cap + rotation * delta, -PI, PI)
	var etait := Vector2(_ou.x, _ou.z)
	_ou += Vector3(sin(milieu), 0, cos(milieu)) * (vitesse - _arriere) * delta
	var bouge := vitesse > 0.05 and not _chemin.is_empty()
	if (
		not perche
		and not passage
		and _ou.y < 0.05
		and (bouge or (absf(rotation) > 0.3 and not Lieux.dehors.is_valid()))
	):
		_s_ecarte(delta)
	if vitesse > 0.0 and not perche and not passage and _ou.y < 0.05:
		_glisse_le_long(etait, delta)
	_ou.y = lerpf(_ou.y, _haut_sous(_ou), 1.0 - exp(-delta * 9.0))
	effort = lerpf(effort, smoothstep(0.7, 2.0, vitesse), 1.0 - exp(-delta * 2.0))


## Quand quelque chose l'arrête alors qu'il veut avancer, il se fait mince et passe quand même,
## comme un vrai chat ; sans cela, il resterait là à pousser.
func _se_faufile(delta: float) -> void:
	if _chemin.is_empty() and _cap_final != INF and nom == "marche" and progres >= 1.0:
		# arrivé, il finit de se tourner ; si sa tête bute, il en reste là
		if absf(angle_difference(cap, _cap_etait)) > 0.12:
			_cap_etait = cap
			_bloque = 0.0
		_bloque += delta
		_autour += delta
		if _bloque > 0.7 or _autour > 3.0:
			_bloque = 0.0
			_autour = 0.0
			_cap_final = INF
			arrive.emit()
		return
	if _chemin.is_empty() or _halte > 0.0 or passage:
		_bloque = 0.0
	elif (
		_plat(_ou - _etait_la) > 0.07 or (perche and absf(angle_difference(cap, _cap_etait)) > 0.3)
	):
		_etait_la = _ou
		_cap_etait = cap
		_bloque = maxf(_bloque - 0.6, 0.0)
	elif nom == "marche" and progres >= 1.0:
		_bloque += delta
		# c'est tout près : il s'arrête là ; là-haut, le nez au mur, il n'insiste pas
		if _bloque > (0.6 if perche else 3.2) and _reste() < (0.24 if perche else 0.20):
			_chemin.clear()
			arrive.emit()
	if _bloque > 1.6 and not perche:  # coincé : il se dégage en arrière, puis il réessaie
		if _plat(_ou - _coince_la) > 0.6:
			_essais = 0
		_coince_la = _ou
		_essais += 1
		_t_degage = 0.9
		_bloque = 0.0
	# à deux pas du but, il tourne autour sans arriver à s'y mettre
	var tourne := (
		not _chemin.is_empty() and _chemin.size() < 4 and _reste() < 0.45 and _halte <= 0.0
	)
	_autour = _autour + delta if tourne and not passage else 0.0
	if _chemin.is_empty() or passage or _plat(_ou - _pietine_la) > 0.30:
		_pietine_la = _ou
		_pietine = 0.0
	elif _halte <= 0.0 and nom == "marche":
		_pietine += delta
	solide.presse = maxf(smoothstep(0.8, 1.5, _bloque), 0.5 if _t_degage > 0.0 else 0.0)


## Rien à faire, il ne passera pas : à lui de changer d'idée.
func renonce() -> bool:
	if perche:
		return _bloque > 1.3 or _autour > 4.5 or _pietine > 4.5
	return _essais > (0 if _allure > 1.4 else 2) or _autour > 3.0 or _pietine > 4.5


## Il voulait tourner par ici, mais sa tête bute.
func contrarie() -> bool:
	return _t_par > 0.0


func y_est_presque() -> bool:
	return _autour > 0.0


## Coincé le nez contre un meuble, il fait quelques petits pas en arrière avant de tourner.
func _recule(delta: float) -> bool:
	_t_recule -= delta
	var dos := Vector2(_ou.x, _ou.z) - Vector2(sin(cap), cos(cap)) * 0.27
	_t_degage -= delta
	var veut := (
		_t_degage > 0.0 or (_t_sort > 0.0 and _t_sort < 2.5) or (_t_recule > 0.0 and _bloque < 1.0)
	)
	var peut := veut and _loin(Lieux.air, dos) > 0.06
	_arriere = lerpf(_arriere, 0.20 if peut else 0.0, 1.0 - exp(-delta * 6.0))
	return peut


## Au fond d'un recoin trop étroit pour un demi-tour, il ressort à reculons, puis il se tourne.
func _a_reculons(ecart: float, delta: float) -> bool:
	var devant := Vector2(sin(cap), cos(cap))
	var ici := Vector2(_ou.x, _ou.z) + devant * 0.12
	if (
		(_chemin.is_empty() or perche or passage or _ou.y > 0.05 or absf(ecart) < 1.0)
		or (_loin(Lieux.air, ici - devant * 0.39) < 0.06 or _t_sort > 2.5)
	):
		_t_sort = maxf(_t_sort - delta, 0.0) if _t_sort > 2.5 else 0.0
		return false
	if _t_sort > 0.0:  # il recule jusqu'à ce qu'il ait la place
		_t_sort = 0.0 if _loin(Lieux.air, ici) > 0.30 else _t_sort + delta
		return _t_sort > 0.0
	var cote := Vector2(devant.y, -devant.x) * 0.22
	var large := maxf(_loin(Lieux.air, ici + cote), _loin(Lieux.air, ici - cote))
	var bute := absf(solide.couple) > 0.4 and _loin(Lieux.air, ici + devant * 0.23) < 0.12
	if absf(ecart) > 1.4 and (large < 0.05 or (bute and large < 0.26)):
		_t_sort = delta
	return _t_sort > 0.0


## Un meuble l'empêche de tourner par là : il fait le tour par l'autre côté.
func _par_ou_tourner(ecart: float, delta: float) -> float:
	_t_par -= delta
	if solide.couple * ecart < -0.15 and absf(ecart) > 0.9 and _t_par <= 0.0:
		_par = signf(solide.couple)
		_t_par = 2.5
	if _t_par <= 0.0 or absf(ecart) < 0.4 or ecart * _par > 0.0:
		return ecart
	return ecart + TAU * _par


## Il s'installe, la croupe ou les épaules contre un meuble : il se met un peu plus loin.
func _se_fait_de_la_place(delta: float) -> void:
	if passage or _ou.y > 0.05 or Lieux.dehors.is_valid():
		return
	for z: float in [-0.13, 0.02]:
		var p := Vector2(_ou.x, _ou.z) + Vector2(sin(cap), cos(cap)) * z
		var trop := 0.07 - _loin(Lieux.meubles, p)
		if trop > 0.0:
			var n := _loin_du_meuble(p) * minf(trop, 0.18 * delta)
			_ou += Vector3(n.x, 0, n.y)


func _loin_du_meuble(p: Vector2) -> Vector2:
	return (
		Vector2(
			_loin(Lieux.meubles, p + Vector2(0.03, 0)) - _loin(Lieux.meubles, p - Vector2(0.03, 0)),
			_loin(Lieux.meubles, p + Vector2(0, 0.03)) - _loin(Lieux.meubles, p - Vector2(0, 0.03))
		)
		. normalized()
	)


## Contre un meuble, il glisse le long : il ne s'en rapproche jamais plus que la largeur de son
## corps.
func _glisse_le_long(etait: Vector2, delta: float) -> void:
	var p := Vector2(_ou.x, _ou.z)
	var assez := minf(0.075, _loin(Lieux.meubles, etait) + 0.12 * delta)  # trop près : il s'en écarte
	for i in 2:
		var manque := assez - _loin(Lieux.meubles, p)
		if manque <= 0.0:
			break
		p += _loin_du_meuble(p) * manque
		# s'il n'avance plus, ses pattes ne courent pas dans le vide
		var va := maxf(p.distance_to(etait) / delta, 0.12)
		vitesse = lerpf(vitesse, minf(vitesse, va), 1.0 - exp(-delta * 10.0))
	_ou = Vector3(p.x, _ou.y, p.y)


## Ni la croupe, ni les épaules, ni la tête n'entrent dans un mur ou un meuble qu'il longe.
func _s_ecarte(delta: float) -> void:
	var devant := Vector2(sin(cap), cos(cap))
	var pousse := Vector2.ZERO
	for z: float in [-0.14, 0.0, 0.13, 0.28]:
		var p := Vector2(_ou.x, _ou.z) + devant * z
		var air := Lieux.air if z < 0.2 else Lieux.dur
		var trop: float = (0.075 if z < 0.2 else 0.035) - _loin(air, p)
		if trop <= 0.0:
			continue
		var n := Vector2(
			_loin(air, p + Vector2(0.05, 0)) - _loin(air, p - Vector2(0.05, 0)),
			_loin(air, p + Vector2(0, 0.05)) - _loin(air, p - Vector2(0, 0.05))
		)
		pousse += n.normalized() * trop
		# presque arrivé, le nez contre un meuble : il n'ira pas plus loin
		if z > 0.2 and _chemin.size() == 1 and _plat(_chemin[0] - _ou) < 0.25:
			_chemin.clear()
	pousse = pousse.limit_length(0.06) * (1.0 - exp(-delta * 12.0))
	_ou += Vector3(pousse.x, 0, pousse.y)


## Poussé par l'autre, il glisse, mais pas dans un meuble : son bassin s'arrête contre lui.
func _bouscule(d: Vector3) -> Vector3:
	if perche or passage or solide.niche or _ou.y > 0.05 or d.length_squared() < 1e-8:
		return d
	var large := 0.12 if nom in ROULES else 0.07  # sur le flanc ou le dos, il tient plus de place
	for p: Vector3 in [_ou * taille, solide.boules[0]]:
		var libre := _loin(Lieux.air, Vector2(p.x + d.x, p.z + d.z) / taille)
		if libre < large and libre < _loin(Lieux.air, Vector2(p.x, p.z) / taille):
			return Vector3.ZERO
	return d


## Le point d'après est plus près, et rien ne l'en sépare.
func _coupe(point: Vector3, suivant: Vector3) -> bool:
	if _plat(suivant - _ou) >= _plat(point - _ou):
		return false
	return Lieux.voit(Vector2(_ou.x, _ou.z) * taille, Vector2(suivant.x, suivant.z) * taille)


## Il a atteint ce point du chemin, ou il l'a passé en coupant un peu le virage.
func _depasse(point: Vector3) -> bool:
	if _plat(point - _ou) < 0.07 + 0.05 * vitesse:
		return true
	var ligne := point - _depuis
	ligne.y = 0.0
	return _plat(point - _ou) < 0.22 and (_ou - _depuis).dot(ligne) >= ligne.length_squared()


## La patte qui allait partir reste pliée, la main pendante, tant qu'il est aux aguets.
func _suspend_une_patte(delta: float) -> void:
	var tenue := _halte > 0.30 and _avec_patte and vitesse < 0.06 and progres >= 1.0
	if tenue and _suspend <= 0.0:
		_laquelle = 0 if _u[0] > _u[1] else 1
	_suspend = move_toward(_suspend, 1.0 if tenue else 0.0, delta * (2.6 if tenue else 3.4))


static func _plat(d: Vector3) -> float:
	return Vector2(d.x, d.z).length()


## La posture voulue à l'instant t, avec ses petits mouvements vivants.
func _vise(t: float) -> void:
	var b := _base(nom)
	_but_f = b[0].duplicate()
	_but_v = b[1].duplicate()
	var o := TAU * t / 4.0
	if nom in ["marche", "debout"]:
		var droite := effort * 0.6  # plus il va vite, plus elle s'allonge derrière lui
		for i in 7:
			_but_v[Corps.QUEUE + i] = QUEUE_SOUPLE[i].lerp(_but_v[Corps.QUEUE + i], droite)
		# quand il vient vers toi, il porte la tête à hauteur du dos, les yeux levés
		var vers_toi := _queue_haute * float(nom == "marche")
		_but_f[Corps.COU] += 7.0 - 9.0 * vers_toi
		_but_f[Corps.COU + 1] += 4.0 - 5.0 * vers_toi
	elif nom not in DEBOUTS:
		_but_v[Corps.QUEUE + 2].y += 0.13  # posée par terre, elle est ronde : elle repose dessus
	if _queue_haute > 0.01 and nom in DEBOUTS and nom != "campe":
		var bas := _plis(_but_v)
		var haut := _but_v.duplicate()
		for i in 7:
			var onde := 0.10 * sin(TAU * phase - i * 0.5) * (0.2 + 0.15 * i)
			# le bout se recourbe tantôt d'un côté, tantôt de l'autre
			var bout := i * i / 36.0
			onde += 0.75 * bout * Foulee.hasard(_vie * 0.6, 51.0)
			var avant := 0.45 * bout * Foulee.hasard(_vie * 0.5, 52.0)
			haut[Corps.QUEUE + i] = QUEUE_HAUTE[i] + Vector3(onde, 0, avant)
		haut = _plis(haut)
		for i in 7:
			haut[i] = bas[i].lerp(haut[i], smoothstep(0.0, 1.0, _queue_haute))
		_deplie(haut, _but_v)
	gestes.installe(nom, _but_f, _but_v)
	if dos_rond > 0.001 and nom in ["campe", "marche", "debout"]:
		var k := dos_rond * (1.0 if nom == "campe" else 0.4)
		for i in GROS_DOS.size():
			_but_f[GROS_DOS[i].x] += GROS_DOS[i].y * k
		_but_v[Corps.BP] += Vector3(0, 0.020, 0.022) * k
		if nom == "campe":
			_pointe_des_pieds(k)
			for i in 7:  # la queue droite comme un i, le bout en crochet vers l'avant
				_but_v[Corps.QUEUE + i] = _but_v[Corps.QUEUE + i].lerp(QUEUE_CROCHET[i], 0.85 * k)
	if _suspend > 0.0 and nom in ["marche", "debout"]:
		var k := smoothstep(0.0, 1.0, _suspend)
		var c := Corps.COTE * _laquelle
		_but_f[Corps.APPUI + _laquelle] = 0.0
		_but_v[c + Corps.PAUME] += Vector3(0, 0.056, 0.040) * k
		_but_v[c + Corps.MAIN] = _but_v[c + Corps.MAIN].lerp(Vector3(0, -0.86, -0.50), k)
		_but_v[c + Corps.MAINP] = _but_v[c + Corps.MAINP].lerp(Vector3(0, -0.50, 0.86), k)
		_but_v[c + Corps.DOIGT] = _but_v[c + Corps.DOIGT].lerp(Vector3(0, -0.95, -0.30), k)
		_but_v[c + Corps.DOIGTP] = _but_v[c + Corps.DOIGTP].lerp(Vector3(0, -0.30, 0.95), k)
		_but_v[Corps.BP].x += (0.006 if _laquelle == 1 else -0.006) * k
	match nom:
		"debout":
			_but_v[Corps.BP] += Vector3(0.002 * sin(o), 0.0012 * sin(o + 1.2), 0)
			_queue(3.0, 4.0, o)
		"campe":
			_but_v[Corps.BP] += Vector3(0.002 * sin(o), 0.0012 * sin(o + 1.2), 0)
			_queue(5.0, 3.0, o)
		"assis", "toilette", "patte":
			_but_f[Corps.SP] += 0.5 * sin(o)
			_but_f[Corps.SP + 3] += 0.6 * sin(o)
			_but_v[Corps.QUEUE + 5].y += 0.09
			_but_v[Corps.QUEUE + 6].y += 0.20
		"couche":
			_but_f[Corps.SP] += 0.5 * sin(o)
			_but_f[Corps.SP + 3] += 0.5 * sin(o)
	match nom:
		"toilette":
			gestes.toilette(t, _but_f, _but_v, _dt)
		"soin":
			gestes.soin(t, _but_f, _dt)
		"mange":
			gestes.mange(t, _but_f, _dt)
		"patte":
			var w := sin(TAU * 2.0 * clampf((t - 0.24) / 0.93, 0.0, 1.0))
			_but_v[Corps.PAUME] += Vector3(-0.036 * w, -0.032 * w, 0.010 * absf(w))
			_but_v[Corps.MAIN] += Vector3(-0.45 * w, -0.5 * w, 0)
			_but_v[Corps.DOIGT] += Vector3(-0.3 * w, 0, 0)
			_but_f[Corps.TETE + 1] -= 4.0 * w
			_but_f[Corps.TETE + 2] += 3.0 * w
		"gratte":  # une patte tire pendant que l'autre revient devant
			for k in 2:
				var w := TAU * 1.05 * t + PI * k
				_but_f[Corps.APPUI + k] = 0.0
				_but_v[Corps.COTE * k + Corps.PAUME] += Vector3(
					0, 0.016 * maxf(0.0, sin(w)), -0.030 * cos(w)
				)
				_but_f[Corps.OMO + 2 * k] += 5.0 * cos(w)
			_but_f[Corps.SY + 2] += 2.0 * cos(TAU * 1.05 * t)
			_but_f[Corps.TETE + 2] += 2.5 * cos(TAU * 1.05 * t)
		"renifle":  # il suit l'odeur, le nez au ras du sol
			_but_f[Corps.COUY] += 7.0 * sin(o * 1.3)
			_but_f[Corps.TETE + 1] += 12.0 * sin(o * 1.3 + 0.5)
			_but_f[Corps.COU] += 3.0 * sin(o * 2.9)
			_but_f[Corps.TETE] += 1.6 * sin(TAU * 3.2 * t) * smoothstep(-0.2, 0.4, sin(o * 1.1))
		"rond", "pain", "allonge":
			_but_f[Corps.SP + 1] += 0.5 * sin(o)
		"etale":  # il dort : le souffle est lent
			_but_f[Corps.SP + 1] += 0.6 * sin(o * 0.7)
		"pacha":  # la patte qui pend se balance à peine, au rythme du souffle
			_but_f[Corps.SP + 1] += 0.6 * sin(o * 0.8)
			_but_v[Corps.PAUME] += Vector3(0.002, 0.003, 0.002) * sin(o * 0.8 - 0.6)
		"ventre":
			_but_f[Corps.TETE + 2] += 3.0 * sin(o * 1.25)
			for k in 2:
				var m := 0.012 * sin(o * 1.25 + PI * k)
				_but_v[Corps.COTE * k + Corps.PAUME] += Vector3(m * 0.1, m * 0.5, m)
				_but_v[Corps.COTE * k + Corps.PIED].z -= m
				_but_v[Corps.COTE * k + Corps.JARRET].z -= m * 0.6
	if gestes.queue_derriere and nom in ["assis", "toilette", "patte"]:
		for i in 7:
			_but_v[Corps.QUEUE + i] = QUEUE_DERRIERE[i]


## Les pattes tendues, presque sur la pointe des pieds : le talon et le poignet montent, les doigts
## restent à plat par terre.
func _pointe_des_pieds(k: float) -> void:
	for c: int in [0, Corps.COTE]:
		var pied := _but_v[c + Corps.JARRET] - _but_v[c + Corps.PIED]
		_but_v[c + Corps.PIED].y += 0.007 * k
		_but_v[c + Corps.JARRET] = _but_v[c + Corps.PIED] + Corps.leve(-9.0 * k) * pied
		_but_v[c + Corps.PAUME].y += 0.006 * k
		_but_v[c + Corps.METAP] = Corps.leve(-9.0 * k) * _but_v[c + Corps.METAP]
		var ligne := Corps.LIGNE + 2 + (3 if c > 0 else 0)
		_but_v[ligne] = Corps.leve(-9.0 * k) * _but_v[ligne]
		for i: int in [Corps.ORTEIL, Corps.ORTEILP, Corps.DOIGT, Corps.DOIGTP]:
			_but_v[c + i] = Corps.leve(-16.0 * k) * _but_v[c + i]


## La queue ondule : une vague va de la base vers le bout.
func _queue(cote: float, haut: float, o: float) -> void:
	for i in 7:
		var r := (
			Basis(Vector3.UP, deg_to_rad(cote * (i + 1) * 0.7 * sin(o - i * 0.55)))
			* Basis(Vector3.RIGHT, deg_to_rad(haut * (i + 1) * 0.6 * sin(o - i * 0.63)))
		)
		_but_v[Corps.QUEUE + i] = r * _but_v[Corps.QUEUE + i]


## Passe d'une posture à l'autre : l'écart avec la nouvelle s'efface, sans jamais casser l'élan.
func _melange(delta: float) -> void:
	_t_change += delta
	progres = clampf(_t_change / _d_change, 0.0, 1.0)
	var e := _hier_f
	_hier_f = _sorti_f
	_sorti_f = e
	var ev := _hier_v
	_hier_v = _sorti_v
	_sorti_v = ev
	if progres >= 1.0 and _t_change > 0.7:
		_sorti_f = _but_f.duplicate()
		_sorti_v = _but_v.duplicate()
	else:
		var garde := PackedFloat32Array()
		for g: Array in _temps_groupes:
			var x := clampf((progres - g[0]) / (g[1] - g[0]), 0.0, 1.0)
			garde.append(1.0 - x * x * x * (x * (x * 6.0 - 15.0) + 10.0))
		var lance := _t_change * exp(-_t_change * 11.0)
		for i in Corps.NF:
			_sorti_f[i] = _but_f[i] + _ecart_f[i] * garde[GROUPE_F[i]] + _elan_f[i] * lance
		for i in Corps.NV:
			_sorti_v[i] = _but_v[i] + _ecart_v[i] * garde[GROUPE_V[i]] + _elan_v[i] * lance
		if _detour:
			for i in Corps.NF:
				_sorti_f[i] += _detour.nombre(i, garde[GROUPE_F[i]])
			for i in Corps.NV:
				_sorti_v[i] += _detour.vecteur(i, garde[GROUPE_V[i]])
		for i in PAIRES.size():
			var p: Array = PAIRES[i]
			var q := (
				_tourne(_virages[i][1] * lance)
				* _tourne(_virages[i][0] * garde[GROUPE_V[p[0]]])
				* _oriente(_but_v[p[0]], _but_v[p[1]])
			)
			if _detour:
				q = _detour.virage(i, garde[GROUPE_V[p[0]]]) * q
			_sorti_v[p[0]] = q * Vector3.RIGHT
			_sorti_v[p[1]] = q * Vector3.UP
		for k in 2:
			var c := Corps.COTE * k
			var pied := _sorti_v[Corps.LIGNE + 3 * k + 2]
			var pente := (_sorti_v[c + Corps.PIED].y - 0.016) / corps.meta
			if _detour and pied.y > pente:  # en roulant, le talon ne rentre pas dans le sol
				pied = (
					Vector3(pied.x, 0, pied.z).normalized() * sqrt(1.0 - minf(pente * pente, 1.0))
				)
				pied.y = pente
				_sorti_v[Corps.LIGNE + 3 * k + 2] = pied
			_sorti_v[c + Corps.JARRET] = _sorti_v[c + Corps.PIED] - pied * corps.meta
		var plis := _plis(_but_v)
		for i in 7:
			plis[i] += _queue_de[i] * garde[7]
			if _detour:
				plis[i] += _detour.queue(i, garde[7])
		_deplie(plis, _sorti_v)
	f = _sorti_f.duplicate()
	v = _sorti_v.duplicate()


# ---------------------------------------------------------------- pattes


static func _selon(vit: float, colonne: int) -> float:
	for i in range(1, PAS.size()):
		if vit < PAS[i][0]:
			var a: Array = PAS[i - 1]
			var b: Array = PAS[i]
			return lerpf(a[colonne], b[colonne], (vit - a[0]) / (b[0] - a[0]))
	return PAS[-1][colonne]


func trot() -> float:
	return smoothstep(0.85, 1.15, vitesse) * (1.0 - galop())


func galop() -> float:
	return smoothstep(1.65, 2.0, vitesse)


## Quand chaque patte se pose dans le cycle : le pas (l'une après l'autre), le trot (en diagonale),
## le galop (les deux arrière, puis les deux avant).
func _moment(i: int) -> float:
	var t := lerpf(0.25, 0.5, smoothstep(0.85, 1.15, vitesse))
	var pas: float = [t, t + 0.5, 0.0, 0.5][i]
	var gal: float = [0.70, 0.58, 0.0, 0.06][i]
	return pas + wrapf(gal - pas, -0.5, 0.5) * galop()


func _au_sol(p: Vector3) -> Vector3:
	var q := _ou + Basis(Vector3.UP, cap) * Vector3(p.x, 0, p.z)
	q.y = _haut_sous(q)
	return q


## Où sera le corps dans t secondes, s'il continue comme ça.
func _dans(t: float) -> Array:
	var c := cap + rotation * t
	var m := cap + rotation * t * 0.5
	return [_ou + Vector3(sin(m), 0, cos(m)) * (vitesse - _arriere) * t, c]


func _pas(delta: float) -> void:
	if saut > 0.0:
		return
	var agite := absf(vitesse - _arriere) + 0.13 * absf(rotation)
	# assis ou couché, il soulève d'abord l'arrière-train ; les pattes partent après
	if nom == "marche" and _d_en_bas and progres < (0.08 if _part else 0.5):
		return
	if _part and progres < 0.8:  # assis, sa première patte avant part avant le reste du corps
		agite = maxf(agite, 0.42)
	var marche_voulue := nom == "marche" and agite > 0.05
	if marche_voulue and not _en_marche:
		_en_marche = true
		# premier pas : une patte avant, l'autre côté du virage
		phase = 0.89 if rotation <= 0.0 else 0.39
		for i in 4:
			_u[i] = minf(fposmod(phase - _moment(i), 1.0), 0.62)
	elif not marche_voulue and _en_marche:
		_en_marche = false
	if _en_marche:
		_cadence(delta, agite)
	else:
		_replace(delta)


## Marche, trot, galop : chaque patte suit son rang dans le cycle.
func _cadence(delta: float, agite: float) -> void:
	var longueur := _selon(agite, 1) * (1.0 + 0.05 * Foulee.hasard(_vie * 1.3, 2.0))
	var duree := longueur / maxf(agite, 0.12)
	if absf(rotation) > 0.01:
		duree = minf(duree, maxf(0.40, 1.0 / absf(rotation)))
	duree = minf(duree, 1.15)
	var appui := _selon(agite, 2)
	phase = fposmod(phase + delta / duree, 1.0)
	var leste := lerpf(0.23, 0.195, smoothstep(0.5, 1.5, vitesse))  # le geste le plus court (s)
	for i in 4:
		if i > 1 and _part and progres < 0.46 and _etat[i] != LEVEE:
			continue  # l'arrière-train est encore par terre
		var veut := fposmod(phase - _moment(i), 1.0)
		var ecart := wrapf(veut - _u[i], -0.5, 0.5)
		var a := appui + (0.02 + 0.09 * galop() if i > 1 else -0.01)
		var avance := delta / duree * (1.0 + clampf(ecart * 4.0, -0.55, 0.9))
		if _etat[i] == LEVEE:  # en l'air, ni un éclair pour rattraper son rang, ni un ralenti
			avance = clampf(avance, delta * (1.0 - a) / 0.38, delta * (1.0 - a) / leste)
		_u[i] += avance
		if _etat[i] != LEVEE:
			# trop tendue, ou son tour est venu : elle se lève
			var bout: float = corps.tensions[i]
			var tordue := absf(wrapf(cap - _sol_cap[i], -PI, PI)) > 0.45 and _u[i] > a * 0.35
			if _u[i] >= a or bout > 1.02 or tordue or (bout > 0.985 and _u[i] > a * 0.5):
				_u[i] = maxf(_u[i], a)
				_leve(i)
			else:
				continue
		_s[i] = maxf(_s[i], (_u[i] - a) / (1.0 - a))
		if _s[i] >= 1.0:
			_u[i] = 0.0
			_s[i] = 0.0
			_etat[i] = POSEE
			_hausse[i] = 0.0
			continue
		# elle ira là où sera le corps au milieu du prochain appui
		var d := _dans((1.0 - _s[i]) * (1.0 - a) * duree + a * duree * 0.5)
		var neutre := v[APPUIS[i]]
		neutre.z += (0.035 if i > 1 else 0.02) * galop()
		neutre.x += 0.004 * Foulee.hasard(_vie * 1.7, 5.0 + i)
		neutre.x *= 1.0 - (0.42 if i < 2 else 0.30) * smoothstep(0.15, 0.6, vitesse)
		var but: Vector3 = d[0] + Basis(Vector3.UP, d[1]) * Vector3(neutre.x, 0, neutre.z)
		but = _a_sa_portee(i, but, _dans((1.0 - _s[i]) * (1.0 - a) * duree))
		but.y = _haut_sous(but)
		_vole(i, but, d[1])
		var grand := smoothstep(0.15, 1.3, agite)
		_hausse[i] = lerpf(0.013, 0.034, grand) if i < 2 else lerpf(0.017, 0.034, grand)
		_hausse[i] *= 1.0 + 0.16 * Foulee.hasard(_vie * 2.1, 9.0 + i)
		if i < 2:
			_hausse[i] += 0.016 * galop()
		# un petit pas se fait sans plier beaucoup la patte
		var pas := smoothstep(0.02, 0.28, _plat(_vers[i] - _de[i]))
		_ample[i] = lerpf(0.30, 1.0, pas) * lerpf(0.75, 1.0, smoothstep(0.2, 0.75, vitesse))


## En virage serré, ses pattes se croisent un peu ou s'écartent, mais pas plus qu'un vrai chat.
func _a_sa_portee(i: int, but: Vector3, corps_la: Array) -> Vector3:
	var tour := Basis(Vector3.UP, corps_la[1])
	var p: Vector3 = (but - corps_la[0]) * tour
	var cote := 1.0 - 2.0 * (i & 1)
	p.x = cote * clampf(p.x * cote, -0.055 if i < 2 else -0.03, 0.125)
	return corps_la[0] + tour * p


func _leve(i: int) -> void:
	_etat[i] = LEVEE
	_s[i] = 0.0
	_de[i] = _sol[i]
	_de_cap[i] = _sol_cap[i]
	_vers[i] = Vector3.INF
	_pli_de[i] = _pli[i]
	_doigt_de[i] = _doigt[i]


## La patte en l'air vise l'endroit où elle va se poser ; s'il change, elle y glisse.
func _vole(i: int, but: Vector3, vers: float) -> void:
	if _vers[i].is_finite():
		# presque posée, elle ne change plus d'avis : s'il le faut, il refera un petit pas
		var suit := (1.0 - exp(-_dt * 14.0)) * (1.0 - smoothstep(0.55, 0.9, _s[i]))
		_vers[i] = _vers[i].lerp(but, suit)
		_vers_cap[i] = lerp_angle(_vers_cap[i], vers, suit)
	else:
		_vers[i] = but
		_vers_cap[i] = vers
	var k := Foulee.lit(Foulee.AVANT if i < 2 else Foulee.ARRIERE, _s[i]).x
	_sol[i] = _de[i].lerp(_vers[i], k)
	_sol_cap[i] = _de_cap[i] + wrapf(_vers_cap[i] - _de_cap[i], -PI, PI) * k


## À l'arrêt : une patte mal placée fait un petit pas, jamais deux du même côté à la fois.
func _replace(delta: float) -> void:
	var en_l_air := 0
	for i in 4:
		if _etat[i] == LEVEE:
			_s[i] += delta / _duree[i]
			_vole(i, _au_sol(_but_v[APPUIS[i]]), cap)
			if _s[i] >= 1.0:
				_etat[i] = POSEE
				_s[i] = 0.0
				_hausse[i] = 0.0
			else:
				en_l_air += 1
	if en_l_air > 1:
		return
	var pire := 0.016
	var qui := -1
	for i in 4:
		if _libre[i] > 0.5:
			# pendant qu'elle quitte le sol, elle part encore de là où elle était posée
			if _libre[i] >= 1.0 or _but_f[Corps.APPUI + i] >= 0.5:
				_sol[i] = _au_sol(_but_v[APPUIS[i]])
				_sol_cap[i] = cap
			continue
		if _etat[i] == LEVEE or _etat[i ^ 1] == LEVEE:
			continue
		var g: Array = _temps_groupes[[3, 4, 5, 6][i]]
		var tiree: float = maxf(corps.tensions[i] - 0.995, 0.0)
		if progres < g[0] and tiree <= 0.0:
			continue
		var e := (
			_plat(_au_sol(_but_v[APPUIS[i]]) - _sol[i])
			+ 0.13 * absf(wrapf(cap - _sol_cap[i], -PI, PI))  # à l'arrêt, aucun pied de travers
			+ tiree
		)
		if e > pire:
			pire = e
			qui = i
	if qui >= 0:
		_leve(qui)
		_duree[qui] = clampf(0.18 + pire * 1.3, 0.2, 0.42)
		_hausse[qui] = clampf(0.008 + pire * 0.10, 0.010, 0.026)
		_ample[qui] = clampf(pire / 0.14, 0.2, 0.55)


## Ramène chaque patte dans le repère du corps, avec le poignet et la cheville qui suivent.
func _pattes(delta: float) -> void:
	var inv := Basis(Vector3.UP, -cap)
	corps.vrille = 0.0
	for i in 4:
		if saut <= 0.0:
			# une patte en l'air ne se pose qu'une fois arrivée à sa place
			var prete := progres > (0.7 if corps.ecarts[i] < 0.6 else 0.94)
			if _but_f[Corps.APPUI + i] < 0.5 or prete or nom == "marche":
				_libre[i] = move_toward(_libre[i], 1.0 - _but_f[Corps.APPUI + i], delta / 0.24)
		var tient := 1.0 - smoothstep(0.0, 1.0, _libre[i])
		var ici := inv * (_sol[i] - _ou)
		var tourne := Basis(Vector3.UP, wrapf(_sol_cap[i] - cap, -PI, PI) * tient)
		if i < 2:
			_patte_avant(i, ici, tourne, tient, delta)
		else:
			_patte_arriere(i, ici, tourne, tient, delta)


## Le poignet mène le geste, la main suit : elle pend souple derrière l'avant-bras, puis se déplie
## juste avant de se poser. Au sol, le poignet avance au-dessus de la main, qui se déroule.
func _patte_avant(i: int, ici: Vector3, tourne: Basis, tient: float, delta: float) -> void:
	var c := Corps.COTE * i
	var neutre := v[Corps.PAUME + c]
	var mm := v[c + Corps.MAIN].normalized()
	var dd := v[c + Corps.DOIGT].normalized()
	# couché, la patte glisse à plat : le poignet ne se casse que s'il est debout
	var droite := smoothstep(0.2, 0.8, -mm.y) * tient
	var pose := Vector3(0, _semelle(i) + ici.y, 0) + Vector3(ici.x, 0, ici.z)
	corps.souplesse[i] = 0.0
	if _etat[i] == LEVEE:
		var x := _s[i]
		var g := Foulee.lit(Foulee.AVANT, x)
		var arrive_a := 18.0 * _marche * _ample[i]
		_pli[i] = lerpf(_pli_de[i], arrive_a, smoothstep(0.0, 1.0, x))
		_doigt[i] = _doigt_de[i] * (1.0 - smoothstep(0.0, 0.5, x))
		# au galop, les pattes avant se tendent loin devant avant de se poser
		var tend := 0.0
		if _en_marche:
			tend = galop() * smoothstep(0.35, 0.8, x) * (1.0 - smoothstep(0.78, 1.0, x))
		pose.y += g.y * _hausse[i] + 0.030 * tend
		pose.z += 0.03 * tend
		pose.x += (0.004 - 0.008 * i) * sin(PI * x) * _ample[i]
		corps.souplesse[i] = (
			smoothstep(0.0, 0.24 + 0.12 * galop(), x)
			* (1.0 - smoothstep(0.74, 1.0, x))
			* droite
			* _ample[i]
		)
		corps.poignet[i] = g.z * (1.0 - 0.8 * tend)
		corps.doigts[i] = g.w
	else:
		var u := _u[i] / _selon(vitesse, 2) if _en_marche else 0.0
		var fin := smoothstep(0.70, 1.0, u) * smoothstep(0.12, 0.5, vitesse)
		_pli[i] = lerpf(_pli[i], -17.0 * fin, 1.0 - exp(-delta * 26.0))
		_doigt[i] = lerpf(_doigt[i], -34.0 * fin, 1.0 - exp(-delta * 26.0))
	mm = Corps.leve(_pli[i] * droite) * mm
	var bout := Corps.leve(_doigt[i] * droite) * dd
	pose += tourne * (dd - bout) * DOIGTS  # le bout des doigts reste posé, la paume se soulève
	dd = bout
	v[c + Corps.PAUME] = pose.lerp(neutre, 1.0 - tient)
	# vue de face, la patte est d'un seul tenant : la main prolonge la ligne de l'épaule au pied
	var epaule := corps.lieu[17 + 10 * i]
	var haut := epaule.y - v[c + Corps.PAUME].y
	_colonne = move_toward(_colonne, 1.0 if saut <= 0.0 else 0.0, delta * 2.5)
	if haut > 0.05:
		var pente := clampf((v[c + Corps.PAUME].x - epaule.x) / haut, -0.4, 0.4)
		mm.x = lerpf(mm.x, -pente * mm.y, droite * tient * smoothstep(0.0, 1.0, _colonne))
	_dirige(c + Corps.MAIN, c + Corps.MAINP, mm, tourne)
	_dirige(c + Corps.DOIGT, c + Corps.DOIGTP, dd, tourne)
	# quand la patte est de travers, tout le bras tourne un peu, pas seulement le poignet
	var bras := Basis.IDENTITY.slerp(tourne, 0.45)
	var ligne: int = Corps.LIGNE + 3 * i
	v[c + Corps.COUDE] = bras * v[c + Corps.COUDE]
	v[ligne] = bras * v[ligne]
	corps.vrille = maxf(corps.vrille, 0.6 * droite)
	f[Corps.OMO + 2 * i] -= _recul[i] * 14.0 * _marche * tient
	# l'omoplate monte sous le poids, redescend quand la patte part devant
	var leve_omo := (0.016 * _porte[i] - 0.007) * _marche * tient
	corps.glisse[i] = Vector3(0, leve_omo, -0.006 * _recul[i] * _marche * tient)


## Le jarret mène, le pied se déplie devant. Au sol, le talon se lève peu à peu.
func _patte_arriere(i: int, ici: Vector3, tourne: Basis, tient: float, delta: float) -> void:
	var c := Corps.COTE * (i - 2)
	var neutre := v[c + Corps.PIED]
	var pied := neutre - v[c + Corps.JARRET]
	var debout := rad_to_deg(atan2(pied.z, -pied.y))
	var marche := smoothstep(0.0, 1.0, _marche)
	var grand := lerpf(0.55, 1.0, smoothstep(0.2, 0.75, vitesse))
	var pose := Vector3(ici.x, _semelle(i) + ici.y, ici.z)
	if _etat[i] == LEVEE:
		var x := _s[i]
		var g := Foulee.lit(Foulee.ARRIERE, x)
		var douce := smoothstep(0.0, 1.0, x)
		var arrive_a := (30.0 + 28.0 * grand - debout) * marche
		_pli[i] = lerpf(_pli_de[i], arrive_a, douce)
		_doigt[i] = lerpf(_doigt_de[i], 0.0, douce)
		var de_plus := (g.z - lerpf(-20.0, 58.0, douce)) * _ample[i]
		var orteils := (g.w - lerpf(-36.0, 0.0, douce)) * _ample[i]
		pose.y += g.y * _hausse[i]
		var avant := lerpf(
			sin(deg_to_rad(debout + _pli_de[i])), sin(deg_to_rad(debout + arrive_a)), g.x
		)
		pose += (
			tourne
			* Vector3.BACK
			* (corps.meta * (sin(deg_to_rad(debout + _pli[i] + de_plus)) - avant))
		)
		_pose_arriere(i, pose, _pli[i] + de_plus, orteils, tourne, tient)
	else:
		var u := _u[i] / (_selon(vitesse, 2) + 0.02) if _en_marche else 0.0
		var g := Foulee.lit(Foulee.APPUI_ARRIERE, u)
		var veut := (30.0 + (g.x - 30.0) * grand - debout) * marche
		_pli[i] = lerpf(_pli[i], veut, 1.0 - exp(-delta * 26.0))
		_doigt[i] = lerpf(_doigt[i], g.y * marche * grand, 1.0 - exp(-delta * 26.0))
		_pose_arriere(i, pose, _pli[i], 0.0, tourne, tient)


## angle : du pied depuis la posture ; orteils : pli en plus de celui qui garde leur bout au sol.
func _pose_arriere(
	i: int, pose: Vector3, angle: float, orteils: float, tourne: Basis, tient: float
) -> void:
	var c := Corps.COTE * (i - 2)
	var neutre := v[c + Corps.PIED]
	var pied := Corps.leve(angle * tient) * (neutre - v[c + Corps.JARRET]).normalized()
	var oo := v[c + Corps.ORTEIL].normalized()
	pose += tourne * (oo - Corps.leve(_doigt[i] * tient) * oo) * ORTEILS
	v[c + Corps.PIED] = pose.lerp(neutre, 1.0 - tient)
	v[c + Corps.JARRET] = v[c + Corps.PIED] - tourne * pied * corps.meta
	oo = Corps.leve((_doigt[i] + orteils) * tient) * oo
	_dirige(c + Corps.ORTEIL, c + Corps.ORTEILP, oo, tourne)
	var ligne: int = Corps.LIGNE + 3 * (i - 2)
	v[c + Corps.METAP] = tourne * v[c + Corps.METAP]
	v[ligne + 2] = tourne * v[ligne + 2]
	var cuisse := Basis.IDENTITY.slerp(tourne, 0.45)
	v[c + Corps.GENOU] = cuisse * v[c + Corps.GENOU]
	v[ligne + 1] = cuisse * v[ligne + 1]


func _semelle(i: int) -> float:
	if saut > 0.0 and _saut.etape > 0:  # la posture bascule, mais la patte au sol y reste
		return _base("tapi")[1][APPUIS[i]].y
	return v[APPUIS[i]].y


## Change la direction d'un bout de patte : le dessus suit.
func _dirige(quoi: int, dessus: int, vers: Vector3, tourne := Basis.IDENTITY) -> void:
	var d := vers.normalized()
	v[dessus] = tourne * Corps.porte(v[quoi].normalized(), d, v[dessus])
	v[quoi] = tourne * d


# ---------------------------------------------------------------- corps


## Où en est chaque patte : devant ou derrière sa place, et le poids qu'elle porte.
func _appuis(delta: float) -> void:
	var inv := Basis(Vector3.UP, -cap)
	var part := _selon(vitesse, 2)
	var course := clampf(_selon(vitesse, 1) * part * 0.5, 0.06, 0.17)
	for i in 4:
		var p := inv * (_sol[i] - _ou)
		var recul := clampf((_but_v[APPUIS[i]].z - p.z) / course, -1.4, 1.4)
		# quand il s'arrête pour s'asseoir, sa place change d'un coup : les épaules suivent en douceur
		_recul[i] = lerpf(_recul[i], recul, 1.0 if nom == "marche" else 1.0 - exp(-delta * 6.0))
		var poids := 0.0
		if _etat[i] != LEVEE:
			poids = 1.0
			if _en_marche:
				var u := _u[i] / part
				poids = smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))
		_porte[i] = lerpf(_porte[i], poids, 1.0 - exp(-delta * 24.0))


## Le corps est porté par les pattes. Pour chaque paire : tourne, penche, monte, glisse de côté.
func _port(g: int, d: int, au_trot: float) -> Vector4:
	var tourne := (_recul[d] - _recul[g]) * 0.5  # la patte devant emmène sa hanche
	var penche := _porte[g] - _porte[d]
	var somme := _porte[g] + _porte[d] + 0.05
	var haut := (
		(_porte[g] * (1.0 - _recul[g] * _recul[g]) + _porte[d] * (1.0 - _recul[d] * _recul[d]))
		/ somme
	)
	# au pas il passe par-dessus sa patte tendue ; au trot elle plie comme un ressort
	return Vector4(-tourne, -penche, (haut - 0.62) * lerpf(1.0, -1.1, au_trot), penche)


## Ce que le corps ajoute en marchant : tout vient des pattes, et du poids qui suit.
func _corps_en_marche(delta: float) -> void:
	_marche = move_toward(_marche, 1.0 if _en_marche else 0.0, delta * 4.0)
	_appuis(delta)
	var c := rotation * 0.38 / maxf(vitesse, 0.20)
	_courbe = lerpf(_courbe, clampf(c, -0.95, 0.95) if _en_marche else 0.0, 1.0 - exp(-delta * 7.0))
	v[Corps.BP].y -= _tasse + 0.050 * affut * _marche
	# couché sur un coussin bombé, son poitrail monte avec ses pattes
	var bosse := 0.0
	if nom not in DEBOUTS and nom != "assis":
		bosse = clampf(_au_sol(Vector3(0, 0, 0.26)).y - _ou.y, 0.0, 0.05)
	_bosse = lerpf(_bosse, bosse, 1.0 - exp(-delta * 5.0))
	v[Corps.BP].y += _bosse * 0.35
	f[Corps.B] += _bosse * 120.0
	f[Corps.CHAIR + 6] = maxf(f[Corps.CHAIR + 6], affut * _marche)
	f[Corps.COU] -= 14.0 * affut * _marche
	f[Corps.COU + 1] -= 6.0 * affut * _marche
	if nom in DEBOUTS:
		f[Corps.B] -= _souple.tangue * 1.5
		f[Corps.COU] += _souple.tangue * 1.2
		_flotte()
	_porte_la_tete(delta)
	var m := smoothstep(0.0, 1.0, _marche)
	# en marche, c'est le milieu du corps qui suit le chemin ; quand il s'arrête, cela passe peu à peu
	var milieu := m * smoothstep(0.4, 1.0, progres) if nom == "marche" else 0.0
	_centre = move_toward(_centre, milieu, delta * 3.5)
	f[Corps.CENTRE] = maxf(f[Corps.CENTRE], smoothstep(0.0, 1.0, _centre))
	if _marche <= 0.0 and absf(_courbe) < 0.001:
		return
	var t := trot()
	var g := galop()
	var p := (1.0 - g) * m * smoothstep(0.0, 0.5, vitesse + 0.1 * absf(rotation))
	var x := TAU * phase
	var doux := 1.0 - exp(-delta * 26.0)
	_hanches = _hanches.lerp(_port(2, 3, t), doux)
	_epaules = _epaules.lerp(_port(0, 1, t), doux)
	var ample := 1.0 - 0.45 * t
	var bassin := 7.8 * _hanches.x * ample
	var poitrail := 7.2 * _epaules.x * ample
	f[Corps.BY] += bassin * p
	f[Corps.BR] += 5.0 * _hanches.y * p * ample
	for i in 4:
		f[Corps.SY + i] += [0.20, 0.27, 0.28, 0.25][i] * (poitrail - bassin) * p
		f[Corps.SR + i] += 0.25 * (4.0 * _epaules.y - 5.0 * _hanches.y) * p * ample
	# hanches et épaules montent chacune à leur tour : il ondule de l'arrière vers l'avant
	var monte := (_hanches.z + _epaules.z) * 0.5
	v[Corps.BP].y += (0.017 * monte - 0.004 - 0.004 * t) * p
	f[Corps.B] += 5.4 * (_epaules.z - _hanches.z) * p * ample
	f[Corps.COU] -= 2.4 * (_epaules.z - _hanches.z) * p * ample
	v[Corps.BP].x += 0.0060 * (_hanches.w * 0.6 + _epaules.w * 0.4) * p * ample
	f[Corps.COU] -= 5.0 * t * m
	f[Corps.COUY] -= poitrail * 0.6 * p
	# au galop : les pattes arrière passent devant les avant, dos rond ; puis il s'étire en vol
	if g > 0.0:
		var plie := cos(x - 0.15)
		plie = plie if plie > 0.0 else plie * 0.55
		v[Corps.BP].y += (0.012 * cos(x - 5.3) - 0.014) * g * m
		f[Corps.B] += (6.0 + 17.0 * plie) * g * m
		for i in 4:
			f[Corps.SP + i] -= ([5.0, 11.0, 10.0, 6.0][i] * plie + 1.5) * g * m
		f[Corps.COU] -= (12.0 - 9.0 * plie) * g * m
		f[Corps.COU + 1] -= 6.0 * g * m
	# en virage : la tête entre d'abord, le dos se courbe, la queue équilibre dehors
	var d := rad_to_deg(_courbe)
	f[Corps.BY] -= 0.36 * d
	for i in 4:
		f[Corps.SY + i] += [0.14, 0.18, 0.20, 0.20][i] * d
	f[Corps.COUY] += 0.12 * d
	f[Corps.COUY + 1] += 0.12 * d
	f[Corps.TETE + 1] += 0.55 * d
	f[Corps.BR] -= 6.0 * clampf(vitesse * rotation / 3.0, -1.0, 1.0)
	for i in 7:
		var vague := (
			3.5 * sin(x * (1.0 - g) - 0.55 * i + 1.9) + 5.0 * Foulee.hasard(_vie - 0.3 * i, 31.0)
		)
		vague *= m * (0.5 + 0.12 * i)
		var souleve := (-14.0 * g * cos(x + 0.6 - 0.35 * i) + 10.0 * t + 22.0 * g) * m
		v[Corps.QUEUE + i] = (
			Basis(Vector3.UP, deg_to_rad(vague - d * (0.30 + 0.05 * i)))
			* Basis(Vector3.RIGHT, deg_to_rad(souleve * minf(1.0, 0.4 + 0.2 * i)))
			* v[Corps.QUEUE + i]
		)


## La tête n'est pas vissée : elle hoche à chaque pas et suit les épaules avec un temps de retard.
func _porte_la_tete(delta: float) -> void:
	var m := smoothstep(0.0, 1.0, _marche) * (1.0 - galop()) * (1.0 - 0.45 * trot())
	var suit := Vector3(5.0 * _epaules.z, 4.0 * _epaules.x, 2.4 * _epaules.y) * m
	_tete = _tete.lerp(suit, 1.0 - exp(-delta * 9.0))
	f[Corps.TETE] += _tete.x
	f[Corps.TETE + 1] += _tete.y
	f[Corps.TETE + 2] += _tete.z
	# pressé, la tête basse, le cou allongé vers l'avant ; en flânant, il la relève par moments
	var veut := -9.0 * smoothstep(0.42, 0.95, vitesse) + 6.0 * Foulee.hasard(_vie * 0.45, 61.0)
	veut = 16.0 if _halte > 0.2 else veut * m  # aux aguets, le cou se dresse
	_port_tete = lerpf(_port_tete, veut, 1.0 - exp(-delta * (5.0 if _halte > 0.2 else 2.2)))
	f[Corps.COU] += _port_tete
	f[Corps.COU + 1] += _port_tete * 0.45
	f[Corps.TETE] += _port_tete * 0.25


## Il n'est jamais tout à fait immobile, ni tout à fait régulier.
func _flotte() -> void:
	var t := _vie
	f[Corps.COUY] += 1.6 * Foulee.hasard(t * 0.8, 21.0)
	f[Corps.COU] += 1.3 * Foulee.hasard(t * 0.7, 22.0)
	f[Corps.TETE] += 1.4 * Foulee.hasard(t * 0.9, 23.0)
	f[Corps.TETE + 2] += 1.8 * Foulee.hasard(t * 0.6, 24.0)
	f[Corps.SY + 1] += 1.0 * Foulee.hasard(t * 0.5, 25.0)
	v[Corps.BP].x += 0.0025 * Foulee.hasard(t * 0.7, 26.0) * (1.0 - _marche)


# ---------------------------------------------------------------- sauts


## Saute vers un point (sol ou meuble). vite : bond de chasse, sans prendre son temps.
func saute(la: Vector3, cap_vers: float, vite := false, sommet_a := 0.0) -> void:
	_devie = Vector3.ZERO
	_arriere = 0.0
	var vers := la / taille
	var sommet := sommet_a / taille
	var haut := vers.y - _ou.y
	var plat := _plat(vers - _ou)
	var bas := haut < -0.1
	var marge := sommet if sommet > 0.0 else (0.05 if haut > 0.1 else 0.10)
	var h := maxf(haut, 0.0) + marge  # sommet du vol, au-dessus du départ
	var te := 0.30 if bas else 0.15
	# il pousse sur ses pattes arrière pendant te, puis il vole : vitesse voulue en quittant le sol
	var vy := G * (sqrt(te * te * 0.25 + 2.0 * h / G) - te * 0.5)
	if bas:  # il se penche, tend les pattes avant vers le sol et se laisse tomber
		vy = -0.35
	var monte := vy * te * 0.5
	var vol := (vy + sqrt(vy * vy + 2.0 * G * (monte - haut))) / G
	_saut = {
		de = _ou,
		vers = vers,
		cap = cap_vers,
		pret = 0.22 if vite else (0.62 if haut > 0.1 else 0.50),
		te = te,
		vy = vy,
		monte = monte,
		vol = vol,
		vx = plat / (te * 0.5 + vol),
		# tout près du meuble, il monte d'abord et avance ensuite ; pour descendre, l'inverse
		pres = (1.0 - smoothstep(0.32, 0.62, plat)) * smoothstep(0.15, 0.45, absf(haut)),
		pente =
		(
			rad_to_deg(atan2(vy, plat / (te * 0.5 + vol))) * 0.85
			if haut > 0.1
			else (-34.0 if bas else lerpf(20.0, 58.0, smoothstep(0.10, 0.20, sommet)))
		),
		fin = -30.0 if bas else 4.0,
		haut = haut,
		vite = vite,
		etape = 0,
	}
	saut = 0.0001
	_chemin.clear()
	_cap_final = INF
	_en_marche = false
	vitesse = 0.0
	rotation = 0.0
	change("tapi", _saut.pret * 0.9)


## Arrivé à peu près, il finit de se placer à tout petits pas.
func s_ajuste(vers: Vector3, cap_vers: float, dt: float) -> void:
	var d := (vers / taille - _ou) * Vector3(1, 0, 1)
	_ou += d.limit_length(minf(dt * 0.22, d.length() * dt * 5.0))
	cap += clampf(angle_difference(cap, cap_vers) * minf(dt * 3.0, 1.0), -1.4 * dt, 1.4 * dt)


## Jusqu'où ses pattes montent pendant ce saut.
func sommet() -> float:
	return (_saut.monte + _saut.vy * _saut.vy / (2.0 * G)) * taille if saut > 0.0 else 0.0


## Vrai dès que ses pattes ont quitté le sol.
func decolle() -> bool:
	return saut > 0.0 and saut > _saut.pret + _saut.te


## Vrai quand il retombe et que ses pattes avant doivent chercher le sol.
func va_toucher() -> bool:
	return saut > 0.0 and saut > _saut.pret + _saut.te + _saut.vol - 0.14


## Où il atterrit, ou INF.
func cible_du_saut() -> Vector3:
	return _saut.vers * taille if saut > 0.0 else Vector3.INF


func _bondit(delta: float) -> void:
	saut += delta
	_marche = move_toward(_marche, 0.0, delta * 5.0)
	_courbe = lerpf(_courbe, 0.0, 1.0 - exp(-delta * 10.0))
	var s := _saut
	var x: float = saut - s.pret
	if x > 0.0:  # il se tourne en l'air, pas sur des pattes encore plantées
		cap = lerp_angle(cap, s.cap, 1.0 - exp(-delta * 14.0))
	var d := Vector3(s.vers.x - s.de.x, 0, s.vers.z - s.de.z).normalized()
	if x < 0.0:
		_replace(delta)
		return
	if s.etape == 0:
		s.etape = 1
		change("vol", 0.17)
	if x < s.te:
		var k: float = x / s.te
		_ou = s.de + d * _en_avant(s.te * 0.5 * k * k) + Vector3.UP * s.monte * k * k
	elif x < s.te + s.vol:
		var t: float = x - s.te
		_ou = s.de + d * _en_avant(s.te * 0.5 + t)
		_ou.y = s.de.y + s.monte + s.vy * t - 0.5 * G * t * t
	else:
		_ou = s.vers
		if not s.has("pose"):  # plus il tombe de haut, plus ses pattes plient
			s.pose = true
			_souple.choc(Vector3(0, 0.42 * (s.vy - G * s.vol), 0))
	_ou += _devie * (1.0 - smoothstep(0.6, 1.0, x / (s.te + s.vol)))
	if s.etape == 1 and x > s.te + s.vol - 0.05:
		s.etape = 2
		change(atterrit, 0.16 if atterrit == "tapi" else 0.24)
	if s.etape == 2 and x > s.te + s.vol + 0.17:
		s.etape = 3
		if atterrit == "tapi":
			change("debout", 0.42)
	if s.etape == 3 and x > s.te + s.vol + 0.42:
		saut = 0.0
		retombe.emit()


## Ce qu'il a parcouru à plat, t secondes après sa poussée (m).
func _en_avant(t: float) -> float:
	var s := _saut
	var loin: float = s.vx * (s.te * 0.5 + s.vol)
	var k: float = clampf(t / (s.te * 0.5 + s.vol), 0.0, 1.0)
	var arc: float = k * k if s.haut > 0.0 else k * (2.0 - k)
	return loin * lerpf(k, arc, s.pres)


## Là où sa patte avant i touchera le sol à la réception, vu de lui en ce moment.
func _ou_retomber(i: int) -> Vector3:
	var q: Vector3 = _base("debout")[1][APPUIS[i]]
	var p: Vector3 = _saut.vers + Basis(Vector3.UP, _saut.cap) * Vector3(q.x, 0, q.z)
	p.y = _haut_sous(p) if saut > _saut.pret + _saut.te + _saut.vol * 0.5 else _saut.vers.y
	p.y += q.y
	return Basis(Vector3.UP, -cap) * (p - _ou)


## En l'air, le corps bascule d'un bloc : les pattes libres tournent avec lui.
func _corps_en_saut() -> void:
	var s := _saut
	var x: float = saut - s.pret
	var pente := 0.0
	var vol: float = clampf((x - s.te) / s.vol, 0.0, 1.0)
	# les pattes avant touchent alors que l'arrière est encore en l'air
	var pose_av: float = s.te + s.vol - minf(0.10 / maxf(s.vx, 0.5), 0.10)
	if x < 0.0:
		pente = (6.0 if s.haut > 0.1 else -9.0) * smoothstep(-s.pret, 0.0, x)
		if s.vite or s.haut > 0.4:
			# il tortille des hanches juste avant de bondir
			var w := smoothstep(-0.45, -0.2, x) * (1.0 - smoothstep(-0.10, 0.0, x))
			f[Corps.BY] += 5.0 * w * sin(x * 26.0)
			f[Corps.SY] -= 5.0 * w * sin(x * 26.0)
	elif x < s.te:
		pente = lerpf(6.0 if s.haut > 0.1 else -9.0, s.pente, smoothstep(0.0, 1.0, x / s.te))
	else:
		# vers un jouet en l'air, il reste dressé jusqu'au sommet
		pente = lerpf(s.pente, s.fin, smoothstep(0.40 if s.pente > 40.0 else 0.0, 1.0, vol))
		pente *= 1.0 - smoothstep(pose_av, pose_av + (0.12 if s.fin > -10.0 else 0.26), x)
	f[Corps.CENTRE] = smoothstep(-0.08, 0.04, x) * (1.0 - smoothstep(pose_av, pose_av + 0.2, x))
	f[Corps.B] += pente * smoothstep(-s.pret, 0.02, x)
	var en_vol: bool = x > s.te * 0.9 and x < s.te + s.vol + 0.1
	if en_vol:
		# dos rond au milieu du vol, quand il ramène ses pattes arrière
		var rond := sin(PI * smoothstep(0.1, 1.0, vol))
		f[Corps.B] += 12.0 * rond
		for i in 4:
			f[Corps.SP + i] -= 6.0 * rond
	var r := Corps.leve(pente)
	var c := Vector3(0, 0.244, 0.052)
	var tend := smoothstep(0.15, 0.75, vol) if x > s.te else 0.0
	if s.haut < -0.1:
		tend = smoothstep(0.1, 0.9, x / s.te)
	var rentre := smoothstep(0.25, 0.85, vol)
	for i in 4:
		var cote := Corps.COTE * (i & 1)
		var signe := 1.0 - 2.0 * (i & 1)
		var pose_quand: float = pose_av + [0.0, 0.03, 0.09, 0.115][i]
		var tient: bool = x < (0.0 if i < 2 else s.te) or x >= pose_quand
		_but_f[Corps.APPUI + i] = 1.0 if tient else 0.0
		if tient:
			if x > 0.0 and _libre[i] >= 1.0:
				_etat[i] = POSEE
				_hausse[i] = 0.0
				# l'endroit où il se pose est compté depuis l'arrivée, pas depuis le corps encore en l'air
				var q: Vector3 = _base("debout")[1][APPUIS[i]]
				_sol[i] = s.vers + Basis(Vector3.UP, s.cap) * Vector3(q.x, 0, q.z)
				_sol[i].y = _haut_sous(_sol[i])
				_sol_cap[i] = s.cap
			_libre[i] = move_toward(_libre[i], 0.0, _dt * 9.0)
		else:
			_libre[i] = move_toward(_libre[i], 1.0, _dt * 9.0)
		if _libre[i] <= 0.0:
			continue
		# la patte se détache du sol peu à peu : elle bascule avec le corps en même temps
		var l := smoothstep(0.0, 1.0, _libre[i])
		var rb := Corps.leve(pente * l)
		if i < 2:
			# pattes avant : repliées, puis tendues vers l'endroit où il va se poser
			var pp := v[cote + Corps.PAUME].lerp(Vector3(0.032 * signe, 0.080, 0.380), tend)
			var mm := v[cote + Corps.MAIN].lerp(Vector3(0, -0.75, 0.65), tend)
			var dd := v[cote + Corps.DOIGT].lerp(Vector3(0, -0.25, 0.95), tend)
			# elles partent chercher l'endroit où il va se poser, sans quitter l'épaule
			var epaule := corps.lieu[17 + 10 * i]
			var bond := (_ou_retomber(i) - epaule).limit_length(0.225)
			v[cote + Corps.PAUME] = (c + r * (pp - c)).lerp(epaule + bond, tend)
			v[cote + Corps.COUDE] = v[cote + Corps.COUDE].lerp(rb * v[cote + Corps.COUDE], tend)
			_dirige(cote + Corps.MAIN, cote + Corps.MAINP, v[cote + Corps.MAIN].lerp(mm, l), rb)
			_dirige(cote + Corps.DOIGT, cote + Corps.DOIGTP, v[cote + Corps.DOIGT].lerp(dd, l), rb)
		else:
			# pattes arrière : tendues derrière, puis ramenées sous le ventre
			var jj := v[cote + Corps.JARRET].lerp(Vector3(0.036 * signe, 0.095, -0.13), rentre)
			var pp := v[cote + Corps.PIED].lerp(Vector3(0.038 * signe, 0.030, -0.05), rentre)
			var oo := v[cote + Corps.ORTEIL].lerp(Vector3(0, -0.35, 0.94), rentre)
			var pied := (v[cote + Corps.JARRET] - v[cote + Corps.PIED]).lerp(jj - pp, l)
			v[cote + Corps.PIED] = c + r * (pp - c)
			v[cote + Corps.JARRET] = v[cote + Corps.PIED] + rb * pied
			_dirige(
				cote + Corps.ORTEIL, cote + Corps.ORTEILP, v[cote + Corps.ORTEIL].lerp(oo, l), rb
			)
	for i in 7:
		v[Corps.QUEUE + i] = (
			Corps.leve(pente * 0.6 * smoothstep(0.0, 0.14, x)) * v[Corps.QUEUE + i]
		)
