extends CanvasLayer
## La fin du jeu (décidé par Elena) : quand on bat Meurtue, on a fini le jeu.
## Provisoire : le combat dans l'arène n'existe pas encore ; on y arrive par le mode test
## (« Battre Meurtue »). Meurtue est gris (comme les arbres qu'il abîme), le jeu est en pause.

const TexteElena := preload("res://scripts/texte_elena.gd")
const GRIS := preload("res://scripts/gris.gdshader")

var _cadre: Control   ## dessiné pour 1920 × 1080, centré sur le vrai écran
var _etait_en_pause := false


func _ready() -> void:
	name = "EcranFin"
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_etait_en_pause = get_tree().paused
	get_tree().paused = true
	var fond := ColorRect.new()
	fond.color = Color(0.05, 0.05, 0.1, 0.95)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_cadre = Control.new()
	_cadre.size = Vector2(1920, 1080)
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cadre)

	var bravo = _texte("Bravo !", ["vert", "rose", "bleu", "jaune", "orange", "violet"], 110.0, 7.0)
	bravo.position = Vector2((1920 - bravo.size.x) / 2.0, 70)
	_cadre.add_child(bravo)
	var t1 = _texte("Tu as battu Meurtue !", ["jaune"], 64.0, 5.0)
	t1.position = Vector2((1920 - t1.size.x) / 2.0, 230)
	_cadre.add_child(t1)

	var meurtue := TextureRect.new()
	meurtue.texture = load("res://assets/personnages/meurtue/debout.png")
	meurtue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meurtue.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	meurtue.size = Vector2(360, 360)
	meurtue.position = Vector2((1920 - 360) / 2.0, 340)
	var m := ShaderMaterial.new()
	m.shader = GRIS
	meurtue.material = m
	_cadre.add_child(meurtue)

	var t2 = _texte("Tu as fini le jeu !", ["vert"], 64.0, 5.0)
	t2.position = Vector2((1920 - t2.size.x) / 2.0, 730)
	_cadre.add_child(t2)

	var credits = _bouton("Crédits", ["rose"], func() -> void:
		add_child(load("res://scripts/ecran_credits.gd").new()))
	credits.position = Vector2(1920 / 2.0 - credits.size.x - 80.0, 900)
	var continuer = _bouton("Continuer", ["jaune"], fermer)
	continuer.position = Vector2(1920 / 2.0 + 80.0, 900)


func fermer() -> void:
	get_tree().paused = _etait_en_pause
	queue_free()


func _process(_delta: float) -> void:
	_cadre.position = (get_viewport().get_visible_rect().size - Vector2(1920, 1080)) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("retour") or event.is_action_pressed("pause") or event.is_action_pressed("agir"):
		get_viewport().set_input_as_handled()
		fermer()


func _bouton(t: String, couleurs: Array, quoi: Callable):
	var b = _texte(t, couleurs, 48.0, 4.0)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
				or (ev is InputEventScreenTouch and ev.pressed):
			quoi.call())
	_cadre.add_child(b)
	return b


func _texte(t: String, couleurs: Array, taille: float, contour: float):
	var n = TexteElena.new()
	n.couleurs = PackedStringArray(couleurs)
	n.taille = taille
	n.contour = contour
	n.texte = t
	return n
