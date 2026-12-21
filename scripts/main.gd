extends Node2D
## Premier prototype : l'écran autour de la maison.
## Le monde est construit à partir de data/ecran_test.json et assets/manifest.json.

const DONNEES := "res://data/ecran_test.json"
const MANIFEST := "res://assets/manifest.json"
const DUREE_FONDU := 0.35

var manifest: Dictionary
var donnees: Dictionary

var monde: Node2D            # l'extérieur
var tri: Node2D              # tout ce qui est trié par profondeur (Y-sort)
var interieur: Node2D        # le rez-de-chaussée de la maison
var joueur: CharacterBody2D
var fondu: ColorRect
var aide: Label
var _en_transition := false
var _dans_maison := false


func _ready() -> void:
	_creer_commandes()
	manifest = _lire_json(MANIFEST)
	donnees = _lire_json(DONNEES)
	_creer_fondu()
	_creer_monde()
	_creer_interieur()
	_creer_joueur("feuille")
	_placer_joueur_dehors(Vector2(donnees["depart"][0], donnees["depart"][1]))


# ---------------------------------------------------------------- commandes

func _creer_commandes() -> void:
	# Flèches + touches de position WASD (= ZQSD sur un clavier AZERTY) + manette.
	var touches := {
		"gauche": [KEY_LEFT, KEY_A], "droite": [KEY_RIGHT, KEY_D],
		"haut": [KEY_UP, KEY_W], "bas": [KEY_DOWN, KEY_S],
	}
	var axes := {"gauche": [JOY_AXIS_LEFT_X, -1.0], "droite": [JOY_AXIS_LEFT_X, 1.0],
		"haut": [JOY_AXIS_LEFT_Y, -1.0], "bas": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in touches:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		for code in touches[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
		var joy := InputEventJoypadMotion.new()
		joy.axis = axes[action][0]
		joy.axis_value = axes[action][1]
		InputMap.action_add_event(action, joy)


func _unhandled_input(event: InputEvent) -> void:
	# Touche Tab : changer de personnage (pour tester avec Elena).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		var autre := "pasteque" if joueur.personnage == "feuille" else "feuille"
		joueur.choisir(autre, manifest)


# ---------------------------------------------------------------- monde

func _creer_monde() -> void:
	monde = Node2D.new()
	monde.name = "Monde"
	add_child(monde)

	var taille := Vector2(donnees["taille"][0], donnees["taille"][1])
	var sol := Sprite2D.new()
	sol.name = "Sol"
	sol.texture = load(donnees["sol"])
	sol.centered = false
	monde.add_child(sol)

	tri = Node2D.new()
	tri.name = "Tri"
	tri.y_sort_enabled = true
	monde.add_child(tri)

	for o in donnees["objets"]:
		tri.add_child(_creer_objet(o))

	# L'eau et le jardin bloquent le passage.
	var eau := PackedVector2Array()
	for p in donnees["eau"]:
		eau.append(Vector2(p[0], p[1]))
	monde.add_child(_obstacle_polygone("Eau", eau))
	var j: Array = donnees["jardin"]
	monde.add_child(_obstacle_rect("Jardin", Rect2(j[0], j[1], j[2] - j[0], j[3] - j[1])))

	# Les bords du monde.
	var e := 200.0
	monde.add_child(_obstacle_rect("BordHaut", Rect2(-e, -e, taille.x + 2 * e, e)))
	monde.add_child(_obstacle_rect("BordBas", Rect2(-e, taille.y, taille.x + 2 * e, e)))
	monde.add_child(_obstacle_rect("BordGauche", Rect2(-e, 0, e, taille.y)))
	monde.add_child(_obstacle_rect("BordDroite", Rect2(taille.x, 0, e, taille.y)))

	# La porte de la maison.
	var porte := Vector2(donnees["porte"][0], donnees["porte"][1])
	monde.add_child(_zone("Porte", Rect2(porte.x - 45, porte.y - 10, 90, 50), _entrer_maison))


func _creer_objet(o: Dictionary) -> Node2D:
	var chemin: String = o["texture"]
	var racine := Node2D.new()
	racine.name = chemin.get_file().get_basename()
	racine.position = Vector2(o["x"], o["y"])   # = les pieds de l'objet

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = load("res://assets/" + chemin)
	sprite.centered = false
	var pieds := Vector2(manifest[chemin]["pieds"][0], manifest[chemin]["pieds"][1])
	sprite.flip_h = o.get("flip", false)
	if sprite.flip_h:
		pieds.x = sprite.texture.get_width() - pieds.x
	sprite.offset = -pieds
	racine.add_child(sprite)

	match o["type"]:
		"batiment":
			var b: Array = o["bloque"]
			racine.add_child(_obstacle_rect("Bloque", Rect2(b[0], b[1], b[2], b[3])))
		"personnage":
			racine.add_child(_obstacle_personnage("Bloque", sprite.texture.get_size()))
		_:
			pass   # décor : on passe devant ou derrière
	return racine


func _obstacle_rect(nom: String, r: Rect2) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var forme := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	forme.shape = rect
	forme.position = r.position + r.size / 2.0
	corps.add_child(forme)
	return corps


## Zone qui bloque autour d'un personnage : une ovale couchée qui couvre
## le bas de son corps (on ne peut plus marcher « dans » le dessin).
const PERSO_LARGEUR := 0.90   # part de la largeur du dessin
const PERSO_HAUTEUR := 0.50   # part de la hauteur du dessin

func _obstacle_personnage(nom: String, taille_dessin: Vector2) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var forme := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	var largeur := taille_dessin.x * PERSO_LARGEUR
	var hauteur := taille_dessin.y * PERSO_HAUTEUR
	# Capsule couchée : on la tourne de 90°, donc « height » = la largeur.
	capsule.radius = hauteur / 2.0
	capsule.height = maxf(largeur, hauteur)
	forme.shape = capsule
	forme.rotation = PI / 2.0
	forme.position = Vector2(0, -hauteur * 0.30)   # dépasse un peu sous les pieds
	corps.add_child(forme)
	return corps


func _obstacle_polygone(nom: String, points: PackedVector2Array) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var poly := CollisionPolygon2D.new()
	poly.polygon = points
	corps.add_child(poly)
	return corps


func _zone(nom: String, r: Rect2, quand_on_entre: Callable) -> Area2D:
	var zone := Area2D.new()
	zone.name = nom
	var forme := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	forme.shape = rect
	forme.position = r.position + r.size / 2.0
	zone.add_child(forme)
	zone.body_entered.connect(func(corps: Node2D) -> void:
		if corps == joueur:
			quand_on_entre.call())
	return zone


# ---------------------------------------------------------------- maison

func _creer_interieur() -> void:
	interieur = Node2D.new()
	interieur.name = "Interieur"
	interieur.position = Vector2(0, -5000)   # loin du monde
	interieur.visible = false
	add_child(interieur)

	var piece := Sprite2D.new()
	piece.texture = load("res://assets/interieur/rez_de_chaussee.png")
	piece.centered = false
	interieur.add_child(piece)
	var t := piece.texture.get_size()

	var e := 100.0
	interieur.add_child(_obstacle_rect("MurHaut", Rect2(0, -e, t.x, e + 120)))   # le haut du dessin
	interieur.add_child(_obstacle_rect("MurBas", Rect2(0, t.y, t.x, e)))
	interieur.add_child(_obstacle_rect("MurGauche", Rect2(-e, 0, e, t.y)))
	interieur.add_child(_obstacle_rect("MurDroite", Rect2(t.x, 0, e, t.y)))

	# Sortie : en redescendant tout en bas de la pièce.
	interieur.add_child(_zone("Sortie", Rect2(0, t.y - 40, t.x, 40), _sortir_maison))

	var cam := Camera2D.new()
	cam.name = "CameraPiece"
	cam.position = t / 2.0
	interieur.add_child(cam)


func _entrer_maison() -> void:
	if _en_transition or _dans_maison:
		return
	await _fondu_noir()
	_dans_maison = true
	monde.visible = false
	monde.process_mode = Node.PROCESS_MODE_DISABLED
	interieur.visible = true
	joueur.reparent(interieur, false)
	var t: Vector2 = (interieur.get_node("CameraPiece") as Camera2D).position * 2.0
	joueur.position = Vector2(t.x * 0.5, t.y - 140)
	joueur.camera.enabled = false
	(interieur.get_node("CameraPiece") as Camera2D).make_current()
	await _fondu_clair()


func _sortir_maison() -> void:
	if _en_transition or not _dans_maison:
		return
	await _fondu_noir()
	_dans_maison = false
	interieur.visible = false
	monde.visible = true
	monde.process_mode = Node.PROCESS_MODE_INHERIT
	_placer_joueur_dehors(Vector2(donnees["porte"][0], donnees["porte"][1] + 110))
	await _fondu_clair()


# ---------------------------------------------------------------- joueur

func _creer_joueur(nom: String) -> void:
	joueur = preload("res://scenes/joueur.tscn").instantiate()
	tri.add_child(joueur)
	joueur.choisir(nom, manifest)
	var taille := Vector2(donnees["taille"][0], donnees["taille"][1])
	joueur.camera.limit_left = 0
	joueur.camera.limit_top = 0
	joueur.camera.limit_right = int(taille.x)
	joueur.camera.limit_bottom = int(taille.y)


func _placer_joueur_dehors(position_pieds: Vector2) -> void:
	if joueur.get_parent() != tri:
		joueur.reparent(tri, false)
	joueur.position = position_pieds
	joueur.camera.enabled = true
	joueur.camera.make_current()
	joueur.camera.reset_smoothing()


# ---------------------------------------------------------------- fondu au noir

func _creer_fondu() -> void:
	var calque := CanvasLayer.new()
	calque.layer = 10
	add_child(calque)
	fondu = ColorRect.new()
	fondu.color = Color.BLACK
	fondu.modulate.a = 0.0
	fondu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondu.set_anchors_preset(Control.PRESET_FULL_RECT)
	calque.add_child(fondu)
	aide = Label.new()
	aide.text = "Flèches ou ZQSD pour bouger  •  Tab : changer de personnage"
	if Godmode.actif:
		aide.text += "  •  F1 : mode test"
	aide.position = Vector2(24, 20)
	aide.add_theme_font_size_override("font_size", 26)
	aide.add_theme_color_override("font_color", Color.WHITE)
	aide.add_theme_color_override("font_outline_color", Color.BLACK)
	aide.add_theme_constant_override("outline_size", 6)
	calque.add_child(aide)


func _fondu_noir() -> void:
	_en_transition = true
	var t := create_tween()
	t.tween_property(fondu, "modulate:a", 1.0, DUREE_FONDU)
	await t.finished


func _fondu_clair() -> void:
	var t := create_tween()
	t.tween_property(fondu, "modulate:a", 0.0, DUREE_FONDU)
	await t.finished
	_en_transition = false


# ---------------------------------------------------------------- outils

func _lire_json(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	var resultat = JSON.parse_string(texte)
	if resultat == null:
		push_error("Impossible de lire " + chemin)
		return {}
	return resultat
