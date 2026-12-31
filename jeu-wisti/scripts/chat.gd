class_name Chat
extends Node3D
## Wisti : apparence, humeur et décisions.

signal content(position: Vector3)

## Chair de chaque posture (atelier/6b_chair.py) : le ventre s'étale, la cuisse se plie.
const FORMES := [
	"assis",
	"couche",
	"ventre",
	"etire",
	"toilette",
	"patte",
	"tapi",
	"frotte",
	"campe",
	"soin",
	"mi_assis",
	"allonge",
	"etale",
	"pacha"
]
const OUVERTE := 14  ## la forme d'après : la mâchoire qui descend
const NUQUE := 15  ## et la suivante : tête levée, la peau de la nuque file jusqu'aux épaules
## Sa voix : de tout petits miaulements, et des roucoulements quand il est content.
## Au repos ; Bibou a les yeux ronds.
const PAUPIERES := {
	wisti = 0.17, bibou = -0.18, roux = 0.12, ecaille = 0.0, gris = 0.10, tigre = -0.16
}
## Les points de sa peau qui touchent le sol quand il roule sur le flanc (os, place dans l'os),
## choisis par atelier/contacts.py : à 1 cm près, le plus bas d'entre eux est le plus bas du corps.
const CONTACTS := [
	["queue1", Vector3(0.0372, 0.0716, -0.0486)],
	["quadriceps.R", Vector3(-0.0425, -0.0535, -0.0560)],
	["aine.L", Vector3(0.0536, 0.0263, 0.0945)],
	["dos2", Vector3(-0.0198, 0.1195, -0.1707)],
	["triceps.L", Vector3(0.0366, -0.0794, -0.0543)],
	["triceps.R", Vector3(-0.0326, -0.0796, -0.0687)],
	["bassin", Vector3(0.0044, -0.0548, -0.0878)],
	["quadriceps.L", Vector3(0.0485, -0.0305, -0.0493)],
	["quadriceps.R", Vector3(-0.0573, -0.0465, -0.0258)],
	["oreille.L", Vector3(0.0145, 0.0539, 0.0048)],
	["quadriceps.R", Vector3(-0.0446, 0.0058, -0.0476)],
	["dos3", Vector3(0.0327, 0.0582, -0.1605)],
	["quadriceps.R", Vector3(-0.0545, -0.0779, -0.0200)],
	["dos1", Vector3(-0.0293, 0.0716, 0.0396)]
]
## Postures où il est par terre : il faut d'abord se relever.
## On n'y passe, et on n'en sort, que couché.
const PAR_COUCHE := ["rond", "ventre", "pain", "allonge", "etale", "pacha"]
const COUCHEES := ["couche", "pain", "rond", "ventre", "allonge", "etale", "pacha"]
const DORMEUSES := ["rond", "etale"]  ## là, il dort pour de bon
## Vitesses en m/s : un chat flâne, marche, trotte, galope.
const FLANE := 0.42
const MARCHE := 0.62
const TROT := 1.25
const COURSE := 2.3

const MONTE := 0.16  ## en roulant, son corps ne se soulève pas plus vite (m/s)

var qui := "wisti"  ## ou « bibou » : à dire avant de le mettre dans la pièce
var modele: Node3D
var squelette: Skeleton3D
var allure: Allure
var lieux: Lieux
var compagnon: Chat  ## l'autre chat de la maison, s'il y en a un
var duo: Duo  ## ce qu'ils font ensemble
var vivant: Vivant
var etat := "assis"
var plaisir := 0.0
var excitation := 0.0
var penombre := 0.56  ## ses pupilles au repos : plus larges dans la maison qu'au grand jour
var affection := 0.0
var camera: Camera3D
var plumeau := Vector3.INF  ## position du jouet, INF si rangé
var automatique := true
var guide: Callable = _choisit  ## qui décide quand il n'a plus de plan : lui, ou la balade
var mois := Croissance.ADULTE  ## son âge
var taille := 1.0  ## 1 : adulte ; un chaton est plus petit (Croissance)
var tete := 1.0  ## et sa tête, à côté du reste, plus grosse
var voix := 1.0  ## plus aiguë
var etage := Lieux.SOL  ## où il est : sol, fauteuil, buffet
var endroit := ""  ## l'endroit où il est venu exprès
var chez := {}  ## celui-là, tel que la pièce est meublée (Coins)
var energie := 0.8
var jeu := Jeu.new(self)  ## comment il joue
var porter := Porter.new(self)  ## dans tes mains
var cascade := Cascade.new(self)  ## quand il tombe, glisse ou culbute
var folie := Folie.new(self)  ## son quart d'heure de folie, et ses ratés
var attention := Attention.new(self)  ## ce qu'il entend, ce qu'il regarde
var humeur := Humeur.new(self)  ## où il en est de sa journée
var ralenti := Ralenti.new(self)  ## sa dernière chute, à revoir
var joie := 0.0  ## 1 : tout ému de te retrouver, le dos rond et le poil dressé
var farces: Farces  ## toutes les autres
var farce := Callable()  ## une bêtise à portée de patte, sur le buffet (Gobelet)
var main_dessus := false  ## une main posée sur lui : il ne s'élance pas

