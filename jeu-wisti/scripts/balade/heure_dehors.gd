class_name HeureDehors
extends RefCounted
## Le quartier à l'heure qu'il est : la même peinture, sous une autre lumière. Les ombres gardent
## leur place ; le soleil, le ciel, l'air changent, et le soir les réverbères s'allument
## (leur lumière est lancée par rayons dans Blender, atelier/quartier/cuit.py --lampes).

const D := "res://decor/quartier/"
## Chaque moment : le ciel et les rebonds, le soleil (ou la lune), l'air au loin et son épaisseur,
## les réverbères, l'éclat du ciel peint, ce que Wisti en reçoit et ce qu'il en reflète.
const MOMENTS := {
	"matin":
	{
		jour = Vector3(1.10, 1.14, 1.34),
		soleil = Vector3(1.20, 0.86, 0.58),
		air = Vector4(0.90, 0.80, 0.80, 0.56),
		reverberes = 0.0,
		ciel = 1.22,
	},
	"jour":
	{
		jour = Vector3(1.30, 1.40, 1.58),
		soleil = Vector3(1.58, 1.47, 1.27),
		air = Vector4(0.72, 0.84, 0.98, 0.32),
		reverberes = 0.0,
		ciel = 1.40,
	},
	"or":
	{
		jour = Vector3(1.26, 1.30, 1.48),
		soleil = Vector3(1.50, 1.10, 0.62),
		air = Vector4(0.92, 0.84, 0.72, 0.46),
		reverberes = 0.0,
		ciel = 1.55,
	},
	"soir":
	{
		jour = Vector3(0.56, 0.49, 0.64),
		soleil = Vector3(0.34, 0.150, 0.080),
		air = Vector4(0.52, 0.36, 0.50, 0.44),
		reverberes = 0.85,
		ciel = 1.10,
	},
	"nuit":
	{
		jour = Vector3(0.120, 0.170, 0.310),
		soleil = Vector3(0.080, 0.115, 0.190),
		air = Vector4(0.055, 0.095, 0.21, 0.42),
		reverberes = 1.0,
		ciel = 0.90,
	},
}
const FLAMME := Vector3(1.0, 0.61, 0.27)  ## la couleur des réverbères (dehors.gdshaderinc)
const REVERBERES: Array[Vector3] = [
	Vector3(-5.0, 2.47, 9.95),
	Vector3(7.0, 2.47, 9.9),
	Vector3(12.8, 2.47, 4.9),
	Vector3(6.6, 2.47, -2.0),
	Vector3(-12.9, 2.47, 10.0),
]
const SONDES := Vector3i(51, 41, 4)
const ECLAT := 4.3  ## ce qu'un réverbère envoie, à un mètre

var moment := {}


func _init(m := {}) -> void:
	moment = Heure.vu() if m.is_empty() else m


func vaut(quoi: String) -> Variant:
	var v: Variant = _vaut_sans_brume(quoi)
	var b := brume()
	if b <= 0.0 or quoi != "air":
		return v
	# dans le brouillard, tout se fond dans la clarté du ciel
	var c: Vector3 = Lumieres.grise(_vaut_sans_brume("jour"), 1.0) * 0.60
	c = Vector3(v.x, v.y, v.z).lerp(c, b)
	return Vector4(c.x, c.y, c.z, lerpf(v.w, 0.985, minf(b * 1.6, 1.0)))


func brume() -> float:
	return moment.get("brume", 0.0)


func _vaut_sans_brume(quoi: String) -> Variant:
	var v: Variant = lerp(MOMENTS[moment.de][quoi], MOMENTS[moment.vers][quoi], moment.k)
	var g := couvert()
	if g <= 0.0:
		return v
	match quoi:
		"soleil":
			return v * (1.0 - g)
		"jour":
			return Lumieres.grise(v, g) * (1.0 + 0.10 * g - 0.16 * temps().y - 0.14 * temps().w)
		"air":
			var a := Lumieres.grise(Vector3(v.x, v.y, v.z), g)
			return Vector4(a.x, a.y, a.z, v.w + 0.24 * g * (0.5 + 0.5 * temps().y))
	return v


## Le temps qu'il fait : ciel couvert, pluie, neige qui tombe, neige par terre.
func temps() -> Vector4:
	return moment.get("temps", Vector4.ZERO)


func couvert() -> float:
	return temps().x


func est_or() -> bool:
	return moment.de == "or" and moment.k == 0.0 and couvert() == 0.0


## Le moment dont on voit le ciel.
func etat() -> String:
	return moment.vers if moment.k >= 0.5 else moment.de


