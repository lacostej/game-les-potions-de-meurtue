extends Control
## La petite horloge en haut à droite : soleil le jour, lune la nuit,
## et un anneau qui se remplit pendant le jour (ou la nuit).
## C'est un affichage provisoire, en attendant l'interface dessinée par Elena.

const RAYON := 38.0
const JAUNE := Color(1.0, 0.85, 0.25)
const LUNE := Color(0.88, 0.9, 1.0)


func _ready() -> void:
	name = "Horloge"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	position = Vector2(get_viewport_rect().size.x - 400.0, 14.0)
	queue_redraw()


func _draw() -> void:
	var c := Vector2(RAYON + 6.0, RAYON + 6.0)
	var nuit := Partie.est_la_nuit()
	var duree := Partie.DUREE_NUIT if nuit else Partie.DUREE_JOUR
	var ecoule := Partie.heure - (Partie.DUREE_JOUR if nuit else 0.0)
	var fond := Color(0.05, 0.05, 0.15, 0.6)

	draw_circle(c, RAYON, fond)
	draw_arc(c, RAYON - 4.0, -PI / 2.0, -PI / 2.0 + TAU * ecoule / duree, 48,
		LUNE if nuit else JAUNE, 6.0, true)
	if nuit:
		draw_circle(c, 17.0, LUNE)
		draw_circle(c + Vector2(8.0, -6.0), 15.0, Color(0.1, 0.1, 0.25))   # croissant
	else:
		draw_circle(c, 17.0, JAUNE)

	var reste := ceili((duree - ecoule) / 60.0)
	var texte := "%s : encore %d min" % ["Nuit" if nuit else "Jour", reste]
	var police := ThemeDB.fallback_font
	var p := Vector2(c.x + RAYON + 14.0, c.y + 9.0)
	draw_string_outline(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color.BLACK)
	draw_string(police, p, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
