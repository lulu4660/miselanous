class_name Betises
extends Node
## Il vient de faire une bêtise : ça se voit, ça se sent dans la main, et ça se note dans le carnet.

## Le carnet : le titre, ce qu'on en dit, et comment la voir quand on ne l'a pas encore vue.
const TOUTES := {
	folie =
	{
		nom = "Quart d'heure de folie",
		dit = "Il a traversé la pièce à fond, sans aucune raison.",
		aide = "Ça lui prend tout seul, quand il est en forme.",
	},
	glissade =
	{
		nom = "La glissade",
		dit = "Le virage était serré, et le parquet bien ciré.",
		aide = "Fais-le courir très vite, puis tourner d'un coup.",
	},
	culbute =
	{
		nom = "La culbute",
		dit = "Cul par-dessus tête, en pleine course.",
		aide = "Quand il est tout fou, il s'emmêle parfois les pattes.",
	},
	queue =
	{
		nom = "Après sa queue",
		dit = "Il a failli l'avoir. Puis la pièce s'est mise à tourner.",
		aide = "Il l'aperçoit parfois, au milieu de ses folies.",
	},
	manque =
	{
		nom = "Le saut manqué",
		dit = "Le buffet était un peu plus haut que prévu.",
		aide = "Tout fou, il saute sans bien regarder.",
	},
	dort =
	{
		nom = "Tombé du lit",
		dit = "Il rêvait qu'il courait. Le fauteuil s'est arrêté avant lui.",
		aide = "Regarde-le dormir en boule sur le fauteuil.",
	},
	voltige =
	{
		nom = "La voltige",
		dit = "Un saut périlleux, juste pour trois plumes.",
		aide = "Tiens son plumeau bien haut.",
	},
	rattrape =
	{
		nom = "Rattrapé au vol",
		dit = "Il tombait, et tes mains étaient là.",
		aide = "Quand il tombe, touche-le avant le sol.",
	},
	gobelet =
	{
		nom = "Le gobelet",
		dit = "Il t'a regardé droit dans les yeux. Et il l'a poussé.",
		aide = "Il y a un gobelet sur le buffet. Plus pour longtemps.",
	},
	bulle =
	{
		nom = "Pop !",
		dit = "Il la tenait. Mais où est-elle passée ?",
		aide = "Souffle-lui des bulles de savon.",
	},
	rouleau =
	{
		nom = "Le rouleau",
		dit = "Il voulait juste savoir où ça finissait. Au milieu du tapis.",
		aide = "Un rouleau de papier, au bord du buffet. Mauvaise idée.",
	},
	lumiere =
	{
		nom = "Extinction des feux",
		dit = "Clic. On ne voyait plus que deux yeux.",
		aide = "La nuit, la lampe du buffet est à portée de patte.",
	},
	papillon =
	{
		nom = "Sur le nez",
		dit = "Il l'a chassé partout. Il était sur son nez.",
		aide = "Parfois, un papillon entre par la fenêtre.",
	},
	rideau =
	{
		nom = "Le rideau",
		dit = "Monter, c'est facile. Redescendre, ça fait des bruits de griffes.",
		aide = "En pleine forme, il regarde le rideau d'un drôle d'air.",
	},
	ecran =
	{
		nom = "Toc, toc",
		dit = "Tu ne bougeais plus. Il est venu taper à la vitre.",
		aide = "Va le voir, et ne touche à rien. Attends un peu.",
	},
	minuit =
	{
		nom = "Folie de minuit",
		dit = "Toute la maison dort. Sauf lui, et au galop.",
		aide = "Même la nuit, ça peut lui prendre d'un coup.",
	},
	carton =
	{
		nom = "Dans le carton",
		dit = "Trop petit ? Jamais. C'est chez lui, maintenant.",
		aide = "Pose un carton vide sur le tapis.",
	},
	herbe =
	{
		nom = "Herbe à chat",
		dit = "Il s'est roulé dedans, et après, ça a été n'importe quoi.",
		aide = "L'épicerie en vend, en petits pots.",
	},
}
## Et ensuite, si ça peut servir : ce qu'on peut faire du bout du doigt.
const ASTUCES := {
	lumiere = "Touche une lampe pour rallumer.",
	rouleau = "Touche le papier : il se rembobine.",
}
const PRIME := 15  ## des pièces, la première fois
const REVOIR := 14.0  ## combien de temps on propose de revoir la chute (s)

var salon: Node3D
var revoir := 0.0  ## temps qu'il reste pour la revoir

var _a_dire: Array[String] = []
var _t_dit := 0.0
var _astuce := ""
var _dedans := false  ## il est dans le carton
var _vue := Vector3.ZERO  ## comment était la vue avant le ralenti


