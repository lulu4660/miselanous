class_name PageMeteo
extends Page
## Le temps qu'il fait à la maison, et celui qui vient. On l'ouvre en touchant le petit ciel, à côté
## de l'heure.

const PAS := 3.0 * 3600.0
const COMBIEN := 5
const BRUN := Color("55503f")


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("bleu", "Le temps qu'il fait", Color("2d6d93"))
	var t := Time.get_unix_time_from_system()
	_maintenant(Meteo.ici())
	for k in COMBIEN:
		_plus_tard(k, t + (k + 1) * PAS)
	Ui.texte(corps, _source(t), Ui.r(10, 173, 236, 14), 28, Color("8b8366"), Ui.FIN)


func _maintenant(m: Dictionary) -> void:
	var p := Control.new()
	p.position = Ui.r(12, 38, 0, 0).position
	p.size = Ui.r(0, 0, 232, 66).size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(p)
	Ui.plaque(p, Rect2(Vector2.ZERO, p.size), _boite(Color("e3f1f8"), 9))
	Ui.image(p, Meteo.image(m), Ui.r(8, 8, 50, 50))
	var a := HORIZONTAL_ALIGNMENT_LEFT
	var l := Meteo.lieu()
	Ui.texte(p, l.get("nom", "Chez vous"), Ui.r(66, 4, 100, 16), 36, Color("3a7fb5"), Ui.GRAS, a)
	var mots := Meteo.mots(m, Heure.nuit() > 0.6)
	Ui.texte(p, mots, Ui.r(66, 18, 162, 20), 48, BRUN, Ui.GRAS, a)
	Ui.texte(p, _details(m), Ui.r(66, 38, 162, 24), 32, BRUN, Ui.FIN, a, true)
	Ui.texte(p, "%d°" % roundi(m.degres), Ui.r(168, 2, 58, 20), 62, Color("3a7fb5"))


## Le vent, la neige par terre : ce qu'on ne voit pas toujours sur le dessin.
static func _details(m: Dictionary) -> String:
	var l: Array[String] = []
	if m.vent > 0.75:
		l.append("Ça souffle très fort")
	elif m.vent > 0.4:
		l.append("Il y a du vent")
	else:
		l.append("L'air est calme")
	if m.get("au_sol", 0.0) > 0.7:
		l.append("tout est blanc")
	elif m.get("au_sol", 0.0) > 0.25:
		l.append("un peu de neige par terre")
	elif m.degres < -1.0:
		l.append("il gèle")
	return ", ".join(l) + "."


func _plus_tard(k: int, t: float) -> void:
	var m := Meteo.a(t)
	var h := Time.get_datetime_dict_from_unix_time(
		int(t) + int(Time.get_time_zone_from_system().bias) * 60
	)
	var p := Control.new()
	p.position = Ui.r(12 + k * 46.8, 110, 0, 0).position
	p.size = Ui.r(0, 0, 44.8, 60).size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(p)
	Ui.plaque(p, Rect2(Vector2.ZERO, p.size), _boite(Color("fff6df"), 5))
	Ui.texte(p, "%dh" % h.hour, Ui.r(0, 2, 44.8, 14), 36, Color("8b7a50"))
	var s := Heure.soleil()
	var noir: bool = h.hour < s.x or h.hour > s.y
	Ui.image(p, Meteo.image(m, noir), Ui.r(9.4, 16, 26, 26))
	Ui.texte(p, "%d°" % roundi(m.degres), Ui.r(0, 43, 44.8, 14), 40, BRUN)


static func _boite(couleur: Color, bord: int) -> StyleBoxFlat:
	var s := Ui.boite(couleur, 34, Color.WHITE, bord)
	s.shadow_color = Color(0.3, 0.25, 0.15, 0.20)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 4)
	return s


static func _source(t: float) -> String:
	if not Meteo.est_vrai(t):
		return "Sans réseau, le ciel est imaginé. Le vrai revient tout seul."
	var passe := maxi(int((t - Meteo.su_a()) / 60.0), 0)
	var quand := "à l'instant" if passe < 2 else "il y a %d min" % passe
	if passe >= 120:
		quand = "il y a %d h" % roundi(passe / 60.0)
	return "Le vrai temps, relevé %s. Merci à %s." % [quand, Meteo.source()]
