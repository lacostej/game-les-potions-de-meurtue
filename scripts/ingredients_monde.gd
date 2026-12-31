extends Node
## Les ingrédients à ramasser dans le monde (data/monde.json, « ingredients »).
## Chacun est posé au hasard dans sa zone (toujours au même endroit : graine fixe).
## Quand le joueur est tout près, un « A » apparaît : le bouton A le met dans le sac.
## Il repousse après un moment (Partie.ramasses). Certains n'existent que la nuit
## (champignon lumineux, mousse de lune) ou le matin (goutte de rosée).

const Sol := preload("res://scripts/sol.gd")
const TexteElena := preload("res://scripts/texte_elena.gd")
const TAILLE := 64.0          ## taille d'un ingrédient posé par terre (pixels)
const PORTEE := 120.0         ## distance pour pouvoir le ramasser
const TAILLE_BAIE := 90.0     ## les baies : plus grandes, devant le buisson
const PORTEE_BAIE := 200.0    ## … et on les ramasse de tout autour du buisson
const DUREE_MATIN := 180.0    ## la rosée : les 3 premières minutes du jour

var main                      ## scripts/main.gd
var pieces: Array = []        ## [{cle, id, noeud, quand, repousse}]
var _signe                    ## le « A » au-dessus de l'ingrédient le plus proche
var _proche := -1
var _bloquants: Array = []    ## l'eau et le jardin, un peu agrandis


func _init(le_main) -> void:
	main = le_main
	name = "IngredientsMonde"


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(main.donnees.get("graine", 1)) + 101
	for nom in main.zones:
		if main.zones[nom]["bloque"]:
			var grand: PackedVector2Array = Geometry2D.offset_polygon(main.zones[nom]["poly"], 60.0)[0]
			_bloquants.append([grand, Sol.boite(grand)])
	for entree in main.donnees.get("ingredients", []):
		var buissons: Array = []
		if entree.get("sur", "") == "arbuste":
			# Les baies (choix d'Elena) : sur les buissons, juste devant.
			buissons = main.tri.get_children().filter(func(o): return main.est_un_arbuste(o))
			buissons.sort_custom(func(a, b): return a.position.x < b.position.x or (a.position.x == b.position.x and a.position.y < b.position.y))
		for k in int(entree["nombre"]):
			var p = null
			var buisson = null
			if entree.get("sur", "") == "arbuste":
				if buissons.is_empty():
					break
				buisson = buissons.pop_at(rng.randi() % buissons.size())
				p = buisson.position + Vector2(rng.randf_range(-25, 25), 30)
			else:
				p = _trouver_place(entree, rng)
			if p == null:
				push_warning("Pas de place pour %s" % entree["id"])
				continue
			var cle := "%s#%d" % [entree["id"], k]
			var image: String = entree.get("image", "objets/ingredients/%s.png" % entree["id"])
			pieces.append({"cle": cle, "id": entree["id"], "noeud": _poser(entree["id"], p, image, TAILLE_BAIE if buisson != null else TAILLE),
				"quand": entree.get("quand", ""), "repousse": float(entree.get("repousse", 90)),
				"image": image, "buisson": buisson})
			main._places.append(p)
	_signe = TexteElena.new()
	_signe.couleurs = PackedStringArray(["vert"])
	_signe.taille = 40.0
	_signe.contour = 4.0
	_signe.texte = "A"
	var porteur := Node2D.new()
	porteur.name = "SigneA"
	porteur.z_index = 50
	porteur.add_child(_signe)
	porteur.visible = false
	main.monde.add_child(porteur)
	_signe = porteur


func _trouver_place(entree: Dictionary, rng: RandomNumberGenerator):
	var boite: Rect2
	var dedans: Callable
	if entree.has("rect"):
		var r: Array = entree["rect"]
		boite = Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])
		dedans = func(p: Vector2) -> bool: return true
	elif entree.get("bord", false):
		var poly: PackedVector2Array = main.zones[entree["zone"]]["poly"]
		var autour: PackedVector2Array = Geometry2D.offset_polygon(poly, 220.0)[0]
		boite = Sol.boite(autour)
		dedans = func(p: Vector2) -> bool:
			return Geometry2D.is_point_in_polygon(p, autour) and not Geometry2D.is_point_in_polygon(p, poly)
	else:
		boite = main.zones[entree["zone"]]["boite"]
		var nom: String = entree["zone"]
		dedans = func(p: Vector2) -> bool: return main._dans_zone(nom, p)
	for essai in 400:
		var p := Vector2(rng.randf_range(boite.position.x, boite.end.x), rng.randf_range(boite.position.y, boite.end.y))
		if dedans.call(p) and _on_peut_y_aller(p) and main._loin_des_objets(p, 110.0):
			return p
	return null


## Pas dans l'eau, ni dans le jardin, ni dans le monde hors des bords.
func _on_peut_y_aller(p: Vector2) -> bool:
	if not Rect2(Vector2(80, 80), main._taille() - Vector2(160, 160)).has_point(p):
		return false
	if main.carte_peinte and main.carte_peinte.bloque(p):
		return false
	for b in _bloquants:
		if b[1].has_point(p) and Geometry2D.is_point_in_polygon(p, b[0]):
			return false
	for c in main.chemins:
		if c["bloque"] and Sol.distance_ligne(p, c["points"]) < c["largeur"] / 2.0 + 60.0:
			return false
	return true


