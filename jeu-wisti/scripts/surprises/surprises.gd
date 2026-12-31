class_name Surprises
extends Node
## Les petites surprises cachées dans le jeu. Chacune vit de son côté ; ici, on les réunit, et on
## leur dit quand le moment est bon.

var salon: Node3D
var nouvel_an: NouvelAn


func _init(s: Node3D) -> void:
	salon = s
	name = "Surprises"
	nouvel_an = NouvelAn.new(self)


func _ready() -> void:
	add_child(nouvel_an)


## On est à la maison, tranquille : ni refuge, ni promenade, ni page ouverte, ni message.
func tranquille() -> bool:
	return chez_nous() and salon.ui.a_la_maison() and not salon.ui.occupe()


## On est dans la pièce ou au jardin, même un menu ouvert.
func chez_nous() -> bool:
	if salon.refuge or salon.promenade or salon.ui.ouverture or salon.maison.en_main():
		return false
	return salon.is_inside_tree() and not salon.duo.chats.is_empty()


## Balou est là, ou un chat est dans les bras : on attend.
func libre() -> bool:
	return tranquille() and not salon.maison.balou.la() and not salon.chat.porter.actif


## La vue s'occupe un moment d'autre chose que du chat.
func cadre(but: Vector3) -> Vector3:
	return nouvel_an.cadre(but)
