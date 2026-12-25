class_name Prise
extends RefCounted
## Ses pattes vont vraiment chercher ce qu'il vise : la paume part vers un point de la pièce, le dos
## de la main tourné du bon côté, et tout l'avant du corps accompagne le geste.
## Aussi : ce que font ses pattes arrière quand il pédale sur le dos, ou quand on le porte.

const LONG := 0.262  ## de l'épaule à la paume, patte presque tendue (m)
const COURT := 0.118  ## la même, repliée autant qu'il le peut (m)
const TOURNE := 1.25  ## de combien sa main peut tourner autour de l'avant-bras (radians)
const MAIN := 0.038  ## du poignet à la paume (m)
const COUSSIN := 0.012  ## du milieu de la main à la peau de la paume

## Pour poser sa bouche sur ce qu'il tient par terre : cou, haut du cou, tête (degrés).
const BAISSE := Vector3(-18.0, -16.0, -24.0)
const BAISSE_COUCHE := Vector3(-46.0, -26.0, -48.0)

## Le crâne et le museau : centre dans le repère de la tête, rayon avec l'épaisseur d'une patte (m).
const TETE := [[Vector3(0, -0.004, 0.045), 0.078], [Vector3(0, -0.034, 0.105), 0.046]]

var force := PackedFloat32Array([0.0, 0.0])  ## 0 : la patte fait sa vie, 1 : elle est sur sa cible
var pedale := 0.0  ## sur le dos : 1, il donne des coups de pattes arrière
var pli := 26.0  ## les doigts se referment sur ce qu'ils touchent (degrés)
var balance := Vector3.ZERO  ## porté : ses pattes et sa queue traînent derrière le mouvement (m)
var gigote := 0.0  ## porté : 1, il en a assez, il remue
var fretille := 0.0  ## à l'affût, il tortille des fesses
var resiste := 0.0  ## tu tires sur ce qu'il tient : il s'arc-boute
var penche := 0.0  ## il avance la tête et le cou vers ce qu'il tient (0 à 1)

var _but: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _dessus: Array[Vector3] = [Vector3.UP, Vector3.UP]
var _ici := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _vite := PackedFloat32Array([30.0, 30.0])
var _baisse := BAISSE
var _avance := 0.0  ## il s'allonge vers un objet un peu loin (m)
var _t := 0.0


## La patte k (0 : gauche) va poser sa paume là. dessus : où regarde le dos de sa main.
## vite : à quel point elle colle à la cible (1/s).
func vise(k: int, point: Vector3, dessus: Vector3, vite := 30.0) -> void:
	_but[k] = point
	_dessus[k] = dessus
	_vite[k] = vite


## Elle vient se plaquer contre un objet rond, du côté donné.
func touche(k: int, centre: Vector3, cote: Vector3, rayon: float, vite := 30.0) -> void:
	vise(k, centre + cote * (rayon + COUSSIN), cote, vite)


func lache(k := -1) -> void:
	for i in 2:
		if k < 0 or k == i:
			_but[i] = Vector3.INF


func tient(k: int) -> bool:
	return _but[k].is_finite()


## Une patte occupée ne porte plus le corps.
func libere(f: PackedFloat32Array) -> void:
	for k in 2:
		if tient(k):
			f[Corps.APPUI + k] = 0.0


