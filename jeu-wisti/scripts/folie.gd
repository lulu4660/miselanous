class_name Folie
extends RefCounted
## Le quart d'heure de folie : il détale, dérape dans les virages, saute de côté le dos rond,
## chasse sa queue... et parfois il se rate. C'est son corps qui tombe (physique/cascade.gd) ;
## ici, on décide seulement quand, et ce qui lui fait perdre pied.

signal raconte(quoi: String)  ## une bêtise à noter dans le carnet

const COURSE := 2.5
## Ce qui peut rater, et la part de chacun dans ses maladresses.
const RATES := {glissade = 1.0, culbute = 0.7, manque = 0.55, tournis = 0.6}

var chat: Chat
var fou := 0.0  ## 1 : les yeux tout noirs, les oreilles de côté, prêt à repartir

var _reste := 0.0  ## combien de temps il est encore tout fou
var _rate := ""  ## ce qu'il va rater pendant cette étape
var _t := 0.0
var _tours := 0.0  ## de combien il a tourné après sa queue
var _songe := 0.0  ## endormi au bord : avant de glisser
var _saute := false  ## ce saut-là, on a déjà tiré au sort
var _t_vire := 0.0


func _init(c: Chat) -> void:
	chat = c
	c.cascade.relevee.connect(_releve)


func actif() -> bool:
	return _reste > 0.0


## Un bruit : il tourne la tête d'un coup.
func surprend(ou: Vector3) -> void:
	chat._regard_libre = ou
	chat._t_regard = 2.2
	chat._curieux = ou
	chat._t_curieux = 1.2
	chat.excitation = maxf(chat.excitation, 0.6)


## Il est tout fou, là, maintenant. ratages : combien de fois il va perdre pied (hasard si négatif).
func commence(ratages := -1, cause := "") -> void:
	_reste = 30.0
	chat.excitation = 1.0
	if ratages < 0:
		ratages = [0, 1, 1, 2].pick_random()
	chat._plan.append_array(_crise(ratages))
	raconte.emit("folie")
	if Heure.nuit() > 0.9:
		raconte.emit("minuit")
	if cause != "":
		raconte.emit(cause)


## Une suite de courses et de sauts, jamais la même.
func _crise(ratages: int) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	var idees := ["course", "course", "crabe", "fige", "fauteuil", "course"]
	idees.shuffle()
	idees.push_front("course")
	var ou := chat.position
	for i in idees.size():
		match idees[i]:
			"course":
				for k in randi_range(1, 2):
					ou = _loin_de(ou)
					suite.append({fais = "va", vers = ou, allure = COURSE, fou = true})
			"crabe":
				suite.append_array(_crabe(ou))
			"fige":
				suite.append(Envies.pose("tapi", 0.28, randf_range(0.4, 1.0)))
			"fauteuil":
				var l := _un_fauteuil()
				if l.is_empty():
					continue
				var m: Dictionary = Lieux.montee(l.etage)[0]
				var d: Dictionary = Lieux.descente(l.etage)[0]
				var cap := Chat._cap(m.de, m.vers)
				suite.append({fais = "va", vers = m.de, allure = COURSE, cap = cap})
				suite.append(
					{fais = "saute", vers = m.vers, etage = l.etage, vite = true, fou = true}
				)
				suite.append({fais = "saute", vers = d.vers, etage = Lieux.SOL, vite = true})
				ou = d.vers
	for i in ratages:
		_glisse_un_rate(suite)
	suite.append(Envies.pose("tapi", 0.35, 0.9))
	suite.append_array(Envies.vers_toi(chat, Chat.MARCHE))
	return suite


## Un siège où il peut bondir du sol, et d'où il repart aussitôt.
func _un_fauteuil() -> Dictionary:
	var l := Lieux.les("fauteuil").filter(
		func(d: Dictionary) -> bool:
			var p := Lieux.perche(d.etage)
			return p.y > 0.3 and p.depuis == Lieux.SOL and p.monte.bord <= 0.0
	)
	return l.pick_random() if not l.is_empty() else {}


