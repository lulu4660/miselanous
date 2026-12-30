extends Node
## Wisti vit sans l'afficher : ce qu'il fait, si ses pattes glissent, s'il touche un meuble,
## s'il fait des mouvements brusques. Argument : minutes. À lancer avec --headless --fixed-fps 60.

const BOUTS := ["doigts.L", "doigts.R", "pied.L", "pied.R"]

var chat: Chat


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var minutes := float(a[0]) if a.size() > 0 else 3.0
	seed(int(a[1]) if a.size() > 1 else 1)
	var bavard := a.size() > 2
	Foyer.depart = Foyer.salon_d_avant()
	var salon: Node3D = load("res://salon.tscn").instantiate()
	add_child(salon)
	chat = salon.chat
	var avant := PackedVector3Array()
	avant.resize(4)
	var pose := [false, false, false, false]
	var glisse := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var pied: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var pire_glisse := 0.0
	var glisses := 0
	var pas := 0
	var serre := INF
	var vus := {}
	var etat := ""
	var tours: Array[Quaternion] = []
	var vites := PackedFloat32Array()
	var secousses := {}
	var quand := {}
	var tendu := 0
	var images := 0
	var s := chat.squelette
	var n := s.get_bone_count()
	for i in n:
		tours.append(s.get_bone_pose_rotation(i))
		vites.append(0.0)
	for image in int(minutes * 3600.0):
		await get_tree().process_frame
		images += 1
		var t := image / 60.0
		if chat.etat != etat:
			etat = chat.etat
			vus[etat] = vus.get(etat, 0) + 1
			if bavard:
				print(
					(
						"%6.1f s  %-9s %s  (%.2f, %.2f, %.2f)  %s"
						% [
							t,
							etat,
							chat.endroit,
							chat.position.x,
							chat.position.y,
							chat.position.z,
							chat._etape.get("fais", "")
						]
					)
				)
		if chat.etage == Lieux.SOL and chat.allure.saut <= 0.0 and chat.allure.vitesse > 0.1:
			serre = minf(serre, Lieux.air(Vector2(chat.position.x, chat.position.z)))
		if chat.allure.corps.tension > 1.02 and chat.allure.saut <= 0.0:
			tendu += 1
		for k in 4:
			var os: int = [20, 30, 24, 34][k]
			# le bout des doigts : le talon, lui, se lève avant la fin du pas
			var bout := (chat.allure.corps.tour[os] * chat.allure.corps._repos[os]).y
			bout *= Allure.DOIGTS if k < 2 else Allure.ORTEILS
			var b := s.global_transform * (chat.allure.corps.lieu[os] + bout)
			var posee: bool = chat.allure._etat[k] == Allure.POSEE and chat.allure._libre[k] <= 0.0
			# couché, il replie ses pattes, puis les déplie en se levant : ce n'est pas un pas
			posee = posee and chat.allure.nom not in Chat.COUCHEES
			posee = posee and not (chat.allure._d_en_bas and chat.allure.progres < 1.0)
			if posee and pose[k] and image > 3:
				var dg := Vector2(b.x - avant[k].x, b.z - avant[k].z).length()
				if bavard and dg > 0.0015:
					print(
						(
							"%7.2f s  ripe %s %.1f mm (%s depuis %.2f) tension %.2f libre %s"
							% [
								t,
								BOUTS[k],
								dg * 1000.0,
								etat,
								chat.allure.temps,
								chat.allure.corps.tensions[k],
								chat.allure._libre[k]
							]
						)
					)
				# l'écart avec l'endroit où elle s'est posée : la respiration va et vient, elle ne glisse pas
				glisse[k] = maxf(glisse[k], Vector2(b.x - pied[k].x, b.z - pied[k].z).length())
			else:
				if glisse[k] > 0.004:
					glisses += 1
				if posee:
					pas += 1
				if glisse[k] > pire_glisse:
					pire_glisse = glisse[k]
					if bavard and glisse[k] > 0.004:
						print(
							(
								"%6.1f s  glisse %s %.1f cm (%s)"
								% [t, BOUTS[k], glisse[k] * 100.0, etat]
							)
						)
				glisse[k] = 0.0
				pied[k] = b
			pose[k] = posee
			avant[k] = b
		for i in n:
			var q := s.get_bone_pose_rotation(i)
			var v := tours[i].angle_to(q) * 60.0
			var sec := absf(v - vites[i]) * 60.0
			if image > 5 and sec > 500.0:
				var cle := "%s (%s)" % [s.get_bone_name(i), etat]
				if sec > secousses.get(cle, 0.0):
					secousses[cle] = sec
					quand[cle] = "%.2f s, depuis %.2f s" % [t, chat.allure.temps]
			if bavard and image > 5 and v > 25.0:
				print(
					(
						"%6.2f s  %-12s tourne de %3.0f° d'un coup (%s depuis %.2f s, vitesse %.2f, libre %s)"
						% [
							t,
							s.get_bone_name(i),
							rad_to_deg(v / 60.0),
							etat,
							chat.allure.temps,
							chat.allure.vitesse,
							chat.allure._libre
						]
					)
				)
				if v > 40.0:
					var al := chat.allure
					print(
						(
							"      tensions %s etat %s s %s u %s phase %.2f progres %.2f etage %d sol-place %s"
							% [
								al.corps.tensions,
								al._etat,
								al._s,
								al._u,
								al.phase,
								al.progres,
								chat.etage,
								[
									al._sol[0] - al.place,
									al._sol[1] - al.place,
									al._sol[2] - al.place,
									al._sol[3] - al.place
								]
							]
						)
					)
			vites[i] = v
			tours[i] = q
	print("états : ", vus)
	print(
		(
			"pas : %d, dont %d glissent de plus de 4 mm ; pire %.1f mm"
			% [pas, glisses, pire_glisse * 1000.0]
		)
	)
	print(
		(
			"au plus près d'un meuble : %.2f m ; pattes trop tendues : %.2f %% du temps"
			% [serre, 100.0 * tendu / images]
		)
	)
	var l := secousses.keys()
	l.sort_custom(func(x: String, y: String) -> bool: return secousses[x] > secousses[y])
	print(
		"mouvements les plus brusques (rad/s²) : ",
		l.slice(0, 24).map(
			func(x: String) -> String: return "\n   %s %.0f à %s" % [x, secousses[x], quand[x]]
		)
	)
	get_tree().quit()
