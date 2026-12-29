extends CanvasLayer
## L'écran de pause : le jeu s'arrête (le temps, les monstres, le joueur).
## On reprend avec « Reprendre », P, Échap, B ou Start.
## « Nouvelle partie » efface la sauvegarde et recommence, après « Tu es sûr ? ».

const TexteElena := preload("res://scripts/texte_elena.gd")

var _cadre: Control   ## dessiné pour 1920 × 1080, centré sur le vrai écran
var _boutons: Array = []   ## Reprendre, Crédits, Nouvelle partie
var _question: Control     ## « Tu es sûr ? » Oui / Non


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
	var nouvelle = _bouton("Nouvelle partie", ["orange"], 44.0, 800, demander_nouvelle_partie)
	_boutons = [reprendre, credits, nouvelle]
	_creer_question()


## Un texte d'Elena qu'on peut cliquer, centré.
func _bouton(t: String, couleurs: Array, taille: float, y: float, action: Callable, parent: Control = null):
	var b = _texte(t, couleurs, taille, 4.0)
	b.position = Vector2((1920 - b.size.x) / 2.0, y)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
				or (ev is InputEventScreenTouch and ev.pressed):
			action.call())
	(parent if parent else _cadre).add_child(b)
	return b


func _creer_question() -> void:
	_question = Control.new()
	_question.name = "Question"
	_question.size = Vector2(1920, 1080)
	_question.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_question.visible = false
	_cadre.add_child(_question)
	var q = _texte("Tu es sûr ? Tout sera effacé.", ["jaune"], 54.0, 5.0)
	q.position = Vector2((1920 - q.size.x) / 2.0, 580)
	_question.add_child(q)
	var oui = _bouton("Oui", ["rouge"], 60.0, 720, confirmer_nouvelle_partie, _question)
	oui.position.x = 960 - 120 - oui.size.x / 2.0
	var non = _bouton("Non", ["vert"], 60.0, 720, annuler_nouvelle_partie, _question)
	non.position.x = 960 + 120 - non.size.x / 2.0


func demander_nouvelle_partie() -> void:
	for b in _boutons:
		b.visible = false
	_question.visible = true


func annuler_nouvelle_partie() -> void:
	for b in _boutons:
		b.visible = true
	_question.visible = false


func confirmer_nouvelle_partie() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("nouvelle_partie"):
		scene.nouvelle_partie()
	else:
		Partie.nouvelle_partie()
		Partie.effacer_sauvegarde()
		reprendre_le_jeu()


func _process(_delta: float) -> void:
	_cadre.position = (get_viewport().get_visible_rect().size - Vector2(1920, 1080)) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if get_node_or_null("EcranCredits"):
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("retour"):
		get_viewport().set_input_as_handled()
		if _question.visible:
			annuler_nouvelle_partie()
		else:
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
