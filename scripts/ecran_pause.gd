extends CanvasLayer
## L'écran de pause : le jeu s'arrête (le temps, les monstres, le joueur).
## On reprend avec « Reprendre », P, Échap, B ou Start.

const TexteElena := preload("res://scripts/texte_elena.gd")

var _cadre: Control   ## dessiné pour 1920 × 1080, centré sur le vrai écran


func _ready() -> void:
	name = "EcranPause"
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var fond := ColorRect.new()
	fond.color = Color(0, 0, 0, 0.6)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_cadre = Control.new()
	_cadre.size = Vector2(1920, 1080)
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cadre)
	var titre = _texte("PAUSE", ["vert", "rose", "bleu", "jaune", "orange"], 120.0, 7.0)
	titre.position = Vector2((1920 - titre.size.x) / 2.0, 330)
	_cadre.add_child(titre)
	var reprendre = _texte("Reprendre", ["jaune"], 60.0, 5.0)
	reprendre.position = Vector2((1920 - reprendre.size.x) / 2.0, 560)
	reprendre.mouse_filter = Control.MOUSE_FILTER_STOP
	reprendre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reprendre.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			reprendre_le_jeu())
	_cadre.add_child(reprendre)
	var credits = _texte("Crédits", ["rose"], 44.0, 4.0)
	credits.position = Vector2((1920 - credits.size.x) / 2.0, 680)
	credits.mouse_filter = Control.MOUSE_FILTER_STOP
	credits.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	credits.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			add_child(load("res://scripts/ecran_credits.gd").new()))
	_cadre.add_child(credits)


func _process(_delta: float) -> void:
	_cadre.position = (get_viewport().get_visible_rect().size - Vector2(1920, 1080)) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if get_node_or_null("EcranCredits"):
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("retour"):
		get_viewport().set_input_as_handled()
		reprendre_le_jeu()


func reprendre_le_jeu() -> void:
	get_tree().paused = false
	queue_free()


func _texte(t: String, couleurs: Array, taille: float, contour: float):
	var n = TexteElena.new()
	n.couleurs = PackedStringArray(couleurs)
	n.taille = taille
	n.contour = contour
	n.texte = t
	return n
