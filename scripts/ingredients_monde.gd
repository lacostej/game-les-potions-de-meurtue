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
		for k in int(entree["nombre"]):
			var p = _trouver_place(entree, rng)
			if p == null:
				push_warning("Pas de place pour %s" % entree["id"])
				continue
			var cle := "%s#%d" % [entree["id"], k]
			pieces.append({"cle": cle, "id": entree["id"], "noeud": _poser(entree["id"], p),
				"quand": entree.get("quand", ""), "repousse": float(entree.get("repousse", 90))})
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


func _poser(id: String, p: Vector2) -> Node2D:
	var racine := Node2D.new()
	racine.name = "Ingredient_" + id
	racine.position = p
	var s := Sprite2D.new()
	s.texture = load("res://assets/objets/ingredients/%s.png" % id)
	var t := s.texture.get_size()
	var k := TAILLE / maxf(t.x, t.y)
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
	match piece["quand"]:
		"nuit":
			return Partie.est_la_nuit()
		"matin":
			return Partie.heure < DUREE_MATIN
	return true


func _process(_delta: float) -> void:
	var j: Vector2 = main.joueur.global_position
	_proche = -1
	var meilleur := PORTEE
	for i in pieces.size():
		var piece: Dictionary = pieces[i]
		var v := _visible(piece)
		piece["noeud"].visible = v
		if v and not main._dans_maison:
			var d: float = piece["noeud"].global_position.distance_to(j)
			if d < meilleur:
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
	_bulle("+1", piece["noeud"].global_position)
	_proche = -1
	return piece["id"]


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
