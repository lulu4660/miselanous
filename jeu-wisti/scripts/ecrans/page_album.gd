class_name PageAlbum
extends Page
## L'album : ses photos, huit par page. On en touche une pour la voir en grand.

const PAR_PAGE := 8
const LARGE := 4

var _debut := 0
var _photos: Control


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("bleu", "Album photo", Color("2b7296"))
	_photos = Control.new()
	_photos.size = corps.size
	_photos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_photos)
	_remplit()


func _remplit() -> void:
	for c in _photos.get_children():
		c.queue_free()
	var l := Album.liste()
	if l.is_empty():
		var vide := "Pas encore de photo.\nVa voir Wisti, et touche l'appareil : clic !"
		var t := Ui.recit(_photos, Duo.dit(vide), Ui.r(24, 74, 208, 60), 46, Ui.GRIS)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	_debut = clampi(_debut, 0, (l.size() - 1) / PAR_PAGE * PAR_PAGE)
	for k in mini(PAR_PAGE, l.size() - _debut):
		_vignette(l[_debut + k], k)
	if l.size() > PAR_PAGE:
		var ici := _debut / PAR_PAGE + 1
		var mots := "%d / %d" % [ici, (l.size() - 1) / PAR_PAGE + 1]
		Ui.texte(_photos, mots, Ui.r(228, 98, 28, 16), 36, Ui.GRIS, Ui.ROND)
		Ui.touche(_photos, "fleche_haut", Ui.r(233, 62, 18, 18), _tourne.bind(-1))
		Ui.touche(_photos, "fleche_bas", Ui.r(233, 132, 18, 18), _tourne.bind(1))


func _vignette(nom: String, k: int) -> void:
	var l := 53.0
	var place := Ui.r(9 + (k % LARGE) * (l + 2.0), 33 + (k / LARGE) * 74.0, l, 72.0)
	var t := Ui.touche(_photos, "", place, _ouvre.bind(nom))
	var s := Ui.boite(Color("fffdf6"), 14, Color("e2dccd"), 3)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	var v := TextureRect.new()
	v.texture = Album.image(nom)
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(v)
	v.position = Vector2(9, 9)
	v.size = t.size - Vector2(18, 18)


func _tourne(sens: int) -> void:
	_debut += sens * PAR_PAGE
	_remplit()


func _ouvre(nom: String) -> void:
	ui.va(PagePhoto.new.bind(ui, nom))