func applique(al: Allure, dt: float) -> void:
	_t += dt
	var inv := Basis(Vector3.UP, -al.cap)
	var manque := 0.0
	for k in 2:
		var c := Corps.COTE * k
		force[k] = move_toward(force[k], 1.0 if tient(k) else 0.0, dt * (9.0 if tient(k) else 5.0))
		if force[k] <= 0.0:
			_ici[k] = al.v[c + Corps.PAUME]
			continue
		var w := smoothstep(0.0, 1.0, force[k])
		var epaule := al.corps.lieu[17 + 10 * k]
		if tient(k):
			_ici[k] = _ici[k].lerp(inv * (_but[k] - al.place), 1.0 - exp(-dt * _vite[k]))
		var d := _devant_lui(al.corps, _ici[k] - epaule, k)
		manque = maxf(manque, (d.length() - LONG) * w)
		var but := _hors_de_la_tete(al.corps, epaule + d.limit_length(LONG))
		d = but - epaule
		_tend(al, k, but, d.normalized(), inv * _dessus[k], w)
		al._libre[k] = maxf(al._libre[k], w)
	_avance = lerpf(_avance, clampf(manque, 0.0, 0.05), 1.0 - exp(-dt * 12.0))
	if _avance > 0.0005:
		al.v[Corps.BP].z += _avance
	if penche > 0.0:
		var bas := BAISSE_COUCHE if al.nom == "couche" else BAISSE
		_baisse = _baisse.lerp(bas, 1.0 - exp(-dt * 5.0))
		al.f[Corps.COU] += _baisse.x * penche
		al.f[Corps.COU + 1] += _baisse.y * penche
		al.f[Corps.TETE] += _baisse.z * penche
	if fretille > 0.0:
		var o := fretille * sin(_t * 19.0)
		al.f[Corps.BY] += 5.5 * o
		al.f[Corps.SY] -= 5.0 * o
		al.v[Corps.BP] += Vector3(0.009 * o, 0.006 * fretille, 0)
	resiste = maxf(resiste - dt * 2.0, 0.0)
	if resiste > 0.0:
		al.v[Corps.BP] += Vector3(0.004 * sin(_t * 13.0), -0.012, -0.030) * resiste
		al.f[Corps.TETE + 1] += 5.0 * resiste * sin(_t * 13.0)
	if pedale > 0.0:
		_pedale(al)
	if balance.length_squared() > 1e-8 or gigote > 0.0:
		_pend(al)


## Jusqu'où une patte avant peut aller, comptée depuis l'épaule : pas par-dessus le dos (au pire,
## elle s'étire dans l'axe du corps, devant sa tête), peu sur le côté et peu vers l'arrière,
## comme chez un vrai chat ; et jamais repliée dans l'épaule.
func _devant_lui(c: Corps, d: Vector3, k: int) -> Vector3:
	var avant := (c.lieu[5] - c.lieu[3]).normalized()
	var gauche := (c.lieu[17] - c.lieu[27]).normalized()
	var dos := avant.cross(gauche)
	var dehors := gauche * (1.0 - 2.0 * k)
	var l := maxf(d.length(), 1e-4)
	d -= dos * maxf(d.dot(dos) + 0.12 * l, 0.0)
	d -= dehors * (d.dot(dehors) - clampf(d.dot(dehors), -0.50 * l, 0.55 * l))
	d -= avant * minf(d.dot(avant) + 0.25 * l, 0.0)
	if d.length() < 0.02:
		d = avant - dos
	return d.normalized() * maxf(d.length(), COURT)


## Ses pattes passent autour de sa tête, pas au travers.
func _hors_de_la_tete(c: Corps, p: Vector3) -> Vector3:
	for b: Array in TETE:
		var centre := c.lieu[8] + c.tour[8] * (b[0] as Vector3)
		var v := p - centre
		var l := v.length()
		if l < b[1]:
			# par le bas plutôt que par le haut
			v += c.tour[8] * Vector3(0, -0.035, 0.010) * (1.0 - l / b[1])
			p = centre + v.normalized() * b[1]
	return p


## Le dos de la main ne tourne pas plus que l'avant-bras ne le permet.
static func _supine(d: Vector3, dos: Vector3, droit: Vector3) -> Vector3:
	var voulu := dos - d * d.dot(dos)
	if voulu.length() < 0.05:
		return droit
	var angle := droit.signed_angle_to(voulu, d)
	var peut := angle
	if absf(angle) > TOURNE:  # au-delà, elle revient peu à peu : jamais de volte-face
		peut = signf(angle) * TOURNE * (PI - absf(angle)) / (PI - TOURNE)
	return dos.rotated(d, peut - angle)