var _robe: Array[ShaderMaterial] = []  ## la peau peinte, puis les mèches du contour
var _oeil: Array[ShaderMaterial] = []
var _maille: MeshInstance3D
var _souples: Array[MeshInstance3D] = []  ## ce que l'on voit de lui et qui change de forme
var _peaux: Array[MeshInstance3D] = []  ## sa peau, de la plus fine à la plus légère
var _poils: Array[MeshInstance3D] = []  ## son poil, de loin puis de près, et la crête
var _palier := 0
var _grand := 3000.0
var _densite := 1.0
var _crete := 0.0
var _corps := PackedVector4Array()  ## tête, cou, poitrine, ventre, bassin : cinq boules (m)
var _poids: Array[float] = []
var _duree := 6.0
var _cligne := 2.0
var _roule := 0.0  ## 1 -> 0 pendant qu'il roule sur le dos ou se remet sur ses pattes
var _souleve := 0.0  ## de combien son corps est soulevé, pendant qu'il roule (m)
var _roule_duree := 1.0
var _fondu := 0.5
var _respire := 0.0
var _pupille := 0.4
var _plan: Array[Dictionary] = [{fais = "reste", dure = 5.0}]  ## ce qu'il a décidé, étape par étape
var _etape := {}
var _t_etape := 0.0
var _dernier := ""
var _cap_couche := 0.0  ## vers où il était tourné avant de se rouler en boule
var _lieu_couche := Vector3.INF  ## et où, avant de glisser contre un coussin
var _en_scene := false
var _loin := 0  ## combien de fois de suite il est parti loin de toi
var _caresse := 0.0
var _depuis_caresse := 99.0
var _main := Vector3.ZERO
var _temps_cajole := 0.0
var _regard_libre := Vector3.INF
var _t_regard := 0.0
var _t := 0.0
var _t_flane := 2.0
var _curieux := Vector3.ZERO  ## ce qui attire son regard en chemin
var _t_curieux := 0.0
var _son: AudioStreamPlayer
var _voix: AudioStreamPlayer
var _bouche: Gueule
var _ouverte := -1.0  ## la forme de la mâchoire, déjà donnée à la peau
var _levee := -1.0  ## la forme de la nuque, de même
var _t_voix := 14.0  ## avant son prochain miaulement
var _dernier_cri := ""
var _attendu := false  ## tu viens de revenir : il va venir te voir
var _emoi := 0.0
var _t_emoi := 0.0


## memes : les lieux qu'il partage avec l'autre.
func _init(memes: Lieux = null) -> void:
	lieux = memes if memes else Lieux.new()


func _ready() -> void:
	add_to_group("chats")
	modele = load("res://modeles/chat.scn").instantiate()
	add_child(modele)
	squelette = modele.find_children("*", "Skeleton3D", true, false)[0]
	allure = Allure.new(squelette)
	allure.hauteur = func(q: Vector3) -> float: return Lieux.hauteur(etage, q)
	allure.pose_net("assis", position, rotation.y)
	vivant = Vivant.new()
	vivant.solide = allure.solide
	squelette.add_child(vivant)
	Robe.habille(self)
	_son = AudioStreamPlayer.new()
	Voix.ronron(_son, qui)
	add_child(_son)
	_son.play()
	_voix = AudioStreamPlayer.new()
	_voix.volume_db = -7.0
	add_child(_voix)
	_bouche = Gueule.new(squelette)
	squelette.add_child(_bouche)
	_applique()
	# la forme de départ, sur la peau comme sur les poils
	_poids.resize(FORMES.size())
	_poids[0] = 1.0
	for m in _souples:
		for k in FORMES.size():
			m.set_blend_shape_value(k, _poids[k])


## Change de posture ; fondu négatif : tout de suite.
func va(nom: String, fondu := -1.0) -> void:
	var garde := Vector3.INF  # hors d'un somme, il n'a nulle part où revenir
	if fondu <= 0.0:
		allure.pose_net(nom, position, rotation.y)
	elif nom != etat:
		if etat in Allure.ROULES or nom in Allure.ROULES:
			_roule = 1.0
			_roule_duree = fondu
		allure.change(nom, fondu)
		if nom == "rond" or (nom == "pacha" and endroit == "coussin"):
			_cap_couche = rotation.y
			garde = position
			if nom == "pacha":  # il se laisse aller contre le coussin
				allure.pivote(chez.cap, chez.contre)
			else:  # en boule, il montre son visage, et se cale au creux du fauteuil
				allure.solide.enroule(self)
		elif nom == "couche" and etat in ["rond", "pacha"] and _lieu_couche.is_finite():
			allure.solide.deroule(self, _cap_couche, _lieu_couche)
		_lieu_couche = garde
	_fondu = maxf(fondu, 0.0)
	etat = nom


## Le pose quelque part, sans bouger.
func place(ou: Vector3, cap: float) -> void:
	position = ou
	rotation.y = cap
	allure.pose_net(etat, ou, cap)


func _applique() -> void:
	position = allure.place
	rotation.y = allure.cap


