extends CharacterBody2D
## Les personnages qui bougent tout seuls (demandé par Elena) :
##  - les monstres se promènent autour de chez eux ; si le joueur s'approche, ils le
##    poursuivent, puis rentrent quand il s'éloigne trop (comme les monstres de Zelda) ;
##    s'ils le touchent, il perd un demi-cœur (main.touche_par_un_monstre) ;
##  - Meurtue ne sort que la nuit, et se promène loin autour de sa maison ; il va vers les
##    arbres, et ceux qu'il touche deviennent gris (main.abimer_arbre ; sylvo les répare).
##    S'il voit le joueur, il le poursuit : s'il le touche, plus de cœurs (on se réveille à
##    la maison) ; de loin, il lui lance des potions (un cœur ; on peut les éviter) ;
##  - l'oiseau vole de temps en temps (le jour), le hibou la nuit ; le reste du temps, posés ;
##  - l'escargot avance tout doucement.
## Créé par scripts/main.gd (_creer_objet) pour ces dessins ; les gentils ne bougent pas.
## Les dessins regardent vers la droite (miroir quand on va à gauche), sauf le hibou qui vole.

const VOIR := 480.0          ## le monstre voit le joueur de si près…
const LAISSE := 1300.0       ## … et le lâche s'il s'éloigne de chez lui de plus que ça
const SAUTILLE_HAUTEUR := 6.0
const SAUTILLE_FREQUENCE := 7.0
const RECUL := 1.2           ## après avoir touché le joueur, le monstre attend un peu
const TOUCHE_ARBRE := 140.0  ## Meurtue abîme un arbre à moins de ça (de pieds à pieds)
const MEURTUE_VOIT := 700.0  ## Meurtue voit le joueur de si près
const MEURTUE_LANCE := [260.0, 700.0]   ## il lance une potion si le joueur est entre ces distances
const ENTRE_DEUX_LANCERS := 3.0
const POTION_TOUCHE := 110.0 ## la potion de Meurtue touche le joueur à moins de ça d'où elle tombe
const POTION_COEURS := 1.0

## Le combat (choix d'Elena : les monstres ont des cœurs).
## Chaque coup (A) lui enlève un cœur, deux avec tapou. Sans cœurs, il est battu
## (« quand ils sont KO, ils sont morts »). Une potion de mort lancée sur lui le bat
## tout de suite. Battu, il revient la nuit suivante.
const VIE := 3
const POINTS := 100
const BUTIN := ["oeil_araignee", "poil_monstre", "dent_monstre"]   ## un au hasard (document § 6)
const PROTEGES := {"goutu": "Goutu glisse comme de l'eau ! Il faut la potion plouf."}


## Goutu ne se bat qu'une fois qu'on a lancé plouf (les nénuphars) : document du jeu § 2.
func protege() -> bool:
	return PROTEGES.has(nom) and not "plouf" in Partie.pouvoirs
## Battu, chaque monstre donne une page du livre (le papier dessiné par Elena) :
## Caspied donne sylvo ; les autres, une page qu'on n'a pas encore, au hasard (choix d'Elena).
const PAGE_DE := {"caspied": "sylvo"}

## Les bêtises des monstres (document du jeu § 2, décidé par Elena) :
##  Mailliau change les arbres en sucre d'orge et les buissons en barbe à papa (sylvo, florie) ;
##  Scorpio endort les animaux (savora les réveille) ; Caibu pose des rochers devant le joueur (kasso).
##  Scorpio endort aussi l'ours (choix d'Elena).
const BETISES := {"mailliau": {"arbre": "sucre", "arbuste": "barbe"}, "scorpio": {"animal": "dort", "ours": "dort"}}
const RAYON_BETISES := 2600.0   ## ils vont faire des bêtises jusque-là autour de chez eux
const RAYON_BETISES_DE := {"scorpio": 6500.0}   ## Scorpio va jusque chez l'ours
const ENTRE_DEUX_ROCHERS := 9.0
var _prochain_rocher := 0.0
var endormi := false            ## un animal endormi par Scorpio
var _zzz: Node2D
var derniere_page := ""      ## la page donnée la dernière fois qu'il a été battu
var page_reprise := false    ## … et c'était une page qu'il nous avait volée

