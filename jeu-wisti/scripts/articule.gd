class_name Articule
extends RefCounted
## Quand il se laisse rouler d'une position couchée à l'autre, ses pattes ne visent pas un endroit :
## chaque articulation tourne simplement de son pli de départ à son pli d'arrivée, et la patte suit
## le bassin ou l'épaule. Le genou ne peut donc pas faire le tour par derrière. corps.gd relève ce
## qui passerait sous le sol.

const GROUPES := [Corps.PAUME, Corps.COTE + Corps.PAUME, Corps.JARRET, Corps.COTE + Corps.JARRET]
## Dans ces positions-là, ses pattes avant ne tiennent pas au sol non plus.
const DE_TOUT_SON_LONG := ["rond", "ventre", "pacha"]

## L'épaisseur de la patte au genou, au jarret, au pied, aux orteils : plus haut, rien ne touche.
const EPAIS := [0.050, 0.030, 0.022, 0.014]

var actives := [false, false, false, false]
var _essai: Corps  ## pour savoir quels plis demande une posture sans la montrer
var _hier := [[], [], [], []]  ## les plis des deux dernières images
var _avant_hier := [[], [], [], []]
var _arcs := [[], [], [], []]
var _elans := [[], [], [], []]
var _milieux := [[], [], [], []]  ## vers la posture par laquelle il passe
var _bas_de := [[], [], [], []]  ## hauteur de chaque articulation au départ, ou à mi-chemin

var _bas_par := [[], [], [], []]


func _init(s: Skeleton3D) -> void:
	_essai = Corps.new(s)


## Il change de position : d'où part chaque articulation, et jusqu'où elle doit tourner.
func part(corps: Corps, de: String, vers: String, but: Array, dt: float) -> void:
	var roule: bool = de in Allure.ROULES or vers in Allure.ROULES
	var avant: bool = de in DE_TOUT_SON_LONG or vers in DE_TOUT_SON_LONG
	actives = [avant, avant, roule, roule]
	if not roule:
		return
	_regle(corps)
	_essai.calcule(but[0], but[1])
	var par: String = Detour.PAR.get(de + " " + vers, "")
	var passe := [[], [], [], []]
	var fin := [[], [], [], []]
	for k in 4:
		fin[k] = _essai.articulations(k)
	if par != "":
		var p := Allure._base(par)
		_essai.calcule(p[0], p[1])
		for k in 4:
			passe[k] = _essai.articulations(k)
			_bas_par[k] = _essai.hauteurs(k)
	for k in 4:
		if not actives[k]:
			continue
		var ici := corps.articulations(k)
		_arcs[k] = []
		_elans[k] = []
		_milieux[k] = []
		for i in 4:
			var arc := Allure._arc(fin[k][i], ici[i])
			_arcs[k].append(arc)
			var elan := Vector3.ZERO
			if _avant_hier[k].size() == 4:
				elan = -Allure._arc(_hier[k][i], _avant_hier[k][i]) / dt
			_elans[k].append(elan.limit_length(12.0))
			var mi := Vector3.ZERO
			if par != "":
				mi = Allure._arc(Allure._tourne(arc * 0.5) * fin[k][i], passe[k][i])
			_milieux[k].append(mi)
		_bas_de[k] = corps.hauteurs(k)
		if par != "":
			for i in 4:
				_bas_de[k][i] = minf(_bas_de[k][i], _bas_par[k][i])


## À chaque image du passage : les plis de l'instant. gardes : ce qu'il reste du départ, par patte.
func vit(corps: Corps, but: Array, gardes: Array, lance: float, libre: Array) -> void:
	_regle(corps)
	_essai.calcule(but[0], but[1])
	for k in 4:
		if not actives[k] or not libre[k]:
			corps.articule[k] = []
			continue
		var g: float = gardes[k]
		var cloche := Detour._cloche(g)
		var la := _essai.articulations(k)
		var bas := _essai.hauteurs(k)
		var plis := []
		for i in 4:
			var q := Allure._tourne(_milieux[k][i] * cloche)
			q = Allure._tourne(_elans[k][i] * lance) * q * Allure._tourne(_arcs[k][i] * g)
			plis.append((q * la[i]).normalized())
			bas[i] = minf(minf(bas[i], _bas_de[k][i]), EPAIS[i])
		corps.articule[k] = plis
		corps.pas_dessous[k] = bas


## Le corps d'essai, comme neuf : pour calculer une posture sans la montrer.
func essai() -> Corps:
	for k in 2:
		_essai.garde[k] = 0.0
		_essai.souplesse[k] = 0.0
		_essai.poignet[k] = 0.0
		_essai.doigts[k] = 0.0
		_essai.glisse[k] = Vector3.ZERO
	_essai.libres.fill(1.0)
	_essai.vrille = 0.0
	_essai.dessous = 0.0
	_essai.rase = 0.0
	return _essai


func fini(corps: Corps) -> void:
	actives = [false, false, false, false]
	corps.articule = [[], [], [], []]


## Une image de plus : d'où viendra son élan s'il change d'avis.
func note(corps: Corps) -> void:
	for k in 4:
		_avant_hier[k] = _hier[k]
		_hier[k] = corps.articulations(k)


func oublie() -> void:
	_hier = [[], [], [], []]
	_avant_hier = [[], [], [], []]


func _regle(corps: Corps) -> void:
	for quoi: String in ["libres", "garde", "souplesse", "poignet", "doigts", "glisse"]:
		_essai.set(quoi, corps.get(quoi).duplicate())
	_essai.vrille = corps.vrille
	_essai.dessous = corps.dessous
	_essai.vise_haut = corps.vise_haut