func _poser(id: String, p: Vector2, image := "", taille := TAILLE) -> Node2D:
	var racine := Node2D.new()
	racine.name = "Ingredient_" + id
	racine.position = p
	var s := Sprite2D.new()
	s.texture = load("res://assets/" + (image if image != "" else "objets/ingredients/%s.png" % id))
	var t := s.texture.get_size()
	var k := taille / maxf(t.x, t.y)
	s.scale = Vector2(k, k)
	s.offset = Vector2(0, -t.y / 2.0)   # posé par terre : l'origine est en bas
	racine.add_child(s)
	main.tri.add_child(racine)
	return racine


func _visible(piece: Dictionary) -> bool:
	if Partie.est_ramasse(piece["cle"]):
		return false
	if main.carte_peinte and main.carte_peinte.bloque(piece["noeud"].position):
		return false   # dans l'eau peinte (éditeur de carte)
	if piece.get("buisson") != null and is_instance_valid(piece["buisson"]) and main.est_abime(piece["buisson"]):
		return false   # le buisson est en barbe à papa (Mailliau) : plus de baies
	if Partie.jardin_casse and piece["id"] in ["carotte", "fraise"]:
		return false   # Meurtue a cassé le jardin (florie le répare)
	match piece["quand"]:
		"nuit":
			return Partie.est_la_nuit()
		"matin":
			return Partie.heure < DUREE_MATIN
	return true


func _process(_delta: float) -> void:
	var j: Vector2 = main.joueur.global_position
	_proche = -1
	var meilleur := INF
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		var v := _visible(piece)
		piece["noeud"].visible = v
		if v and not main._dans_maison:
			var d: float = piece["noeud"].global_position.distance_to(j)
			var portee: float = PORTEE_BAIE if piece.get("buisson") != null else PORTEE
			if d < portee and d < meilleur:
				meilleur = d
				_proche = i
	_signe.visible = _proche >= 0
	if _proche >= 0:
		_signe.global_position = pieces[_proche]["noeud"].global_position + Vector2(-12, -TAILLE - 70)


## Bouton A : ramasse l'ingrédient le plus proche. Renvoie son identifiant (ou "").
func ramasser_le_plus_proche() -> String:
	_process(0.0)
	if _proche < 0:
		return ""
	var piece: Dictionary = pieces[_proche]
	Partie.ramasser(piece["cle"], piece["id"], piece["repousse"])
	piece["noeud"].visible = false
	montrer_au_dessus(piece["id"], piece.get("image", ""))
	_proche = -1
	return piece["id"]


## L'ingrédient ramassé apparaît au-dessus de la tête du joueur, avec « +1 » :
## il grandit d'un coup, reste un moment, puis monte et disparaît.
## (Demandé par Elena.) Il suit le joueur s'il bouge.
## `chemin` : une autre image (dans assets/) que le symbole d'un ingrédient ; `dx` : décalage.
func montrer_au_dessus(id: String, chemin := "", dx := 0.0, texte := "+1") -> Node2D:
	var j = main.joueur
	var porteur := Node2D.new()
	porteur.name = "Ramasse_" + id
	porteur.z_index = 60
	porteur.z_as_relative = false   # devant les arbres, même ceux qui sont plus bas que le joueur
	var tete: float = j.sprite.get_rect().position.y * j.sprite.scale.y   # le haut du dessin (négatif)
	porteur.position = Vector2(dx, tete - 55.0)
	# Un rond clair derrière, pour bien voir l'ingrédient sur n'importe quel fond.
	var rond := Node2D.new()
	rond.draw.connect(func() -> void:
		rond.draw_circle(Vector2.ZERO, 68.0, Color(1.0, 0.98, 0.9, 1.0))
		rond.draw_arc(Vector2.ZERO, 68.0, 0, TAU, 48, Color(0.95, 0.84, 0.05), 5.0, true))
	porteur.add_child(rond)
	var s := Sprite2D.new()
	s.texture = load("res://assets/" + chemin if chemin != "" else "res://assets/objets/ingredients/%s.png" % id)
	var t := s.texture.get_size()
	var k := 110.0 / maxf(t.x, t.y)
	s.scale = Vector2(k, k)
	porteur.add_child(s)
	var b = TexteElena.new()
	b.couleurs = PackedStringArray(["jaune"])
	b.taille = 40.0
	b.contour = 4.0
	b.texte = texte
	b.position = Vector2(74, -b.size.y / 2.0)
	porteur.add_child(b)
	j.add_child(porteur)
	porteur.scale = Vector2(0.2, 0.2)
	var tw := porteur.create_tween()
	tw.tween_property(porteur, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(porteur, "position:y", porteur.position.y - 80.0, 0.6)
	tw.parallel().tween_property(porteur, "modulate:a", 0.0, 0.6)
	tw.tween_callback(porteur.queue_free)
	return porteur


## Un petit « +1 » qui monte et disparaît.
func _bulle(t: String, ou: Vector2) -> void:
	var porteur := Node2D.new()
	porteur.z_index = 60
	porteur.global_position = ou + Vector2(-20, -TAILLE - 40)
	var b = TexteElena.new()
	b.couleurs = PackedStringArray(["jaune"])
	b.taille = 44.0
	b.contour = 4.0
	b.texte = t
	porteur.add_child(b)
	main.monde.add_child(porteur)
	var tw := porteur.create_tween()
	tw.tween_property(porteur, "position:y", porteur.position.y - 70.0, 0.8)
	tw.parallel().tween_property(porteur, "modulate:a", 0.0, 0.8)
	tw.tween_callback(porteur.queue_free)


## Mode test : tout repousse tout de suite.
func tout_faire_repousser() -> void:
	Partie.ramasses.clear()