## Un point à l'autre bout de la pièce : il lui faut de l'élan.
func _loin_de(ou: Vector3) -> Vector3:
	var mieux := ou
	for i in 14:
		var r := Lieux.bornes().grow(-0.6)
		var au_hasard := r.position + Vector2(randf(), randf() * 0.86) * r.size
		var p := chat.lieux.accessible(Vector3(au_hasard.x, 0, au_hasard.y))
		var la := Vector2(p.x, p.z)
		var devant := la + (la - Vector2(ou.x, ou.z)).normalized() * 0.42
		if Lieux.air(la) < 0.42 or Lieux.air(devant) < 0.14:  # la place de freiner et de se retourner
			continue
		if p.distance_to(ou) > mieux.distance_to(ou):
			mieux = p
		if mieux.distance_to(ou) > 1.7:
			break
	return mieux


## Le dos rond, le poil dressé, il saute de côté, comme devant son ombre.
func _crabe(ou: Vector3) -> Array[Dictionary]:
	var suite: Array[Dictionary] = []
	var face := chat._vers_camera(ou) + randf_range(-0.5, 0.5)
	var cote := Vector3(cos(face), 0, -sin(face)) * (1.0 if ou.x < Lieux.centre().x else -1.0)
	suite.append({fais = "va", vers = ou, allure = 1.2, cap = face})
	var debut := Envies.campe(0.5)
	debut.fondu = 0.35
	debut.merge({emoi = 1.0})
	suite.append(debut)
	for i in randi_range(2, 3):
		var la := chat.lieux.accessible(ou + cote * randf_range(0.26, 0.40))
		if la.distance_to(ou) > 0.55:  # pas la place
			break
		ou = la
		suite.append(
			{
				fais = "saute",
				vers = ou,
				etage = Lieux.SOL,
				vite = true,
				cap = face,
				emoi = 1.0,
				dure = 3.0
			}
		)
	return suite


## Parmi ses courses, il y en a une qui finit mal.
func _glisse_un_rate(suite: Array[Dictionary]) -> void:
	var total := 0.0
	for r: String in RATES:
		total += RATES[r]
	var tire := randf() * total
	var quoi := "glissade"
	for r: String in RATES:
		tire -= RATES[r]
		if tire <= 0.0:
			quoi = r
			break
	var libres: Array[int] = []
	for i in suite.size():
		if suite[i].has("fou") and suite[i].fais == "va" and not suite[i].has("rate"):
			libres.append(i)
	if libres.is_empty():
		return
	var ici: int = libres.pick_random()
	if quoi == "manque" and manque().is_empty():
		quoi = "glissade"
	match quoi:
		"manque":
			var chute := manque()
			for e in chute.size():
				suite.insert(ici + 1 + e, chute[e])
		"tournis":
			var p: Vector3 = suite[ici].vers
			suite.insert(ici + 1, {fais = "queue", tours = randf_range(2.6, 4.2), ou = p})
		_:
			suite[ici].rate = quoi


## Il vise le dessus d'un meuble, trop court : les pattes avant s'accrochent au bord, et il
## dégringole. Rien si aucun ne s'y prête.
func manque() -> Array[Dictionary]:
	for r in Lieux.coins.rebords():
		if r.y < 0.44 or r.y > minf(1.0, ASaTaille.bond(chat)):
			continue
		var rep := Transform3D(Basis(Vector3.UP, r.a), r.bord)
		for i in 9:
			var x := lerpf(r.de, r.fin, i / 8.0) + randf_range(-0.03, 0.03)
			var de := rep * Vector3(x, 0, 0.38)
			de.y = 0.0
			if not (Lieux.libre(de) and Lieux.chez.atteint(Vector2(de.x, de.z))):
				continue
			var bord := rep * Vector3(x, 0, 0)
			var vise := rep * Vector3(x + 0.03, 0, -0.18)
			return [
				{fais = "va", vers = de, allure = 1.5, cap = Chat._cap(de, vise)},
				{
					fais = "saute",
					vers = vise,
					etage = r.id,
					vite = true,
					rate = "manque",
					bord = bord,
					vide = rep.basis.z
				},
			]
	return []


# ---------------------------------------------------------------- à chaque image