static var figes := false    ## mode test et tests : tout le monde s'arrête

## genre -> réglages : vitesse de promenade, de poursuite, rayon autour de chez soi, attente (s)
const GENRES := {
	"monstre": {"vitesse": 110.0, "poursuite": 200.0, "rayon": 650.0, "attente": [1.0, 3.5]},
	"meurtue": {"vitesse": 130.0, "poursuite": 230.0, "rayon": 2600.0, "attente": [2.0, 5.0]},
	"oiseau": {"vitesse": 280.0, "poursuite": 0.0, "rayon": 1000.0, "attente": [4.0, 10.0]},
	"hibou": {"vitesse": 240.0, "poursuite": 0.0, "rayon": 900.0, "attente": [4.0, 10.0]},
	"escargot": {"vitesse": 14.0, "poursuite": 0.0, "rayon": 160.0, "attente": [3.0, 8.0]},
}

var main
var genre := "monstre"
var maison: Vector2          ## d'où il part et où il revient
var sprite: Sprite2D
var forme: CollisionShape2D
var _textures := {}          ## pose -> [texture, pieds]
var _cible := Vector2.INF
var _attente := 0.0
var _coince := 0.0
var _temps := 0.0
var _rng := RandomNumberGenerator.new()
var _regarde_gauche := false ## le dessin regarde vers la gauche (le hibou qui vole)
var poursuit := false        ## en train de poursuivre le joueur
var nom := ""                ## « caspied », « goutu »… (le nom du dessin)
var de_nuit := false         ## un monstre en plus, venu pour la nuit (main._monstres_de_la_nuit)
var arene := false           ## Meurtue dans l'arène du combat (scripts/arene.gd) : là jour et nuit
var vie := VIE
var _coeurs: HBoxContainer   ## ses cœurs, au-dessus de lui, quand on le tape
var _coeurs_jusqua := 0.0
var _prochain_lancer := 0.0


## Le genre d'après le dessin, ou "" s'il ne bouge pas.
static func genre_de(chemin: String) -> String:
	if chemin.begins_with("personnages/monstres/"):
		return "monstre"
	if chemin.begins_with("personnages/meurtue/"):
		return "meurtue"
	for g in ["oiseau", "hibou", "escargot"]:
		if chemin == "personnages/animaux/%s.png" % g:
			return g
	return ""


func preparer(le_main, chemin: String, le_sprite: Sprite2D, la_forme: CollisionShape2D) -> void:
	collision_mask = 1 | 2   # le décor et l'eau (main.COUCHE_EAU) : les monstres ne vont pas dans l'eau
	main = le_main
	genre = genre_de(chemin)
	nom = chemin.get_file().get_basename().replace("_debout", "")
	maison = position
	sprite = le_sprite
	forme = la_forme
	_rng.seed = hash(chemin + str(position))   # chacun a sa façon de se promener, toujours la même
	_attente = _rng.randf_range(0.0, 2.0)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Les poses : « debout » et « court » (monstres, Meurtue) ; posé et « vole » (oiseaux).
	var debout := chemin
	var bouge := chemin
	if genre in ["monstre", "meurtue"]:
		bouge = chemin.replace("debout", "court")
	elif genre in ["oiseau", "hibou"]:
		bouge = chemin.replace(".png", "_vole.png")
	for pose in [["debout", debout], ["bouge", bouge]]:
		var p: String = pose[1]
		if not ResourceLoader.exists("res://assets/" + p) or not main.manifest.has(p):
			p = chemin
		var info: Dictionary = main.manifest[p]
		_textures[pose[0]] = [load("res://assets/" + p), Vector2(info["pieds"][0], info["pieds"][1])]
	if genre in ["oiseau", "hibou"] and forme:
		forme.disabled = true   # les oiseaux ne bloquent pas : ils s'envolent
	if genre == "meurtue":
		_montrer_meurtue(Partie.est_la_nuit())
	if genre == "monstre":
		_creer_coeurs()
		_creer_chapeau()
		_montrer_si_present()


