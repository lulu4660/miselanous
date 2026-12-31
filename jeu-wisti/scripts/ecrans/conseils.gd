# gdlint: disable=max-returns
class_name Conseils
## Ce que dit l'ampoule : d'abord ce dont il a besoin, sinon une idée.

const IDEES := [
	"Glisse le doigt sur lui : il ronronne quand tu le caresses sous le menton.",
	"Touche le sol ou un meuble : il vient, ou il saute dessus.",
	"Glisse le doigt à côté de lui pour tourner autour, écarte deux doigts pour t'approcher.",
	"Laisse ton doigt posé sur lui sans bouger : tu le prends dans tes bras.",
	"Une fois dans tes bras, ne bouge plus : il se blottit et il ronronne.",
	"Porte-le au-dessus du fauteuil ou du buffet, et lâche-le : il retombe sur ses pattes.",
	"Sors son plumeau et agite-le doucement : il guette, il bondit, il s'y accroche.",
	"Lance-lui sa balle : il court après, la fait rouler, et parfois il te la rapporte.",
	"Pose un carton vide sur le tapis : Affaires, puis Jouets. Il ne résistera pas longtemps.",
	"Avec le petit miroir, fais courir la lumière, puis change de côté d'un coup !",
	"L'appareil photo est juste sous moi. Tes photos t'attendent dans Affaires, puis Souvenirs.",
	"Ses bêtises sont notées dans un carnet : Affaires, puis Souvenirs. Il y en a douze à voir.",
	"Il vient de tomber ? Touche « revoir » : tu verras sa chute au ralenti.",
	"S'il tombe, touche-le avant qu'il n'arrive par terre : tu le rattrapes au vol.",
	"Prends-le par le ventre, ou par les épaules : il ne pend pas de la même façon.",
	"Emmène-le en balade : Sortir, puis Balade. Tu traces le chemin, et il te suit en laisse.",
	"Touche son portrait : la vue s'approche tout près de lui.",
]

const MAISON := [
	"Touche « Aménager » : meubles, papiers peints, sols, fenêtres, tout peut changer.",
	"Deux doigts qui s'écartent, et tu vois un meuble de tout près quand tu aménages.",
	"Le petit plan bleu, en haut : tu peux y agrandir la pièce, ou en construire une autre.",
	"Les défis rapportent des pièces, et parfois un meuble : la feuille, en haut.",
	"Touche une porte-fenêtre : ils y courent, et vous voilà au jardin.",
	"Le jardin aussi s'aménage : arbres, fleurs, bassins, clôtures, allées... jusqu'à la façade.",
	"Un chat assis devant la porte ? Il demande à sortir.",
	"La chatière, au bas du mur : ils sortent et ils rentrent quand ils veulent. Touche-la !",
	"Quand tu n'es pas là, ils vivent leur vie. Tout est noté : Affaires, Souvenirs, Leur journal.",
	"Une bibliothèque, un tapis, un coussin au soleil : ils y trouveront vite leur place.",
]

## Ce qu'on raconte : des surprises sont cachées, en voilà des bouts.
const RUMEURS := [
	"On raconte que le chat du titre est très chatouilleux. Surtout du nez.",
	"Luciano tient beaucoup à ses lunettes. N'y touche pas trop souvent...",
	"Le carton est livré vide. Normalement.",
	"Il y a un portrait très majestueux au magasin. Essaie donc de le revendre.",
	"Entre chats, on se salue en secret : le nez, une oreille, l'autre, et encore le nez.",
	"Un miroir par terre, et le voilà qui s'admire. Regarde bien son reflet.",
	"Les soirs de pleine lune, les chats du jardin ont des choses à se dire.",
	"Certains matins, il y a quelqu'un de plus au jardin. Marche doucement.",
	"Quand il neige pour de vrai dehors, va faire un tour au jardin.",
	"Il y a des jours qui comptent plus que les autres. La maison s'en souvient.",
]

const A_DEUX := [
	"Touche l'autre chat, ou son petit portrait rond : c'est de lui que tu t'occupes.",
	"Laisse-les vivre : ils se saluent, se courent après, et parfois ils dorment ensemble.",
]

const DEHORS := [
	"Pose le doigt n'importe où et glisse : Wisti va par là. Plus tu t'écartes, plus il va vite.",
	"Lève le doigt : il reprend tout seul le chemin de la carte.",
	"Touche un endroit : il y va, et il s'y arrête un instant.",
	"Un petit coup sec vers le bas, et il s'arrête pour te regarder.",
	"Les « ? » de la carte cachent une surprise. D'autres ne sont pas dessinés !",
	"Une lueur dans l'herbe ? Mène-le par là : il y a quelque chose à trouver.",
	"Tu peux le caresser en chemin, et écarter deux doigts pour t'approcher.",
]

static var _i := -1
static var _j := -1


static func dehors() -> String:
	_j = (_j + 1) % DEHORS.size()
	return DEHORS[_j]


static func donne(p: Partie, c: Chat, avec: bool) -> String:
	if p.ventre < 0.30:
		return Duo.dit("Wisti a faim ! Sors ses croquettes : Affaires, puis Soins.")
	if p.soif < 0.30:
		return Duo.dit("Wisti a soif. Pose-lui un bol d'eau : Affaires, puis Soins.")
	if p.jeu < 0.30:
		return Duo.dit("Wisti s'ennuie ! Son plumeau, sa balle, une balade… il n'attend que toi.")
	if p.poil < 0.30:
		return "Son poil est tout en bataille. Un coup de brosse lui ferait du bien."
	if c.compagnon:  # et l'autre, comment va-t-il ?
		var b: Dictionary = p.besoins[c.compagnon.qui]
		var son_nom: String = Duo.NOMS[c.compagnon.qui]
		if minf(b.ventre, b.soif) < 0.30:
			var mal := "faim" if b.ventre < 0.30 else "soif"
			return "%s a %s ! Touche-le, puis ouvre Affaires et Soins." % [son_nom, mal]
		if b.jeu < 0.30:
			return "%s s'ennuie ! Touche-le, et joue un peu avec lui." % son_nom
	if Litiere.combien(p.foyer) >= Litiere.SALE:
		return "Leur litière aurait besoin d'un coup de pelle ! Touche « litière », puis « nettoyer »."
	if avec and c.etat == "rond":
		return "Chut… il dort. Une caresse douce le réveillera sans le fâcher."
	if avec and c.excitation > 0.5:
		return "Regarde ses pupilles toutes rondes : il a très envie de jouer !"
	var toutes := MAISON + IDEES + (A_DEUX if c.compagnon else [])
	_i += 1
	if _i % 4 == 3:  # de temps en temps, une rumeur
		return RUMEURS[(_i / 4) % RUMEURS.size()]
	return toutes[(_i - _i / 4) % toutes.size()]


## Le tout premier mot : la maison est vide, et elle est à toi.
static func bienvenue(connu: bool, eux: String) -> String:
	if connu:
		return (
			"Grande nouvelle : la maison est à toi ! Tout est vide.\n"
			+ (
				"Tes anciens meubles t'attendent dans la réserve, avec %d pièces."
				% Maisonnee.ETRENNES
			)
		)
	return (
		"Voici %s. Leur maison est encore toute vide !\n" % eux
		+ "Voilà %d pièces et quelques affaires pour commencer.\n" % Maisonnee.BOURSE
		+ "Leur coin litière, juste à côté, est déjà prêt."
	)
