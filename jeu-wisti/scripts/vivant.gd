class_name Vivant
extends SkeletonModifier3D
## Mouvements ajoutés par-dessus les animations : regard, paupières, oreilles, queue.

## Réglage du regard droit, mesuré sur ses photos : l'iris étant au fond de l'œil, il paraît décalé.
const REGARD_DROIT := Vector2(-0.050, 0.21)
const COUS := [["cou1", 0.30], ["cou2", 0.32], ["tete", 0.38]]

var cible := Vector3(0, 0.3, 2)  ## point regardé, en coordonnées monde
var attention := 1.0  ## 0 = ne suit pas la cible
var paupieres := 0.06  ## 0 ouvert, 1 fermé
var clin := 0.0
var clin_d_oeil := [0.0, 0.0]  ## un seul des deux yeux : gauche, droite
var oreilles_arriere := 0.0
var entend: Array[Vector3] = [Vector3.INF, Vector3.INF]  ## ce que chaque oreille écoute, monde
var ecoute_fort := PackedFloat32Array([1.0, 1.0])  ## un vrai bruit : 1 ; un rien, au loin : moins
var vif := 0.6  ## à quelle vitesse sa tête suit ses yeux : 0 mollement, 1 d'un coup
## au repos les deux oreilles sont pareilles ; chacune se tourne seule vers les bruits
var ecoute := PackedFloat32Array([0.0, 0.0])
var dressees := 0.0  ## oreilles dressées, bien ouvertes vers l'avant : il est attentif
var ecoute_forcee := false  ## essais : les oreilles gardent la direction donnée
var agitation := 0.0
var ronron := 0.0
var regard_force := Vector2.INF  ## essais : impose la direction des yeux
var tete_monde := Basis()  ## x : sa gauche, y : le haut du crâne, z : devant lui
var tete_ou := Vector3.INF  ## où elle est vraiment, une fois tournée vers ce qu'il regarde
var axes := [Vector3.BACK, Vector3.BACK]  ## direction de chaque pupille, monde (gauche, droite)
var dessus := [Vector3.UP, Vector3.UP]  ## haut de chaque œil, monde
var angles := [Vector2.ZERO, Vector2.ZERO]  ## rotation de chaque œil dans son orbite
var traine := 0.0  ## vitesse à laquelle le corps tourne : la queue suit avec retard
var couchee := 0.0  ## l'oreille droite, pliée par la patte quand il se lave
var solide: Solide = null  ## ce que sa tête ne traverse pas
var songe := 0.0  ## il rêve
var claque := 0.0  ## les oreilles quand il s'ébroue
var pousse := Vector2.ZERO  ## la tête vient chercher la main (lacet, tangage)

var _os := {}
var _regard := Vector2.ZERO
var _suit := Vector2.ZERO  ## où sa tête a décidé d'aller
var _vitesse := Vector2.ZERO
var _yeux := Vector2.ZERO
var _saccade := Vector2.ZERO
var _t := 0.0
var _t_saccade := 0.0
var _tic := [0.0, 0.0]
var _lache := 0.0
var _onde := 0.0  ## où en est le balancement de la queue


## Fermeture des paupières : 1 fermé, 0 au repos, négatif quand il écarquille les yeux.
func ferme(k := 0) -> float:
	var c := maxf(clin, clin_d_oeil[k] as float)
	return clampf(paupieres + (1.0 - paupieres) * c, -0.4, 1.0)


func _os_id(nom: String) -> int:
	if not _os.has(nom):
		_os[nom] = get_skeleton().find_bone(nom)
	return _os[nom]


func _tourne(nom: String, r: Basis) -> void:
	var s := get_skeleton()
	var i := _os_id(nom)
	var g := s.get_bone_global_pose(i)
	s.set_bone_global_pose(i, Transform3D(r * g.basis, g.origin))


## De combien l'oreille k se tourne pour que son creux regarde le bruit : vers l'avant et le côté,
## chacune s'occupe du sien ; derrière lui, elles y vont toutes les deux.
func _vers_le_bruit(k: int) -> float:
	if not entend[k].is_finite() or not tete_ou.is_finite():
		return 0.0
	var d := tete_monde.transposed() * (entend[k] - tete_ou)
	var angle := atan2(d.x, d.z) * (1.0 if k == 0 else -1.0)
	if angle >= 0.0:
		return clampf(angle - 0.30, -0.12, 0.90)
	return lerpf(-0.12, 0.70, smoothstep(1.7, 2.9, -angle)) * smoothstep(0.0, 0.4, -angle)


