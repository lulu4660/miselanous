extends Node
## Ce sur quoi tout repose, et qu'une mise à jour ne doit jamais casser : les sauvegardes d'avant,
## le repos de la batterie, et la liste de ce qu'on prépare d'avance.
## godot --headless --fixed-fps 60 --path . res://essais/test_base.tscn

## La sauvegarde d'un joueur de la 0.23, telle quelle.
const ANCIENNE := """[wisti]

affection=63.5
vu=%f

[besoins]

ventre=0.5
soif=0.4
poil=0.9

[affaires]

pieces=345
liste={
"balle": 1,
"croquettes": 7,
"plumeau": 1
}
tresors={
"plume": 2
}

[reglages]

son=true
musique=false
vibrations=true
nettete=5
nettete_dehors=3
ronde=false

[moments]

sait_guider=true
sait={
"caresse": true
}
jours=12
dernier_jour="2026-12-24"
balades=9
repas=21
caresses=812.5
"""

var echecs := 0


func _ready() -> void:
	_sauvegardes()
	_abimees()
	_plusieurs()
	_prepare_d_avance()
	_assises()
	await _sieste()
	Partie.efface()
	print("ECHECS %d" % echecs)
	get_tree().quit(mini(echecs, 1))


func _verifie(nom: String, ok: bool) -> void:
	print(("OK     " if ok else "ECHEC  ") + nom)
	echecs += int(not ok)


func _ecrit(chemin: String, texte: String) -> void:
	FileAccess.open(chemin, FileAccess.WRITE).store_string(texte)


func _ancienne() -> String:
	return ANCIENNE % Time.get_unix_time_from_system()


func _sauvegardes() -> void:
	Partie.efface()
	var p := Partie.new()
	_verifie("première fois : rien à relire", not p.charge() and p.pieces == 120)
	p.pieces = 200
	p.affection = 40.0
	p.sauve()
	var q := Partie.new()
	_verifie(
		"ce qui est gardé est retrouvé", q.charge() and q.pieces == 200 and q.affection == 40.0
	)

	Partie.efface()
	_ecrit(Partie.CHEMIN, _ancienne())
	p = Partie.new()
	var lu := p.charge()
	_verifie("une partie de la 0.23 est reprise", lu and p.pieces == 345 and p.jours == 12)
	_verifie(
		"avec ses affaires et ses réglages",
		p.a("croquettes") == 7 and p.tresors.get("plume") == 2 and p.balades == 9 and not p.ronde
	)
	_verifie("et son lien avec Wisti", is_equal_approx(p.affection, 63.5) and p.sait.has("caresse"))
	p.sauve()
	q = Partie.new()
	_verifie("puis gardée à la nouvelle façon", q.charge() and q.pieces == 345 and not q.ronde)
	_verifie("la finesse de l'image, elle, se cherche à nouveau", q.nettete == 4)

	var f := ConfigFile.new()
	f.load(Partie.CHEMIN)
	f.set_value("demain", "chapeau", "rouge")
	f.set_value("fin", "version", 99)
	f.save(Partie.CHEMIN)
	p = Partie.new()
	p.charge()
	p.sauve()
	f = ConfigFile.new()
	f.load(Partie.CHEMIN)
	_verifie(
		"ce qui vient d'une version plus récente n'est pas perdu",
		f.get_value("demain", "chapeau", "") == "rouge" and f.get_value("fin", "version") == 99
	)


func _abimees() -> void:
	Partie.efface()
	var p := Partie.new()
	p.pieces = 500
	p.sauve()
	p.pieces = 510
	p.sauve()
	var tout := FileAccess.get_file_as_string(Partie.CHEMIN)
	for part: float in [0.0, 0.2, 0.5, 0.8, 0.95]:
		_ecrit(Partie.CHEMIN, tout.left(int(tout.length() * part)))
		var q := Partie.new()
		_verifie(
			"coupée à %d %% : on reprend celle d'avant" % int(part * 100),
			q.charge() and q.pieces == 500
		)
	_ecrit(Partie.CHEMIN, "\u0001\u0002[[[ n'importe quoi ===")
	p = Partie.new()
	_verifie("illisible : celle d'avant", p.charge() and p.pieces == 500)
	p.sauve()
	_verifie("et elle est réparée", Partie.new().charge())

	Partie.efface()
	var drole := _ancienne().replace("pieces=345", 'pieces="beaucoup"')
	drole = drole.replace("affection=63.5", "affection=nan").replace("nettete=5", "nettete=[]")
	drole = drole.replace('"croquettes": 7', '"croquettes": "sept"').replace("son=true", "son=3")
	_ecrit(Partie.CHEMIN, drole)
	p = Partie.new()
	var lu := p.charge()
	_verifie(
		"des valeurs absurdes sont écartées, le reste est gardé",
		lu and p.pieces == 120 and p.affection == 0.0 and p.nettete == 4 and p.jours == 12
	)
	_verifie("sans perdre ses jouets", p.a("balle") == 1 and p.a("croquettes") == 0 and p.son)


