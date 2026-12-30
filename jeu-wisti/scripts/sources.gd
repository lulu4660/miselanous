class_name Sources
extends RefCounted
## Les deux lumières les plus fortes, telles que le poil des chats les renvoie : deux vitres, une
## vitre et une lampe, ou le grand ciel. Trois nombres à quatre chacune (chat_peint.gdshaderinc).

const LOIN := 400.0  ## le ciel est au bout du monde (m)
const COTE_CLAIR := Vector3(-0.396, 0.660, -0.638)  ## du côté du soleil
const EN_HAUT := Vector3(0.11, 0.94, 0.32)
const CLAIR := Vector3(2.9, 2.6, 2.2)
const BLEU := Vector3(3.75, 4.5, 5.4)
const CIEL := Vector3(6.6, 7.0, 7.4)  ## celui de la fin d'après-midi


## v : les nombres de la vitre (Salle.nombres).
static func vitre(v: Array[Vector4], ciel: Vector3) -> Array[Vector4]:
	var face := v[0].x < 0.5 or v[0].x > 2.5  # au fond ou devant ; sinon, à gauche ou à droite
	var y := (v[0].z + v[0].w) * 0.5
	var h := (v[0].w - v[0].z) * 0.5
	var demi := v[1].x
	return [
		Vector4(v[0].y, y, v[1].w, 0) if face else Vector4(v[1].w, y, v[0].y, 0),
		Vector4(demi, 0, h, 0) if face else Vector4(0, demi, h, 0),
		Vector4(ciel.x, ciel.y, ciel.z, 3.63 * h)
	]


static func ampoule(ou: Vector3, rayon: float, c: Vector3) -> Array[Vector4]:
	return [Vector4(ou.x, ou.y, ou.z, rayon), Vector4(0, 0, 0, 1), Vector4(c.x, c.y, c.z, 0)]


## Un grand pan de ciel. large : la tangente de l'angle qu'il couvre.
static func ciel(vers: Vector3, large: float, c: Vector3) -> Array[Vector4]:
	var ou := vers.normalized() * LOIN
	return [
		Vector4(ou.x, ou.y, ou.z, large * LOIN),
		Vector4(0, 0, 0, LOIN * LOIN),
		Vector4(c.x, c.y, c.z, 0)
	]


static func rien() -> Array[Vector4]:
	return [Vector4(0, LOIN, 0, 1), Vector4.ZERO, Vector4.ZERO]


## Dehors : très clair du côté du soleil, bleu ailleurs.
static func dehors(ciel_vu: Vector3, bleu := 1.0) -> Array:
	return [
		ciel(COTE_CLAIR, 0.467, CLAIR * ciel_vu / CIEL),
		ciel(EN_HAUT, 1.05, BLEU * ciel_vu / CIEL * bleu)
	]


static func dit(laquelle: int, s: Array[Vector4]) -> void:
	for k in 3:
		RenderingServer.global_shader_parameter_set("source_%d%s" % [laquelle, "abc"[k]], s[k])
