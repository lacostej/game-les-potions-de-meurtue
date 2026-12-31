extends Node
## Le combat contre Meurtue (décidé par Elena, document du jeu § 2) :
## Meurtue nous envoie par un portail dans une arène : le dessin d'Elena, le froid (flocons
## bleus, à gauche) contre le chaud (soleil et chaleur, à droite). Son trait vert à gauche et
## son trait rouge à droite sont les bords de l'arène (assets/decor/arene.png, 2ᵉ dessin ; le
## tour rouge, les personnages et « VS » ont été enlevés, comme elle l'a demandé).
## Il a 15 cœurs ; il nous poursuit, nous lance ses potions et appelle des monstres.
## Chaque potion lancée sur lui lui enlève des cœurs (une potion de mort : 3, les autres : 1).
## S'il nous bat, on se réveille à la maison ; si on le bat, c'est la fin du jeu.
## L'arène est en dehors du monde (à droite), dans le même nœud Y-sort : les potions,
## les monstres et les collisions marchent comme dehors.
## Pour l'instant, on y va avec le bouton « Battre Meurtue » du mode test.

const TexteElena := preload("res://scripts/texte_elena.gd")
const EcranFin := preload("res://scripts/ecran_fin.gd")

const VIE_MEURTUE := 15
const DESSIN := "res://assets/decor/arene.png"
const ECHELLE := 1.6
## Les traits d'Elena (les bords), en pixels du dessin : haut-gauche, haut-droite, bas-droite, bas-gauche.
const BORDS := [Vector2(172, 40), Vector2(1890, 40), Vector2(1890, 1224), Vector2(40, 1224)]
const DEGATS_MORT := 3             ## une potion de mort lancée sur Meurtue
const DEGATS := 1                  ## une autre potion
const MONSTRES_MAX := 3            ## monstres appelés en même temps
const ENTRE_DEUX_APPELS := 10.0    ## secondes
const APPELES := ["caspied", "mailliau", "scorpio", "caibu"]   ## pas Goutu (il faut plouf)

var main
var actif := false
var vie := VIE_MEURTUE
var centre: Vector2
var meurtue: Node2D
var _racine: Node2D
var _calque: CanvasLayer
var _barre: HBoxContainer
var _prochain_appel := 0.0


func _init(le_main) -> void:
	main = le_main
	name = "Arene"


var _taille_dessin := Vector2(2000, 1308)


## Le dessin entier, dans le monde.
func rect_dessin() -> Rect2:
	var t := _taille_dessin * ECHELLE
	return Rect2(centre - t / 2.0, t)


## L'intérieur (entre les traits d'Elena).
func rect() -> Rect2:
	var r := Rect2(_coin(BORDS[0]), Vector2.ZERO)
	for b in BORDS:
		r = r.expand(_coin(b))
	return r


func _coin(b: Vector2) -> Vector2:
	return rect_dessin().position + b * ECHELLE


## Le portail : Meurtue nous envoie dans l'arène.
func entrer() -> void:
	if actif or main._en_transition:
		return
	actif = true
	vie = VIE_MEURTUE
	var t: Vector2 = main._taille()
	centre = Vector2(t.x + 3000.0, t.y / 2.0)
	if main.potions:
		main.potions.dire("Meurtue t'envoie dans un portail !")
	await main._fondu_noir()
	if main.carte_ouverte:
		main.basculer_carte()
	if main._dans_maison:
		main._quitter_maison_directement()
	_construire()
	main._placer_joueur_dehors(centre + Vector2(-800, 0))
	_limiter_camera(rect_dessin())
	meurtue = main._creer_objet({"texture": "personnages/meurtue/debout.png",
		"x": centre.x + 600.0, "y": centre.y, "type": "personnage"})
	meurtue.name = "MeurtueArene"
	meurtue.arene = true
	main.tri.add_child(meurtue)
	_prochain_appel = Partie.temps + 6.0
	_rafraichir_barre()
	_calque.visible = true
	await main._fondu_clair()
	if main.potions:
		main.potions.dire("Le combat contre Meurtue ! Lance-lui tes potions avec Y !")


## Une potion lancée sur Meurtue (potions._effet_lance). Renvoie la phrase à dire.
func toucher_meurtue(degats: int) -> String:
	if not actif or vie <= 0:
		return ""
	vie = maxi(0, vie - degats)
	_rafraichir_barre()
	if meurtue:
		var tw := meurtue.create_tween()
		tw.tween_property(meurtue, "modulate", Color(1, 0.4, 0.4), 0.1)
		tw.tween_property(meurtue, "modulate", Color.WHITE, 0.2)
	if vie <= 0:
		_gagne()
		return "Tu as battu Meurtue !"
	return "Meurtue perd %d cœur%s ! (encore %d)" % [degats, "s" if degats > 1 else "", vie]