func _process(delta: float) -> void:
	_t += delta
	if duo:
		Lieux.voisins = duo.gene_pour(self)
	if ralenti.actif:
		ralenti.maj(delta)
		_applique()
		_chair()
		_visage(delta)
		return
	_depuis_caresse += delta
	if _depuis_caresse > 0.25:
		_caresse = move_toward(_caresse, 0.0, delta * 1.6)
		plaisir = move_toward(plaisir, 0.0, delta * 0.045)
		_temps_cajole = move_toward(_temps_cajole, 0.0, delta * 0.7)
	excitation = move_toward(excitation, 0.0, delta * 0.05)
	# le poil se dresse vite, et ne se recouche que peu à peu
	_t_emoi -= delta
	var emu := _emoi if _t_emoi > 0.0 else 0.0
	joie = move_toward(joie, emu, delta * (0.9 if emu > joie else 0.18))
	allure.dos_rond = smoothstep(0.0, 1.0, joie)
	porter.maj(delta)
	folie.maj(delta)
	cascade.maj(delta)
	humeur.maj(delta)
	_range_la_scene()
	if automatique and not porter.actif and not cascade.actif():
		_decide(delta)
	allure.perche = etage != Lieux.SOL
	allure.solide.entre(etage)
	allure.solide.present = visible and not (porter.actif or ralenti.actif)
	allure.solide.autre = compagnon.allure.solide if compagnon else null
	allure.solide.melee = _en_scene or (compagnon != null and compagnon._en_scene)
	var rampe: float = 1.0 if _etape.has("rampe") else jeu.rampe
	allure.affut = move_toward(allure.affut, rampe, delta * 2.2)
	# petit, il fait tout plus vite : c'est ce qui rend ses sauts et ses chutes justes
	allure.maj(delta / sqrt(taille))
	ralenti.note(delta)
	_applique()
	_chair()
	_au_sol(delta)
	_parle(delta)
	_visage(delta)
	var force := _caresse
	for m in _robe:
		m.set_shader_parameter("main_caresse", Vector4(_main.x, _main.y, _main.z, force))
	if _son.stream:
		_son.volume_db = lerpf(
			_son.volume_db, linear_to_db(clampf(plaisir * 1.1, 0.001, 0.9)), 1.0 - exp(-delta * 2.0)
		)


## Quand il roule, c'est ce qui touche le tapis qui le porte : le corps se soulève d'autant.
func _au_sol(delta: float) -> void:
	if _roule <= 0.0 and _souleve <= 0.0:
		return
	_roule = maxf(0.0, _roule - delta / _roule_duree)
	modele.position.y = 0.0
	var bas := INF
	for p: Array in CONTACTS:
		var os := squelette.get_bone_global_pose(squelette.find_bone(p[0]))
		bas = minf(bas, (squelette.global_transform * (os * p[1])).y)
	# les poils s'écrasent un peu : il ne monte qu'au-delà, et sans à-coup
	var creux := maxf(0.0, (global_position.y - bas) / taille - 0.006)
	# à plat ventre, il s'enfonce un peu dans le tapis : cela part et revient en douceur
	var pris := smoothstep(0.0, 0.25, _roule) * smoothstep(1.0, 0.85, _roule)
	var veut := creux * creux / (creux + 0.004) * pris
	# un coude qui passe dessous un instant ne soulève pas tout son corps d'un coup
	var doux := lerpf(_souleve, veut, 1.0 - exp(-delta * 16.0))
	_souleve = move_toward(_souleve, doux, delta * MONTE)
	if _roule <= 0.0 and _souleve < 0.0004:
		_souleve = 0.0
	modele.position.y = _souleve


## La forme de la peau suit la posture : ventre qui s'étale, cuisse qui se plie.
func _chair() -> void:
	var chair := ralenti.chair() if ralenti.actif else allure.chair()
	for i in FORMES.size():
		var but := snappedf(chair[i], 0.004)
		if _poids[i] != but:
			_poids[i] = but
			for m in _souples:
				m.set_blend_shape_value(i, but)
	var cou := (_tour("dos4").inverse() * _tour("cou2")).z
	var leve := snappedf(smoothstep(0.37, 0.77, cou.y), 0.004)
	if leve != _levee:
		_levee = leve
		for m in _souples:
			m.set_blend_shape_value(NUQUE, leve)
	var g := snappedf(allure.gestes.gueule, 0.01)
	if g != _ouverte:
		_ouverte = g
		for m in _souples:
			m.set_blend_shape_value(OUVERTE, g)
		_robe[0].set_shader_parameter("gueule", g)
	_bouche.regle(g, allure.gestes.langue, allure.gestes.courbe)


# ---------------------------------------------------------------- voix


## Un petit miaulement, très court ; la bouche s'ouvre avec le son.
func miaule(doux := false) -> void:
	if _voix.playing or etat in ["toilette", "soin", "saut", "rond", "etale"]:
		return
	var c := Voix.cris(qui, doux)
	var choix: Array = c.choix.filter(func(n: String) -> bool: return n != _dernier_cri)
	_dernier_cri = choix.pick_random()
	_voix.stream = Voix.son(_dernier_cri)
	_voix.pitch_scale = randf_range(0.96, 1.07) * c.timbre * voix
	_voix.play()
	# il roucoule la bouche fermée
	if not doux:
		allure.gestes.miaule(_voix.stream.get_length() / _voix.pitch_scale)
	_t_voix = randf_range(28.0, 65.0)
	Attention.bruit(position, 0.25 if doux else 0.6, "voix", self)


## De temps en temps, assis devant toi, il te réclame quelque chose.
func _parle(delta: float) -> void:
	_t_voix -= delta
	if _t_voix > 0.0 or _joue() or _caresse > 0.1:
		return
	if etat in ["assis", "debout", "campe"] and etage == Lieux.SOL and allure.progres >= 1.0:
		miaule(randf() < 0.25)
	else:
		_t_voix = 3.0


