class_name PanneauHaut
extends Page
## L'écran du haut quand on est avec lui : la date, l'heure, et comment il va.

const JOURS := ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"]

var _etat: Etat
var _jour: Label
var _date: Label
var _an: Label


func _init(i: Interface) -> void:
	super(i, "", true)
	bandeau("vert", "", Color.BLACK, false)
	var c := carte(0, "", true)
	_jour = c.get_node("Nom")
	_date = Ui.texte(c, "", Ui.r(6, 17, 62, 23), 66, Ui.OR)
	_an = Ui.texte(c, "", Ui.r(6, 38, 62, 23), 66, Ui.OR)
	c = carte(1, Duo.nom)
	portrait(c, 1)
	_etat = Etat.new(self, carte(2, ""), carte(3, ""))
	disque(49)
	corps.add_child(Horloge.new(partie, Ui.r(83, 67, 90, 90)))
	voisin(Ui.r(158, 57, 32, 32))
	rafraichit()


func rafraichit() -> void:
	var d := Time.get_date_dict_from_system()
	_jour.text = JOURS[d.weekday]
	_date.text = "%02d/%02d" % [d.day, d.month]
	_an.text = str(d.year)
	_etat.rafraichit()
