class_name PageInfos
extends Page
## Vos moments ensemble, les réglages, et les remerciements.

const CREDITS := (
	"Wisti est joué par lui-même.\n"
	+ "Modèle 3D de départ : « 3d modelling my cat: Fripouille » de guillaume.bolis (Sketchfab), "
	+ "licence CC BY 4.0, remodelé et animé pour ce jeu. "
	+ "Meubles et plantes : Poly Haven (CC0), repeints pour ce jeu. "
	+ "Écritures : Cabin (The Cabin Project Authors) et M PLUS Rounded 1c (The Rounded M+ Project "
	+ "Authors), licence OFL. Fait avec Godot Engine (licence MIT)."
)


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("brun", "Infos", Color("6d4620"))
	_barre(0, "Nos moments", Color("a9d3ea"), _moments)
	_barre(1, "Son : %s" % ("oui" if partie.son else "non"), Color("b9dfa0"), _son)
	_barre(2, "Vibrations : %s" % ("oui" if partie.vibrations else "non"), Color("f1e49c"), _vibre)
	_barre(3, "Merci à…", Color("f3b795"), _merci)


func _barre(k: int, mots: String, couleur: Color, action: Callable) -> void:
	var t := Ui.touche(corps, "", Ui.r(14 + k * 5, 37 + k * 37.5, 208, 33), action)
	var s := Ui.boite(couleur, 34, Color.WHITE, 6)
	s.shadow_color = Color(0.3, 0.25, 0.15, 0.22)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 4)
	Ui.plaque(t, Rect2(Vector2.ZERO, t.size), s)
	Ui.texte(t, mots, Ui.r(12, 0, 184, 33), 50, Color("55503f"), Ui.GRAS, HORIZONTAL_ALIGNMENT_LEFT)


func _son() -> void:
	partie.son = not partie.son
	ui.salon.applique()
	ui.refait()


func _vibre() -> void:
	partie.vibrations = not partie.vibrations
	ui.salon.applique()
	ui.refait()


func _moments() -> void:
	ui.va(PageTexte.new.bind(ui, "Nos moments", _souvenirs(), 46))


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

	func _init(i: Interface, titre: String, mots: String, taille: int) -> void:
		super(i, "fond_liste")
		bandeau("brun", titre, Color("6d4620"))
		var s := Ui.boite(Color(1, 1, 1, 0.9), 36, Color("dcc65a"), 3)
		Ui.plaque(corps, Ui.r(10, 36, 236, 148), s)
		Ui.recit(corps, mots, Ui.r(18, 41, 220, 138), taille)