# ---------------------------------------------------------------- décisions


func _joue() -> bool:
	return plumeau != Vector3.INF


## Une scène à deux s'arrête, ou on l'interrompt : ses pattes et sa tête reviennent à lui.
func _range_la_scene() -> void:
	var y_est: bool = _etape.get("fais", "") == "scene"
	if _en_scene and not y_est:
		allure.prise.lache()
		allure.prise.penche = 0.0
		allure.prise.pedale = 0.0
		allure.gestes.serre = 0.0
	_en_scene = y_est


func occupe() -> bool:
	return not _plan.is_empty() or not _etape.is_empty()


func _va_sauter() -> bool:
	return (
		_plan.any(func(e: Dictionary) -> bool: return e.fais == "saute")
		or _etape.get("fais", "") == "saute"
	)


func oublie() -> void:
	_plan.clear()
	_etape = {}


## Il suit son plan, étape par étape ; quand il a fini, il en trouve un autre.
func _decide(delta: float) -> void:
	var bouge := allure.vitesse > 0.1
	energie = clampf(energie + delta * (-0.010 - 0.03 * allure.vitesse if bouge else 0.0), 0.0, 1.0)
	if etat in ["rond", "pain", "etale", "pacha"]:
		energie = minf(1.0, energie + delta * 0.03)
	if _joue() and allure.saut > 0.0:
		jeu.en_vol(delta)
	elif not _joue() and jeu.fait != "" and allure.saut <= 0.0:
		jeu.arrete()
	if _joue() and allure.saut <= 0.0:
		if etage != Lieux.SOL:
			if not occupe() or (etage == Lieux.CARTON and not _va_sauter()):
				_descend()
		else:
			if _etape.get("fais", "") != "saute":
				oublie()
				jeu.joue(delta)
				return
	elif _attendu and allure.saut <= 0.0:
		_accueille()
	elif _caresse > 0.3 and allure.saut <= 0.0 and etage == Lieux.SOL and etat != "mange":
		_cajole()
		return
	if not _etape.has("fais"):
		if _plan.is_empty():
			guide.call()
		_etape = _plan.pop_front()
		_t_etape = 0.0
		_commence()
	_t_etape += delta
	if not _etape.has("fais") or _poursuit(delta):  # rien : on vient de le déranger
		_etape = {}


## Caressé, il reste avec toi, puis il se couche et montre son ventre.
func _cajole() -> void:
	oublie()
	allure.stoppe()
	_duree = 2.5
	if etat in ["marche", "renifle", "gratte", "tapi", "mange"]:
		if allure.vitesse < 0.05:
			va("campe", 0.7)
	elif etat in ["debout", "campe"] and _temps_cajole > 3.0:
		va("assis", 1.3)
	elif etat in ["assis", "debout", "campe"] and _temps_cajole > 5.0:
		va("couche", 1.3)
		_temps_cajole = 1.5
	elif etat in ["rond", "pain", "etale"] and _temps_cajole > 3.0:
		va("couche", 1.2)
	elif etat == "allonge" and _temps_cajole > 9.0:
		va("couche", 1.2)
	elif etat == "couche" and _temps_cajole > 10.0:
		va("ventre", 1.2)
		_temps_cajole = 4.0
	_plan = [{fais = "reste", dure = randf_range(5.0, 8.0)}]


func _choisit() -> void:
	# de temps en temps, il s'ébroue avant de passer à autre chose
	if etat in ["debout", "campe"] and randf() < 0.12:
		allure.gestes.fait("ebroue", 0.7)
	# il ne quitte pas une position confortable d'un bond
	if etat == "ventre":
		_plan = [Envies.pose("couche", 1.2, randf_range(4, 8))]
		return
	_plan = humeur.ici()
	if not _plan.is_empty():
		return
	if etat in COUCHEES:
		_plan.append_array(Envies.se_leve(self))
	var envies := Envies.gouts(self)
	Heure.penche(envies)
	if farces:
		farces.tente(self, envies)
	if duo:
		duo.copains.penche(self, envies)
	humeur.penche(envies)
	envies.erase(_dernier)
	var choix := Humeur.tire(envies)
	if choix == "":
		choix = "toi"
	_loin = 0 if choix in ["toi", "toilette", "soleil", "tapis"] else _loin + 1
	_entreprend(choix, FLANE if randf() < 0.4 else MARCHE)


## Il abandonne ce qu'il faisait et part vers un de ses endroits.
func va_vers(quoi: String, vitesse := MARCHE) -> void:
	oublie()
	if etat in PAR_COUCHE:
		_plan.append(Envies.pose("couche", 1.2, 0.3))
	_entreprend(quoi, vitesse)


func _entreprend(quoi: String, vitesse: float) -> void:
	_dernier = quoi
	match quoi:
		"toilette":
			_plan.append(Envies.pose("assis", 1.3, 0.8))
			_plan.append_array(Envies.toilette())
		"folie":
			folie.commence()
		"toi":
			_plan.append_array(Envies.vers_toi(self, vitesse))
		_ when farces and farces.sait(quoi):
			_plan.append_array(farces.plan(self, quoi, vitesse))
		_ when duo and duo.copains.sait(quoi):
			_plan.append_array(duo.copains.plan(self, quoi, vitesse))
		_:
			_plan.append_array(Envies.vers(self, quoi, vitesse))


