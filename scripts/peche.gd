extends Node
## La pêche (choix d'Elena) : Plana donne sa canne à pêche quand on lui rend son chapeau.
## Au bord de l'eau (lac, mer, rivière), P (ou A s'il n'y a rien à ramasser) lance la ligne :
## on voit la canne d'Elena, on attend un peu sans bouger… et le poisson arrive dans le sac.
## Le poisson se cuit au four de l'étage (saumon grillé) ; X pour manger (Partie.manger).

const BORD := 230.0              ## à moins de ça de l'eau, on peut pêcher
const ATTENTE := [2.0, 4.0]      ## secondes avant que le poisson morde

var main
var en_train := false
var _fin := 0.0
var _depart := Vector2.ZERO
var _canne: Sprite2D
var _eaux: Array = []            ## [polygone agrandi, boîte, polygone de l'eau]


func _init(le_main) -> void:
	main = le_main
	name = "Peche"


func _ready() -> void:
	var Sol = load("res://scripts/sol.gd")
	for nom in main.zones:
		var z: Dictionary = main.zones[nom]
		if z["bloque"] and z.get("sol", "") == "eau":
			var grand: PackedVector2Array = Geometry2D.offset_polygon(z["poly"], BORD)[0]
			_eaux.append([grand, Sol.boite(grand), z["poly"]])
	for c in main.chemins:
		if c["bloque"] and c["sol"] == "eau":
			var grand2: PackedVector2Array = Geometry2D.offset_polygon(c["poly"], BORD)[0]
			_eaux.append([grand2, Sol.boite(grand2), c["poly"]])


func a_la_canne() -> bool:
	return "canne" in Partie.pouvoirs


func au_bord_de_l_eau(p: Vector2) -> bool:
	for e in _eaux:
		if e[1].has_point(p) and Geometry2D.is_point_in_polygon(p, e[0]):
			return true
	return false


func _eau_a(p: Vector2) -> bool:
	for e in _eaux:
		if Geometry2D.is_point_in_polygon(p, e[2]):
			return true
	return false


## P (ou A au bord de l'eau). Renvoie la phrase dite ("" si on n'a rien fait).
func pecher() -> String:
	if en_train or main._dans_maison or main.carte_ouverte:
		return ""
	var t := ""
	if not au_bord_de_l_eau(main.joueur.global_position):
		t = "Va au bord de l'eau pour pêcher." if a_la_canne() else ""
	elif not a_la_canne():
		t = "Il te faut une canne à pêche. Plana en a une : rends-lui son chapeau !"
	else:
		en_train = true
		_depart = main.joueur.global_position
		_fin = Partie.temps + randf_range(ATTENTE[0], ATTENTE[1])
		_montrer_canne(true)
		t = "Tu pêches. Ne bouge pas !"
	if t != "" and main.potions:
		main.potions.dire(t)
	return t


func _process(_delta: float) -> void:
	if not en_train:
		return
	if main.joueur.global_position.distance_to(_depart) > 20.0 or main._dans_maison:
		en_train = false   # on a bougé : le poisson s'en va
		_montrer_canne(false)
		return
	if _canne:
		_canne.rotation = sin(Partie.temps * 3.0) * 0.08
	if Partie.temps >= _fin:
		attraper()


func attraper() -> void:
	en_train = false
	_montrer_canne(false)
	Partie.ajouter_ingredient("poisson")
	if main.ingredients_monde:
		main.ingredients_monde.montrer_au_dessus("poisson", "objets/peche/poisson.png")
	if main.potions:
		main.potions.dire("Un poisson ! Cuis-le au four de l'étage, ou mange-le avec X.")


## La canne d'Elena, tenue par le joueur, du côté où il regarde.
func _montrer_canne(oui: bool) -> void:
	if not oui:
		if is_instance_valid(_canne):
			_canne.queue_free()
		_canne = null
		return
	_canne = Sprite2D.new()
	_canne.name = "Canne"
	_canne.texture = load("res://assets/objets/peche/canne_a_peche.png")
	# Le joueur se tourne vers l'eau.
	var p: Vector2 = main.joueur.global_position
	var gauche: bool = _eau_a(p + Vector2(-BORD - 60, 0)) or (_eau_a(p + Vector2(-BORD - 60, -120)) and not _eau_a(p + Vector2(BORD + 60, 0)))
	if _eau_a(p + Vector2(BORD + 60, 0)):
		gauche = false
	main.joueur.sprite.flip_h = gauche
	_canne.flip_h = not gauche   # le dessin de la canne penche vers la gauche
	_canne.offset = Vector2(0, -_canne.texture.get_height() / 2.0)
	_canne.position = Vector2(-70.0 if gauche else 70.0, -40.0)
	_canne.z_index = 1
	main.joueur.add_child(_canne)
