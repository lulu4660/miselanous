class_name PageCadeau
extends Page
## Un paquet vient de s'ouvrir : ce qu'il y avait dedans, et l'envie de le poser tout de suite.


func _init(i: Interface, quoi: String, mots: String) -> void:
	super(i, "fond_liste")
	bandeau("jaune", "Cadeau !", Color("a08c10"))
	Ui.texte(corps, mots, Ui.r(10, 34, 236, 14), 46, Ui.OR, Ui.ROND)
	var v := Ui.plaque(corps, Ui.r(82, 52, 92, 84), Ui.boite(Color.WHITE, 40, Color("f0c24a"), 7))
	var im := Ui.image(v, "objet_cadeau", Rect2(20, 14, v.size.x - 40, v.size.y - 28))
	if ResourceLoader.exists(PageAmenage.vignette(quoi)):
		im.texture = load(PageAmenage.vignette(quoi))
	im.pivot_offset = im.size * 0.5
	im.scale = Vector2.ONE * 0.2
	im.ready.connect(
		func() -> void:
			var t := im.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			t.tween_property(im, "scale", Vector2.ONE, 0.45)
	)
	Ui.texte(corps, Foyer.fiche(quoi).nom, Ui.r(10, 138, 236, 16), 54)
	Ui.bouton(corps, "Plus tard", Ui.r(22, 158, 98, 26), Color("b9ab97"), ui.retour).bruit = "retour"
	var va := func() -> void: ui.salon.maison.pose(quoi)
	Ui.bouton(corps, "Le poser", Ui.r(136, 158, 98, 26), Color("6cb33f"), va)