func maj(dt: float) -> void:
	_t += dt
	_reste = maxf(_reste - dt, 0.0)
	var veut := 1.0 if _reste > 0.0 and not chat.cascade.actif() else 0.0
	fou = move_toward(fou, veut, dt * (3.0 if veut > fou else 0.5))
	if fou > 0.3:
		chat.excitation = maxf(chat.excitation, fou)
	if chat.cascade.actif() or chat.porter.actif:
		_songe = 0.0
		return
	_dort_au_bord(dt)
	_voltige()
	_vire_trop_court(dt)
	var e := chat._etape
	if e.is_empty():
		return
	match e.get("rate", ""):
		"glissade", "culbute":
			_perd_pied(e)
		"manque":
			_rate_son_saut(e)


## En pleine course, les pattes se dérobent dans le virage ; ou celles de devant accrochent, et il
## fait la culbute.
func _perd_pied(e: Dictionary) -> void:
	var a := chat.allure
	if e.fais != "va" or a.vitesse < 1.2:
		return
	e.fond = maxf(e.get("fond", 0.0), a.vitesse)
	# en plein élan, dans un virage, ou quand il commence à freiner
	var vire := absf(a.rotation) > 0.8 and a.vitesse > 1.9
	if not (vire or a.vitesse > 2.15 or a.vitesse < e.fond - 0.06 or a.reste() < 0.6):
		return
	if e.rate == "glissade":
		glisse(1.0 if a.rotation >= 0.0 else -1.0)
	else:
		culbute(Vector3(sin(a.cap), 0, cos(a.cap)))


## Ses pattes partent vers l'extérieur du virage, il tombe sur la hanche et file sur sa lancée.
## sens : 1 s'il tournait à gauche.
func glisse(sens: float) -> void:
	var a := chat.allure
	var avant := Vector3(sin(a.cap), 0, cos(a.cap))
	var cote := Vector3(avant.z, 0, -avant.x) * sens
	var c := chat.cascade
	c.part("glissade", avant * 0.5 + Vector3(0, 0.25, 0), avant * -5.0 * sens)
	var p := a.pantin
	for m: int in [Pantin.JAMBE, Pantin.PIED, Pantin.CUISSE]:
		p.frappe(m, cote * -1.6)
		p.frappe(m + Pantin.COTE, cote * -1.6)
	c.s_affole(0.75)
	Bruitages.joue("derape", 0.8, randf_range(0.92, 1.08))


## Cul par-dessus tête.
func culbute(avant: Vector3) -> void:
	var c := chat.cascade
	var cote := Vector3(avant.z, 0, -avant.x)
	c.part("culbute", avant * 0.3 + Vector3(0, 1.25, 0), cote * 9.5)


## Il s'emmêle les pattes à force de tourner : la tête lui tourne, et il s'affale.
func s_affale(sens: float) -> void:
	var a := chat.allure
	var avant := Vector3(sin(a.cap), 0, cos(a.cap))
	chat.cascade.part(
		"tournis", Vector3(0, 0.15, 0), avant * 3.2 * sens + Vector3(0, 3.0 * sens, 0)
	)


## Le bond est trop court : il tape le bord, s'y accroche des pattes avant, et lâche.
func _rate_son_saut(e: Dictionary) -> void:
	var a := chat.allure
	if e.fais != "saute" or a.saut <= 0.0 or not a.decolle():
		return
	var nez := a.place + Vector3(sin(a.cap), 0, cos(a.cap)) * 0.20 * chat.taille
	if (nez - e.bord).dot(e.vide) > 0.02 and a.place.y < e.bord.y - 0.157 * chat.taille:
		return
	chat.cascade.accroche(e.bord, e.vide, 0.2)


## Ses plumes sont si haut qu'en sautant il part cul par-dessus tête. Une fois sur sept, à peu près.
func _voltige() -> void:
	var a := chat.allure
	if a.saut <= 0.0 or not chat._joue() or not a.decolle():
		_saute = false
		return
	if _saute:
		return
	_saute = true
	if chat.plumeau.y - a.place.y > 0.44 * chat.taille and randf() < 0.15:
		voltige()


## Un salto arrière, puis il retrouve ses pattes, ou presque.
func voltige() -> void:
	var a := chat.allure
	var avant := Vector3(sin(a.cap), 0, cos(a.cap))
	var c := chat.cascade
	c.part("voltige", avant * -0.35 + Vector3(0, 0.9, 0), Vector3(avant.z, 0, -avant.x) * -11.0)
	c.reflexe = 0.85