## Plusieurs parties : on recommence, on revient, et rien ne se mélange ni ne se perd.
func _plusieurs() -> void:
	Partie.efface()
	var une := Partie.new()
	une.charge()
	une.pieces = 345
	une.jours = 12
	une.musique = false
	une.besoins.wisti.affection = 63.5
	une.sauve()
	_verifie("on joue la première, les autres sont libres", Parties.ici() == 1)
	_verifie("rien n'attend", Parties.derniere() == 0 and Parties.resume(2).is_empty())
	_verifie("on ne reprend pas une place vide", not Parties.reprend(2) and Parties.ici() == 1)
	_verifie("on recommence", Parties.neuve(2))
	var deux := Partie.new()
	_verifie("c'est vraiment le début", not deux.charge() and deux.pieces == 120)
	_verifie("avec les réglages du téléphone", not deux.musique)
	_verifie("la première attend", Parties.derniere() == 1 and Parties.resume(1).jours == 12)
	_verifie("arrêté là, on est encore au début", not Partie.new().charge() and Parties.ici() == 2)
	deux.pieces = 77
	deux.sauve()
	deux.pieces = 78
	deux.sauve()
	_verifie("on ne recommence pas par-dessus", not Parties.neuve(1) and not Parties.neuve(2))
	_verifie("on revient à la première", Parties.reprend(1))
	deux.fermee = true
	deux.sauve()
	une = Partie.new()
	_verifie(
		"elle est intacte",
		une.charge() and une.pieces == 345 and une.jours == 12 and une.affection == 63.5
	)
	_ecrit(Partie.CHEMIN, "abîmé")
	une = Partie.new()
	_verifie("son secours est bien le sien", une.charge() and une.pieces == 345)
	une.sauve()
	_verifie("la deuxième aussi attend", Parties.resume(2).get("pieces", 0) == 78)
	_verifie("on y retourne", Parties.reprend(2) and Partie.lit(Parties.BOITE % 1) != null)
	Parties.jette(2)
	_verifie("celle qu'on joue ne se jette pas", not Parties.resume(2).is_empty())
	Parties.jette(1)
	_verifie("l'autre, si", Parties.resume(1).is_empty() and Parties.ici() == 2)
	Partie.efface()


func _prepare_d_avance() -> void:
	if not FileAccess.file_exists("res://shaders/tous.tscn"):
		return  # dans l'application, la liste n'est plus un texte : elle a déjà servi
	var liste := FileAccess.get_file_as_string("res://shaders/tous.tscn")
	var manque: Array[String] = []
	for d: String in ["res://shaders/", "res://shaders/dehors/"]:
		for f in ResourceLoader.list_directory(d):
			if f.get_extension() == "gdshader" and not liste.contains(d + f):
				manque.append(f)
	_verifie("tous les ombreurs sont préparés à l'export %s" % str(manque), manque.is_empty())
	var perdus: Array[String] = []
	for f in Reserve.FICHIERS:
		if not ResourceLoader.exists(f) and not f.begins_with("res://prive/"):
			perdus.append(f)
	_verifie("tout ce qu'on lit d'avance existe %s" % str(perdus), perdus.is_empty())


## Refaire le catalogue sans remesurer les assises : ils flottaient sur les canapés.
func _assises() -> void:
	var n := 0
	for i: String in Meubles.tout():
		for l: Dictionary in Meubles.fiche(i).get("places", []):
			n += 1 if l.has("h") else 0
	_verifie("les assises sont mesurées (%d)" % n, n > 100)


func _passe(secondes: float) -> void:
	while secondes > 0.0:
		await get_tree().process_frame
		secondes -= get_process_delta_time()


func _sieste() -> void:
	Partie.efface()
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	salon.chat._attendu = false
	for c: Chat in salon.duo.chats:
		c.automatique = false
	var plein := Engine.max_fps
	_verifie("soixante images par seconde, quel que soit l'écran", plein == 60)
	salon.chat.va("rond")
	await _passe(salon.SIESTE - 5.0)
	_verifie("il dort, mais tu viens de toucher : image fluide", Engine.max_fps == plein)
	await _passe(8.0)
	if salon.duo.deux():
		_verifie("l'autre est encore réveillé : image fluide", Engine.max_fps == plein)
		salon.duo.autre().va("rond")
		await _passe(2.0)
	_verifie("ils dorment depuis un moment : la batterie se repose", Engine.max_fps == 30)
	var e := InputEventScreenTouch.new()
	e.position = Vector2(500, 900)
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	_verifie("au premier toucher, tout redevient fluide", Engine.max_fps == plein)
	salon.queue_free()
