class_name Catalogue
## Toutes les affaires : leur nom, leur rayon, ce qu'on en dit, et leur prix au magasin.

const RAYONS := {
	jouets = "Jouets",
	soins = "Soins",
	douceurs = "Douceurs",
	tresors = "Trésors",
	musique = "Musique",
	horloge = "Horloge",
	livres = "Souvenirs",
}

## garde : on ne l'use pas ; il en suffit d'un.
const TOUT := {
	plumeau =
	{
		nom = "Plumeau",
		rayon = "jouets",
		garde = true,
		dit =
		(
			"Agite-le au bout de sa ficelle : pose le doigt et promène-le. "
			+ "Wisti guette, se tapit, puis il bondit."
		)
	},
	balle =
	{
		nom = "Balle rouge",
		rayon = "jouets",
		garde = true,
		dit =
		"Attrape-la, puis lance-la d'un coup de doigt. Elle rebondit, et Wisti lui court après."
	},
	souris =
	{
		nom = "Souris à ressort",
		rayon = "jouets",
		garde = true,
		prix = 90,
		dit = "Touche le sol : elle y file en zigzag. Wisti ne la quittera pas des yeux."
	},
	reflet =
	{
		nom = "Petit miroir",
		rayon = "jouets",
		garde = true,
		prix = 60,
		dit =
		(
			"Il attrape un rayon de soleil : promène la tache de lumière du bout du doigt, par terre, "
			+ "sur les meubles, sur les murs. Wisti la veut. Il ne l'aura jamais."
		)
	},
	bulles =
	{
		nom = "Bulles de savon",
		rayon = "jouets",
		garde = true,
		prix = 70,
		dit = "Garde le doigt posé à côté de lui : elles s'envolent. Lui, il les éclate."
	},
	carton =
	{
		nom = "Carton vide",
		rayon = "jouets",
		garde = true,
		prix = 40,
		dit =
		(
			"Le plus beau des cadeaux. Il reste sur le tapis : Wisti saute dedans, y dort, et "
			+ "guette par-dessus le bord. Touche-le ici pour le poser, ou pour le ranger."
		)
	},
	croquettes =
	{
		nom = "Croquettes",
		rayon = "soins",
		prix = 12,
		dit =
		"Un bol de croquettes, son repas de tous les jours. Pose-le, il viendra quand il a faim."
	},
	patee =
	{
		nom = "Pâtée au saumon",
		rayon = "soins",
		prix = 25,
		dit = "Un vrai festin ! Elle cale mieux que les croquettes, et il t'en sera reconnaissant."
	},
	eau =
	{
		nom = "Bol d'eau",
		rayon = "soins",
		garde = true,
		dit = "De l'eau bien fraîche, toujours à portée de patte."
	},
	brosse =
	{
		nom = "Brosse",
		rayon = "soins",
		garde = true,
		dit = "Passe-la doucement sur son dos, dans le sens du poil : il devient tout brillant."
	},
	friandise =
	{
		nom = "Petit poisson",
		rayon = "douceurs",
		prix = 18,
		dit = "Sa friandise préférée. Il arrive en courant, la queue bien droite."
	},
	herbe =
	{
		nom = "Herbe à chat",
		rayon = "douceurs",
		prix = 35,
		dit =
		(
			"Une pincée, pas plus ! Il la renifle, il se roule dedans, et après, "
			+ "mieux vaut lui laisser la place."
		)
	},
	musique =
	{
		nom = "Boîte à musique",
		rayon = "musique",
		garde = true,
		prix = 150,
		dit = "Une petite mélodie toute douce. Elle joue tant que la boîte est sortie."
	},
	horloge =
	{
		nom = "Horloge à aiguilles",
		rayon = "horloge",
		garde = true,
		dit = "La grande horloge ronde, avec ses chiffres rouges."
	},
	chiffres =
	{
		nom = "Horloge à chiffres",
		rayon = "horloge",
		garde = true,
		dit = "L'heure en chiffres dorés, facile à lire d'un coup d'œil."
	},
}

const LIVRES := {
	jouer =
	{
		nom = "Jouer avec Wisti",
		dit =
		(
			"Glisse le doigt sur lui : tu le caresses.\n"
			+ "Touche le sol ou un meuble : il y va.\n"
			+ "Glisse à côté de lui : tu tournes autour.\n"
			+ "Écarte deux doigts : tu t'approches."
		)
	},
	soigner =
	{
		nom = "Prendre soin de lui",
		dit =
		(
			"Il mange deux ou trois fois par jour, et boit souvent.\n"
			+ "Un peu de brosse garde son poil brillant.\n"
			+ "L'ampoule s'allume quand il lui manque quelque chose."
		)
	},
	langage =
	{
		nom = "Le langage du chat",
		dit =
		(
			"Queue bien droite : il est content de te voir.\n"
			+ "Yeux mi-clos : il a confiance en toi.\n"
			+ "Dos rond et poil dressé quand tu reviens : il est tout ému."
		)
	},
}

## Ce qu'il trouve en balade, et ce qu'en donne la brocante.
const TRESORS := {
	feuille =
	{nom = "Feuille rousse", prix = 8, dit = "Elle craque sous la patte. Il l'a portée ici."},
	plume =
	{nom = "Plume bleue", prix = 20, dit = "Tombée du ciel, promis. L'oiseau va très bien."},
	caillou =
	{nom = "Caillou rond", prix = 10, dit = "Tout lisse et tiède : il a dormi au soleil."},
	pigne =
	{nom = "Pomme de pin", prix = 14, dit = "Elle roule de travers, c'est ce qui est drôle."},
	bouchon = {nom = "Bouchon", prix = 12, dit = "Léger et bondissant : presque un jouet."},
	marron = {nom = "Marron", prix = 10, dit = "Il brille autant que lui."},
	ruban = {nom = "Ruban rouge", prix = 28, dit = "Trouvé sur le chemin. À qui était-il ?"},
	coquille = {nom = "Coquillage", prix = 35, dit = "Mais… jusqu'où est-il allé ?"},
}

const BOUTIQUES := {
	epicerie = {nom = "Épicerie", vend = ["croquettes", "patee", "friandise", "herbe"]},
	jouets = {nom = "Jouets", vend = ["bulles", "souris", "reflet", "carton"]},
	chansons = {nom = "Musique", vend = ["musique"]},
	brocante = {nom = "Brocante", vend = []},
}


static func du_rayon(rayon: String) -> Array[String]:
	var l: Array[String] = []
	for n: String in TOUT:
		if TOUT[n].rayon == rayon:
			l.append(n)
	return l
