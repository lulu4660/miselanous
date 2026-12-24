# gdlint: disable=max-returns
class_name Conseils
## Ce que dit l'ampoule : d'abord ce dont il a besoin, sinon une idée.

const IDEES := [
	"Glisse le doigt sur lui : il ronronne quand tu le caresses sous le menton.",
	"Touche le sol ou un meuble : il vient, ou il saute dessus.",
	"Glisse le doigt à côté de lui pour tourner autour, écarte deux doigts pour t'approcher.",
	"Sors son plumeau et agite-le doucement : il guette, puis il bondit.",
	"Lance-lui sa balle : il adore courir après.",
	"Quand il revient de balade, il te rapporte parfois un trésor.",
	"Touche son portrait : la vue s'approche tout près de lui.",
]

static var _i := -1


static func donne(p: Partie, c: Chat, avec: bool) -> String:
	if p.dehors():
		return "Wisti est dehors. Il reviendra tout seul, avec peut-être une surprise."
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
