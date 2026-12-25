class_name Detour
extends RefCounted
## Entre deux postures, il passe parfois par une troisième : pour se mettre sur le dos, il bascule
## d'abord sur le flanc, les pattes détendues ; pour les replier sous lui, il les soulève d'abord.
## Le mouvement ne s'y arrête pas.

const PAR := {
	"couche ventre": "flanc",
	"ventre couche": "flanc",
	"couche pain": "replie",
	"pain couche": "replie",
	"couche pacha": "bascule",
	"pacha couche": "bascule",
}

var _f := PackedFloat32Array()
var _v := PackedVector3Array()
var _virages: Array[Vector3] = []
var _queue := PackedVector3Array()


## Ce qui sépare la posture du milieu du chemin direct ; null s'il n'y a pas de détour.
static func entre(
	avant: String,
	apres: String,
	sorti: Array,
	but: Array,
) -> Detour:
	var nom: String = PAR.get(avant + " " + apres, "")
	if nom == "":
		return null
	var d := Detour.new()
	var par := Allure._base(nom)
	var glisse := Vector3(0, 0, but[1][Corps.BP].z - par[1][Corps.BP].z)
	for i in Corps.NF:
		d._f.append(par[0][i] - 0.5 * (sorti[0][i] + but[0][i]))
	for i in Corps.NV:
		var ecart: Vector3 = par[1][i] - 0.5 * (sorti[1][i] + but[1][i])
		d._v.append(ecart + (glisse if i in Allure.LIEUX else Vector3.ZERO))
	for p: Array in Allure.PAIRES:
		var la := Allure._oriente(but[1][p[0]], but[1][p[1]])
		var arc := Allure._arc(la, Allure._oriente(sorti[1][p[0]], sorti[1][p[1]]))
		var mi := Allure._tourne(arc * 0.5) * la
		d._virages.append(Allure._arc(mi, Allure._oriente(par[1][p[0]], par[1][p[1]])))
	var plis := Allure._plis(par[1])
	var ici := Allure._plis(sorti[1])
	var fin := Allure._plis(but[1])
	for i in 7:
		d._queue.append(plis[i] - 0.5 * (ici[i] + fin[i]))
	return d


## garde : ce qu'il reste de la posture de départ. Au milieu du passage, il est tout à fait sur le
## flanc ; au départ et à l'arrivée, il n'en reste rien.
static func _cloche(garde: float) -> float:
	var x := 4.0 * garde * (1.0 - garde)
	return x * x * (3.0 - 2.0 * x)


func nombre(i: int, garde: float) -> float:
	return _f[i] * _cloche(garde)


func vecteur(i: int, garde: float) -> Vector3:
	return _v[i] * _cloche(garde)


func virage(i: int, garde: float) -> Quaternion:
	return Allure._tourne(_virages[i] * _cloche(garde))


func queue(i: int, garde: float) -> Vector3:
	return _queue[i] * _cloche(garde)
