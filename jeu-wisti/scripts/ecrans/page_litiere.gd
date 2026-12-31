class_name PageLitiere
extends Page
## Le panneau du petit jeu : ce qu'il faut faire, les mottes qu'il reste, et le compte à la fin.

const AVIS := [
	"C'est propre… mais beaucoup de sable\nest parti au seau !",
	"Bien propre ! La prochaine fois,\nsecoue un peu plus la pelle.",
	"Impeccable ! Presque pas un grain\nde gâché."
]

var _jeu: Nettoyage
var _tout: Control
var _avant := ""
var _mots: Label
var _barre: Panel
var _pleine: Panel


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	_jeu = i.salon.maison.litiere.jeu
	bandeau("bleu", "La litière", Color("2f7a95"), false, true)
	var r := Ui.touche(corps, "retour", Ui.r(3, 1, 27, 27), i.salon.maison.litiere.finit)
	r.bruit = "retour"
	_jeu.change.connect(rafraichit)
	rafraichit()


## Ce qu'on voit ; tant que ça ne change pas, on ne refait rien.
func _etat() -> String:
	return "%d %d %d %s" % [_jeu.phase, _jeu.jetees, _jeu.total, _consigne()]


func rafraichit() -> void:
	if not is_instance_valid(_jeu):
		return
	if _pleine and _jeu.phase == Nettoyage.VERSE:
		_pleine.size.x = maxf(_barre.size.x * _jeu.plein, 44.0)
	var ici := _etat()
	if ici == _avant:
		return
	_avant = ici
	if _tout:
		_tout.queue_free()
	_tout = Control.new()
	_tout.size = corps.size
	_tout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_tout)
	_pleine = null
	if _jeu.phase == Nettoyage.FINI:
		_le_compte()
		return
	Ui.image(_tout, "litiere" if _jeu.phase == Nettoyage.VERSE else "pelle", Ui.r(10, 88, 50, 50))
	_mots = Ui.recit(_tout, _consigne(), Ui.r(68, 84, 178, 62), 50)
	if _jeu.phase == Nettoyage.VERSE:
		_la_barre()
	else:
		_les_mottes()


func _consigne() -> String:
	match _jeu.phase:
		Nettoyage.VIENT:
			if _jeu.attend != "":
				return "Attends un peu…\n%s n'a pas fini !" % Duo.NOMS[_jeu.attend]
			return "Ils viennent surveiller ce que tu fais à LEUR bac."
		Nettoyage.VERSE:
			return "Plus une motte ! Garde le doigt posé et verse partout de la litière propre."
	var mots := "Et la suivante !"
	if _jeu.charge():
		mots = "Au seau ! Secoue la pelle en chemin : le sable retombe, la motte reste."
	elif _jeu.jetees == 0:
		mots = "Glisse la pelle dans le sable avec ton doigt, et attrape les mottes."
	elif _jeu.bien_cachees():
		mots = "Les autres sont bien enterrées… Cherche les petites bosses !"
	return mots


## Une petite motte par motte : celles du seau sont cochées.
func _les_mottes() -> void:
	var n := _jeu.total
	var pas := minf(27.0, 236.0 / maxi(n, 1))
	var x := 128.0 - pas * n * 0.5
	for i in n:
		var fait := i < _jeu.jetees
		var m := Ui.image(_tout, "motte", Ui.r(x + pas * i + (pas - 24.0) * 0.5, 42, 24, 24))
		m.modulate = Color.WHITE if fait else Color(0.45, 0.38, 0.30, 0.30)
		if fait:
			Ui.image(_tout, "fini", Ui.r(x + pas * i + pas * 0.5 + 1.0, 54, 13, 13))


func _la_barre() -> void:
	var place := Ui.r(28, 48, 200, 15)
	_barre = Ui.plaque(_tout, place, Ui.boite(Color("e6dcc6"), 32, Color.WHITE, 5))
	_pleine = Ui.plaque(_barre, Rect2(0, 0, 44, place.size.y), Ui.boite(Color("5fb9bd"), 32))
	_pleine.size.x = maxf(place.size.x * _jeu.plein, 44.0)


func _le_compte() -> void:
	for i in 3:
		var nom := "etoile" if i < _jeu.etoiles else "etoile_vide"
		var gros := 44.0 if i == 1 else 36.0
		var e := Ui.image(
			_tout, nom, Ui.r(128 + (i - 1) * 46 - gros * 0.5, 56 - gros * 0.5, gros, gros)
		)
		e.pivot_offset = e.size * 0.5
		e.scale = Vector2.ZERO
		var t := e.create_tween()
		t.tween_interval(0.25 + 0.28 * i)
		t.tween_property(e, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(
			Tween.EASE_OUT
		)
		if i < _jeu.etoiles:
			t.parallel().tween_callback(Bruits.joue.bind("ouvre"))
	var avis := Ui.recit(_tout, AVIS[_jeu.etoiles - 1], Ui.r(28, 84, 200, 36), 48)
	avis.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ui.image(_tout, "piece", Ui.r(100, 124, 18, 18))
	Ui.texte(
		_tout,
		"+ %d" % _jeu.gagne,
		Ui.r(121, 124, 60, 18),
		56,
		Ui.BRUN,
		Ui.ROND,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	var fin: Callable = ui.salon.maison.litiere.finit
	Ui.bouton(_tout, "Terminer", Ui.r(78, 150, 100, 26), Color("4aa7ab"), fin)
