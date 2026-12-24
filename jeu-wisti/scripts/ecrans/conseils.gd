# gdlint: disable=max-returns
class_name Conseils
## Ce que dit l'ampoule : d'abord ce dont il a besoin, sinon une idée.

const IDEES := [
	"Glisse le doigt sur lui : il ronronne quand tu le caresses sous le menton.",
	"Touche le sol ou un meuble : il vient, ou il saute dessus.",
	"Glisse le doigt à côté de lui pour tourner autour, écarte deux doigts pour t'approcher.",
	"Sors son plumeau et agite-le doucement : il guette, puis il bondit.",
	"Lance-lui sa balle : il adore courir après.",
	"Emmène-le en balade : Sortir, puis Balade. Tu traces le chemin, et il te suit en laisse.",
	"Touche son portrait : la vue s'approche tout près de lui.",
]

const DEHORS := [
	"Pose le doigt devant Wisti et garde-le posé : il va où tu le conduis. Plus loin, il trotte.",
	"Lève le doigt : il reprend tout seul le chemin de la carte.",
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
		return "Wisti a faim ! Sors ses croquettes : Affaires, puis Soins."
	if p.soif < 0.30:
		return "Wisti a soif. Pose-lui un bol d'eau : Affaires, puis Soins."
	if p.poil < 0.30:
		return "Son poil est tout en bataille. Un coup de brosse lui ferait du bien."
	if avec and c.etat == "rond":
		return "Chut… il dort. Une caresse douce le réveillera sans le fâcher."
	if avec and c.excitation > 0.5:
		return "Regarde ses pupilles toutes rondes : il a très envie de jouer !"
	_i = (_i + 1) % IDEES.size()
	return IDEES[_i]