static func _cap(de: Vector3, vers: Vector3) -> float:
	return atan2(vers.x - de.x, vers.z - de.z)


func _descend() -> void:
	oublie()
	if etat in PAR_COUCHE:
		_plan.append(Envies.pose("couche", 1.0, 0.1))
	_plan.append_array(Envies.descend(etage))


## Tu l'appelles : tu as touché le sol ou un meuble.
func appelle(ou: int, point: Vector3) -> void:
	if allure.saut > 0.0 or _joue() or cascade.actif():
		return
	oublie()
	energie = maxf(energie, 0.6)
	humeur.pour_toi()
	_dernier = ""
	if _t_voix < 45.0 and randf() < 0.6:  # il répond quand on l'appelle
		miaule(randf() < 0.5)
	if ou == etage and ou != Lieux.SOL:
		return
	if etage != Lieux.SOL and Lieux.montee(ou, etage).size() != 1:
		_descend()
	if ou == Lieux.SOL:
		var p := lieux.accessible(point)
		var vite := TROT if p.distance_to(position) > 1.3 else 0.75
		_plan.append({fais = "va", vers = p, allure = vite, cap = "toi", queue = 1.0})
		_plan.append(Envies.pose("assis", 1.3, randf_range(7, 11)))
	else:
		_plan.append_array(Envies.vers(self, Lieux.nom_de(ou), 0.8, Lieux.la_haut(ou)))


## On lui a servi quelque chose. dure : ce qu'il lui faut pour finir ; 0 s'il n'a pas faim.
func va_manger(ou: Vector3, cap: float, quoi: String, dure: float) -> void:
	if _joue() or _attendu or cascade.actif():
		return
	oublie()
	if etage != Lieux.SOL:
		_descend()
	allure.gestes.boit = quoi == "eau"
	_plan.append_array(Envies.mange(self, ou, cap, quoi, dure))


func va_au_bol() -> bool:
	return _etape.has("bol") or _plan.any(func(e: Dictionary) -> bool: return e.has("bol"))


func mange() -> bool:
	return etat == "mange" and _etape.has("repas") and allure.progres >= 1.0


func a_fini() -> void:
	if _etape.has("repas"):
		_etape.dure = 0.0


## Tu reviens après un moment : il ne t'a pas vu depuis longtemps, et il est tout content.
## ouverture : le jeu s'ouvre, il regardait par la fenêtre.
func retrouve(ouverture := false) -> void:
	if ouverture:
		oublie()
		etat = "assis"
		etage = Lieux.SOL
		var l := Lieux.endroit("fenetre")
		if l.is_empty() or l.etage != Lieux.SOL:
			place(Lieux.centre(), 0.3)
		else:
			place(l.ou, l.cap)
	_attendu = true


func _accueille() -> void:
	_attendu = false
	oublie()
	if etage != Lieux.SOL:
		_descend()
	energie = maxf(energie, 0.75)
	humeur.pour_toi()
	endroit = ""
	_dernier = "toi"
	_regard_libre = Vector3.INF
	_t_regard = 6.0
	_plan.append_array(Envies.retrouvailles(self))


# ---------------------------------------------------------------- actions


func _commence() -> void:
	var nom: String = _etape.get("nom", "")
	if _etape.get("ebroue", false):
		allure.gestes.fait("ebroue", 0.7)
	if etat in PAR_COUCHE and nom not in ["couche", etat] and _etape.fais != "reste":
		_plan.push_front(_etape)
		_etape = Envies.pose("couche", 1.1 if etat == "pain" else 1.3, 0.2)
	elif nom in PAR_COUCHE and etat not in ["couche", nom]:
		_plan.push_front(_etape)
		_etape = Envies.pose("couche", 1.3, 0.6)
	elif (
		_etape.fais == "va"
		and etage != Lieux.SOL
		and _etape.vers.y < 0.005
		and not _etape.has("descend")
	):
		# il descend d'abord, si c'est ailleurs
		var suite := _plan.duplicate()
		suite.push_front(_etape)
		_descend()
		_plan.append_array(suite)
		_etape = {fais = "reste", dure = 0.0}
	if _etape.has("emoi"):
		_emoi = _etape.emoi
		_t_emoi = _etape.get("dure", 12.0) + 1.0
	allure.prise.fretille = 0.0
	if _etape.has("ratages"):
		folie.commence(_etape.ratages, _etape.cause)
	if _etape.has("voix"):
		miaule(_etape.voix == "douce")
	if _etape.fais == "pose":
		if allure.solide.se_place(self):
			return
		allure.stoppe()
		_etape.attend = true
		_prend_la_pose()


## S'il marchait encore, il finit d'abord son pas.
func _prend_la_pose() -> void:
	if etat == "marche" and allure.vitesse > 0.10:
		_t_etape = 0.0
		return
	_etape.erase("attend")
	allure.solide.ajuste(self)
	va(_etape.nom, _etape.fondu)
	if _etape.has("geste"):
		allure.gestes.prevu = _etape.geste


