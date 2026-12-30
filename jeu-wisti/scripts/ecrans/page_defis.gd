class_name PageDefis
extends Page
## Les défis : où l'on en est, et la récompense à prendre quand c'est réussi.

const PAR_PAGE := 3

var _debut := 0
var _du_jour := true  ## l'onglet ouvert : les envies du jour, ou les défis de la maison
var _liste: Control


func _init(i: Interface) -> void:
	super(i, "fond_liste")
	bandeau("corail", "Leurs envies", Color("b5472f"))
	_du_jour = Defis.prets(partie) == 0
	_remplit()


func _remplit() -> void:
	if _liste:
		_liste.queue_free()
	_liste = Control.new()
	_liste.size = corps.size
	_liste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_child(_liste)
	_onglets()
	if _du_jour:
		_envies()
		return
	var faits := partie.foyer.faits
	var l := Defis.tous().filter(func(d: Dictionary) -> bool: return not faits.has(d.id))
	var ou := {}
	for d: Dictionary in l:
		ou[d.id] = float(Defis.ou_en_est(d, partie)) / d.but
	var rang := {}
	for d in Defis.tous():
		rang[d.id] = rang.size()
	l.sort_custom(
		func(x: Dictionary, y: Dictionary) -> bool:
			var a: bool = ou[x.id] >= 1.0
			var b: bool = ou[y.id] >= 1.0
			return a if a != b else rang[x.id] < rang[y.id]
	)
	_debut = clampi(_debut, 0, maxi(l.size() - 1, 0) / PAR_PAGE * PAR_PAGE)
	for k in mini(PAR_PAGE, l.size() - _debut):
		_rangee(l[_debut + k], 51.0 + 35.5 * k)
	if l.is_empty():
		Ui.recit(_liste, "Tous les défis sont réussis. Bravo !", Ui.r(40, 90, 180, 40), 48)
	Ui.bourse(_liste, partie.pieces)
	var mots := "%d sur %d" % [faits.size(), Defis.tous().size()]
	Ui.texte(_liste, mots, Ui.r(150, 175.5, 62, 16), 42, Ui.GRIS, Ui.ROND, 2)
	if l.size() > PAR_PAGE:
		Ui.touche(_liste, "fleche_haut", Ui.r(216, 175, 18, 17), _tourne.bind(-1))
		Ui.touche(_liste, "fleche_bas", Ui.r(236, 175, 18, 17), _tourne.bind(1))


func _onglets() -> void:
	for k in 2:
		var ici := (k == 0) == _du_jour
		var fond := Color("e8744f") if ici else Color("cda98d")
		var r := Ui.r(6 + 123 * k, 30, 121, 17)
		var b := Ui.bouton(_liste, ["Aujourd'hui", "Défis"][k], r, fond, _ouvre.bind(k == 0))
		if k == 1 and not ici:
			pastille(b, Defis.prets(partie))


func _ouvre(du_jour: bool) -> void:
	_du_jour = du_jour
	_debut = 0
	_remplit()


## Les trois envies d'aujourd'hui : il suffit de les faire.
func _envies() -> void:
	var l: Array = partie.envies.get("l", [])
	for k in l.size():
		var e: Dictionary = l[k]
		var q: Dictionary = Aujourdhui.TOUTES[e.i]
		var fait: bool = e.n >= q.but
		var y := 51.0 + 35.5 * k
		var bord := Color("7cc04e") if fait else Color("e2dccd")
		Ui.plaque(_liste, Ui.r(5, y, 246, 33), Ui.boite(Color.WHITE, 30, bord, 6 if fait else 3))
		Ui.image(_liste, q.image, Ui.r(9, y + 3, 27, 27))
		Ui.texte(
			_liste, Aujourdhui.mots(e), Ui.r(41, y + 2, 172, 17), 42, Ui.BRUN, Ui.GRAS, 0, true
		)
		var barre := Ui.r(41, y + 21, 124, 7)
		Ui.plaque(_liste, barre, Ui.boite(Color("ece4d4"), 14))
		if e.n > 0.0:
			barre.size.x *= clampf(e.n / q.but, 0.08, 1.0)
			Ui.plaque(_liste, barre, Ui.boite(Color("7cc04e"), 14))
		var ou := "Merci !" if fait else _reste(q.but - e.n) if q.has("s") else ""
		Ui.texte(_liste, ou, Ui.r(168, y + 17, 46, 14), 34, Ui.GRIS, Ui.ROND)
		Ui.image(
			_liste, "portrait" if e.q == "wisti" else "portrait_" + e.q, Ui.r(217, y + 1, 31, 31)
		)
	Ui.bourse(_liste, partie.pieces)
	var fin := "Les trois ? Un cadeau !"
	if Aujourdhui.fini(l):
		fin = "Quelle belle journée !"
	Ui.texte(_liste, fin, Ui.r(108, 175.5, 142, 16), 42, Ui.GRIS, Ui.ROND, 2)


static func _reste(t: float) -> String:
	return "%d min" % ceili(t / 60.0) if t > 60.0 else "%d s" % ceili(t)


func _tourne(de: int) -> void:
	_debut = maxi(_debut + de * PAR_PAGE, 0)
	_remplit()


func _rangee(d: Dictionary, y: float) -> void:
	var la := Defis.ou_en_est(d, partie)
	var pret: bool = la >= d.but
	var bord := Color("f0a52c") if pret else Color("e2dccd")
	Ui.plaque(_liste, Ui.r(5, y, 246, 33), Ui.boite(Color.WHITE, 30, bord, 6 if pret else 3))
	Ui.texte(_liste, d.mots, Ui.r(12, y + 2, 176, 16), 42, Ui.BRUN, Ui.GRAS, 0, true)
	var barre := Ui.r(12, y + 20, 126, 7)
	Ui.plaque(_liste, barre, Ui.boite(Color("ece4d4"), 14))
	if la > 0:
		barre.size.x *= maxf(float(la) / d.but, 0.08)
		Ui.plaque(_liste, barre, Ui.boite(Color("7cc04e"), 14))
	Ui.texte(_liste, "%d / %d" % [la, d.but], Ui.r(140, y + 16, 48, 14), 34, Ui.GRIS, Ui.ROND)
	if pret:
		Ui.bouton(_liste, "Prendre", Ui.r(192, y + 5, 55, 22), Color("f0952c"), _prend.bind(d)).bruit = ""
	elif d.has("don"):
		var im := Ui.image(_liste, "objet_cadeau", Ui.r(204, y + 1, 31, 31))
		if ResourceLoader.exists(PageAmenage.vignette(d.don)):
			im.texture = load(PageAmenage.vignette(d.don))
	else:
		Ui.image(_liste, "piece", Ui.r(194, y + 8, 17, 17))
		Ui.texte(_liste, str(d.prix), Ui.r(213, y + 8, 36, 17), 46, Ui.BRUN, Ui.ROND, 0)


func _prend(d: Dictionary) -> void:
	partie.foyer.faits[d.id] = true
	if d.has("don"):
		ui.salon.maison.offre(d.don, "Bravo ! C'est pour toi")
	else:
		partie.pieces += int(d.prix)
		Bruits.joue("achete")
		ui.bulle("+ %d pièces" % d.prix, "piece", 1.6)
		_remplit()
	ui.salon.sauve()
