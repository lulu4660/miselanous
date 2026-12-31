class_name Nouvelles
## Les nouvelles qu'ils t'envoient quand le jeu est fermé. Tout est calculé ici, au moment où tu
## t'en vas ; le téléphone n'a plus qu'à les montrer à l'heure dite. Rien ne part sur Internet.

const PAS_AVANT := 2.0 * 3600.0  ## on vient de se quitter
const ENTRE := 5.0 * 3600.0
const PAR_JOUR := 2
const JOURS := 3.0  ## ensuite, elles se font rares
const REVEIL := 8.75  ## jamais la nuit
const COUCHER := 21.75
const SEUIL := 0.29

const BESOINS := {
	ventre =
	[
		["{lui} a faim", "Il regarde sa gamelle. Puis la porte. Puis sa gamelle."],
		["{lui} a un petit creux", "Il dit que ça fait des jours. Ça fait quelques heures."],
		["{lui} a faim", "Il a déjà goûté la plante verte. Tu devrais venir."],
	],
	soif =
	[
		["{lui} a soif", "Son bol est vide. Il a vérifié deux fois, avec la patte."],
		["{lui} a soif", "Il attend de l'eau bien fraîche, assis devant son bol."],
	],
	jeu =
	[
		["{lui} s'ennuie", "Il a posé sa balle devant la porte. Au cas où."],
		["{lui} s'ennuie", "Il a compté les lames du parquet. Il recommence."],
		["{lui} a envie de jouer", "Le plumeau n'a pas bougé depuis tout à l'heure. Il a vérifié."],
	],
	poil = [["{lui} est tout ébouriffé", "Un petit coup de brosse, et il redevient magnifique."]],
}
const BAC := [
	["La litière…", "{lui} s'est assis devant, l'air pincé. Un petit coup de pelle ?"],
	["Hum. La litière.", "{lui} a gratté, gratté… puis il t'a cherché du regard."],
]
const LOIN := [
	["Tu leur manques", "{lui} dort près de la porte, une oreille levée."],
	["Tout va bien à la maison", "{lui} garde ta place au chaud."],
]


## Le module du téléphone, ou rien ailleurs.
static func module() -> Object:
	return Engine.get_singleton("Carillon") if Engine.has_singleton("Carillon") else null


static func permises() -> bool:
	var m := module()
	return m != null and m.permis()


## [{quand, qui, titre, mots, image}] pour les jours qui viennent.
static func a_venir(p: Partie, a_deux: bool, t0: float) -> Array[Dictionary]:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = int(t0) + 7
	var toutes: Array[Dictionary] = []
	for qui: String in ["wisti", "bibou"] if a_deux else ["wisti"]:
		var b: Dictionary = p.besoins[qui]
		var vite := {
			ventre = Partie.FAIM, soif = Partie.SOIF, jeu = Partie.ENNUI, poil = Partie.POIL
		}
		for quoi: String in vite:
			var t: float = t0 + maxf(b[quoi] - SEUIL, 0.0) * vite[quoi] * 3600.0
			for jour in 3:  # il le redira demain
				var dit: Array = BESOINS[quoi][hasard.randi() % BESOINS[quoi].size()]
				var n := _une(t + jour * hasard.randf_range(17.0, 26.0) * 3600.0, qui, dit)
				n.poids = {ventre = 3.0, soif = 2.0, jeu = 2.6, poil = 0.6}[quoi] + hasard.randf()
				toutes.append(n)
	for e in Chronique.new(p, a_deux).ecrit(t0, t0 + JOURS * 86400.0):
		if e.note >= 3 and _debout(e.quand):
			var titre := (
				"{lui} a trouvé quelque chose" if e.has("tresor") else "Des nouvelles de {lui}"
			)
			var n := _une(e.quand + 60.0, e.qui, [titre, e.mots])
			n.poids = 2.2 + e.note * 0.4 + hasard.randf()
			toutes.append(n)
	if not Litiere.bacs(p.foyer).is_empty():
		var reste := maxi(Litiere.TROP - Litiere.combien(p.foyer), 0)
		var qui := "bibou" if a_deux and hasard.randf() < 0.5 else "wisti"
		var n := _une(t0 + reste * Litiere.SANS_TOI, qui, BAC[hasard.randi() % BAC.size()])
		n.poids = 2.4 + hasard.randf()
		toutes.append(n)
	var l := _choisit(toutes, t0)
	for k in 3:  # une petite pensée, de loin en loin
		var qui := "bibou" if a_deux and k == 1 else "wisti"
		l.append(_une(t0 + (5.0 + 5.0 * k) * 86400.0, qui, LOIN[k % LOIN.size()]))
	l.append_array(_a_minuit(t0))
	l.append_array(_jours_de_fete(t0))
	return l