## Continue l'étape en cours ; vrai quand elle est finie.
# gdlint: disable=max-returns
func _poursuit(delta: float) -> bool:
	match _etape.fais:
		"reste":
			return _t_etape > _etape.dure
		"pose":
			if _etape.has("attend"):
				_prend_la_pose()
				return false
			if _etape.has("la"):
				allure.s_ajuste(_etape.la, _etape.cap, delta)
			if _etape.has("fretille"):  # à l'affût, il tortille des fesses juste avant de bondir
				var reste: float = _etape.fondu + _etape.dure - _t_etape
				allure.prise.fretille = 1.0 - smoothstep(0.4, 0.6, reste)
			return allure.progres >= 1.0 and _t_etape > _etape.fondu + _etape.dure
		"tourne", "va":
			return _chemine(delta)
		"queue":
			return folie.chasse_sa_queue(_etape, delta)
		"farce", "scene":
			var de: Callable = _etape.get("de", farce)
			return not de.is_valid() or de.call(delta)
		"saute":
			if not _etape.has("parti"):
				if main_dessus or (duo and not duo.peut_sauter(self)):
					return false
				_etape.parti = true
				allure.solide.retombe(self)
				_regard_libre = _etape.vers + Vector3(0, 0.1, 0)
				_t_regard = 1.2
				etat = "saut"
				endroit = _etape.get("lieu", "")
				chez = _etape.get("chez", {})
				var cap: float = _etape.get("cap", _cap(position, _etape.vers))
				allure.saute(_etape.vers, cap, _etape.get("vite", false), _etape.get("sommet", 0.0))
				if _etape.has("sommet"):  # par-dessus un bord : il s'allonge au lieu de se dresser
					allure._saut.pente = 26.0
				return false
			# en l'air, il change d'étage
			if allure.saut > 0.0:
				if allure.decolle():
					etage = _etape.etage
				return false
			etat = "debout"
			return true
	return true


## Il regarde d'abord où il va, se lève, y va, puis se tourne comme il faut.
func _chemine(_delta: float) -> bool:
	if not _etape.has("parti"):
		if duo and not duo.peut_aller(self):
			return false
		if _etape.fais == "va":
			if allure.solide.prevoit(self):
				return false  # et le chemin, à l'image d'après : chaque calcul la sienne
			_regard_libre = _etape.vers + Vector3(0, 0.12, 0)
			_t_regard = 0.8
		var presse: float = 0.0 if etat in ["marche", "debout", "campe"] else 0.35
		if etat == "assis" and _etape.has("vers"):  # il se lèche les babines, puis il y va
			presse = _etape.get_or_add("avant", 0.8 if randf() < 0.5 else 0.35)
			if presse > 0.5 and not allure.gestes.occupe() and _t_etape < 0.1:
				allure.gestes.fait("babines", 0.75)
		if _t_etape < presse or not Lieux.mon_tour(_etape):
			return false
		_etape.parti = true
		etage = _etape.get("monte", etage)  # le bord d'un panier : il l'enjambe en marchant
		endroit = ""
		var fin := INF
		if _etape.has("cap"):
			fin = (
				_vers_camera(_etape.get("vers", position))
				if _etape.cap is String
				else float(_etape.cap)
			)
		allure.tout_droit = _devant_libre(_etape.get("vers", position))
		if etat != "marche":
			var calme: float = 1.0 if _etape.get("allure", 0.4) < 1.0 else 0.75
			va(
				"marche",
				(
					calme
					* (
						1.25
						if etat in COUCHEES
						else (0.95 if etat not in ["debout", "campe"] else 0.45)
					)
				)
			)
		allure.queue_haute = _etape.get("queue", 0.0)
		_etape.fin = fin
		_prend_le_chemin()
		if _etape.get("allure", 0.0) > 1.6:
			excitation = 1.0
		return false
	if allure.renonce() or (_etape.get("perdu", false) and not allure.en_route()):
		# il ne passera pas par là : tant pis, il pense à autre chose ; tout près, il s'installe ici
		if allure.y_est_presque() and not _plan.is_empty():
			if etage != Lieux.SOL or (_plan[0].fais == "pose" and not _plan[0].has("la")):
				allure.stoppe()
				_y_est()
				return true
		if _etape.has("monte") and Lieux.meubles(Vector2(position.x, position.z)) > 0.0:
			etage = Lieux.SOL
		allure.stoppe()
		if _etape.has("emoi"):  # trop content de te voir : il te fait la fête là où il est
			return true
		oublie()
		if etage == Lieux.SOL:  # il s'assoit, l'air de rien, et réfléchit
			_plan = [Envies.pose("assis", 1.0, randf_range(1.5, 4.0))]
		_t_etape = 0.0
		return true
	if _etape.fais == "tourne" and allure.contrarie():
		while not _plan.is_empty() and _plan[0].fais == "tourne":  # pas la place de tourner en rond
			_plan.pop_front()
			allure.stoppe()
	if allure.en_route():
		_flane(_delta)
		return false
	if _etape.has("descend"):
		etage = Lieux.SOL
	_y_est()
	if not _plan.is_empty() and _plan[0].fais != "va":
		allure.queue_haute = 0.0
	return true


func _y_est() -> void:
	if _etape.has("lieu"):
		endroit = _etape.lieu
		chez = _etape.get("chez", {})