func _physics_process(delta: float) -> void:
	if main == null:
		return
	if genre == "monstre":
		_coeurs.visible = Partie.temps < _coeurs_jusqua
		if not _montrer_si_present():
			return
		if not figes and BETISES.has(nom):
			_faire_des_betises()
	if genre in ["oiseau", "hibou", "escargot"]:
		var dort: bool = cle() in Partie.animaux_endormis
		if dort != endormi:
			_dormir(dort)
		if endormi:
			_poser("debout", Vector2.ZERO)
			_zzz.position.y = -_textures["debout"][1].y - 40.0 - sin(Partie.temps * 2.0) * 8.0
			return
	if figes:
		_poser("debout", Vector2.ZERO)
		return
	match genre:
		"meurtue":
			var nuit := Partie.est_la_nuit() or arene
			if nuit != visible:
				_montrer_meurtue(nuit)
			if not nuit:
				return
			if not figes and not arene:
				_toucher_les_arbres()
		"oiseau", "hibou":
			# L'oiseau vole le jour, le hibou la nuit ; sinon ils restent posés.
			var reveille := Partie.est_la_nuit() == (genre == "hibou")
			if not reveille and _cible == Vector2.INF:
				_poser("debout", Vector2.ZERO)
				return
	_avancer(delta)


func _avancer(delta: float) -> void:
	var r: Dictionary = GENRES[genre]
	var vitesse: float = r["vitesse"]
	poursuit = false
	# Le monstre voit le joueur : il le poursuit (sauf si le joueur est loin de chez lui).
	if genre == "monstre" and main.joueur and not main._dans_maison:
		var j: Vector2 = main.joueur.global_position
		if touche(j):
			main.touche_par_un_monstre(self)
			_arrive(r)
			_attente = RECUL
			return
		if global_position.distance_to(j) < VOIR and maison.distance_to(j) < LAISSE:
			poursuit = true
			_cible = j
			vitesse = r["poursuite"]
			_attente = 0.0
	# Meurtue voit le joueur : il le poursuit, le tue s'il le touche, lui lance des potions.
	if genre == "meurtue" and main.joueur and not main._dans_maison:
		var j: Vector2 = main.joueur.global_position
		var d := global_position.distance_to(j)
		if touche(j):
			# Dehors, il nous tue d'un coup ; dans l'arène, un cœur (sinon le combat serait trop court).
			main.blesser(1.0 if arene else Partie.coeurs)
		elif d < MEURTUE_VOIT or arene:
			poursuit = true
			_cible = j
			vitesse = r["poursuite"]
			_attente = 0.0
			if d > MEURTUE_LANCE[0] and d < MEURTUE_LANCE[1] and Partie.temps >= _prochain_lancer:
				_prochain_lancer = Partie.temps + ENTRE_DEUX_LANCERS
				lancer_potion(j)
	# Caibu : quand il poursuit le joueur, il pose des rochers devant lui pour le bloquer.
	if nom == "caibu" and poursuit and not de_nuit and Partie.temps >= _prochain_rocher:
		_prochain_rocher = Partie.temps + ENTRE_DEUX_ROCHERS
		poser_rocher_devant()
	if _cible == Vector2.INF:
		_attente -= delta * Partie.vitesse_temps
		_poser("debout", Vector2.ZERO)
		if _attente <= 0.0:
			_cible = _nouvelle_cible(r["rayon"])
		return
	var vers := _cible - global_position
	if vers.length() < 12.0:
		_arrive(r)
		return
	velocity = vers.normalized() * vitesse * Partie.vitesse_temps
	var avant := global_position
	if genre in ["oiseau", "hibou"]:
		global_position += velocity * delta   # en l'air : rien ne bloque
	else:
		move_and_slide()
	# Coincé contre quelque chose (l'eau, un arbre, le joueur…) : on va ailleurs.
	if global_position.distance_to(avant) < vitesse * delta * 0.25:
		_coince += delta
		if _coince > 0.6 and not poursuit:
			_arrive(r)
	else:
		_coince = 0.0
	_poser("bouge", vers)


