class_name ASaTaille
extends RefCounted
## Les lieux de la maison sont réglés pour un chat adulte. Un chaton s'approche un peu plus de ce
## qu'il touche, et ne saute pas encore sur les hauts meubles.

## D'un seul bond, à trois mois : le canapé, une chaise, pas la table (m).
const PETIT_BOND := 0.56
const GRAND_BOND := 1.35


static func bond(c: Chat) -> float:
	return remap(c.taille, 0.63, 0.80, PETIT_BOND, GRAND_BOND) if c.taille < 0.80 else INF


## Il peut y monter tout seul.
static func atteint(c: Chat, l: Dictionary) -> bool:
	var haut := bond(c)
	if haut == INF or l.get("etage", Lieux.SOL) == Lieux.SOL:
		return true
	for s in Lieux.montee(l.etage):
		if (s.vers as Vector3).y - (s.de as Vector3).y > haut:
			return false
	return true


## Il y a là un endroit de ce nom, et il peut y aller.
static func a(c: Chat, nom: String) -> bool:
	if not Lieux.a(nom):
		return false
	return bond(c) == INF or Lieux.les(nom).any(func(l: Dictionary) -> bool: return atteint(c, l))


## Le même endroit, pour lui : plus près de ce qu'il touche s'il est petit.
static func place(c: Chat, nom: String, l: Dictionary) -> Dictionary:
	if c.taille >= 1.0 or l.is_empty():
		return l
	var devant := Vector3(sin(l.cap), 0, cos(l.cap))
	var touche := Vector3.INF  # ce que sa joue, son nez ou sa patte vont toucher
	match nom:
		"coin":
			var cote: float = l.get("cote", 1.0)
			touche = l.ou + devant * 0.24
			touche += Vector3(devant.z, 0, -devant.x) * Coins.JOUE * cote
		"eau":
			if l.get("boire", false):
				touche = l.ou + devant * Envies.AU_BOL
		"plante":
			touche = l.ou + devant * Coins.NEZ
		"coussin":
			touche = l.get("contre", Vector3.INF)
		"rideau":
			l = l.duplicate()
			l.la.y *= c.taille
		"lampe":
			touche = l.la
		"rouleau", "buffet":
			var b: Dictionary = Lieux.bords.get("rouleau" if nom == "rouleau" else "gobelet", {})
			if not b.is_empty() and (l.ou as Vector3).distance_to(b.siege) < 0.05:
				touche = b.ou
	if not touche.is_finite():
		return l
	l = l.duplicate()
	l.ou = Vector3(touche.x, l.ou.y, touche.z).lerp(l.ou, c.taille)
	return l
