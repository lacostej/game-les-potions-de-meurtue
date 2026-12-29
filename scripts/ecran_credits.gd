extends CanvasLayer
## La page des crédits (depuis la pause, ou le mode test).

const TexteElena := preload("res://scripts/texte_elena.gd")

var _cadre: Control   ## dessiné pour 1920 × 1080, centré sur le vrai écran
const LIGNES := [
	["Concept du jeu", "Elena"],
	["Test", "Elena et Pappa"],
	["Remplissage, codage et média", "Claude"],
	["Moteur de jeu", "Godot Engine"],
	["Modèle", "Anthropic, grâce au dur labeur de l'humanité pendant des milliers d'années."],
]


func _ready() -> void:
	name = "EcranCredits"
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color(0.05, 0.05, 0.1, 0.95)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_cadre = Control.new()
	_cadre.size = Vector2(1920, 1080)
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cadre)
	var titre = _texte("Les potions de Meurtue", ["vert", "rose", "bleu", "jaune", "orange", "violet"], 80.0, 6.0)
	titre.position = Vector2((1920 - titre.size.x) / 2.0, 70)
	_cadre.add_child(titre)
	var y := 210.0
	for l in LIGNES:
		var a = _texte(l[0], ["gris"], 30.0, 3.0)
		a.position = Vector2((1920 - a.size.x) / 2.0, y)
		_cadre.add_child(a)
		var b = _texte(l[1], ["jaune"], 42.0, 4.0)
		b.largeur_max = 1400.0
		b.centre = true
		b.position = Vector2((1920 - b.size.x) / 2.0, y + 44)
		_cadre.add_child(b)
		y += 44.0 + b.size.y + 22.0
	var retour = _texte("Retour", ["jaune"], 44.0, 4.0)
	retour.position = Vector2((1920 - retour.size.x) / 2.0, maxf(y + 10.0, 960.0))
	retour.mouse_filter = Control.MOUSE_FILTER_STOP
	retour.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	retour.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			queue_free())
	_cadre.add_child(retour)


func _process(_delta: float) -> void:
	_cadre.position = (get_viewport().get_visible_rect().size - Vector2(1920, 1080)) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("retour") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		queue_free()


func _texte(t: String, couleurs: Array, taille: float, contour: float):
	var n = TexteElena.new()
	n.couleurs = PackedStringArray(couleurs)
	n.taille = taille
	n.contour = contour
	n.texte = t
	return n
