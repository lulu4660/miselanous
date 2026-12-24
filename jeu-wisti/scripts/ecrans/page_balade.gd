class_name PageBalade
extends Page
## Wisti est dehors : on le voit passer dans le jardin, et le chemin qu'il lui reste.

var _chat: TextureRect
var _mot: Label
var _reste: Panel
var _t := 0.0


func _init(i: Interface) -> void:
	super(i, "fond_jardin")
	bandeau("brun", "Balade", Color("6d4620"), true, true)
	_chat = Ui.image(corps, "marcheur", Ui.r(100, 84, 52, 52))
	_chat.pivot_offset = _chat.size * Vector2(0.5, 0.9)
	Ui.plaque(corps, Ui.r(12, 142, 232, 42), Ui.boite(Color("fffdf6"), 34, Color("e0a83a"), 5))
	_mot = Ui.texte(corps, "", Ui.r(16, 144, 150, 22), 40)
	Ui.plaque(corps, Ui.r(22, 168, 140, 9), Ui.boite(Color("e6dcc4"), 18))
	_reste = Ui.plaque(corps, Ui.r(22, 168, 10, 9), Ui.boite(Color("7cc653"), 18))
	Ui.bouton(corps, "L'appeler", Ui.r(170, 149, 68, 28), Color("f0934a"), _appelle)
	rafraichit()


func _process(delta: float) -> void:
	_t += delta
	var tour := fposmod(_t * 0.055, 2.0)
	var x := tour if tour < 1.0 else 2.0 - tour
	_chat.position.x = lerpf(-10.0, 214.0, x) * Ui.P
	_chat.flip_h = tour >= 1.0
	_chat.rotation = sin(_t * 7.0) * 0.035
	_chat.position.y = (84.0 - absf(sin(_t * 7.0)) * 1.4) * Ui.P


func rafraichit() -> void:
	if not partie.dehors():
		return
	var fait := inverse_lerp(
		partie.balade.depart, partie.balade.retour, Time.get_unix_time_from_system()
	)
	_reste.size.x = lerpf(9.0, 140.0, clampf(fait, 0.0, 1.0)) * Ui.P
	var mots := ["Il part en exploration…", "Il a trouvé quelque chose ?", "Il est sur le retour…"]
	_mot.text = mots[clampi(int(fait * 3.0), 0, 2)]


func _appelle() -> void:
	ui.demande("L'appeler maintenant ?\nIl rentrera sans avoir fini son tour.", _rentre)


func _rentre() -> void:
	ui.salon.revient_de_balade(true)