## Le matin d'un jour qui compte (la Saint-Valentin, vos dates) : il se passe quelque chose.
static func _jours_de_fete(t0: float) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if not Fetes.actives:
		return l
	for k in range(1, 15):  # les deux semaines à venir
		var t := t0 + k * 86400.0
		t += (9.3 - Chronique.heure(t)) * 3600.0
		var d := Time.get_datetime_dict_from_unix_time(
			int(t + Time.get_time_zone_from_system().bias * 60.0)
		)
		if not JourDeFete.du(d).is_empty():
			var n := _une(
				t, "wisti", ["Tu devrais venir voir…", "Il se passe quelque chose à la maison."]
			)
			n.quand = t
			l.append(n)
	return l


## Le 31 décembre, un peu avant minuit : la seule qui vienne la nuit.
static func _a_minuit(t0: float) -> Array[Dictionary]:
	var t := t0 + Fetes.avant_minuit() - 600.0
	# c'est un autre jour, ou c'est déjà l'heure
	if not Fetes.actives or Fetes.avant_minuit() < 1800.0:
		return []
	var n := _une(
		t,
		"wisti",
		["C'est bientôt minuit…", "{lui} est déjà assis devant la fenêtre. Il t'attend."]
	)
	n.quand = t
	return [n]


static func _une(quand: float, qui: String, dit: Array) -> Dictionary:
	var nom: String = Duo.NOMS[qui]
	return {
		quand = _de_jour(quand),
		qui = qui,
		titre = dit[0].replace("{lui}", nom),
		mots = dit[1].replace("{lui}", nom)
	}


static func _debout(t: float) -> bool:
	var h := Chronique.heure(t)
	return h >= REVEIL and h <= COUCHER


## La nuit, elles attendent le matin.
static func _de_jour(t: float) -> float:
	if _debout(t):
		return t
	return t + fposmod(REVEIL - Chronique.heure(t), 24.0) * 3600.0 + 300.0


## Les plus belles d'abord, et jamais trop près l'une de l'autre.
static func _choisit(toutes: Array[Dictionary], t0: float) -> Array[Dictionary]:
	toutes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.poids > b.poids)
	var l: Array[Dictionary] = []
	for n in toutes:
		if n.quand < t0 + PAS_AVANT or n.quand > t0 + JOURS * 86400.0:
			continue
		var pres := l.any(func(m: Dictionary) -> bool: return absf(m.quand - n.quand) < ENTRE)
		var jour := func(t: float) -> int:
			return int((t - Chronique.heure(t) * 3600.0 + 1800.0) / 86400.0)
		var deja := l.filter(
			func(m: Dictionary) -> bool: return jour.call(m.quand) == jour.call(n.quand)
		)
		var redite := l.any(func(m: Dictionary) -> bool: return m.mots == n.mots)
		if not pres and not redite and deja.size() < PAR_JOUR:
			l.append(n)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.quand < b.quand)
	return l


## Tu t'en vas : le téléphone les garde pour plus tard.
static func confie(p: Partie, a_deux: bool) -> void:
	var m := module()
	if m == null:
		return
	if not p.nouvelles or not m.permis():
		m.efface()
		return
	var l := a_venir(p, a_deux, p.vu)
	for n in l:
		n.quand = int(n.quand)
		n.image = _tete(n.qui)
	m.regle(JSON.stringify(l))


static func efface() -> void:
	var m := module()
	if m:
		m.efface()


## Sa tête, là où le téléphone peut la lire.
static func _tete(qui: String) -> String:
	var ou := "user://tete_%s.png" % Duo.portrait_de(qui)
	if not FileAccess.file_exists(ou):
		var i := Ui.image_de(Duo.portrait_de(qui)).get_image()
		if i == null:
			return ""
		if i.is_compressed():
			i.decompress()
		i.save_png(ou)
	return ProjectSettings.globalize_path(ou)