## Le monstre touche-t-il le joueur (ses pieds contre les pieds du joueur) ?
func touche(j: Vector2) -> bool:
	var t: Vector2 = _textures["debout"][0].get_size()
	var rx := t.x * 0.45 + 85.0
	var ry := t.y * 0.25 + 45.0
	var d := j - global_position
	return (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) < 1.0


func _arrive(r: Dictionary) -> void:
	_cible = Vector2.INF
	_coince = 0.0
	velocity = Vector2.ZERO
	_attente = _rng.randf_range(r["attente"][0], r["attente"][1])


## Meurtue lance une potion là où est le joueur (s'il bouge, il peut l'éviter).
func lancer_potion(vers: Vector2) -> Sprite2D:
	var fiole := Sprite2D.new()
	fiole.name = "PotionDeMeurtue"
	fiole.texture = load("res://assets/objets/potions/potion_meurtue.png")   # la potion orange du dessin d'Elena
	_montrer_lance(vers)
	fiole.scale = Vector2.ONE * (64.0 / fiole.texture.get_height())
	fiole.z_index = 45
	fiole.z_as_relative = false
	var depart := global_position + Vector2(0, -120)
	fiole.global_position = depart
	main.monde.add_child(fiole)
	var tw := fiole.create_tween()
	tw.tween_method(func(t: float) -> void:
		fiole.global_position = depart.lerp(vers, t) + Vector2(0, -sin(t * PI) * 160.0)
		fiole.rotation = t * TAU * 1.5, 0.0, 1.0, 0.9)
	tw.tween_callback(func() -> void:
		fiole.queue_free()
		if main.potions:
			main.potions._tache(vers, "jaune")
		if main.joueur.global_position.distance_to(vers) < POTION_TOUCHE and not main._dans_maison:
			main.blesser(POTION_COEURS))
	return fiole


## Meurtue qui lance (dessin d'Elena), un petit moment.
var _lance_jusqua := 0.0
func _montrer_lance(vers: Vector2) -> void:
	if not _textures.has("lance"):
		var p := "personnages/meurtue/lance.png"
		_textures["lance"] = [load("res://assets/" + p), Vector2(main.manifest[p]["pieds"][0], main.manifest[p]["pieds"][1])]
	_lance_jusqua = Partie.temps + 0.6
	_poser("lance", vers - global_position)


# ---------------------------------------------------------------- les bêtises

## Pour retrouver un animal (endormi) après une sauvegarde : son dessin et sa place de départ.
func cle() -> String:
	return "%s@%d,%d" % [nom, roundi(maison.x), roundi(maison.y)]


## Caibu pose un rocher un peu devant le joueur, là où il va.
func poser_rocher_devant() -> Node2D:
	var j = main.joueur
	var dir: Vector2 = j.regard if j.regard != Vector2.ZERO else (j.global_position - global_position).normalized()
	# Sur le chemin de terre (choix d'Elena), là où le joueur va.
	return main.poser_rocher(main.sur_le_chemin_de_terre(j.global_position + dir.normalized() * 230.0))


## Mailliau et Scorpio abîment ce qu'ils touchent.
func _faire_des_betises() -> void:
	var b: Dictionary = BETISES[nom]
	for o in main.tri.get_children():
		if o.global_position.distance_squared_to(global_position) > TOUCHE_ARBRE * TOUCHE_ARBRE:
			continue
		if b.has("arbre") and main.est_un_arbre(o):
			main.abimer(o, b["arbre"])
		elif b.has("arbuste") and main.est_un_arbuste(o):
			main.abimer(o, b["arbuste"])
		elif b.has("animal") and o != self and "genre" in o and o.genre in ["oiseau", "hibou", "escargot"]:
			o.endormir()
		elif b.has("ours") and o.name == "ours" and not Partie.ours_dort():
			main.endormir_ours()