func _tend(al: Allure, k: int, but: Vector3, d: Vector3, dos: Vector3, w: float) -> void:
	var c := Corps.COTE * k
	var v := al.v
	# le coude pend du côté de sa queue : vers l'arrière debout, vers le bas quand il est dressé
	var l := al.corps.lieu
	var dehors := (l[17] - l[27]).normalized() * (1.0 - 2.0 * k)
	var coude := (l[3] - l[5]).normalized() + dehors * 0.38
	var pli_bras := al.corps.avant_bras(k, but - d * MAIN, coude.normalized())
	var bras := pli_bras[0]
	dos = _supine(bras, dos, pli_bras[1])
	# la main prolonge l'avant-bras autant que le permet le côté où elle doit se plaquer
	var main := bras - dos * bras.dot(dos) * 0.85
	main = main.normalized() if main.length() > 0.15 else Vector3(0, -0.5, 0.86)
	var axe := main.cross(dos).normalized()
	var doigt := main.rotated(axe, deg_to_rad(-pli))
	var dos_doigt := dos.rotated(axe, deg_to_rad(-pli))
	var souleve := Vector3(0, 0.022, 0) * sin(PI * w)  # elle quitte le sol avant de partir
	v[c + Corps.PAUME] = v[c + Corps.PAUME].lerp(but, w) + souleve
	for p: Array in [[Corps.MAIN, main, dos], [Corps.DOIGT, doigt, dos_doigt]]:
		var de := Allure._oriente(v[c + p[0]], v[c + p[0] + 1])
		var q := de.slerp(Allure._oriente(p[1], p[2]), w)
		v[c + p[0]] = q * Vector3.RIGHT
		v[c + p[0] + 1] = q * Vector3.UP
	v[c + Corps.COUDE] = v[c + Corps.COUDE].normalized().lerp(coude.normalized(), w)
	al.v = v
	al.f[Corps.OMO + 2 * k] += 9.0 * w
	# le poids passe sur l'autre patte
	if not tient(1 - k):
		al.v[Corps.BP].x += (-0.007 if k == 0 else 0.007) * w


## Sur le dos : les deux pattes arrière poussent ensemble, par rafales, contre ce qu'il serre.
func _pedale(al: Allure) -> void:
	var rafale := smoothstep(-0.25, 0.25, sin(_t * 2.1))
	for k in 2:
		var c := Corps.COTE * k
		var x := 0.5 + 0.5 * sin(TAU * 4.6 * _t - 0.7 * k)
		var pousse := pedale * lerpf(0.35, 1.0, rafale)
		var pas := Vector3(0, -0.028 + 0.012 * x, 0.045 + 0.075 * x) * pousse
		al.v[c + Corps.JARRET] += pas * Vector3(1.0, 0.8, 0.7)
		al.v[c + Corps.PIED] += pas
		al.v[c + Corps.PIED].x *= 1.0 - 0.35 * pousse
	al.f[Corps.B] += 3.0 * pedale * rafale * sin(TAU * 4.6 * _t)


## Porté : tout ce qui pend traîne un peu derrière la main qui le tient.
func _pend(al: Allure) -> void:
	for k in 2:
		var c := Corps.COTE * k
		var s := 1.0 - 2.0 * k
		var rue := gigote * sin(_t * 9.5 + PI * k)
		var bouge := balance + Vector3(0, 0.030 * maxf(rue, 0.0), 0.034 * rue)
		al.v[c + Corps.JARRET] += bouge * 0.6
		al.v[c + Corps.PIED] += bouge
		al.v[c + Corps.PAUME] += balance * 0.22 + Vector3(s * 0.006, 0.014, 0) * gigote * rue
	al.f[Corps.SR + 1] += 5.0 * gigote * sin(_t * 4.7)
	al.f[Corps.SY + 1] += 6.0 * gigote * sin(_t * 4.7 + 0.8)
	al.f[Corps.BY] += 6.0 * gigote * sin(_t * 4.7 + 1.6)
	for i in 7:
		al.v[Corps.QUEUE + i] += balance * (0.8 * i)
