class_name Guide
extends Control
## Les premiers pas : une main montre le geste, un petit mot l'explique, et on essaie quand on
## veut. Rien n'est bloqué ; ce qu'on a déjà fait n'est plus montré.

## Dans l'ordre : ce qu'on dit, le dessin, et la main (ou l'anneau) qui montre.
const PAS := {
	amenager = ["Touche « Aménager » pour meubler la pièce.", "amenager"],
	litiere = ["Touche « litière » : ils ont leur petit coin à eux !", "litiere"],
	voir = ["Touche le rond doré : tu vas le voir de tout près.", "main"],
	caresse = ["Fais glisser ton doigt sur lui, tout doucement.", "main"],
	appelle = ["Touche le tapis : il vient où tu l'appelles.", "main"],
	porte = ["Pose ton doigt sur lui sans bouger : tu le prends dans tes bras.", "poing"],
	joue = ["Il a envie de jouer ! Ouvre ses affaires, puis ses jouets.", "affaires"],
	sortir = ["Et si vous alliez vous promener ? Touche « Sortir ».", "sortir"],
}
## La première fois qu'on sort un objet : comment s'en servir.
const OBJETS := {
	plumeau = "Fais danser les plumes avec ton doigt : il va bondir !",
	balle = "Attrape la balle, puis lance-la d'un coup de doigt.",
	souris = "Pose ton doigt au sol : la souris file jusque-là.",
	reflet = "Promène la lumière avec ton doigt : il va lui courir après !",
	bulles = "Garde ton doigt posé à côté de lui : les bulles s'envolent.",
	brosse = "Passe la brosse sur son dos, dans le sens du poil.",
}
const ATTEND := 1.6  ## tout doit être calme avant de montrer
const INSISTE := 11.0  ## puis on se tait un moment
const REPOS := 30.0

var ui: Interface
var montre := ""  ## ce qu'on montre en ce moment

var _t := 0.0
var _calme := 0.0
var _repos := 0.0
var _cajole := -1.0
var _doigt: TextureRect
var _anneau := 0.0
var _ou := Vector2.ZERO


func _init(i: Interface) -> void:
	ui = i
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doigt = Ui.image(self, "main", Rect2(0, 0, 170, 170))
	_doigt.pivot_offset = Vector2(85, 60)
	_doigt.modulate.a = 0.0


## Il l'a fait : on n'en parle plus.
func fait(quoi: String) -> void:
	if ui.partie.sait.has(quoi):
		return
	ui.partie.sait[quoi] = true
	if quoi == montre:
		montre = ""
		_calme = -1.5
		ui.efface_bulle()
		if quoi != "voir":
			Bruits.joue("gagne")


## Un objet vient de sortir pour la première fois.
func objet(nom: String) -> void:
	if not OBJETS.has(nom) or ui.partie.sait.has("objet_" + nom):
		return
	ui.partie.sait["objet_" + nom] = true
	ui.bulle(OBJETS[nom], Luciano.portrait("objet_" + nom), 5.5)


## Le premier geste qu'il ne connaît pas encore, si c'est le moment d'en parler.
func _prochain() -> String:
	var s: Node3D = ui.salon
	if s.promenade or ui.occupe() or s.objets.sorti != "":
		return ""
	for nom: String in PAS:
		if ui.partie.sait.has(nom):
			continue
		return nom if _c_est_le_moment(nom, s.chat) else ""
	return ""


func _c_est_le_moment(nom: String, chat: Chat) -> bool:
	if nom in ["amenager", "litiere", "voir", "sortir"]:
		return ui.a_la_maison()
	if not ui.avec or chat.etat in ["marche", "saut"]:
		return false
	match nom:
		"appelle":
			return chat.etage == Lieux.SOL
		"porte":
			return chat.porter.peut()
		"joue":
			return chat.etat not in Chat.DORMEUSES
	return true