## Meurtue est battu : on rentre devant la maison, et c'est la fin du jeu.
func _gagne() -> void:
	await main._fondu_noir()
	_nettoyer()
	main._placer_joueur_dehors(Vector2(main.donnees["porte"][0], main.donnees["porte"][1] + 110))
	await main._fondu_clair()
	main.get_tree().root.add_child(EcranFin.new())


## Meurtue nous a battus (plus de cœurs) : main._se_reveiller_a_la_maison appelle ça dans le noir.
func perdu() -> void:
	if actif:
		_nettoyer()


func _nettoyer() -> void:
	actif = false
	if is_instance_valid(meurtue):
		meurtue.queue_free()
	meurtue = null
	for o in main.tri.get_children():
		if o.has_meta("arene"):
			o.queue_free()
	if is_instance_valid(_racine):
		_racine.queue_free()
	_racine = null
	if _calque:
		_calque.visible = false
	_limiter_camera(Rect2(Vector2.ZERO, main._taille()))


func _limiter_camera(r: Rect2) -> void:
	var c: Camera2D = main.joueur.camera
	c.limit_left = int(r.position.x)
	c.limit_top = int(r.position.y)
	c.limit_right = int(r.end.x)
	c.limit_bottom = int(r.end.y)


func _ready() -> void:
	# Les cœurs de Meurtue, en haut au milieu de l'écran.
	_calque = CanvasLayer.new()
	_calque.layer = 5
	_calque.visible = false
	add_child(_calque)
	var nom = TexteElena.new()
	nom.name = "Nom"
	nom.couleurs = PackedStringArray(["jaune"])
	nom.taille = 36.0
	nom.contour = 4.0
	nom.texte = "Meurtue"
	_calque.add_child(nom)
	_barre = HBoxContainer.new()
	_barre.add_theme_constant_override("separation", 2)
	_calque.add_child(_barre)


func _process(_delta: float) -> void:
	if not actif:
		return
	var l: float = main.get_viewport().get_visible_rect().size.x
	var nom: Control = _calque.get_node("Nom")
	nom.position = Vector2((l - nom.size.x) / 2.0, 120)
	_barre.position = Vector2((l - VIE_MEURTUE * 38.0) / 2.0, 175)
	# Meurtue appelle des monstres (choix d'Elena).
	if is_instance_valid(meurtue) and Partie.temps >= _prochain_appel and _monstres_appeles() < MONSTRES_MAX:
		_prochain_appel = Partie.temps + ENTRE_DEUX_APPELS
		appeler_un_monstre()


func _monstres_appeles() -> int:
	var n := 0
	for o in main.tri.get_children():
		if o.has_meta("arene") and o.visible and not o.is_queued_for_deletion():
			n += 1
	return n


func appeler_un_monstre() -> Node2D:
	var nom: String = APPELES[randi() % APPELES.size()]
	var p: Vector2 = meurtue.global_position + Vector2.from_angle(randf() * TAU) * 300.0
	var r := rect().grow(-150.0)
	p = p.clamp(r.position, r.end)
	var m: Node2D = main._creer_objet({"texture": "personnages/monstres/%s_debout.png" % nom,
		"x": p.x, "y": p.y, "type": "personnage"})
	m.name = "%s_arene" % nom
	m.de_nuit = true          # comme les monstres de la nuit : battu, il disparaît
	m.set_meta("arene", true)
	main.tri.add_child(m)
	if main.potions:
		main.potions.dire("Meurtue appelle %s !" % nom.capitalize())
	return m


func _rafraichir_barre() -> void:
	for c in _barre.get_children():
		c.queue_free()
	for i in VIE_MEURTUE:
		var c := TextureRect.new()
		c.texture = load("res://assets/interface/coeur_%s.png" % ("plein" if i < vie else "vide"))
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.custom_minimum_size = Vector2(36, 32)
		_barre.add_child(c)


## Le dessin de l'arène d'Elena, et des murs le long de ses traits.
func _construire() -> void:
	_racine = Node2D.new()
	_racine.name = "Arene"
	_racine.z_index = -1
	main.monde.add_child(_racine)
	var fond := Sprite2D.new()
	fond.name = "Dessin"
	fond.texture = load(DESSIN)
	_taille_dessin = fond.texture.get_size()
	fond.centered = false
	fond.scale = Vector2.ONE * ECHELLE
	fond.position = rect_dessin().position
	_racine.add_child(fond)
	var murs := StaticBody2D.new()
	murs.name = "MursArene"
	for i in BORDS.size():
		var f := CollisionShape2D.new()
		var s := SegmentShape2D.new()
		s.a = _coin(BORDS[i])
		s.b = _coin(BORDS[(i + 1) % BORDS.size()])
		f.shape = s
		murs.add_child(f)
	_racine.add_child(murs)
