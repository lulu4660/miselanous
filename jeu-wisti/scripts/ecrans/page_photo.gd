class_name PagePhoto
extends Page
## Une photo de l'album, en grand.

var _nom: String


func _init(i: Interface, nom: String) -> void:
	super(i, "fond_liste")
	_nom = nom
	bandeau("bleu", "Album photo", Color("2b7296"))
	var dit := Album.dit(nom)
	var cadre := Ui.plaque(corps, Ui.r(10, 33, 104, 150), Ui.boite(Color("fffdf6"), 14))
	cadre.rotation = deg_to_rad(-1.6)
	cadre.pivot_offset = cadre.size * 0.5
	var v := TextureRect.new()
	v.texture = Album.image(nom)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(v)
	v.position = Vector2(16, 16)
	v.size = cadre.size - Vector2(32, 32)
	var gauche := HORIZONTAL_ALIGNMENT_LEFT
	Ui.texte(corps, dit.quoi, Ui.r(124, 38, 124, 36), 50, Ui.BRUN, Ui.GRAS, gauche, true)
	Ui.texte(corps, dit.quand, Ui.r(124, 74, 124, 16), 40, Ui.GRIS, Ui.FIN, gauche)
	var place := Ui.r(120, 104, 130, 22)
	Ui.bouton(corps, "Copier sur le téléphone", place, Color("6fbf46"), _copie)
	Ui.touche(corps, "poubelle", Ui.r(218, 150, 28, 28), _jette)


func _copie() -> void:
	var ou := Album.copie(_nom)
	if ou != "":
		ui.message("C'est fait ! Elle est aussi dans le téléphone, dossier « %s »." % ou)
	else:
		ui.message("Le téléphone n'a pas voulu. Elle reste bien au chaud dans l'album.")


func _jette() -> void:
	ui.demande("Jeter cette photo ?\nElle ne reviendra pas.", _jette_vraiment)


func _jette_vraiment() -> void:
	Album.jette(_nom)
	ui.retour()