func _init(s: Node3D) -> void:
	salon = s


func _ready() -> void:
	for c: Chat in salon.duo.chats:
		c.folie.raconte.connect(note)
		c.cascade.heurt.connect(_heurt.bind(c))
		c.ralenti.pret.connect(
			func() -> void:
				if c == salon.chat:
					revoir = REVOIR
		)
		c.ralenti.fini.connect(_fin_du_film)
	salon.duo.change.connect(func() -> void: revoir = 0.0)
	salon.objets.bulle_eclatee.connect(
		func(par_lui: bool) -> void:
			if par_lui:
				note("bulle")
	)


## Une bêtise de plus dans le carnet.
func note(nom: String) -> void:
	if not TOUTES.has(nom) or salon.promenade:
		return
	var b: Dictionary = salon.partie.betises
	b[nom] = mini(int(b.get(nom, 0)) + 1, 999)
	if b[nom] == 1:
		_a_dire.append(nom)
		salon.partie.pieces += PRIME


## Combien il en a déjà fait de différentes.
static func vues(p: Partie) -> int:
	var n := 0
	for nom: String in TOUTES:
		n += int(int(p.betises.get(nom, 0)) > 0)
	return n


func _heurt(force: float, ou: Vector3, c: Chat) -> void:
	if force > 0.2:
		salon.effets.poussiere(ou, force)
	if salon.partie.vibrations and salon.ui.avec and c == salon.chat:
		Input.vibrate_handheld(int(lerpf(14.0, 46.0, force)), lerpf(0.15, 0.8, force))


func _process(delta: float) -> void:
	var c: Chat = salon.chat
	if c.ralenti.actif:
		_filme(delta)
		return
	revoir = maxf(revoir - delta, 0.0) if salon.ui.avec else 0.0
	if (
		c.cascade.actif()
		or c.porter.actif
		or salon.objets.sorti in Objets.JOUETS and c.jeu.fait != ""
	):
		revoir = 0.0 if c.cascade.actif() else revoir
	salon.ui.outils.montre_revoir(revoir > 0.0 and not salon.promenade)
	_annonce(delta)
	var dedans := false
	for l: Chat in salon.duo.chats:
		dedans = dedans or l.etage == Lieux.CARTON and l.allure.saut <= 0.0 and not l.porter.actif
	if dedans and not _dedans:
		note("carton")
	_dedans = dedans


## Quand il est relevé, et que rien d'autre n'est écrit.
func _annonce(delta: float) -> void:
	_t_dit = maxf(_t_dit - delta, 0.0)
	var libre: bool = salon.ui.avec and not salon.ui.occupe() and not salon.promenade
	if _t_dit > 0.0 or not libre or salon.chat.cascade.actif():
		return
	if _astuce != "":
		if salon.piece.eteint if _astuce == "lumiere" else salon.farces.rouleau.en_vrac():
			salon.ui.bulle(ASTUCES[_astuce], "betise_" + _astuce, 4.6)
			_t_dit = 5.5
		_astuce = ""
		return
	if _a_dire.is_empty():
		return
	var nom: String = _a_dire.pop_front()
	_t_dit = 5.5
	_astuce = nom if ASTUCES.has(nom) else ""
	Bruits.joue("gagne")
	salon.ui.bulle("Nouvelle bêtise : %s !" % TOUTES[nom].nom, "betise_" + nom, 4.6)


# ---------------------------------------------------------------- le ralenti


func rejoue() -> void:
	var r: Ralenti = salon.chat.ralenti
	r.joue()
	if not r.actif:
		return
	revoir = 0.0
	_vue = Vector3(salon._lacet_voulu, salon._tangage_voulu, salon._recul_voulu)
	salon.objets.visible = false
	salon.ui.efface_bulle()
	salon.ui.outils.au_ralenti(true)
	Bruits.joue("ouvre")


## La vue tourne doucement autour de lui, d'un peu plus près.
func _filme(delta: float) -> void:
	var k: float = salon.chat.ralenti.ou_en_est()
	salon._t_vue = 0.0
	salon._lacet_voulu = clampf(_vue.x, -0.5, 0.5) + lerpf(-0.28, 0.28, smoothstep(0.0, 1.0, k))
	salon._tangage_voulu = lerpf(0.12, 0.24, k)
	salon._recul_voulu = move_toward(salon._recul_voulu, 1.45, delta * 0.6)
	salon.ui.outils.avance_du_film(k)


func _fin_du_film() -> void:
	salon._lacet_voulu = _vue.x
	salon._tangage_voulu = _vue.y
	salon._recul_voulu = _vue.z
	salon.objets.visible = true
	salon.ui.outils.au_ralenti(false)
	revoir = REVOIR * 0.5