## Où aller faire une bêtise (arbre, buisson ou animal pas encore abîmé), ou INF.
func _betise_a_faire() -> Vector2:
	var b: Dictionary = BETISES.get(nom, {"arbre": "gris"} if genre == "meurtue" else {})
	if b.is_empty():
		return Vector2.INF
	var rayon: float = RAYON_BETISES_DE.get(nom, RAYON_BETISES) if genre == "monstre" else GENRES[genre]["rayon"]
	var choix: Array = []
	for o in main.tri.get_children():
		var p: Vector2 = o.global_position
		if p.distance_to(maison) > rayon or p.distance_to(global_position) > 1500.0:
			continue
		var ok := false
		if b.has("arbre") and main.est_un_arbre(o) and not main.est_abime(o):
			ok = true
		elif b.has("arbuste") and main.est_un_arbuste(o) and not main.est_abime(o):
			ok = true
		elif b.has("animal") and "genre" in o and o.genre in ["oiseau", "hibou", "escargot"] and not o.endormi:
			ok = true
		elif b.has("ours") and o.name == "ours" and not Partie.ours_dort():
			ok = true
		if ok:
			choix.append(p)
	if choix.is_empty():
		return Vector2.INF
	return choix[_rng.randi() % choix.size()] + Vector2(_rng.randf_range(-40, 40), 30)


func endormir() -> void:
	if cle() not in Partie.animaux_endormis:
		Partie.animaux_endormis.append(cle())
		Partie.change.emit()
	_dormir(true)


func reveiller() -> void:
	Partie.animaux_endormis.erase(cle())
	Partie.change.emit()
	_dormir(false)


## Endormi : il ne bouge plus, il se pose, et des « Zzz » (lettres d'Elena) flottent au-dessus.
func _dormir(oui: bool) -> void:
	endormi = oui
	if oui:
		_cible = Vector2.INF
		velocity = Vector2.ZERO
		if _zzz == null:
			_zzz = Node2D.new()
			_zzz.z_index = 50
			_zzz.z_as_relative = false
			var t = load("res://scripts/texte_elena.gd").new()
			t.couleurs = PackedStringArray(["bleu"])
			t.taille = 34.0
			t.contour = 3.0
			t.texte = "Zzz"
			t.position = Vector2(-t.size.x / 2.0, -t.size.y)
			_zzz.add_child(t)
			add_child(_zzz)
	if _zzz:
		_zzz.visible = oui


## Meurtue abîme les arbres qu'il touche.
func _toucher_les_arbres() -> void:
	for o in main.tri.get_children():
		if o.global_position.distance_squared_to(global_position) < TOUCHE_ARBRE * TOUCHE_ARBRE \
				and main.est_un_arbre(o):
			main.abimer_arbre(o)


## Meurtue va plutôt vers un arbre encore en couleurs, pas trop loin.
func _arbre_a_abimer(rayon: float) -> Vector2:
	var choix: Array = []
	for o in main.tri.get_children():
		if main.est_un_arbre(o) and not main.est_abime(o) \
				and o.global_position.distance_to(maison) < rayon \
				and o.global_position.distance_to(global_position) < 1200.0:
			choix.append(o.global_position)
	if choix.is_empty():
		return Vector2.INF
	return choix[_rng.randi() % choix.size()] + Vector2(_rng.randf_range(-40, 40), 30)


## Un endroit au hasard autour de chez lui, où on peut aller (pas dans l'eau, dans le monde).
func _nouvelle_cible(rayon: float) -> Vector2:
	if (genre == "meurtue" or BETISES.has(nom)) and _rng.randf() < 0.65:
		var a := _betise_a_faire()
		if a != Vector2.INF:
			return a
	for essai in 12:
		var p := maison + Vector2.from_angle(_rng.randf() * TAU) * rayon * sqrt(_rng.randf())
		if not Rect2(Vector2(100, 100), main._taille() - Vector2(200, 200)).has_point(p):
			continue
		if genre in ["oiseau", "hibou"] and _bloque_ici(p):
			continue   # ne pas se poser sur l'eau
		return p
	return maison