## Le reflet du miroir, la balle ou la souris change de côté d'un coup, et lui est lancé à fond :
## ses pattes ne suivent pas.
func _vire_trop_court(dt: float) -> void:
	_t_vire -= dt
	var a := chat.allure
	if _t_vire > 0.0 or not chat._joue() or a.vitesse < 1.75 or a.saut > 0.0:
		return
	var d := (chat.plumeau - a.place) * Vector3(1, 0, 1)
	var ecart := angle_difference(a.cap, atan2(d.x, d.z))
	if d.length() < 0.35 or absf(ecart) < 1.9 or Lieux.air(Vector2(a.place.x, a.place.z)) < 0.3:
		return
	_t_vire = randf_range(16.0, 30.0)
	glisse(signf(ecart))


## Il court après sa queue. Vrai quand il a fini.
func chasse_sa_queue(e: Dictionary, dt: float) -> bool:
	var a := chat.allure
	if not e.has("parti"):
		if a.en_route() or a.vitesse > 0.35:
			return false
		e.parti = true
		e.sens = 1.0 if randf() < 0.5 else -1.0
		_tours = 0.0
		if chat.etat != "marche":
			chat.va("marche", 0.3)
	_tours += absf(a.rotation) * dt / TAU
	var r := 0.15
	var de := chat.position
	var chemin := PackedVector3Array()
	for i in 4:
		var x: float = a.cap + e.sens * (0.9 + 0.8 * i)
		de += Vector3(sin(x), 0, cos(x)) * r
		chemin.append(de)
	a.tourne_en_rond = true
	a.suit(chemin, 1.2)
	chat._curieux = chat._os("queue6")
	chat._t_curieux = 0.2
	if _tours < e.tours and chat._t_etape < 7.0:
		return false
	a.tourne_en_rond = false
	s_affale(e.sens)
	raconte.emit("queue")
	return true


## Il dort en boule au bord du fauteuil, il rêve qu'il court... et il glisse.
func _dort_au_bord(dt: float) -> void:
	var haut: bool = Lieux.mou(chat.etage) and Lieux.perche(chat.etage).y > 0.3
	if not haut or chat.etat != "rond" or chat.allure.progres < 1.0:
		_songe = -1.0
		return
	if _songe < -0.5:  # une sieste sur trois, à peu près
		_songe = randf_range(9.0, 20.0) if randf() < 0.35 else 1e6
	if chat._caresse > 0.1 or chat.main_dessus:
		_songe = maxf(_songe, 4.0)
	_songe -= dt
	if _songe <= 0.0:
		tombe_du_lit()


func tombe_du_lit() -> void:
	var c := chat.cascade
	var m: Dictionary = Lieux.perche(chat.etage).monte
	var d: Vector3 = ((m.de - m.vers) * Vector3(1, 0, 1)).normalized()
	c.part("dort", d * 1.25 + Vector3(0, 1.2, 0), Vector3(d.z, 0, -d.x) * 3.0)
	c.reflexe = 0.15


# ---------------------------------------------------------------- après


## Il se relève : l'air de rien, ou il repart de plus belle.
func _releve(sorte: String) -> void:
	if sorte in ["pose", "lache", "lance"]:
		return
	raconte.emit(sorte)
	if chat._joue():  # le jouet est toujours là : il y retourne
		return
	var suite: Array[Dictionary] = []
	if sorte == "dort":
		suite.append({fais = "reste", dure = 1.6, ebroue = true, voix = "claire"})
		suite.append(Envies.pose("assis", 0.9, 2.2))
		suite.append_array(Envies.toilette())
	elif _reste > 6.0 and randf() < 0.6:
		suite.append({fais = "reste", dure = 0.35})
		suite.append_array(_crise(0 if randf() < 0.6 else 1))
	else:
		_reste = 0.0
		suite.append({fais = "reste", dure = randf_range(0.7, 1.2)})
		# ni vu ni connu : un petit coup de langue, l'air très digne
		var digne := Envies.pose("assis", 0.8, randf_range(1.6, 2.4))
		digne.geste = {quoi = "babines", dure = 0.75, sens = 1.0}
		suite.append(digne)
		suite.append(Envies.pose("toilette", 0.8, randf_range(3.5, 6.0)))
		suite.append(Envies.pose("assis", 0.9, 3.0))
	chat.cascade.suite = suite
