class_name Melange
extends RefCounted
## Entre deux moments de la journée, ce qui éclaire Wisti lui-même : les sondes de lumière, et la
## pièce que reflètent son poil, ses yeux et le parquet. Rangé par atelier/piece/6_range.gd ; le
## mélange se calcule à côté du jeu, sans jamais le retenir.

const SONDES := Vector3i(19, 18, 8)
const TOUR := Vector2i(256, 128)
const MURS := Vector2i(128, 64)

static var _gardes := {}  ## les moments déjà lus
static var _verrou := Mutex.new()  ## on peut les lire depuis deux fils à la fois


static func lit(etat: String) -> Dictionary:
	_verrou.lock()
	var d: Dictionary = _gardes.get(etat, {})
	if d.is_empty():
		var r: Resource = load("res://decor/heures/etat_%s.res" % etat)
		for quoi: String in ["sondes", "tour", "murs", "reflet", "teintes"]:
			d[quoi] = r.get_meta(quoi)
		_gardes[etat] = d
	_verrou.unlock()
	return d


## On ne garde que ceux dont on se sert.
static func garde(etats: Array[String]) -> void:
	_verrou.lock()
	for e: String in _gardes.keys():
		if e not in etats:
			_gardes.erase(e)
	_verrou.unlock()


## Peut tourner hors du fil du jeu : tout est lu avant, rien n'est affiché ici.
static func images(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var r := {sondes = [], teintes = _entre(a.teintes, b.teintes, k)}
	var s := _entre(a.sondes, b.sondes, k).to_byte_array()
	var tranche := SONDES.x * SONDES.y * 16
	for c in 3:
		var couches: Array[Image] = []
		for z in SONDES.z:
			var ou := (c * SONDES.z + z) * tranche
			var bouts := s.slice(ou, ou + tranche)
			var im := Image.create_from_data(SONDES.x, SONDES.y, false, Image.FORMAT_RGBAF, bouts)
			im.convert(Image.FORMAT_RGBAH)
			couches.append(im)
		r.sondes.append(couches)
	for quoi: String in ["tour", "murs", "reflet"]:
		var t := MURS if quoi == "murs" else TOUR
		var bouts := _entre(a[quoi], b[quoi], k).to_byte_array()
		var im := Image.create_from_data(t.x, t.y, false, Image.FORMAT_RGBF, bouts)
		im.convert(Image.FORMAT_RGB8 if quoi == "reflet" else Image.FORMAT_RGBAH)
		im.generate_mipmaps()
		r[quoi] = im
	return r


static func _entre(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> PackedFloat32Array:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var r := a.duplicate()
	for i in r.size():
		r[i] += (b[i] - r[i]) * k
	return r


## Les images deviennent des textures.
static func textures(r: Dictionary) -> Dictionary:
	var t := {sondes = [], teintes = PackedVector3Array()}
	for couches: Array[Image] in r.sondes:
		var tex := ImageTexture3D.new()
		tex.create(Image.FORMAT_RGBAH, SONDES.x, SONDES.y, SONDES.z, false, couches)
		t.sondes.append(tex)
	for quoi: String in ["tour", "murs", "reflet"]:
		t[quoi] = ImageTexture.create_from_image(r[quoi])
	for i in 5:
		t.teintes.append(Vector3(r.teintes[i * 3], r.teintes[i * 3 + 1], r.teintes[i * 3 + 2]))
	return t
