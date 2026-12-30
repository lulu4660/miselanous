class_name Finesse
extends RefCounted
## La finesse de l'image : ce téléphone tient-il la cadence ? On monte ou l'on descend d'un étage ; et
## quand on a trouvé, on s'en souvient : la fois d'après, plus rien ne bouge pendant qu'on joue.

## Du téléphone modeste au plus puissant :
## largeur de l'image 3D, anticrénelage.
const ETAGES: Array[Vector2i] = [
	Vector2i(600, 2),
	Vector2i(720, 2),
	Vector2i(900, 2),
	Vector2i(1080, 2),
	Vector2i(1080, 4),
	Vector2i(1300, 4),
	Vector2i(1600, 4),
]
## La part du temps que le dessin peut prendre ; au-delà, une image plus fine ferait chauffer.
const A_L_AISE := 0.7

var salon: Node3D
var niveau := 4
var plafond := 6
var cadence := 60.0  ## images par seconde visées

var _t := 0.0
var _images := 0
var _essais := 0


func _init(s: Node3D) -> void:
	salon = s


## Ce qu'on avait trouvé la dernière fois. connue : c'est sûr, on ne cherche plus au-dessus.
func retient(n: int, connue: bool) -> void:
	niveau = clampi(n, 0, ETAGES.size() - 1)
	plafond = niveau if connue else ETAGES.size() - 1


## Autre décor (la maison, la rue) : on repart de ce qu'on y avait trouvé.
func change(n: int, connue: bool) -> void:
	retient(n, connue)
	recommence()
	salon.regle_qualite(niveau)


func recommence() -> void:
	_essais = 0
	mesure_encore()


## La mesure en cours ne vaut plus rien.
func mesure_encore() -> void:
	_t = 0.0
	_images = 0


## Assez mesuré pour s'y fier la prochaine fois.
func sure() -> bool:
	return _essais > 6


## Pour les essais : plus rien ne bouge.
func fige() -> void:
	_t = -100000.0


func adapte(delta: float) -> void:
	_t += delta
	_images += 1
	# au début on juge vite ; ensuite, sans se presser
	if _t < (1.0 if _essais < 8 else 3.0):
		return
	var ips := _images / _t
	_t = 0.0
	_images = 0
	_essais += 1
	if _essais == 1:
		return  # la première seconde sert à charger, elle ne compte pas
	# sur un écran rapide on vise plus haut, mais jamais au prix d'une image grossière
	var assez := cadence * 0.84 if niveau > 3 else minf(50.0, cadence * 0.84)
	if ips < assez and niveau > 0:
		plafond = niveau - 1
		salon.regle_qualite(niveau - (2 if ips < 30.0 and niveau > 1 else 1))
	elif ips > cadence * 0.96 and niveau < plafond and _tiendrait(niveau + 1):
		salon.regle_qualite(niveau + 1)


## Vrai si la carte graphique ferait une image plus fine sans forcer.
func _tiendrait(n: int) -> bool:
	var pris := RenderingServer.viewport_get_measured_render_time_gpu(
		salon.ui.vue.get_viewport_rid()
	)
	if pris < 0.1:  # ce téléphone ne sait pas le dire
		return true
	return pris * _travail(n) / _travail(niveau) < 1000.0 / cadence * A_L_AISE


func _travail(n: int) -> float:
	var e := ETAGES[n]
	return pow(minf(e.x, salon.ui.vue.size.x), 2.0) * (1.25 if e.y == 4 else 1.0)


## Taille et anticrénelage de l'image 3D, à cet étage.
func regle(vue: SubViewport) -> void:
	var e := ETAGES[niveau]
	vue.msaa_3d = Viewport.MSAA_4X if e.y == 4 else Viewport.MSAA_2X
	# les écrans très fins n'ont pas besoin de tous leurs points pour la 3D
	vue.scaling_3d_scale = clampf(float(e.x) / maxf(1.0, vue.size.x), 0.4, 1.0)