func ciel() -> String:
	if etat() == "nuit":
		return "heures/ciel_nuit.webp"  # sans perte : rien autour des étoiles
	return "ciel.jpg" if etat() == "or" else "heures/ciel_%s.jpg" % etat()


func images() -> Array[String]:
	var r: Array[String] = [D + ciel()]
	if vaut("reverberes") > 0.0:
		r.append_array([D + "heures/sol_lampes.png", D + "heures/murs_lampes.png"])
		r.append(D + "heures/sondes_lampes.res")
	return r


## Tout ce que les ombreurs lisent partout.
func globales() -> Dictionary:
	var soleil: Vector3 = vaut("soleil")
	var jour: Vector3 = vaut("jour")
	return {
		vers_soleil = -Lumieres.MOMENTS["or"].vers.normalized(),
		or_soleil = soleil / Vector3(0.92, 0.736, 0.46) * Lumieres.MOMENTS["or"].couleur,
		ciel_vu = jour / MOMENTS["or"].jour * Lumieres.MOMENTS["or"].ciel,
		jour_dehors = jour,
		or_dehors = soleil,
		air_dehors = vaut("air"),
		reverberes = vaut("reverberes"),
		lampe = Vector4.ZERO,
		temps = temps(),
	}


## Ce que son poil et ses yeux reflètent du quartier, par rapport à la fin d'après-midi.
func teinte() -> Vector3:
	var s: Vector3 = vaut("soleil") / MOMENTS["or"].soleil
	return (vaut("jour") / MOMENTS["or"].jour).lerp(s, 0.35)


## Les sondes de lumière autour de Wisti : celles de la fin d'après-midi, à la couleur du moment,
## et la nuit celles des réverbères par-dessus.
func sondes() -> Array[Texture3D]:
	var r: Array[Texture3D] = []
	var teinte_jour: Vector3 = vaut("jour") / MOMENTS["or"].jour
	var lampes := PackedFloat32Array()
	if vaut("reverberes") > 0.0:
		lampes = load(D + "heures/sondes_lampes.res").get_meta("lampes")
	for c in 3:
		var t: Texture3D = load(D + "sondes_%s.res" % "rvb"[c])
		r.append(t if est_or() else _refait(t, teinte_jour[c], lampes, FLAMME[c]))
	return r


func _refait(t: Texture3D, k: float, lampes: PackedFloat32Array, l: float) -> Texture3D:
	var couches: Array[Image] = []
	var par_couche := SONDES.x * SONDES.y * 4
	l *= vaut("reverberes")
	for z in SONDES.z:
		var im: Image = t.get_data()[z]
		im.convert(Image.FORMAT_RGBAF)
		var v := im.get_data().to_float32_array()
		var ou := z * par_couche
		if lampes.is_empty():
			for i in par_couche:
				v[i] *= k
		else:
			for i in par_couche:
				v[i] = v[i] * k + lampes[ou + i] * l
		im = Image.create_from_data(
			SONDES.x, SONDES.y, false, Image.FORMAT_RGBAF, v.to_byte_array()
		)
		im.convert(Image.FORMAT_RGBAH)
		couches.append(im)
	var r := ImageTexture3D.new()
	r.create(Image.FORMAT_RGBAH, SONDES.x, SONDES.y, SONDES.z, false, couches)
	return r


## Le ciel qui brille dans son poil. bleu : ce qu'il en reste au-dessus de lui, sous un réverbère.
func _dit_le_ciel(bleu := 1.0) -> void:
	var s := Sources.dehors(globales().ciel_vu, bleu)
	for i in 2:
		Sources.dit(i + 1, s[i])


## Le réverbère qui se reflète dans son poil et ses yeux : le plus proche. De l'un à l'autre, il
## s'efface et revient, sans jamais sauter.
func pres_de(p: Vector3) -> void:
	var fort: float = vaut("reverberes")
	if fort <= 0.0:
		_dit_le_ciel()
		return
	var un := INF
	var deux := INF
	var ou := REVERBERES[0]
	for r in REVERBERES:
		var d := r.distance_to(p)
		if d < un:
			deux = un
			un = d
			ou = r
		else:
			deux = minf(deux, d)
	fort *= smoothstep(0.0, 1.6, deux - un) * smoothstep(10.0, 6.5, un)
	_dit_le_ciel(1.0 - smoothstep(0.0, 0.06, fort))
	if fort > 0.06:
		Sources.dit(2, Sources.ampoule(ou, 0.12, FLAMME * ECLAT * (fort - 0.06) / 0.94))
	var c := FLAMME * ECLAT * fort
	RenderingServer.global_shader_parameter_set("lampe_ou", ou)
	RenderingServer.global_shader_parameter_set(
		"lampe", Vector4(c.x, c.y, c.z, 1.0 if fort > 0.01 else 0.0)
	)