## Devant un mur, un meuble ou l'autre chat, son cou se détourne : sa tête n'y entre pas.
func _se_detourne(s: Skeleton3D, delta: float) -> void:
	if solide == null or not solide.actif:
		return
	var it := _os_id("tete")
	var g := s.global_transform
	var pose := s.get_bone_global_pose(it)
	var tour := (
		pose.basis.orthonormalized() * s.get_bone_global_rest(it).basis.orthonormalized().inverse()
	)
	tour = g.basis.orthonormalized() * tour
	var cou := g * s.get_bone_global_pose(_os_id("cou1")).origin
	var e := solide.tete(cou, g * pose.origin, tour, delta)
	if e.length_squared() < 1e-6:
		return
	var droite := g.basis.orthonormalized().inverse() * (tour.x * Vector3(1, 0, 1)).normalized()
	for c: Array in [["cou1", 0.68], ["cou2", 0.32]]:
		_tourne(c[0], Basis(droite, -e.y * c[1]) * Basis(Vector3.UP, e.x * c[1]))


func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null:
		return
	_t += delta
	var it := _os_id("tete")
	var gt := s.get_bone_global_pose(it)
	var tour := gt.basis.orthonormalized() * s.get_bone_global_rest(it).basis.inverse()
	var avant := tour * Vector3.BACK
	var d := s.global_transform.affine_inverse() * cible - gt.origin
	var veut := Vector2.ZERO
	var tete_droite := tour.y.y > 0.2
	if d.length() > 0.02 and tete_droite:
		d = d.normalized()
		veut.x = wrapf(atan2(d.x, d.z) - atan2(avant.x, avant.z), -PI, PI)
		veut.y = asin(clampf(d.y, -1, 1)) - asin(clampf(avant.y, -1, 1))
		# vu de côté, il ne se dévisse pas le cou : il regarde devant lui
		veut *= 1.0 - smoothstep(1.05, 1.60, absf(veut.x))
	veut *= attention
	# Wisti regarde menton un peu rentré, les yeux levés vers nous
	var port := -0.13 * attention * float(tete_droite)
	var tete := Vector2(clampf(veut.x, -0.70, 0.70), clampf(veut.y + port, -0.62, 0.50)) + pousse
	# ses yeux partent les premiers ; sa tête les suit, plus ou moins vite
	_suit = _suit.lerp(tete, 1.0 - exp(-delta * lerpf(6.0, 22.0, vif)))
	var raide := lerpf(22.0, 90.0, vif)
	_vitesse += ((_suit - _regard) * raide - _vitesse * 1.75 * sqrt(raide)) * minf(delta, 0.034)
	_regard += _vitesse * minf(delta, 0.05)
	for c in COUS:
		var y: float = _regard.x * c[1]
		var x: float = _regard.y * c[1]
		var cote := Basis(Vector3.UP, _regard.x) * Vector3.RIGHT
		_tourne(c[0], Basis(cote, -x) * Basis(Vector3.UP, y))
	_se_detourne(s, delta)
	# yeux : ce que la tête n'a pas encore rattrapé + petites saccades
	_t_saccade -= delta
	if _t_saccade < 0.0:
		_t_saccade = randf_range(0.5, 2.6)
		_saccade = Vector2(randf_range(-0.05, 0.05), randf_range(-0.03, 0.03))
	var reste := (
		(veut - _regard + pousse * 0.5).clamp(Vector2(-0.27, -0.12), Vector2(0.27, 0.24)) + _saccade
	)
	if regard_force.is_finite():
		reste = regard_force
	_yeux = _yeux.lerp(reste, 1.0 - exp(-delta * 26.0))
	gt = s.get_bone_global_pose(it)
	var gb := (
		gt.basis.orthonormalized() * s.get_bone_global_rest(it).basis.orthonormalized().inverse()
	)
	tete_monde = (s.global_transform.basis * gb).orthonormalized()
	tete_ou = s.global_transform * s.get_bone_global_pose(it).origin
	for c in ["L", "R"]:
		var k := 0 if c == "L" else 1
		# quand il regarde vers le bas, la pupille reste au milieu de l'œil au lieu de filer vers le nez
		var rentre := lerpf(REGARD_DROIT.x, -0.16, smoothstep(0.08, 0.5, -_regard.y - _yeux.y))
		var vers := _yeux + Vector2(-rentre if k == 0 else rentre, REGARD_DROIT.y)
		_tourne("oeil." + c, Basis(gb.x, -vers.y) * Basis(gb.y, vers.x))
		angles[k] = vers
		var pose := s.get_bone_global_pose(_os_id("oeil." + c))
		axes[k] = (s.global_transform.basis * pose.basis.y).normalized()
		var repos := s.get_bone_global_rest(_os_id("oeil." + c)).basis
		var haut := (Vector3.UP - repos.y.normalized() * repos.y.normalized().y).normalized()
		dessus[k] = (s.global_transform.basis * pose.basis * repos.inverse() * haut).normalized()
		var f := ferme(k)
		var h := _os_id("paupH." + c)
		var b := _os_id("paupB." + c)
		var gh := s.get_bone_global_pose(h)
		var suit := clampf(-_yeux.y, -0.1, 0.25) * 0.5
		# en se plissant, la fente se redresse : sinon il a l'air fâché au lieu d'être content ;
		# en s'écarquillant aussi : grand ouvert, son œil est rond (sa vidéo)
		var redresse := 0.32 * f if f > 0.0 else -0.55 * f
		var roule := Basis(Vector3.UP, -redresse if k == 0 else redresse)
		# content, il remonte surtout la paupière du bas ; surpris, il ouvre surtout celle du haut
		var part := 0.56 if f > 0.0 else 0.72
		s.set_bone_global_pose(
			h, Transform3D(gh.basis * roule * Basis(Vector3.RIGHT, -f * part - suit), gh.origin)
		)
		var gbas := s.get_bone_global_pose(b)
		s.set_bone_global_pose(
			b,
			Transform3D(gbas.basis * roule * Basis(Vector3.RIGHT, f * (1.28 - part)), gbas.origin)
		)
	# oreilles
	for k in 2:
		var signe := 1.0 if k == 0 else -1.0
		_tic[k] = maxf(0.0, _tic[k] - delta * 5.0)
		if randf() < delta * (0.16 + 2.2 * songe):
			_tic[k] = 1.0
		if not ecoute_forcee:
			# elle vise un point de la pièce : elle y reste pendant que la tête tourne
			ecoute[k] = lerpf(
				ecoute[k], _vers_le_bruit(k) * ecoute_fort[k], 1.0 - exp(-delta * 24.0)
			)
			var guette := (ecoute_fort[k] if entend[k].is_finite() else 0.0) * (1.0 - couchee)
			dressees = lerpf(dressees, guette, 1.0 - exp(-delta * 4.0))
		var tic: float = sin(_tic[k] * PI) * 0.30
		var pivote: float = (
			signe * (oreilles_arriere * 0.55 + ecoute[k] + tic + 0.04 * sin(_t * 0.7 + k))
		)
		var plie := couchee * float(k)
		pivote += signe * 0.55 * plie + 0.55 * claque
		_tourne(
			"oreille." + ("L" if k == 0 else "R"),
			(
				Basis(gb.y, pivote)
				* Basis(gb.x, -oreilles_arriere * 0.28 + 0.35 * plie - 0.20 * dressees)
				* Basis(gb.z, signe * (0.12 * dressees - 0.75 * plie - 0.30 * absf(claque)))
			)
		)
	# queue : elle ondule, et traîne derrière quand le corps tourne
	_lache = lerpf(_lache, clampf(traine, -2.5, 2.5), 1.0 - exp(-delta * 3.5))
	_onde += delta * lerpf(1.1, 5.5, agitation)
	for i in range(3, 8):
		var a := sin(_onde - i * 0.55) * lerpf(0.035, 0.17, agitation)
		a *= 0.75 + 0.5 * Foulee.hasard(_t * 0.7, 41.0)
		a -= _lache * 0.055
		_tourne("queue%d" % i, Basis(Vector3.UP, a))
	if ronron > 0.0:
		_tourne("cou1", Basis(Vector3.RIGHT, sin(_t * 150.0) * 0.0028 * ronron))
