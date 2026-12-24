class_name PlanQuartier
extends RefCounted
## Le quartier : écrit par atelier/quartier/plan.py, ne pas modifier à la main.

const COIN := Vector2(-20, -16)  ## le nord-ouest de la carte
const TAILLE := Vector2(40, 32)  ## en mètres
const CROISEMENTS: Array[Vector2] = [
	Vector2(-3, 13),  ## 0 maison
	Vector2(-3, 11),  ## 1 porte
	Vector2(-14.2, 11),  ## 2 ouest
	Vector2(-8.3, 8),  ## 3 allee
	Vector2(8.4, 11),  ## 4 est
	Vector2(15.2, 10.2),  ## 5 coin
	Vector2(9.6, 5),  ## 6 place_s
	Vector2(6.1, 1.5),  ## 7 place_o
	Vector2(13.1, 1.5),  ## 8 place_e
	Vector2(9.6, -2),  ## 9 place_n
	Vector2(-9.2, 5),  ## 10 chene_s
	Vector2(-5.9, 1.6),  ## 11 chene_e
	Vector2(-13.2, 1.6),  ## 12 chene_o
	Vector2(-9.6, -1.4),  ## 13 chene_n
	Vector2(-10.6, -5.6),  ## 14 etang
	Vector2(-5.4, -9.4),  ## 15 pont
	Vector2(-0.6, -7.4),  ## 16 potager_o
	Vector2(6.9, -7),  ## 17 potager_e
	Vector2(13.6, -8.2),  ## 18 marche
]
## de, vers, les points du chemin
const CHEMINS := [
	[
		0,
		1,
		[
			Vector2(-3, 13),
			Vector2(-3, 12.54),
			Vector2(-3, 12.08),
			Vector2(-3, 11.62),
			Vector2(-3, 11.15),
			Vector2(-3, 11),
		]
	],
	[
		2,
		1,
		[
			Vector2(-14.2, 11),
			Vector2(-13, 11.04),
			Vector2(-11.8, 11.08),
			Vector2(-10.6, 11.12),
			Vector2(-9.4, 11.14),
			Vector2(-8.2, 11.15),
			Vector2(-7, 11.13),
			Vector2(-5.8, 11.09),
			Vector2(-4.6, 11.05),
			Vector2(-3.4, 11.01),
			Vector2(-3, 11),
		]
	],
	[
		1,
		4,
		[
			Vector2(-3, 11),
			Vector2(-1.8, 10.96),
			Vector2(-0.61, 10.92),
			Vector2(0.59, 10.88),
			Vector2(1.79, 10.86),
			Vector2(3.01, 10.85),
			Vector2(4.24, 10.87),
			Vector2(5.49, 10.91),
			Vector2(6.74, 10.95),
			Vector2(7.99, 10.99),
			Vector2(8.4, 11),
		]
	],
	[
		4,
		5,
		[
			Vector2(8.4, 11),
			Vector2(9.23, 11.01),
			Vector2(10.07, 11.04),
			Vector2(10.9, 11.06),
			Vector2(11.7, 11.04),
			Vector2(12.44, 10.97),
			Vector2(13.12, 10.83),
			Vector2(13.75, 10.65),
			Vector2(14.37, 10.45),
			Vector2(14.99, 10.26),
			Vector2(15.2, 10.2),
		]
	],
	[
		5,
		8,
		[
			Vector2(15.2, 10.2),
			Vector2(15.26, 9.66),
			Vector2(15.35, 9.13),
			Vector2(15.42, 8.59),
			Vector2(15.43, 8.01),
			Vector2(15.37, 7.38),
			Vector2(15.21, 6.67),
			Vector2(14.99, 5.91),
			Vector2(14.74, 5.14),
			Vector2(14.48, 4.42),
			Vector2(14.23, 3.78),
			Vector2(13.96, 3.18),
			Vector2(13.67, 2.62),
			Vector2(13.38, 2.07),
			Vector2(13.1, 1.5),
		]
	],
	[
		4,
		6,
		[
			Vector2(8.4, 11),
			Vector2(8.4, 10.51),
			Vector2(8.39, 10.03),
			Vector2(8.39, 9.55),
			Vector2(8.43, 9.01),
			Vector2(8.55, 8.38),
			Vector2(8.74, 7.66),
			Vector2(8.99, 6.88),
			Vector2(9.26, 6.06),
			Vector2(9.52, 5.26),
			Vector2(9.6, 5),
		]
	],
	[
		1,
		3,
		[
			Vector2(-3, 11),
			Vector2(-3.24, 10.62),
			Vector2(-3.47, 10.22),
			Vector2(-3.71, 9.84),
			Vector2(-3.99, 9.5),
			Vector2(-4.32, 9.21),
			Vector2(-4.71, 9),
			Vector2(-5.14, 8.83),
			Vector2(-5.6, 8.68),
			Vector2(-6.05, 8.55),
			Vector2(-6.49, 8.41),
			Vector2(-6.94, 8.3),
			Vector2(-7.39, 8.2),
			Vector2(-7.85, 8.1),
			Vector2(-8.3, 8),
		]
	],
	[
		3,
		10,
		[
			Vector2(-8.3, 8),
			Vector2(-8.48, 7.73),
			Vector2(-8.68, 7.46),
			Vector2(-8.87, 7.19),
			Vector2(-9.02, 6.91),
			Vector2(-9.13, 6.59),
			Vector2(-9.18, 6.24),
			Vector2(-9.19, 5.88),
			Vector2(-9.19, 5.5),
			Vector2(-9.19, 5.12),
			Vector2(-9.2, 5),
		]
	],
	[
		3,
		2,
		[
			Vector2(-8.3, 8),
			Vector2(-8.93, 8.08),
			Vector2(-9.58, 8.15),
			Vector2(-10.22, 8.23),
			Vector2(-10.82, 8.32),
			Vector2(-11.38, 8.44),
			Vector2(-11.92, 8.57),
			Vector2(-12.43, 8.71),
			Vector2(-12.89, 8.89),
			Vector2(-13.29, 9.11),
			Vector2(-13.59, 9.4),
			Vector2(-13.79, 9.77),
			Vector2(-13.93, 10.18),
			Vector2(-14.05, 10.6),
			Vector2(-14.2, 11),
		]
	],
	[
		10,
		11,
		[
			Vector2(-9.2, 5),
			Vector2(-8.76, 4.84),
			Vector2(-8.31, 4.7),
			Vector2(-7.86, 4.54),
			Vector2(-7.45, 4.31),
			Vector2(-7.09, 3.97),
			Vector2(-6.78, 3.5),
			Vector2(-6.51, 2.95),
			Vector2(-6.25, 2.36),
			Vector2(-5.99, 1.78),
			Vector2(-5.9, 1.6),
		]
	],
	[
		11,
		13,
		[
			Vector2(-5.9, 1.6),
			Vector2(-6.11, 1.1),
			Vector2(-6.29, 0.58),
			Vector2(-6.5, 0.08),
			Vector2(-6.76, -0.36),
			Vector2(-7.14, -0.7),
			Vector2(-7.63, -0.93),
			Vector2(-8.21, -1.09),
			Vector2(-8.81, -1.21),
			Vector2(-9.41, -1.35),
			Vector2(-9.6, -1.4),
		]
	],
	[
		13,
		12,
		[
			Vector2(-9.6, -1.4),
			Vector2(-10.19, -1.3),
			Vector2(-10.8, -1.24),
			Vector2(-11.39, -1.15),
			Vector2(-11.91, -0.98),
			Vector2(-12.32, -0.68),
			Vector2(-12.6, -0.25),
			Vector2(-12.8, 0.29),
			Vector2(-12.96, 0.86),
			Vector2(-13.13, 1.42),
			Vector2(-13.2, 1.6),
		]
	],
	[
		12,
		10,
		[
			Vector2(-13.2, 1.6),
			Vector2(-12.97, 2.19),
			Vector2(-12.77, 2.81),
			Vector2(-12.55, 3.4),
			Vector2(-12.26, 3.92),
			Vector2(-11.85, 4.31),
			Vector2(-11.32, 4.56),
			Vector2(-10.7, 4.71),
			Vector2(-10.05, 4.82),
			Vector2(-9.4, 4.95),
			Vector2(-9.2, 5),
		]
	],
	[
		11,
		7,
		[
			Vector2(-5.9, 1.6),
			Vector2(-5.21, 1.78),
			Vector2(-4.54, 1.99),
			Vector2(-3.86, 2.18),
			Vector2(-3.13, 2.29),
			Vector2(-2.32, 2.28),
			Vector2(-1.42, 2.1),
			Vector2(-0.46, 1.83),
			Vector2(0.52, 1.55),
			Vector2(1.49, 1.34),
			Vector2(2.42, 1.27),
			Vector2(3.34, 1.28),
			Vector2(4.26, 1.35),
			Vector2(5.18, 1.44),
			Vector2(6.1, 1.5),
		]
	],
	[
		13,
		14,
		[
			Vector2(-9.6, -1.4),
			Vector2(-9.78, -1.82),
			Vector2(-9.97, -2.25),
			Vector2(-10.16, -2.67),
			Vector2(-10.32, -3.1),
			Vector2(-10.43, -3.55),
			Vector2(-10.5, -4.01),
			Vector2(-10.54, -4.49),
			Vector2(-10.56, -4.97),
			Vector2(-10.59, -5.44),
			Vector2(-10.6, -5.6),
		]
	],
	[
		14,
		15,
		[
			Vector2(-10.6, -5.6),
			Vector2(-10.03, -5.74),
			Vector2(-9.44, -5.86),
			Vector2(-8.86, -6),
			Vector2(-8.32, -6.16),
			Vector2(-7.85, -6.38),
			Vector2(-7.43, -6.64),
			Vector2(-7.04, -6.94),
			Vector2(-6.7, -7.26),
			Vector2(-6.39, -7.59),
			Vector2(-6.13, -7.93),
			Vector2(-5.92, -8.29),
			Vector2(-5.74, -8.66),
			Vector2(-5.58, -9.03),
			Vector2(-5.4, -9.4),
		]
	],
	[
		15,
		16,
		[
			Vector2(-5.4, -9.4),
			Vector2(-4.94, -9.39),
			Vector2(-4.48, -9.4),
			Vector2(-4.02, -9.39),
			Vector2(-3.54, -9.31),
			Vector2(-3.03, -9.12),
			Vector2(-2.49, -8.8),
			Vector2(-1.93, -8.4),
			Vector2(-1.35, -7.96),
			Vector2(-0.79, -7.53),
			Vector2(-0.6, -7.4),
		]
	],
	[
		11,
		16,
		[
			Vector2(-5.9, 1.6),
			Vector2(-5.45, 0.96),
			Vector2(-5.01, 0.32),
			Vector2(-4.56, -0.31),
			Vector2(-4.11, -0.96),
			Vector2(-3.64, -1.62),
			Vector2(-3.14, -2.31),
			Vector2(-2.63, -3.01),
			Vector2(-2.14, -3.71),
			Vector2(-1.72, -4.38),
			Vector2(-1.39, -5.02),
			Vector2(-1.15, -5.63),
			Vector2(-0.97, -6.22),
			Vector2(-0.79, -6.81),
			Vector2(-0.6, -7.4),
		]
	],
	[
		16,
		17,
		[
			Vector2(-0.6, -7.4),
			Vector2(-0.07, -7.13),
			Vector2(0.46, -6.84),
			Vector2(0.99, -6.56),
			Vector2(1.53, -6.32),
			Vector2(2.09, -6.15),
			Vector2(2.67, -6.01),
			Vector2(3.26, -5.91),
			Vector2(3.85, -5.86),
			Vector2(4.42, -5.88),
			Vector2(4.95, -5.98),
			Vector2(5.45, -6.19),
			Vector2(5.94, -6.46),
			Vector2(6.41, -6.74),
			Vector2(6.9, -7),
		]
	],
	[
		17,
		9,
		[
			Vector2(6.9, -7),
			Vector2(7.3, -6.56),
			Vector2(7.72, -6.14),
			Vector2(8.12, -5.71),
			Vector2(8.49, -5.24),
			Vector2(8.79, -4.72),
			Vector2(9.02, -4.13),
			Vector2(9.21, -3.5),
			Vector2(9.37, -2.85),
			Vector2(9.54, -2.21),
			Vector2(9.6, -2),
		]
	],
	[
		17,
		18,
		[
			Vector2(6.9, -7),
			Vector2(7.61, -7.23),
			Vector2(8.31, -7.47),
			Vector2(9.01, -7.7),
			Vector2(9.72, -7.9),
			Vector2(10.44, -8.04),
			Vector2(11.16, -8.12),
			Vector2(11.89, -8.15),
			Vector2(12.63, -8.17),
			Vector2(13.36, -8.19),
			Vector2(13.6, -8.2),
		]
	],
	[
		18,
		8,
		[
			Vector2(13.6, -8.2),
			Vector2(13.84, -7.47),
			Vector2(14.1, -6.74),
			Vector2(14.34, -6.01),
			Vector2(14.53, -5.29),
			Vector2(14.62, -4.56),
			Vector2(14.64, -3.81),
			Vector2(14.59, -3.07),
			Vector2(14.49, -2.33),
			Vector2(14.35, -1.63),
			Vector2(14.18, -0.96),
			Vector2(13.94, -0.33),
			Vector2(13.66, 0.28),
			Vector2(13.37, 0.89),
			Vector2(13.1, 1.5),
		]
	],
	[
		6,
		8,
		[
			Vector2(9.6, 5),
			Vector2(10.21, 4.84),
			Vector2(10.86, 4.7),
			Vector2(11.48, 4.55),
			Vector2(12.01, 4.32),
			Vector2(12.42, 3.97),
			Vector2(12.67, 3.48),
			Vector2(12.82, 2.91),
			Vector2(12.93, 2.29),
			Vector2(13.05, 1.69),
			Vector2(13.1, 1.5),
		]
	],
	[
		8,
		9,
		[
			Vector2(13.1, 1.5),
			Vector2(12.96, 0.94),
			Vector2(12.86, 0.35),
			Vector2(12.73, -0.22),
			Vector2(12.51, -0.72),
			Vector2(12.17, -1.12),
			Vector2(11.67, -1.4),
			Vector2(11.07, -1.59),
			Vector2(10.43, -1.76),
			Vector2(9.8, -1.93),
			Vector2(9.6, -2),
		]
	],
	[
		9,
		7,
		[
			Vector2(9.6, -2),
			Vector2(8.99, -1.81),
			Vector2(8.34, -1.65),
			Vector2(7.72, -1.47),
			Vector2(7.19, -1.22),
			Vector2(6.78, -0.87),
			Vector2(6.53, -0.4),
			Vector2(6.38, 0.16),
			Vector2(6.27, 0.74),
			Vector2(6.15, 1.32),
			Vector2(6.1, 1.5),
		]
	],
	[
		7,
		6,
		[
			Vector2(6.1, 1.5),
			Vector2(6.24, 2.09),
			Vector2(6.34, 2.7),
			Vector2(6.47, 3.3),
			Vector2(6.69, 3.82),
			Vector2(7.03, 4.22),
			Vector2(7.53, 4.48),
			Vector2(8.13, 4.66),
			Vector2(8.77, 4.79),
			Vector2(9.4, 4.94),
			Vector2(9.6, 5),
		]
	],
]
## ce qui peut arriver, et où
const LIEUX := [
	["fontaine", Vector2(7.75, 2)],
	["etang", Vector2(-7.15, -8.8)],
	["banc", Vector2(-6.35, 3.1)],
	["herbe", Vector2(-0.35, -7.95)],
	["carton", Vector2(12, -9.35)],
	["papillon", Vector2(-2, 7.4)],
	["papillon", Vector2(2.3, -7.2)],
	["papillon", Vector2(-13.6, 4.8)],
	["oiseaux", Vector2(1.8, 1.4)],
	["oiseaux", Vector2(-8.7, 7.4)],
	["oiseaux", Vector2(8.8, 8.2)],
	["soleil", Vector2(-3.4, 0.2)],
	["soleil", Vector2(12.6, 3.8)],
	["voisin", Vector2(-9, 10.1)],
	["voisin", Vector2(3.4, 10)],
	["feuilles", Vector2(-8, 0.4)],
	["feuilles", Vector2(0.2, 3.6)],
]
const TRESORS: Array[Vector2] = [
	Vector2(-8.2, 2.6),
	Vector2(-14, -4.6),
	Vector2(-12.6, -6.6),
	Vector2(-4.6, -3.2),
	Vector2(-2.9, -10.9),
	Vector2(6.6, -8.9),
	Vector2(11, -10.9),
	Vector2(4.6, 5.3),
	Vector2(-13.8, 7.4),
	Vector2(-11.8, 13.3),
	Vector2(14.9, -3.4),
	Vector2(1, 5),
	Vector2(6.3, 13.3),
	Vector2(-16.4, 10.9),
	Vector2(12.9, 7.3),
]
## arbres : x, z, rayon du feuillage, hauteur du premier feuillage
const ARBRES: Array[Vector4] = [
	Vector4(-9.5, 1.7, 3, 2.35),
	Vector4(-15.6, -2.6, 1.7, 1.75),
	Vector4(-15.8, 6, 1.5, 1.7),
	Vector4(-4, -4, 1.35, 1.45),
	Vector4(-0.9, 4.4, 1.45, 1.5),
	Vector4(3, 4, 1.4, 1.6),
	Vector4(-15.2, -11.4, 1.9, 1.7),
	Vector4(-6.6, -13, 1.4, 1.6),
	Vector4(-1.4, -12.4, 1.35, 1.5),
	Vector4(15.9, 4.6, 1.05, 1.75),
	Vector4(15.6, -2.2, 1.05, 1.75),
	Vector4(5.6, -3.4, 1.2, 1.5),
	Vector4(-12.6, 7, 1.2, 1.55),
	Vector4(1.3, -3.6, 1.3, 1.5),
	Vector4(-19.4, 3.4, 1.7, 1.9),
	Vector4(-19.6, -5.6, 1.9, 1.9),
	Vector4(-19.3, -12.6, 1.8, 1.8),
	Vector4(-13.4, -16.4, 1.7, 1.9),
	Vector4(-4, -16.6, 1.6, 1.8),
	Vector4(2, -16.4, 1.8, 1.9),
	Vector4(-18.9, 9.9, 1.6, 1.8),
	Vector4(10.2, -14.6, 1.2, 2.6),
	Vector4(19.4, 4.5, 1.4, 2.6),
	Vector4(19.4, -2, 1.4, 2.6),
	Vector4(18.6, -9.6, 1.7, 1.8),
	Vector4(18.9, 11.2, 1.7, 1.9),
	Vector4(-12.1, 16.4, 1.3, 2.8),
	Vector4(6, 16.4, 1.3, 2.9),
	Vector4(12.3, 16.6, 1.2, 2.8),
	Vector4(0.1, 16.6, 1.2, 2.9),
]
