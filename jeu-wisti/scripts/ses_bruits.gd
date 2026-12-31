class_name SesBruits
extends RefCounted
## Les bruits que fait un chat rien qu'en vivant : ses pas, ses bonds, sa langue, ses griffes.

const A_COTE := 0.6  ## celui qu'on ne regarde pas s'entend moins fort

var chat: Chat

var _b: Bruitages
var _en_l_air := [false, false, false, false]
var _volait := false
var _haut := 0.0  ## d'où il saute
var _langue := 0.0
var _gueule := 0.0
var _tire := [0, 0]


func _init(c: Chat, b: Bruitages) -> void:
	chat = c
	_b = b


func maj() -> void:
	_pas()
	_bond()
	_bouche()
	_griffes()


func _joue(nom: String, force: float, hauteur: float) -> void:
	_b.bruit(nom, force * (1.0 if chat == _b.salon.chat else A_COTE), hauteur)


## Une patte vient de toucher le sol.
func _pas() -> void:
	var a := chat.allure
	for i in 4:
		var leve: bool = a._etat[i] == Allure.LEVEE
		if _en_l_air[i] and not leve and a.saut <= 0.0 and not a.porte and a._libre[i] < 0.5:
			var fort := lerpf(0.16, 0.62, smoothstep(0.1, 1.5, absf(a.vitesse)))
			fort *= lerpf(1.0, 0.45, a.affut) * (1.0 if i < 2 else 0.72)
			_joue("pas_" + _b.sol(a.patte(i), chat), fort, 1.0)
			if not _b.salon.promenade:
				_b.salon.piece.traces.pas(chat, a.patte(i), a.cap)
		_en_l_air[i] = leve


## Il s'élance, puis tout son poids retombe.
func _bond() -> void:
	var a := chat.allure
	var vole: bool = a.saut > 0.0 and a._saut.etape == 1
	if vole and not _volait:
		_haut = a._saut.de.y + 0.10
		_joue("pas_" + _b.sol(a.place, chat), 0.55, 0.9)
	elif _volait and not vole and a._saut:
		var chute := clampf((_haut - a._saut.vers.y) / 0.6, 0.0, 1.0)
		_joue("tombe_" + _dur(_b.sol(a._saut.vers, chat)), lerpf(0.34, 0.9, chute), 1.0)
		Attention.bruit(a._saut.vers, lerpf(0.15, 0.55, chute), "saute", chat)
	_volait = vole


static func _dur(quoi: String) -> String:
	return "bois" if quoi in ["bois", "pave"] else "tapis"


## Sa langue, ses dents.
func _bouche() -> void:
	var g := chat.allure.gestes
	var a_table := chat.etat == "mange" and chat.allure.progres > 0.9
	if g.langue > 0.45 and _langue <= 0.45:
		if a_table and g.boit:
			_joue("lape", 0.42, 1.0)
		elif not a_table and chat.etat != "ventre":
			_joue("leche", 0.24, 1.0)
	if a_table and not g.boit and g.gueule < 0.13 and _gueule >= 0.13:
		if _b.salon.objets.sorti == "patee":
			_joue("lape", 0.20, 0.72)
		else:
			_joue("croque", randf_range(0.18, 0.44), 1.0)
	_langue = g.langue
	_gueule = g.gueule


## Chaque patte tire à son tour : la laine craque.
func _griffes() -> void:
	if chat.etat != "gratte" or chat.etage != Lieux.SOL:  # dans son bac, c'est le sable qu'on entend
		return
	for k in 2:
		var n := floori(1.05 * chat.allure.temps + 0.5 * k - 0.5)
		if n != _tire[k] and chat.allure.progres > 0.85:
			_joue("griffe", 0.5, 1.0)
		_tire[k] = n
