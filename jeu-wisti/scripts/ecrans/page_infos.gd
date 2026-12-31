class_name PageInfos
extends Page
## Vos moments ensemble, les réglages, et les remerciements.

const CREDITS := (
	"Wisti et Bibou sont joués par eux-mêmes.\n"
	+ "Modèle 3D de départ : « 3d modelling my cat: Fripouille » de guillaume.bolis (Sketchfab), "
	+ "licence CC BY 4.0, remodelé et animé pour ce jeu. "
	+ "Meubles et plantes : Poly Haven (CC0), repeints pour ce jeu. "
	+ "Le temps qu'il fait : Open-Meteo.com et MET Norway (CC BY 4.0). "
	+ "Écritures : Cabin (The Cabin Project Authors) et M PLUS Rounded 1c (The Rounded M+ Project "
	+ "Authors), licence OFL. Fait avec Godot Engine (licence MIT)."
)


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("brun", "Infos", Color("6d4620"))
	_demi(0, 0, "Nos moments", Color("a9d3ea"), _moments)
	_demi(0, 1, Heure.NOMS[partie.heure], Color("f6cf8a"), _heure)
	_demi(1, 0, "Parties", Color("f7dba0"), ui.va.bind(PageParties.new.bind(ui)))
	_demi(1, 1, "Les gestes", Color("c4e3d0"), _gestes)
	_demi(2, 0, "Son : " + _oui(partie.son), Color("b9dfa0"), _son)
	_demi(2, 1, "Musique : " + _oui(partie.musique), Color("d3c3ea"), _musique)
	_demi(3, 0, "Vibrations : " + _oui(partie.vibrations), Color("f1e49c"), _vibre)
	_demi(3, 1, "Nouvelles : " + _oui(_nouvelles_la()), Color("f7c1cb"), _nouvelles)
	_demi(4, 0, "FPS : " + _oui(partie.compteur), Color("bcd8e6"), _compte)
	_demi(4, 1, "Merci à…", Color("f3b795"), _merci)


static func _oui(v: bool) -> String:
	return "oui" if v else "non"


## Deux réglages côte à côte.
func _demi(k: int, cote: int, mots: String, couleur: Color, action: Callable) -> void:
	_plaque(Ui.r(14 + k * 4 + cote * 106, 34 + k * 31, 102, 27.5), mots, couleur, action)


func _plaque(place: Rect2, mots: String, couleur: Color, action: Callable) -> void:
	var t := Ui.touche(corps, "", place, action)
	var s := Ui.boite(couleur, 34, Color.WHITE, 6)
	s.shadow_color = Color(0.3, 0.25, 0.15, 0.22)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 4)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	var large := place.size.x / Ui.P - 14.0
	Ui.texte(
		t, mots, Ui.r(9, 0, large, 27.5), 46, Color("55503f"), Ui.GRAS, HORIZONTAL_ALIGNMENT_LEFT
	)


func _son() -> void:
	partie.son = not partie.son
	ui.salon.applique()
	ui.refait()


func _musique() -> void:
	partie.musique = not partie.musique
	ui.salon.applique()
	ui.refait()


func _vibre() -> void:
	partie.vibrations = not partie.vibrations
	ui.salon.applique()
	ui.refait()


## Le nombre d'images par seconde, dans un coin de l'écran.
func _compte() -> void:
	partie.compteur = not partie.compteur
	ui.salon.applique()
	ui.refait()


func _nouvelles_la() -> bool:
	return partie.nouvelles and Nouvelles.permises()


## Les petits messages qu'ils envoient quand le jeu est fermé.
func _nouvelles() -> void:
	partie.sait["nouvelles"] = true
	if Nouvelles.module() == null:
		ui.message("Leurs nouvelles arrivent sur un téléphone Android.")
		return
	if _nouvelles_la():
		partie.nouvelles = false
	elif partie.nouvelles and not Nouvelles.permises():
		Nouvelles.module().reglages()
	else:
		ui.salon.vie.accepte()
	ui.salon.sauve()
	ui.refait()


## La lumière chez lui : la vraie heure, ou celle qu'on préfère.
func _heure() -> void:
	ui.va(PageHeure.new.bind(ui))


## Revoir les premiers pas : la main montre à nouveau chaque geste.
func _gestes() -> void:
	var su := {}
	for quoi: String in ["bibou", "maison", "jardin", "refuge", "nouvelles"]:  # c'est déjà fait
		if partie.sait.has(quoi):
			su[quoi] = partie.sait[quoi]
	partie.sait = su
	ui.maison()
	ui.message("La main te remontre les gestes, un par un.\nEssaie-les quand tu veux.")


func _moments() -> void:
	var plus := Callable()
	if partie.grandi < 0 and ui.salon.duo.deux():  # on ne l'a pas encore vécue
		plus = Refuge.y_va.bind(ui.salon)
	ui.va(PageTexte.new.bind(ui, "Nos moments", _souvenirs(), 46 if plus.is_null() else 40, plus))


func _souvenirs() -> String:
	var tresors := 0
	for n: String in partie.tresors:
		tresors += int(partie.tresors[n])
	var minutes := int(partie.temps_cajole / 60.0)
	var mots := "%s\n\nJours ensemble : %d\nMinutes de caresses : %d\nRepas partagés : %d"
	mots += "\nBalades : %d\nTrésors gardés : %d"
	return mots % [partie.mot_lien(), partie.jours, minutes, partie.repas, partie.balades, tresors]


func _merci() -> void:
	ui.va(PageTexte.new.bind(ui, "Merci à…", CREDITS, 31))


## Une page de texte.
class PageTexte:
	extends Page

	func _init(i: Interface, titre: String, mots: String, taille: int, plus := Callable()) -> void:
		super(i, "fond_liste")
		bandeau("brun", titre, Color("6d4620"))
		var s := Ui.boite(Color(1, 1, 1, 0.9), 36, Color("dcc65a"), 3)
		Ui.plaque(corps, Ui.r(10, 36, 236, 148), s)
		Ui.recit(corps, mots, Ui.r(18, 41, 220, 138), taille)
		if plus.is_valid():
			Ui.bouton(corps, "Vivre leur adoption", Ui.r(62, 155, 132, 25), Color("6fbf46"), plus)