func _bloque_ici(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	for res in get_world_2d().direct_space_state.intersect_point(q, 4):
		if res["collider"] is StaticBody2D:
			return true
	return false


## Change de dessin, se retourne et sautille quand il bouge.
func _poser(pose: String, direction: Vector2) -> void:
	if genre == "meurtue" and pose != "lance" and Partie.temps < _lance_jusqua:
		pose = "lance"   # il finit son geste
	var t: Array = _textures[pose]
	var tex: Texture2D = t[0]
	if sprite.texture != tex:
		sprite.texture = tex
	_regarde_gauche = genre == "hibou" and pose == "bouge"
	if direction.x != 0.0:
		sprite.flip_h = (direction.x < 0.0) != _regarde_gauche
	var pieds: Vector2 = t[1]
	if sprite.flip_h:
		pieds.x = tex.get_width() - pieds.x
	sprite.offset = -pieds
	if _chapeau:
		_chapeau.position.y = -t[1].y + 32.0
		_chapeau.visible = not nom in Partie.chapeaux_pris
	if pose == "bouge" and genre != "escargot":
		_temps += get_physics_process_delta_time()
		if genre in ["oiseau", "hibou"]:
			sprite.position.y = -40.0 - sin(_temps * 5.0) * 10.0   # il vole un peu au-dessus du sol
			z_index = 40
		else:
			sprite.position.y = -absf(sin(_temps * PI * SAUTILLE_FREQUENCE)) * SAUTILLE_HAUTEUR
	else:
		_temps = 0.0
		sprite.position.y = 0.0
		z_index = 0


# ---------------------------------------------------------------- le combat

## Battu, il n'est pas là jusqu'à la nuit suivante (Partie.monstres_absents).
## Renvoie vrai s'il est là.
func _montrer_si_present() -> bool:
	if de_nuit:
		return visible
	var absent: bool = Partie.monstres_absents.has(nom) and Partie.nuits < int(Partie.monstres_absents[nom])
	if absent == visible:
		visible = not absent
		if forme:
			forme.set_deferred("disabled", absent)
		if not absent:
			global_position = maison
			vie = VIE
			_rafraichir_coeurs()
	return not absent


## Un coup du joueur (A). Renvoie ce qu'on dit au joueur ("" = rien).
func frapper(force: int, depuis: Vector2) -> String:
	if genre != "monstre" or not visible:
		return ""
	if protege():
		_coeurs_jusqua = Partie.temps + 2.0
		return PROTEGES[nom]
	vie = maxi(vie - force, 0)
	_coeurs_jusqua = Partie.temps + 3.0
	_rafraichir_coeurs()
	# Il recule et devient rouge un instant.
	var recul := (global_position - depuis).normalized() * 120.0
	move_and_collide(recul)
	sprite.modulate = Color(1.0, 0.45, 0.45)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.3)
	_arrive(GENRES[genre])
	_attente = RECUL
	if vie == 0:
		battre()
		return message_battu()
	return ""


## Battu (plus de cœurs, ou une potion de mort) : points, un ingrédient, et il part
## jusqu'à la nuit suivante. Renvoie false si on ne peut pas le battre (Goutu sans plouf).
func battre() -> bool:
	if genre != "monstre" or not visible or protege():
		return false
	Partie.monstres_battus[nom] = int(Partie.monstres_battus.get(nom, 0)) + 1
	if de_nuit:
		# Un monstre de la nuit : il ne revient pas, il disparaît.
		_recompenses()
		visible = false
		if forme:
			forme.set_deferred("disabled", true)
		queue_free()
		return true
	Partie.monstres_absents[nom] = Partie.nuits + 1   # il revient quand la prochaine nuit commence
	_recompenses()
	_montrer_si_present()
	return true


## Les chapeaux volés aux gentils sont sur la tête des monstres (choix d'Elena) :
## le chapeau noir d'Elena, posé sur sa tête. Battu 5 fois, le monstre le donne.
var _chapeau: Sprite2D
func _creer_chapeau() -> void:
	_chapeau = Sprite2D.new()
	_chapeau.name = "Chapeau"
	_chapeau.texture = load("res://assets/objets/chapeau_noir.png")
	_chapeau.offset = Vector2(0, -_chapeau.texture.get_height() / 2.0)
	var largeur: float = _textures["debout"][0].get_width()
	_chapeau.scale = Vector2.ONE * clampf(largeur * 0.45 / _chapeau.texture.get_width(), 0.6, 1.4)
	_chapeau.position.y = -_textures["debout"][1].y + 32.0
	_chapeau.visible = not nom in Partie.chapeaux_pris
	sprite.add_child(_chapeau)


