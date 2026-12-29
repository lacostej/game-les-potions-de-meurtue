extends CanvasLayer
## Les commandes à l'écran pour tablette et téléphone :
## un joystick en bas à gauche, et les boutons X Y A B en losange en bas à droite.
## Ils appuient sur les mêmes actions que le clavier et la manette
## (gauche, droite, haut, bas, agir, retour, boire, lancer).
## Visible seulement sur un écran tactile (ou avec le mode test). Sur PC, la souris
## marche aussi, pour essayer.
## Boutons : les lettres d'Elena dans un cercle de leur couleur (cercle de l'ordinateur,
## en attendant le cercle dessiné par Elena). Le joystick est encore provisoire.

const RAYON_JOYSTICK := 120.0
const RAYON_BOULE := 52.0
const RAYON_BOUTON := 62.0
const ZONE_MORTE := 0.2
const MARGE := 50.0                ## distance aux bords de l'écran
const BOUTONS := {"A": "agir", "B": "retour", "X": "boire", "Y": "lancer"}
const COULEURS := {"A": "vert", "B": "rouge", "X": "bleu", "Y": "jaune"}

var centre_joystick := Vector2(220, 860)
var boule := Vector2.ZERO          ## décalage de la boule (-1..1 sur chaque axe)
var _doigt_joystick := -2          ## quel doigt tient le joystick (-1 = la souris)
var _doigts_boutons := {}          ## doigt -> action
var _dessin: Control
var _positions := {}               ## "A" -> centre à l'écran
var _lettres := {}                 ## "A" -> le texte de la lettre
var _taille_ecran := Vector2.ZERO


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dessin = Control.new()
	_dessin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dessin.draw.connect(_dessiner)
	add_child(_dessin)
	for nom in BOUTONS:
		var t = preload("res://scripts/texte_elena.gd").new()
		t.couleurs = PackedStringArray([COULEURS[nom]])
		t.taille = 60.0
		t.contour = 5.0
		t.texte = nom
		add_child(t)
		_lettres[nom] = t
	_placer()
	visibility_changed.connect(_tout_relacher)


## Le joystick en bas à gauche et le losange en bas à droite, collés aux coins
## de l'écran, quelle que soit sa forme (téléphone très large, tablette plus carrée…).
func _placer() -> void:
	var vue := get_viewport().get_visible_rect().size
	_taille_ecran = vue
	centre_joystick = Vector2(MARGE + RAYON_JOYSTICK * 1.25, vue.y - MARGE - RAYON_JOYSTICK * 1.25)
	var b := Vector2(vue.x - MARGE - 110.0 - RAYON_BOUTON, vue.y - MARGE - 110.0 - RAYON_BOUTON)
	_positions = {"A": b + Vector2(110, 0), "B": b + Vector2(0, 110),
		"X": b + Vector2(0, -110), "Y": b + Vector2(-110, 0)}
	for nom in _lettres:
		_lettres[nom].position = _positions[nom] - _lettres[nom].size / 2.0 + Vector2(0, 8)
	if _dessin:
		_dessin.queue_redraw()


func _process(_delta: float) -> void:
	if get_viewport().get_visible_rect().size != _taille_ecran:
		_placer()
	# Pendant la pause ou à la table, on cache les commandes (ces écrans ont leurs propres boutons).
	var cache := get_tree().paused
	for enfant in get_children():
		enfant.visible = not cache
	if cache and (_doigt_joystick != -2 or not _doigts_boutons.is_empty()):
		_tout_relacher()


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		_toucher(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_glisser(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not DisplayServer.is_touchscreen_available():
		_toucher(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and _doigt_joystick == -1:
		_glisser(-1, event.position)


func _toucher(doigt: int, pos: Vector2, appuye: bool) -> void:
	if appuye:
		if pos.distance_to(centre_joystick) < RAYON_JOYSTICK * 1.5:
			_doigt_joystick = doigt
			_glisser(doigt, pos)
			get_viewport().set_input_as_handled()
			return
		for nom in _positions:
			if pos.distance_to(_positions[nom]) < RAYON_BOUTON * 1.2:
				_doigts_boutons[doigt] = BOUTONS[nom]
				_envoyer(BOUTONS[nom], true)
				get_viewport().set_input_as_handled()
				return
	else:
		if doigt == _doigt_joystick:
			_doigt_joystick = -2
			boule = Vector2.ZERO
			_appliquer_joystick()
		if _doigts_boutons.has(doigt):
			_envoyer(_doigts_boutons[doigt], false)
			_doigts_boutons.erase(doigt)
	_dessin.queue_redraw()


func _glisser(doigt: int, pos: Vector2) -> void:
	if doigt != _doigt_joystick:
		return
	boule = ((pos - centre_joystick) / RAYON_JOYSTICK).limit_length(1.0)
	_appliquer_joystick()
	_dessin.queue_redraw()


## Le joystick appuie plus ou moins fort sur gauche / droite / haut / bas.
func _appliquer_joystick() -> void:
	var forces := {"gauche": -boule.x, "droite": boule.x, "haut": -boule.y, "bas": boule.y}
	for action in forces:
		if forces[action] > ZONE_MORTE:
			Input.action_press(action, forces[action])
		else:
			Input.action_release(action)


## Un bouton : comme une touche du clavier (les écrans reçoivent l'action).
func _envoyer(action: String, appuye: bool) -> void:
	if appuye:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = appuye
	Input.parse_input_event(ev)


func _tout_relacher() -> void:
	boule = Vector2.ZERO
	_doigt_joystick = -2
	_appliquer_joystick()
	for doigt in _doigts_boutons:
		_envoyer(_doigts_boutons[doigt], false)
	_doigts_boutons.clear()
	if _dessin:
		_dessin.queue_redraw()


## Une couleur de la palette d'Elena.
static func couleur(nom: String) -> Color:
	var rgb: Array = preload("res://scripts/texte_elena.gd").donnees()["palette"][nom]
	return Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))


func _dessiner() -> void:
	_dessin.draw_circle(centre_joystick, RAYON_JOYSTICK, Color(1, 1, 1, 0.18))
	_dessin.draw_arc(centre_joystick, RAYON_JOYSTICK, 0, TAU, 64, Color(1, 1, 1, 0.7), 5.0, true)
	_dessin.draw_circle(centre_joystick + boule * RAYON_JOYSTICK, RAYON_BOULE, Color(1, 1, 1, 0.75))
	for nom in _positions:
		var enfonce := _doigts_boutons.values().has(BOUTONS[nom])
		var c := couleur(COULEURS[nom])
		_dessin.draw_circle(_positions[nom], RAYON_BOUTON, Color(c, 0.6 if enfonce else 0.25))
		_dessin.draw_arc(_positions[nom], RAYON_BOUTON, 0, TAU, 64, Color(0.1, 0.1, 0.12, 0.6), 11.0, true)
		_dessin.draw_arc(_positions[nom], RAYON_BOUTON, 0, TAU, 64, c, 7.0, true)