## Le chemin part de là où il se retrouve : en se levant, il a déjà avancé d'une longueur de patte.
func _prend_le_chemin() -> void:
	var trajet := PackedVector3Array()
	if _etape.fais == "va":
		trajet = (
			lieux.courbe(allure.place, allure.cap, _etape.vers, _etape.fin)
			if etage == Lieux.SOL
			else PackedVector3Array([_etape.vers])
		)
		var fin := (trajet[-1] - _etape.vers as Vector3) * Vector3(1, 0, 1)
		_etape.perdu = etage == Lieux.SOL and fin.length() > 0.35
	allure.suit(trajet, _etape.get("allure", 0.4), _etape.fin)


## L'autre chat est sur son chemin : il en cherche un autre.
func contourne() -> void:
	if _etape.get("fais", "") == "va" and _etape.has("fin") and allure.en_route():
		_prend_le_chemin()


## Ce point est plutôt devant lui, et rien ne gêne ses premiers pas.
func _devant_libre(vers: Vector3) -> bool:
	if etage != Lieux.SOL or position.distance_to(vers) < 0.5:
		return false
	var nez := position + global_basis.z * 0.42
	return (
		absf(angle_difference(rotation.y, _cap(position, vers))) < 1.1
		and Lieux.air(Vector2(nez.x, nez.z)) > 0.16
	)


## Un chat ne va presque jamais tout droit d'une traite : il jette un œil de côté, et parfois il
## s'arrête net, une patte en l'air, pour écouter, puis il repart.
func _flane(delta: float) -> void:
	if _etape.get("allure", 0.4) > 0.8 or etage != Lieux.SOL or allure.en_halte():
		return
	_t_flane -= delta
	if _t_flane > 0.0:
		return
	_t_flane = randf_range(1.6, 4.2)
	var cote := global_basis.x * randf_range(0.5, 1.1) * (1.0 if randf() < 0.5 else -1.0)
	_curieux = global_position + global_basis.z * 0.9 + cote + Vector3(0, randf_range(0.0, 0.5), 0)
	_t_curieux = randf_range(0.6, 1.1)
	if randf() < 0.38 and allure.reste() > 0.55 and allure.vitesse > 0.25:
		var dure := randf_range(0.9, 2.2)
		_t_curieux = dure
		allure.halte(dure, randf() < 0.65)


## De face, un peu de trois quarts.
func _vers_camera(de: Vector3) -> float:
	if camera == null:
		return 0.3
	return _cap(de, camera.global_position) + 0.25


## Un bond de chasse : il retombe les pattes sur sa proie. sommet : pour attraper en l'air (m).
func bondit(vers: Vector3, cap: float, sommet := 0.0) -> void:
	etat = "saut"
	_etape = {fais = "saute", vers = vers, etage = Lieux.SOL, vite = true, parti = true}
	allure.saute(vers, cap, true, sommet)


# ---------------------------------------------------------------- expression


func _visage(delta: float) -> void:
	vivant.traine = allure.rotation
	attention.maj(delta)
	vivant.agitation = lerpf(
		vivant.agitation, clampf(excitation, 0.0, 1.0), 1.0 - exp(-delta * 3.0)
	)
	vivant.ronron = plaisir
	vivant.oreilles_arriere = lerpf(
		vivant.oreilles_arriere, maxf(_caresse * 0.45, attention.arriere), 1.0 - exp(-delta * 5.0)
	)
	# yeux mi-clos de bonheur
	var ferme := (
		lerpf(
			PAUPIERES[qui], -0.34, maxf(smoothstep(0.1, 0.6, excitation), 0.55 * vivant.attention)
		)
		+ 0.52 * smoothstep(0.15, 0.8, plaisir) * smoothstep(0.0, 0.5, _caresse + plaisir * 0.6)
	)
	if etat in DORMEUSES:
		ferme = 0.96 - maxf(attention.ouvre, 0.12 * allure.gestes.songe * absf(sin(_t * 21.0)))
	elif etat == "pain":
		ferme = maxf(ferme, 0.50 + 0.25 * sin(_t * 0.3))
	elif etat in ["etire", "gratte", "mange"]:
		ferme = 0.4
	elif etat in ["couche", "allonge", "pacha"] and _caresse < 0.1:
		ferme = 0.18 + 0.12 * sin(_t * 0.4)
	if _joue():
		ferme = -0.34
	ferme = maxf(ferme, allure.gestes.yeux)
	vivant.couchee = allure.gestes.oreille
	vivant.claque = allure.gestes.ebroue
	vivant.songe = allure.gestes.songe
	vivant.paupieres = lerpf(
		vivant.paupieres, ferme, 1.0 - exp(-delta * (9.0 if allure.gestes.yeux > 0.1 else 3.5))
	)
	_cligne -= delta
	if _cligne < 0.0:
		_cligne = randf_range(2.2, 6.5)
	vivant.clin = smoothstep(0.0, 1.0, maxf(0.0, 1.0 - absf(_cligne - 0.12) / 0.12))
	# pupilles : larges dans la pénombre, toutes rondes quand il joue
	var pu := (
		lerpf(penombre, 0.94, clampf(excitation, 0, 1)) + 0.12 * plaisir + 0.03 * sin(_t * 1.7)
	)
	_pupille = lerpf(_pupille, clampf(pu, 0.0, 1.0), 1.0 - exp(-delta * 4.0))
	for o in _oeil:
		var k := int(o.get_shader_parameter("tache"))
		o.set_shader_parameter("pupille", _pupille)
		o.set_shader_parameter("axe", vivant.axes[k])
		o.set_shader_parameter("dessus", vivant.dessus[k])
		o.set_shader_parameter("angle", vivant.angles[k])
		o.set_shader_parameter("ferme", vivant.ferme(k))
	_respire += (
		delta * lerpf(1.5 if etat in DORMEUSES else 2.1, 4.2, maxf(excitation * 0.6, allure.effort))
	)
	var souffle := sin(_respire) * 0.0016
	var crane := visage() + Vector3(0, 0.005, -0.01) * taille
	var tete := Vector4(crane.x, crane.y, crane.z, 0.056 * taille)
	var genoux := (_os("jambe.L") + _os("jambe.R")) * 0.5
	var talons := (_os("meta.L") + _os("meta.R")) * 0.5
	var cuisses := Vector4(
		genoux.x, genoux.y, genoux.z, _poids[0] + _poids[4] + _poids[5] + _poids[7]
	)
	# le pli sous la queue : juste derrière et sous son premier anneau
	var croupe := squelette.global_transform.basis * Vector3(0, -0.018, -0.006)
	var pli := _os("queue1").lerp(_os("queue2"), 0.4) + croupe
	var soleil := Lumieres.au_soleil(crane)
	# ce qui, de lui-même, peut lui cacher une fenêtre
	_corps = PackedVector4Array([Vector4(crane.x, crane.y, crane.z, 0.045 * taille)])
	var boules := [
		["cou1", "cou2", 0.045],
		["dos4", "dos4", 0.062],
		["dos2", "dos3", 0.07],
		["dos1", "bassin", 0.07]
	]
	for c: Array in boules:
		var p := _os(c[0]).lerp(_os(c[1]), 0.5)
		_corps.append(Vector4(p.x, p.y, p.z, c[2] * taille))
	_crete = joie
	_robe[1].set_shader_parameter("crete", joie)
	for m in _robe:
		m.set_shader_parameter("soleil_tete", soleil)
		m.set_shader_parameter("souffle", souffle)
		m.set_shader_parameter("ballant", allure.ballant())
		m.set_shader_parameter("queue_monde", pli)
		m.set_shader_parameter("tete_monde", tete)
		m.set_shader_parameter("corps", _corps)
		m.set_shader_parameter("creux_haut", cuisses)
		m.set_shader_parameter("creux_bas", talons)
	Robe.ombre_le_poitrail(self)