var chapeau_donne := false   ## la dernière fois qu'il a été battu, il a donné son chapeau


## Ce que donne un monstre battu : des points, un ingrédient de monstre et une page du livre.
## Renvoie le nom de la page ("" si on les a toutes).
func _recompenses() -> String:
	Partie.ajouter_points(POINTS)
	var id: String = BUTIN[randi() % BUTIN.size()]
	Partie.ajouter_ingredient(id)
	chapeau_donne = false
	if not nom in Partie.chapeaux_pris and int(Partie.monstres_battus.get(nom, 0)) >= Partie.BATTRE_POUR_CHAPEAU:
		Partie.chapeaux_pris.append(nom)
		Partie.chapeaux += 1
		chapeau_donne = true
		if main.ingredients_monde:
			main.ingredients_monde.montrer_au_dessus("chapeau", "objets/chapeau_noir.png", 0.0, "+1")
	var page := page_a_donner()
	page_reprise = page != "" and Partie.pages_volees.has(page)
	if page != "":
		Partie.donner_page(page)
	if main.ingredients_monde:
		main.ingredients_monde.montrer_au_dessus(id, "", -110.0)
		if page != "":
			main.ingredients_monde.montrer_au_dessus("page", "objets/papiers/papier_monstre.png", 110.0, page)
	derniere_page = page
	return page


func message_battu() -> String:
	var t := "Bravo ! Tu as battu %s !" % nom.capitalize()
	if chapeau_donne:
		t += " Il te donne son chapeau ! Rends-le à un gentil."
	elif not nom in Partie.chapeaux_pris and not de_nuit:
		var reste: int = Partie.BATTRE_POUR_CHAPEAU - int(Partie.monstres_battus.get(nom, 0))
		t += " Encore %d fois et il te donne son chapeau." % reste
	if derniere_page != "" and page_reprise:
		t += " Tu reprends ta page : %s." % derniere_page
	elif derniere_page != "":
		t += " Nouvelle page : %s." % derniere_page
	return t


## La page que ce monstre donne : la sienne (PAGE_DE), sinon une qu'on n'a pas, au hasard
## (pas une page volée : elles sont devant la maison de Meurtue).
func page_a_donner() -> String:
	var sienne: String = PAGE_DE.get(nom, "")
	if sienne != "" and sienne not in Partie.pages and not Partie.pages_volees.has(sienne):
		return sienne
	var manquantes: Array = []
	for p in Partie.recettes:
		if p not in Partie.pages and not Partie.pages_volees.has(p):
			manquantes.append(p)
	if manquantes.is_empty():
		return ""
	return manquantes[randi() % manquantes.size()]


func _creer_coeurs() -> void:
	_coeurs = HBoxContainer.new()
	_coeurs.name = "Coeurs"
	_coeurs.add_theme_constant_override("separation", 2)
	_coeurs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coeurs.z_index = 50
	_coeurs.z_as_relative = false
	add_child(_coeurs)
	for k in VIE:
		var c := TextureRect.new()
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.custom_minimum_size = Vector2(34, 34)
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_coeurs.add_child(c)
	_rafraichir_coeurs()


func _rafraichir_coeurs() -> void:
	if _coeurs == null:
		return
	for k in VIE:
		var plein := k < vie
		(_coeurs.get_child(k) as TextureRect).texture = load(
			"res://assets/interface/coeur_%s.png" % ("plein" if plein else "vide"))
	var haut: float = _textures["debout"][1].y
	_coeurs.position = Vector2(-VIE * 36 / 2.0, -haut - 100.0)   # au-dessus du chapeau


## Meurtue n'est là que la nuit : le jour, il est rentré chez lui (invisible, ne bloque pas).
func _montrer_meurtue(nuit: bool) -> void:
	visible = nuit
	if forme:
		forme.set_deferred("disabled", not nuit)
	if not nuit:
		global_position = maison
		_cible = Vector2.INF
