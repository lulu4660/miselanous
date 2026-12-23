class_name Vivant
extends SkeletonModifier3D
## Mouvements ajoutés par-dessus les animations : regard, paupières, oreilles, queue.

## Réglage du regard droit, mesuré sur ses photos : l'iris étant au fond de l'œil, il paraît décalé.
const REGARD_DROIT := Vector2(-0.080, 0.03)
const COUS := [["cou1", 0.30], ["cou2", 0.32], ["tete", 0.38]]

var cible := Vector3(0, 0.3, 2)  ## point regardé, en coordonnées monde
var attention := 1.0  ## 0 = ne suit pas la cible
var paupieres := 0.06  ## 0 ouvert, 1 fermé
var clin := 0.0
var oreilles_arriere := 0.0
var agitation := 0.0
var ronron := 0.0
var regard_force := Vector2.INF  ## essais : impose la direction des yeux
var axes := [Vector3.BACK, Vector3.BACK]  ## direction de chaque pupille, monde (gauche, droite)
var dessus := [Vector3.UP, Vector3.UP]  ## haut de chaque œil, monde
var angles := [Vector2.ZERO, Vector2.ZERO]  ## rotation de chaque œil dans son orbite
var traine := 0.0  ## vitesse à laquelle le corps tourne : la queue suit avec retard
var pousse := Vector2.ZERO  ## la tête vient chercher la main (lacet, tangage)

var _os := {}
var _regard := Vector2.ZERO
var _vitesse := Vector2.ZERO
var _yeux := Vector2.ZERO
var _saccade := Vector2.ZERO
var _t := 0.0
var _t_saccade := 0.0
var _tic := [0.0, 0.0]
var _calme := 1.0  ## 0 -> 1 après un changement de posture
var _calme_duree := 1.0
var _tours: Array[Quaternion] = []
var _places: Array[Vector3] = []
var _lache := 0.0
var _onde := 0.0  ## où en est le balancement de la queue


## Une nouvelle posture commence : pendant ce temps, chaque os part et arrive en douceur.
func change(duree: float) -> void:
	_calme = 0.0
	_calme_duree = maxf(duree, 0.05) + 0.35


## Les animations se mélangent en ligne droite ; on arrondit le départ et l'arrivée de chaque os.
func _adoucit(s: Skeleton3D, delta: float) -> void:
	var n := s.get_bone_count()
	var neuf := _tours.size() != n
	if neuf:
		_tours.resize(n)
		_places.resize(n)
	_calme = minf(1.0, _calme + delta / _calme_duree)
	var k := 1.0 - exp(-delta * lerpf(9.0, 70.0, _calme * _calme * _calme))
	if neuf or _calme >= 1.0:
		for i in n:
			_tours[i] = s.get_bone_pose_rotation(i)
			_places[i] = s.get_bone_pose_position(i)
		return
	for i in n:
		_tours[i] = _tours[i].slerp(s.get_bone_pose_rotation(i), k)
		_places[i] = _places[i].lerp(s.get_bone_pose_position(i), k)
		s.set_bone_pose_rotation(i, _tours[i])
		s.set_bone_pose_position(i, _places[i])


## Fermeture des paupières : 1 fermé, 0 au repos, négatif quand il écarquille les yeux.
func ferme() -> float:
	return clampf(paupieres + (1.0 - paupieres) * clin, -0.4, 1.0)


func _os_id(nom: String) -> int:
	if not _os.has(nom):
		_os[nom] = get_skeleton().find_bone(nom)
	return _os[nom]


func _tourne(nom: String, r: Basis) -> void:
	var s := get_skeleton()
	var i := _os_id(nom)
	var g := s.get_bone_global_pose(i)
	s.set_bone_global_pose(i, Transform3D(r * g.basis, g.origin))


func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null:
		return
	_t += delta
	_adoucit(s, delta)
	var it := _os_id("tete")
	var gt := s.get_bone_global_pose(it)
	var tour := gt.basis * s.get_bone_global_rest(it).basis.inverse()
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
	_vitesse += ((tete - _regard) * 46.0 - _vitesse * 11.5) * minf(delta, 0.05)
	_regard += _vitesse * minf(delta, 0.05)
	for c in COUS:
		var y: float = _regard.x * c[1]
		var x: float = _regard.y * c[1]
		var cote := Basis(Vector3.UP, _regard.x) * Vector3.RIGHT
		_tourne(c[0], Basis(cote, -x) * Basis(Vector3.UP, y))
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
		var f := ferme()
		var h := _os_id("paupH." + c)
		var b := _os_id("paupB." + c)
		var gh := s.get_bone_global_pose(h)
		var suit := clampf(-_yeux.y, -0.1, 0.25) * 0.5
		# en se plissant, la fente se redresse : sinon il a l'air fâché au lieu d'être content
		var roule := Basis(Vector3.UP, (-0.32 if k == 0 else 0.32) * f)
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
		if randf() < delta * 0.16:
			_tic[k] = 1.0
		var tic := sin(_tic[k] * PI) * 0.30
		var pivote := signe * (oreilles_arriere * 0.55 + tic + 0.04 * sin(_t * 0.7 + k))
		_tourne(
			"oreille." + ("L" if k == 0 else "R"),
			Basis(gb.y, pivote) * Basis(gb.x, -oreilles_arriere * 0.28)
		)
	# queue : elle ondule, et traîne derrière quand le corps tourne
	_lache = lerpf(_lache, clampf(traine, -2.5, 2.5), 1.0 - exp(-delta * 3.5))
	_onde += delta * lerpf(1.1, 5.5, agitation)
	for i in range(3, 8):
		var a := sin(_onde - i * 0.55) * lerpf(0.035, 0.17, agitation)
		a -= _lache * 0.055
		_tourne("queue%d" % i, Basis(Vector3.UP, a))
	if ronron > 0.0:
		_tourne("cou1", Basis(Vector3.RIGHT, sin(_t * 150.0) * 0.0028 * ronron))
