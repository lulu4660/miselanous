class_name Foyer
extends RefCounted
## La maison : ses pièces, et ce que chacune contient. Rien que des nombres et des noms, faciles à garder
## (partie.gd) ; c'est Salle qui les montre.
##
## Une pièce : {genre, nom, bornes, haut, sol, plafond, boiserie, papiers (4), trous, objets}
## Un trou dans un mur : {i, m, u, bas?, c, r?}  (quelle fenêtre ou porte, quel mur, où, ses rideaux)
## Un objet : {i, c, x, y, z, a, m?}, ou un tapis {t, c, x, z, a, g}  (m : le mur où il est accroché)


## Une pièce nue : quatre murs blancs, un parquet, une ampoule.
static func piece_vide(nom := "Salon", taille := Vector2(4.8, 4.6)) -> Dictionary:
	return {
		genre = "salon",
		nom = nom,
		bornes = [-taille.x * 0.5, -2.0, taille.x * 0.5, taille.y - 2.0],
		haut = 2.6,
		sol = {i = "chevrons", c = 0},
		plafond = "#F6F0E4",
		boiserie = "#F4EEE2",
		papiers = [{i = "uni", c = 2}, {i = "uni", c = 2}, {i = "uni", c = 2}, {i = "uni", c = 2}],
		trous =
		[
			{i = "porte_fenetre", c = 0, m = 0, u = -0.88},
			{i = "fenetre_campagne", c = 0, m = 1, u = 1.0},
		],
		objets = [{i = "ampoule", c = 0, x = 0.0, y = 2.6, z = taille.y * 0.5 - 2.0, a = 0.0}],
	}
