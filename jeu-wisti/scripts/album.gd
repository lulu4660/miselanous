class_name Album
## Les photos qu'on prend de lui. Elles restent dans le jeu ; on peut en garder une copie dans les
## images du téléphone.

const DOSSIER := "user://photos"
const LISTE := DOSSIER + "/liste.cfg"
const PLEIN := 60
const MOIS := [
	"janvier",
	"février",
	"mars",
	"avril",
	"mai",
	"juin",
	"juillet",
	"août",
	"septembre",
	"octobre",
	"novembre",
	"décembre"
]
## Ce qu'il faisait, écrit sous la photo.
const LEGENDES := {
	chute = "En pleine chute !",
	saut = "En plein bond !",
	rond = "Chut, il dort.",
	etale = "Étalé de tout son long.",
	pacha = "Le pacha.",
	ventre = "Le ventre à l'air.",
	allonge = "Bien installé.",
	pain = "En petit pain.",
	couche = "Couché, tranquille.",
	pendu = "Dans tes mains.",
	blotti = "Blotti contre toi.",
	toilette = "C'est l'heure de la toilette.",
	soin = "Une grande toilette.",
	mange = "À table !",
	gratte = "Il se fait les griffes.",
	etire = "Un bon étirement.",
	campe = "Le dos rond, tout content.",
	tapi = "À l'affût…",
	dresse = "Debout comme un grand !",
	marche = "En vadrouille.",
	assis = "Le beau Wisti.",
}


## Les noms des photos, la dernière d'abord.
static func liste() -> Array[String]:
	var l: Array[String] = []
	if DirAccess.dir_exists_absolute(DOSSIER):
		for f in DirAccess.get_files_at(DOSSIER):
			if f.ends_with(".jpg"):
				l.append(f)
	l.sort()
	l.reverse()
	return l


## Ce qu'on écrit dessous : {quoi, quand}.
static func dit(nom: String) -> Dictionary:
	var f := ConfigFile.new()
	f.load(LISTE)
	var d: Variant = f.get_value("photos", nom, {})
	if d is Dictionary and d.has("quoi") and d.has("quand"):
		return d
	return {quoi = "Le beau Wisti.", quand = ""}


## Vrai si elle est bien gardée.
static func garde(image: Image, quoi: String) -> bool:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var j := Time.get_datetime_dict_from_system()
	var nom := (
		"%04d%02d%02d_%02d%02d%02d.jpg" % [j.year, j.month, j.day, j.hour, j.minute, j.second]
	)
	var i := 1
	while FileAccess.file_exists(DOSSIER + "/" + nom):  # deux dans la même seconde
		nom = nom.left(15) + "_%d.jpg" % i
		i += 1
	if image == null or image.is_empty() or image.save_jpg(DOSSIER + "/" + nom, 0.92) != OK:
		return false
	var f := ConfigFile.new()
	f.load(LISTE)
	f.set_value(
		"photos", nom, {quoi = quoi, quand = "%d %s %d" % [j.day, MOIS[j.month - 1], j.year]}
	)
	f.save(LISTE)
	return true


static func image(nom: String) -> ImageTexture:
	var i := Image.new()
	if i.load(DOSSIER + "/" + nom) != OK or i.is_empty():
		return null
	return ImageTexture.create_from_image(i)


static func jette(nom: String) -> void:
	DirAccess.remove_absolute(DOSSIER + "/" + nom)
	var f := ConfigFile.new()
	if f.load(LISTE) == OK and f.has_section_key("photos", nom):
		f.set_value("photos", nom, null)
		f.save(LISTE)


## Une copie hors du jeu, là où le téléphone range ses images. Renvoie le nom du dossier où elle est
## vraiment arrivée, ou "" : chaque version d'Android a ses règles, alors on vérifie.
static func copie(nom: String) -> String:
	var tout := FileAccess.get_file_as_bytes(DOSSIER + "/" + nom)
	if tout.is_empty():
		return ""
	for d: Array in [
		[OS.SYSTEM_DIR_PICTURES, "/Calicats", "Images"],
		[OS.SYSTEM_DIR_DOWNLOADS, "", "Téléchargements"]
	]:
		var ou := OS.get_system_dir(d[0])
		if ou == "":
			continue
		ou += d[1]
		if not DirAccess.dir_exists_absolute(ou):
			DirAccess.make_dir_recursive_absolute(ou)
		ou += "/calicats_" + nom
		var f := FileAccess.open(ou, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(tout)
		f.close()
		if FileAccess.get_file_as_bytes(ou).size() == tout.size():
			return d[2]
	return ""


static func legende(chat: Chat) -> String:
	if chat.ralenti.actif:
		return "Au ralenti !"
	if chat.jeu.fait in ["tient", "roule", "mord"]:
		return "Il l'a eu !"
	if chat.folie.actif() and chat.etat == "marche":
		return "Tout fou !"
	return LEGENDES.get(chat.etat, "Le beau Wisti.")
