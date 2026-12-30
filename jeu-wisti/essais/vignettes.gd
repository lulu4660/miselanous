extends Node3D
## Le portrait de chaque meuble du catalogue, sous la vraie lumière du jeu : maison/vignettes/*.webp
## -- [taille] [dossier] [morceau de nom ...]
const TOUT := ["sol", "dessus", "mur", "plafond"]

var piece: Piece
var vue := SubViewport.new()
var cam := Camera3D.new()


func _ready() -> void:
	var q := OS.get_cmdline_user_args()
	var taille := int(q[0]) if q.size() > 0 else 192
	var ou: String = q[1] if q.size() > 1 else "res://maison/vignettes"
	Heure.choix = "jour"
	piece = Piece.new()
	add_child(piece)
	var plan := Foyer.piece_vide()
	plan.bornes = [-3.5, -2.0, 3.5, 5.0]
	plan.haut = 3.4
	plan.objets = []
	plan.sol = {i = "beton", c = 0} if Meubles.revetement("sols", "beton") else plan.sol
	plan.trous = []
	for u: float in [-1.6, 1.6]:
		plan.trous.append({i = "grande_baie", c = 0, m = 1, u = 1.5 + u})
	plan.trous.append({i = "grande_baie", c = 0, m = 3, u = -1.6})
	piece.habite(plan)
	vue.size = Vector2i(taille, taille) * 2
	vue.transparent_bg = true
	vue.msaa_3d = Viewport.MSAA_4X
	vue.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vue)
	vue.add_child(cam)
	cam.fov = 22.0
	cam.make_current()
	var env := (
		(
			(piece.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment)
			. environment
			. duplicate()
		)
		as Environment
	)
	env.glow_enabled = false
	env.background_mode = Environment.BG_CLEAR_COLOR
	cam.environment = env
	await piece.rayons.finie
	for g: Vector4 in [Vector4.ZERO]:
		for n in 4:
			RenderingServer.global_shader_parameter_set("soleil_%db" % (n + 1), g)
	piece.salle.visible = false
	for n in piece.find_children("*", "VisualInstance3D", true, false):
		if n is not DirectionalLight3D:
			n.visible = false
	DirAccess.make_dir_recursive_absolute(ou)
	var filtres := q.slice(2)
	for i: String in Meubles.tout():
		var ce := Meubles.fiche(i)
		var va := filtres.is_empty()
		for f in filtres:
			va = va or f in i or f == ce.rayon
		if va:
			await _portrait(i, ce, "%s/%s.webp" % [ou, i], taille)
	get_tree().quit()


func _portrait(i: String, ce: Dictionary, ou: String, taille: int) -> void:
	var y: float = {"mur": 1.3, "plafond": 2.6}.get(ce.get("pose", "sol"), 0.0)
	var m := Meuble.new({i = i, c = 0, x = 0.0, y = y, z = 1.5, a = 0.0})
	add_child(m)
	if ce.rayon in ["lumieres", "lueurs"]:
		m.allume(0.8)
	var de := (
		Vector3(0.52, 0.42, 1.0) if ce.get("pose", "sol") != "mur" else Vector3(0.34, 0.10, 1.0)
	)
	if ce.get("pose", "") == "plafond":
		de = Vector3(0.4, -0.06, 1.0)
	var b := Basis.looking_at(-de.normalized(), Vector3.UP)
	var pts := (m.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if m.vert:  # son feuillage aussi
		pts = pts.duplicate()
		for k in m.vert.mesh.get_surface_count():
			pts.append_array(m.vert.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX])
	var mn := Vector3.INF
	var mx := -Vector3.INF
	for p in pts:
		var v := p * b  # dans le repère de la caméra
		mn = mn.min(v)
		mx = mx.max(v)
	var c := (mn + mx) * 0.5
	var demi := maxf(mx.x - mn.x, mx.y - mn.y) * 0.5
	if ce.has("feuilles"):  # les feuilles dépassent des boules
		demi += 0.07
	var loin := demi / tan(deg_to_rad(cam.fov * 0.5)) * 1.06 + (mx.z - mn.z) * 0.5
	c.z += loin
	cam.global_transform = Transform3D(b, b * c + Vector3(0, y, 1.5))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := vue.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(taille, taille, Image.INTERPOLATE_LANCZOS)
	im.save_webp(ou, true, 0.90)
	m.free()
