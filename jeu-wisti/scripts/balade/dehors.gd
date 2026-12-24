class_name LieuxDehors
extends Lieux
## Le quartier vu par Wisti : par où passer.
## Les mêmes questions que dans le salon, d'autres réponses.

const MAILLE := 0.2
const GRILLE := Vector2i(200, 160)

var _quartier: Quartier


func _init(q: Quartier) -> void:
	_quartier = q
	_carte = AStarGrid2D.new()
	_carte.region = Rect2i(Vector2i.ZERO, GRILLE)
	_carte.cell_size = Vector2(MAILLE, MAILLE)
	_carte.offset = PlanQuartier.COIN + Vector2(MAILLE, MAILLE) * 0.5
	_carte.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_carte.update()
	for y in GRILLE.y:
		for x in GRILLE.x:
			var d := q.air(PlanQuartier.COIN + Vector2(x + 0.5, y + 0.5) * MAILLE)
			if d < LARGEUR + 0.03:
				_carte.set_point_solid(Vector2i(x, y))
			elif d < 0.4:
				_carte.set_point_weight_scale(Vector2i(x, y), 2.0)


func _case(p: Vector2) -> Vector2i:
	var c := Vector2i(((p - PlanQuartier.COIN) / MAILLE).floor())
	c = c.clamp(Vector2i.ZERO, GRILLE - Vector2i.ONE)
	if not _carte.is_point_solid(c):
		return c
	for r in range(1, 16):
		var mieux := Vector2i(-1, -1)
		var pres := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if _carte.is_in_boundsv(q) and not _carte.is_point_solid(q):
					var l := (_carte.get_point_position(q) - p).length()
					if l < pres:
						pres = l
						mieux = q
		if mieux.x >= 0:
			return mieux
	return c