func _process(delta: float) -> void:
	_constate()
	var libre: bool = ui.salon._mode == "" and not ui.salon.maison.balou.la()
	var nom := _prochain()
	_repos -= delta
	if montre == "":
		_calme = _calme + delta if libre and nom != "" else minf(_calme, 0.0)
		if _calme > ATTEND and _repos <= 0.0:
			montre = nom
			_t = 0.0
			ui.bulle(PAS[nom][0], Luciano.portrait(PAS[nom][1]), INSISTE)
	elif nom != montre or _t > INSISTE:
		if nom != montre:
			ui.efface_bulle()
		montre = ""
		_calme = 0.0
		_repos = REPOS if _t > INSISTE else 2.0
	_t += delta
	var voit := montre != "" and libre
	_doigt.modulate.a = move_toward(_doigt.modulate.a, 1.0 if voit else 0.0, delta * 4.0)
	if voit:
		_mime()
	elif _anneau > 0.0:
		_anneau = 0.0
		queue_redraw()


## Ce qu'on fait sans y penser compte aussi.
func _constate() -> void:
	var s: Node3D = ui.salon
	if s.promenade == null and ui.partie.foyer.ici().genre == Foyer.LITIERE:
		fait("litiere")
	if ui.avec and s.promenade == null:
		fait("voir")
		if _cajole < 0.0:
			_cajole = ui.partie.temps_cajole
		if ui.partie.temps_cajole - _cajole > 2.2 and s._mode != "porte":
			fait("caresse")
	if s._mode == "porte" and s._appui > 1.2:
		fait("porte")
	if s.objets.sorti in Objets.JOUETS:
		fait("joue")
	if s.promenade or ui.page() is PageSortir:
		fait("sortir")


## La main fait le geste, là où il faut le faire.
func _mime() -> void:
	var s: Node3D = ui.salon
	var chat: Chat = s.chat
	var x := fposmod(_t, 2.2) / 2.2
	var presse := 0.0  # 1 : le doigt appuie
	match montre:
		"caresse":  # de la nuque aux reins, puis elle revient en l'air
			var va := smoothstep(0.10, 0.62, x)
			var dos := chat.visage().lerp(chat.croupe(), lerpf(0.30, 1.0, va))
			_ou = _ecran(dos + Vector3(0, 0.05, 0))
			presse = smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.62, 0.72, x))
		"appelle":
			var place := Rect2(ui.cadre.position, ui.cadre.size).grow(-150.0)
			var cote := -0.26 if chat.position.x > 0.0 else 0.26
			_ou = _ecran(Vector3(chat.position.x + cote, 0.0, chat.position.z + 0.16))
			_ou = _ou.clamp(place.position, place.end)
			presse = smoothstep(0.30, 0.38, x) * (1.0 - smoothstep(0.46, 0.56, x))
		"porte":
			_ou = _ecran(chat.visage().lerp(chat.croupe(), 0.55))
			presse = smoothstep(0.08, 0.18, x) * (1.0 - smoothstep(0.90, 0.98, x))
		_:
			_ou = ui.ou_est(montre)
			presse = smoothstep(0.30, 0.38, x) * (1.0 - smoothstep(0.46, 0.56, x))
	_doigt.position = _ou - Vector2(85, 40) + Vector2(16, 26) * (1.0 - presse)
	_doigt.scale = Vector2.ONE * lerpf(1.10, 0.94, presse)
	_anneau = x if montre in ["porte"] else smoothstep(0.34, 0.85, x)
	queue_redraw()


func _ecran(p: Vector3) -> Vector2:
	return ui.depuis_piece(ui.salon.camera.unproject_position(p))


func _draw() -> void:
	if montre == "" or _anneau <= 0.0:
		return
	var or_clair := Color("ffd874")
	if montre == "porte":  # l'anneau se remplit pendant qu'on tient
		var plein := smoothstep(0.15, 0.80, _anneau)
		draw_arc(_ou, 96.0, 0.0, TAU, 64, Color(1, 1, 1, 0.35), 12.0, true)
		draw_arc(_ou, 96.0, -PI * 0.5, -PI * 0.5 + TAU * plein, 64, or_clair, 12.0, true)
	elif montre != "caresse":  # une onde s'ouvre là où le doigt a touché
		var c := Color(or_clair, 0.9 * (1.0 - _anneau))
		draw_arc(_ou, lerpf(40.0, 150.0, _anneau), 0.0, TAU, 64, c, 10.0, true)
