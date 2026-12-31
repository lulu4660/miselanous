class_name Surprises
extends Node
## Les petites surprises cachées dans le jeu. Chacune vit de son côté ; ici, on les réunit, et on
## leur dit quand le moment est bon.

const SECRETS := [
	"lunettes",
	"carton",
	"roi",
	"patte",
	"miroir",
	"lune",
	"balou",
	"neige",
	"logo",
	"fete",
	"nouvel_an",
]

var salon: Node3D
var nouvel_an: NouvelAn
var carton: DansLeCarton
var tape_la: TapeLa
var miroir: MiroirMalin
var lune: ClairDeLune
var matin: MatinDeBalou
var neige: ChatDeNeige
var fete: JourDeFete
var lettre: Lettre
var doigt: PetitCoup
var _vers := Vector3.ZERO
var _montre := 0.0
var _k := 0.0
var _a_dire := 0.0  ## un secret vient d'être trouvé : on le dit quand la scène est finie


func _init(s: Node3D) -> void:
	salon = s
	name = "Surprises"
	doigt = PetitCoup.new(s)
	nouvel_an = NouvelAn.new(self)
	carton = DansLeCarton.new(self)
	tape_la = TapeLa.new(self)
	miroir = MiroirMalin.new(self)
	lune = ClairDeLune.new(self)
	matin = MatinDeBalou.new(self)
	neige = ChatDeNeige.new(self)
	fete = JourDeFete.new(self)
	lettre = Lettre.new(self)


func _ready() -> void:
	add_child(nouvel_an)
	add_child(carton)
	add_child(tape_la)
	add_child(miroir)
	add_child(lune)
	add_child(matin)
	add_child(neige)
	add_child(fete)
	add_child(lettre)
	add_child(doigt)


func _process(delta: float) -> void:
	_montre -= delta
	_k = move_toward(_k, 1.0 if _montre > 0.0 else 0.0, delta * 1.1)
	if _a_dire <= 0.0:
		return
	_a_dire -= delta
	if _a_dire <= 0.0:
		if not tranquille() or scene():
			_a_dire = 1.5
			return
		var n: int = trouves().size()
		var tout := possibles().size()
		Bruits.joue("gagne")
		salon.ui.bulle(
			(
				"Tu as trouvé tous les secrets !\nBravo."
				if n >= tout
				else "Secret trouvé !\n%d sur %d." % [n, tout]
			)
		)


## L'une d'elles se joue en ce moment.
func scene() -> bool:
	return [nouvel_an, carton, tape_la, miroir, lune, matin].any(
		func(n: Node) -> bool: return n.en_cours
	)


## On vient d'entrer dans une autre pièce, le rideau est encore tiré.
func change_de_piece() -> void:
	neige.apparait()
	fete.oublie()
	lettre.oublie()
	matin.change_de_piece()


## On va déplacer les meubles (ou on vient de finir) : ce qui n'en est pas un s'écarte, et revient.
func laisse_la_place(oui: bool) -> void:
	if oui:
		neige.disparait()
		fete.range_tout()
		lettre.range_tout()
	else:
		neige.apparait()


## Les secrets qui existent dans ce jeu-ci.
func possibles() -> Array:
	return SECRETS + (["lettre"] if Lettre.existe() else [])


func trouves() -> Dictionary:
	if salon.partie.sait.get("secrets") is not Dictionary:
		salon.partie.sait["secrets"] = {}
	return salon.partie.sait["secrets"]


## La première fois qu'on tombe sur un secret.
func trouve(nom: String) -> void:
	var l := trouves()
	if l.has(nom):
		return
	l[nom] = true
	_a_dire = 5.0


## On est à la maison, tranquille : ni refuge, ni promenade, ni page ouverte, ni message.
func tranquille() -> bool:
	return chez_nous() and salon.ui.a_la_maison() and not salon.ui.occupe()


## On est dans la pièce ou au jardin, même un menu ouvert.
func chez_nous() -> bool:
	if salon.refuge or salon.promenade or salon.ui.ouverture or salon.maison.en_main():
		return false
	return salon.is_inside_tree() and not salon.duo.chats.is_empty()


## Balou est là, ou un chat est dans les bras : on attend.
func libre() -> bool:
	return tranquille() and not salon.maison.balou.la() and not salon.chat.porter.actif


## Un petit coup de doigt dans la pièce : vrai si une surprise était dessous.
func touche(p: Vector2) -> bool:
	return libre() and (lettre.touche(p) or neige.touche(p) or fete.touche(p))


## Celui qui est de l'autre côté du mur revient tout de suite.
func appelle_l_absent() -> void:
	var allees: Allees = salon.maison.allees
	var c := allees.absent()
	if c and allees._attendu != c:
		allees.appelle(c)
		allees._t[c.qui] = 0.0


## La vue s'occupe un moment d'autre chose que du chat.
func cadre(but: Vector3) -> Vector3:
	but = but if _k <= 0.0 else but.lerp(_vers, 0.85 * smoothstep(0.0, 1.0, _k))
	return nouvel_an.cadre(but)


## Il se passe quelque chose là : la vue y va tant qu'on le redit, et revient ensuite.
func montre(ou: Vector3) -> void:
	_vers = ou if _k <= 0.0 else _vers.lerp(ou, 0.1)
	_montre = 0.3