# ---------------------------------------------------------------- caresses


## De combien un os a tourné depuis le repos.
func _tour(nom: String) -> Basis:
	var i := squelette.find_bone(nom)
	var repos := squelette.get_bone_global_rest(i).basis
	return squelette.get_bone_global_pose(i).basis * repos.inverse()


func _os(nom: String) -> Vector3:
	return (
		squelette.global_transform * squelette.get_bone_global_pose(squelette.find_bone(nom)).origin
	)


## Un point accroché à un os, décalé dans le repère de la posture debout.
func _pres(nom: String, ecart: Vector3) -> Vector3:
	var i := squelette.find_bone(nom)
	var pose := squelette.get_bone_global_pose(i)
	var tourne := pose.basis * squelette.get_bone_global_rest(i).basis.inverse()
	return squelette.global_transform * (pose.origin + tourne * ecart)


func croupe() -> Vector3:
	return _os("bassin")


func visage() -> Vector3:
	return _os("tete") + Vector3(0, 0.0, 0.03) * taille


## Cherche où le doigt touche Wisti. Renvoie {} ou {zone, point}.
func touche(origine: Vector3, dir: Vector3) -> Dictionary:
	return Toucher.touche(self, origine, dir)


func caresse(zone: String, point: Vector3, mouvement: Vector3, delta: float) -> void:
	_main = point
	_depuis_caresse = 0.0
	var vitesse := mouvement.length() / maxf(delta, 0.001)
	_caresse = move_toward(_caresse, 1.0, delta * 5.0)
	if mouvement.length() > 0.0004:
		for m in _robe:
			m.set_shader_parameter("sens_caresse", mouvement.normalized() * 0.9)
	var aime: float = {
		tete = 1.0,
		menton = 1.25,
		oreille = 0.9,
		cou = 1.0,
		corps = 0.8,
		ventre = 0.9,
		queue = 0.15,
		patte = 0.3
	}[zone]
	var rythme := smoothstep(0.01, 0.10, vitesse) * (1.0 - 0.6 * smoothstep(0.9, 2.0, vitesse))
	plaisir = clampf(plaisir + aime * rythme * delta * 0.42, 0.0, 1.0)
	affection = minf(affection + aime * rythme * delta * 0.4, 100.0)
	_temps_cajole += delta * rythme * aime
	excitation = move_toward(excitation, 0.0, delta * 0.2)
	if plaisir > 0.35 and randf() < delta * 1.5 * plaisir:
		content.emit(point)
	# la tête vient appuyer contre la main
	if zone in ["tete", "menton", "oreille", "cou"]:
		var local := squelette.global_transform.affine_inverse().basis * (point - _os("tete"))
		var but := Vector2(
			clampf(local.x * 5.0, -0.35, 0.35),
			0.22 if zone == "menton" else clampf(0.10 + local.y, 0.0, 0.25)
		)
		vivant.pousse = vivant.pousse.lerp(but, 1.0 - exp(-delta * 4.0))


func relache(delta: float) -> void:
	vivant.pousse = vivant.pousse.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.5))
