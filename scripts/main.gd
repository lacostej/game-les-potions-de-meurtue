extends Node2D
## Le monde du jeu, construit à partir de data/monde.json et assets/manifest.json.
## (L'ancien écran test, data/ecran_test.json, marche encore : les tests l'utilisent.)

const Sol := preload("res://scripts/sol.gd")
const Horloge := preload("res://scripts/horloge.gd")
const EcranTable := preload("res://scripts/ecran_table.gd")
const EcranPause := preload("res://scripts/ecran_pause.gd")
const CommandesTactiles := preload("res://scripts/commandes_tactiles.gd")
const TexteElena := preload("res://scripts/texte_elena.gd")
const IngredientsMonde := preload("res://scripts/ingredients_monde.gd")
const CartePeinte := preload("res://scripts/carte_peinte.gd")
const QuiBouge := preload("res://scripts/qui_bouge.gd")
const Arene := preload("res://scripts/arene.gd")
const Echanges := preload("res://scripts/echanges.gd")
const Bavardo := preload("res://scripts/bavardo.gd")
const Peche := preload("res://scripts/peche.gd")
const Potions := preload("res://scripts/potions.gd")
## Le poké-coffre du rez-de-chaussée, à côté de la table (ses pieds, dans le dessin de la pièce).
const COFFRE := Vector2(1490, 1090)
## La table du rez-de-chaussée, dans le dessin de la pièce : un clic dessus ouvre l'écran de la table.
const TABLE := Rect2(190, 480, 1240, 630)
const MANIFEST := "res://assets/manifest.json"
const DUREE_FONDU := 0.35
const COULEUR_NUIT := Color(0.32, 0.36, 0.62)   ## la teinte du monde en pleine nuit

## Le fichier du monde (un test peut le changer avant d'ajouter la scène).
var fichier_donnees := "res://data/monde.json"

var manifest: Dictionary
var donnees: Dictionary

var monde: Node2D            # l'extérieur
var tri: Node2D              # tout ce qui est trié par profondeur (Y-sort)
var interieur: Node2D        # le rez-de-chaussée de la maison
var etage: Node2D            # l'étage (le four, le lit…)
var a_l_etage := false
var joueur: CharacterBody2D
var fondu: ColorRect
var aide: Label
var bandeau: Label          # l'état de la partie, en mode test
var nuit: CanvasModulate    # assombrit le monde le soir
var ingredients_monde       # les ingrédients à ramasser (scripts/ingredients_monde.gd)
var carte_peinte            # mode test : la carte peinte (scripts/carte_peinte.gd)
var potions                 # boire et lancer les potions (scripts/potions.gd)
var _sac_nombre             # le nombre affiché à côté du sac
var _boutons_haut: Array = []   # pause et plein écran (ronds), en haut à droite
var _en_transition := false
var _dans_maison := false

var zones := {}             # nom -> {poly, boite, sol, bloque}
var chemins := []           # [{nom, points, largeur, sol, bloque}]
var _places: Array[Vector2] = []   # objets déjà posés (pour ne pas les empiler)
var _rng := RandomNumberGenerator.new()

# La carte du mode test (touche M) : tout le monde en un écran, clic = y aller.
var arene                  # scripts/arene.gd : le combat contre Meurtue
var echanges               # scripts/echanges.gd : baies contre indices
var bavardo                # scripts/bavardo.gd : les animaux parlent (potion bavardo)
var peche                  # scripts/peche.gd : la canne de Plana, les poissons
var carte_ouverte := false
var _camera_carte: Camera2D
var _etiquettes: Node2D
var _marqueur: Polygon2D


func _ready() -> void:
	_creer_commandes()
	_surveiller_la_fenetre()
	# Reprendre la partie sauvegardée (avant de construire le monde : murs cassés, etc.).
	var reprise := Partie.charger()
	manifest = _lire_json(MANIFEST)
	donnees = _lire_json(fichier_donnees)
	_rng.seed = int(donnees.get("graine", 1))
	nuit = CanvasModulate.new()
	nuit.name = "Nuit"
	add_child(nuit)
	_creer_fondu()
	_creer_monde()
	_creer_interieur()
	_creer_joueur(Partie.personnage)
	if reprise and Partie.position_joueur != null:
		_placer_joueur_dehors(Partie.position_joueur)
	else:
		_placer_joueur_dehors(Vector2(donnees["depart"][0], donnees["depart"][1]))
	if donnees.has("ingredients"):
		ingredients_monde = IngredientsMonde.new(self)
		add_child(ingredients_monde)
	potions = Potions.new(self)
	add_child(potions)
	arene = Arene.new(self)
	add_child(arene)
	echanges = Echanges.new(self)
	monde.add_child(echanges)
	bavardo = Bavardo.new(self)
	monde.add_child(bavardo)
	peche = Peche.new(self)
	add_child(peche)
	_creer_carte()
	if reprise and Partie.dans_maison:
		_mettre_dans_maison()
	Partie.change.connect(_marquer_a_sauver)


func _process(delta: float) -> void:
	_sauvegarde_auto(delta)
	if tri:
		_surveiller_le_jardin(delta)
		_surveiller_les_pages(delta)
		_marcher_sur_les_nenuphars()
		_rafraichir_papiers()
		if joueur and not _dans_maison and not carte_ouverte:
			decouvrir_autour(joueur.global_position)
		_montrer_ours_endormi()
	if tri and Partie.est_la_nuit() != _nuit_avec_monstres:
		_monstres_de_la_nuit(Partie.est_la_nuit())
	# Après un coup : le joueur clignote tant qu'il est protégé.
	if joueur:
		var protege := Partie.temps < _protege_jusqua
		joueur.modulate.a = (0.35 if fmod(Partie.temps, 0.25) < 0.125 else 1.0) if protege else 1.0
	# Le jour et la nuit (Partie.clarte : 1 le jour, 0 la nuit).
	nuit.color = Color.WHITE.lerp(COULEUR_NUIT, 1.0 - Partie.clarte())
	if bandeau.visible:
		bandeau.text = _texte_bandeau()
	_placer_boutons_haut()


## En haut à droite, sous l'horloge, même si l'écran est plus large que 1920.
func _placer_boutons_haut() -> void:
	var x: float = get_viewport_rect().size.x - 30.0
	for i in range(_boutons_haut.size() - 1, -1, -1):
		x -= _boutons_haut[i].size.x
		_boutons_haut[i].position = Vector2(x, 100)
		x -= 30.0


# ---------------------------------------------------------------- commandes

const DEPLACEMENTS := ["gauche", "droite", "haut", "bas"]
var _js_relacher   # garde le rappel JavaScript en vie (version Web)
const MONSTRES_EN_PLUS_LA_NUIT := 2   # choix d'Elena : plus de monstres la nuit
var _nuit_avec_monstres := false        # les monstres de la nuit sont là
var _protege_jusqua := 0.0      # après un coup de monstre, Partie.temps jusqu'où on ne perd plus de cœur
const PROTECTION := 2.0         # secondes
var _a_sauver := false          # quelque chose a changé : sauvegarder bientôt
var _depuis_sauvegarde := 0.0   # secondes depuis la dernière sauvegarde
const SAUVER_TOUTES_LES := 5.0  # même sans changement (l'heure, la position)


## Quand la fenêtre perd le clavier (autre onglet, autre fenêtre), le navigateur
## n'envoie pas « touche relâchée » : sans ça, le personnage continuerait à marcher
## tout seul. On relâche donc toutes les touches de déplacement.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		relacher_les_touches()
		sauver_la_partie()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		sauver_la_partie()


func relacher_les_touches() -> void:
	for action in DEPLACEMENTS:
		if InputMap.has_action(action):
			Input.action_release(action)


func _surveiller_la_fenetre() -> void:
	if not OS.has_feature("web"):
		return
	_js_relacher = JavaScriptBridge.create_callback(func(_args: Array) -> void:
		relacher_les_touches()
		sauver_la_partie())   # on change d'onglet ou on ferme la page : on sauvegarde
	var fenetre = JavaScriptBridge.get_interface("window")
	var document = JavaScriptBridge.get_interface("document")
	fenetre.addEventListener("blur", _js_relacher)
	document.addEventListener("visibilitychange", _js_relacher)


func _creer_commandes() -> void:
	# Flèches + touches de position WASD (= ZQSD sur un clavier AZERTY) + manette.
	var touches := {
		"gauche": [KEY_LEFT, KEY_A], "droite": [KEY_RIGHT, KEY_D],
		"haut": [KEY_UP, KEY_W], "bas": [KEY_DOWN, KEY_S],
	}
	var axes := {"gauche": [JOY_AXIS_LEFT_X, -1.0], "droite": [JOY_AXIS_LEFT_X, 1.0],
		"haut": [JOY_AXIS_LEFT_Y, -1.0], "bas": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in touches:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		for code in touches[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
		var joy := InputEventJoypadMotion.new()
		joy.axis = axes[action][0]
		joy.axis_value = axes[action][1]
		InputMap.action_add_event(action, joy)
	# Les boutons (document du jeu § À résoudre A.5) : A agir, B retour (et taper dans le monde,
	# choix d'Elena), X boire, Y lancer,
	# pause, plein écran. Sur tablette, les mêmes boutons sont à l'écran (commandes_tactiles.gd).
	var boutons := {
		"agir": [[KEY_SPACE, KEY_E], JOY_BUTTON_A],
		"retour": [[KEY_ESCAPE, KEY_B], JOY_BUTTON_B],
		"boire": [[KEY_X], JOY_BUTTON_X],
		"lancer": [[KEY_C, KEY_Y], JOY_BUTTON_Y],   # Y comme le bouton Y (Elena le cherchait)
		"pause": [[KEY_ESCAPE], JOY_BUTTON_START],
		"pecher": [[KEY_P], JOY_BUTTON_RIGHT_STICK],   # P comme pêcher (choix d'Elena)
		"plein_ecran": [[KEY_F11], -1],
		"potion_precedente": [[], JOY_BUTTON_LEFT_SHOULDER],
		"potion_suivante": [[], JOY_BUTTON_RIGHT_SHOULDER],
	}
	for action in boutons:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code in boutons[action][0]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			InputMap.action_add_event(action, ev)
		if boutons[action][1] >= 0:
			var b := InputEventJoypadButton.new()
			b.button_index = boutons[action][1]
			InputMap.action_add_event(action, b)


func _unhandled_input(event: InputEvent) -> void:
	# Sur la carte : M, Échap ou B la ferment ; en mode test, un clic y emmène le joueur.
	if carte_ouverte:
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M) \
				or event.is_action_pressed("retour") or event.is_action_pressed("pause"):
			basculer_carte()
		elif Godmode.actif and event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT and not (carte_peinte and carte_peinte.edition):
			var p := monde.get_global_mouse_position()
			if Rect2(Vector2.ZERO, _taille()).has_point(p):
				aller_a(p)
		return
	if event.is_action_pressed("pause"):
		mettre_en_pause()
		return
	if event.is_action_pressed("plein_ecran"):
		basculer_plein_ecran()
		return
	if event.is_action_pressed("agir"):
		agir()
		return
	if event.is_action_pressed("pecher") and peche:
		peche.pecher()
		return
	# B dans le monde : taper le monstre le plus proche (les menus prennent B avant).
	# La caresse à l'ours, c'est Y (choix d'Elena : « B c'est frapper »), dans potions.gd.
	if event.is_action_pressed("retour") and joueur and joueur.assis_sur:
		joueur.lever()
		return
	if event.is_action_pressed("retour") and not _dans_maison and joueur:
		var m = monstre_a_portee()
		if m:
			taper(m)
		elif ours_a_portee():
			demander_miel()   # B près de l'ours : demander du miel (choix d'Elena)
		else:
			_elan(joueur.regard)   # personne à taper : on voit quand même le coup
		return
	# Touche Tab : changer de personnage (pour tester avec Elena).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		var autre := "pasteque" if joueur.personnage == "feuille" else "feuille"
		joueur.choisir(autre, manifest)
		Partie.personnage = autre
		_a_sauver = true
	# Dans la maison : un clic sur la table ouvre l'écran pour fabriquer les potions.
	if _dans_maison and not a_l_etage and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and TABLE.has_point(interieur.get_local_mouse_position()):
		ouvrir_table()
		return
	# M ouvre la carte (pour tout le monde, choix d'Elena).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		basculer_carte()


# ---------------------------------------------------------------- monde

func _creer_monde() -> void:
	monde = Node2D.new()
	monde.name = "Monde"
	add_child(monde)

	var taille := _taille()
	if donnees.has("sol"):
		# L'écran test : une seule image de sol.
		var sol := Sprite2D.new()
		sol.name = "Sol"
		sol.texture = load(donnees["sol"])
		sol.centered = false
		monde.add_child(sol)
	else:
		_creer_sol(taille)

	tri = Node2D.new()
	tri.name = "Tri"
	tri.y_sort_enabled = true
	monde.add_child(tri)

	for p in [donnees["depart"], donnees["porte"]]:
		_places.append(Vector2(p[0], p[1]))
	for nom in donnees.get("lieux", {}):
		var l: Array = donnees["lieux"][nom]
		_places.append(Vector2(l[0], l[1]))
	for o in donnees["objets"]:
		var obj := _creer_objet(o)
		if cle_objet(obj) in Partie.obstacles_casses:
			obj.free()     # cassé par kasso
			continue
		tri.add_child(obj)
		_places.append(Vector2(o["x"], o["y"]))
	_remplir()

	# L'eau et le jardin bloquent le passage.
	if donnees.has("eau"):
		var eau := PackedVector2Array()
		for p in donnees["eau"]:
			eau.append(Vector2(p[0], p[1]))
		var corps_eau := _obstacle_polygone("Eau", eau)
		corps_eau.collision_layer = COUCHE_EAU
		monde.add_child(corps_eau)
	if donnees.has("jardin"):
		var j: Array = donnees["jardin"]
		monde.add_child(_obstacle_rect("Jardin", Rect2(j[0], j[1], j[2] - j[0], j[3] - j[1])))
	for nom in zones:
		if zones[nom]["bloque"]:
			var z := _obstacle_polygone("Zone_" + nom, zones[nom]["poly"])
			if zones[nom].get("sol") == "eau":
				z.collision_layer = COUCHE_EAU
			monde.add_child(z)
	for c in chemins:
		if c["bloque"]:
			var r := _obstacle_polygone("Chemin_" + c["nom"], c["poly"])
			if c["sol"] == "eau":
				r.collision_layer = COUCHE_EAU
			monde.add_child(r)
	for n in Partie.nenuphars:
		_dessiner_nenuphars(Vector2(n[0], n[1]), Vector2(n[2], n[3]))

	# Les bords du monde.
	var e := 200.0
	monde.add_child(_obstacle_rect("BordHaut", Rect2(-e, -e, taille.x + 2 * e, e)))
	monde.add_child(_obstacle_rect("BordBas", Rect2(-e, taille.y, taille.x + 2 * e, e)))
	monde.add_child(_obstacle_rect("BordGauche", Rect2(-e, 0, e, taille.y)))
	monde.add_child(_obstacle_rect("BordDroite", Rect2(taille.x, 0, e, taille.y)))

	# Les arbres et buissons déjà abîmés, les rochers de Caibu, le jardin (sauvegarde).
	for o in tri.get_children():
		if (est_un_arbre(o) or est_un_arbuste(o)) and Partie.arbres_abimes.has(cle_objet(o)):
			_appliquer_etat(o, Partie.arbres_abimes[cle_objet(o)])
	for r in Partie.rochers_caibu:
		_creer_rocher(Vector2(r[0], r[1]))
	_creer_jardin_casse()

	# La carte peinte dans le mode test (gardée dans ce navigateur).
	if carte_peinte:
		carte_peinte.charger()
		carte_peinte.appliquer(false)

	# La porte de la maison.
	var porte := Vector2(donnees["porte"][0], donnees["porte"][1])
	monde.add_child(_zone("Porte", Rect2(porte.x - 45, porte.y - 10, 90, 50), _entrer_maison))


func _taille() -> Vector2:
	return Vector2(donnees["taille"][0], donnees["taille"][1])


## Le sol : le fond (herbe), puis chaque zone, puis les chemins, avec leurs motifs.
func _creer_sol(taille: Vector2) -> void:
	var couche := Node2D.new()
	couche.name = "Sol"
	monde.add_child(couche)
	var bruit := FastNoiseLite.new()
	bruit.seed = _rng.seed
	bruit.frequency = 0.0015
	for z in donnees.get("zones", []):
		var poly := Sol.forme(z, taille, bruit)
		zones[z["nom"]] = {"poly": poly, "boite": Sol.boite(poly), "sol": z.get("sol"),
			"bloque": z.get("bloque", false)}
	for c in donnees.get("chemins", []):
		var pts := PackedVector2Array()
		for p in c["points"]:
			pts.append(Vector2(p[0], p[1]))
		chemins.append({"nom": c["nom"], "points": pts, "largeur": float(c["largeur"]),
			"sol": c["sol"], "bloque": c.get("bloque", false),
			"poly": Sol.forme_de_ligne(pts, float(c["largeur"]))})

	var fond: String = donnees.get("fond", "herbe")
	var tout := PackedVector2Array([Vector2.ZERO, Vector2(taille.x, 0), taille, Vector2(0, taille.y)])
	couche.add_child(Sol.polygone_de_sol(fond, tout))
	couche.add_child(Sol.motifs(fond, Rect2(Vector2.ZERO, taille), taille.x * taille.y,
		func(p: Vector2) -> bool: return _dessus(p) == "", manifest, _rng))
	for nom in zones:
		var z: Dictionary = zones[nom]
		if z["sol"] == null:
			continue
		couche.add_child(Sol.polygone_de_sol(z["sol"], z["poly"]))
		couche.add_child(Sol.motifs(z["sol"], z["boite"], Sol.aire(z["poly"]),
			func(p: Vector2) -> bool: return _dessus(p) == nom, manifest, _rng))
	for c in chemins:
		couche.add_child(Sol.polygone_de_sol(c["sol"], c["poly"]))
		var b := Sol.boite(c["points"]).grow(c["largeur"] / 2.0)
		var cle: String = "chemin:" + c["nom"]
		couche.add_child(Sol.motifs(c["sol"], b, Sol.longueur(c["points"]) * c["largeur"],
			func(p: Vector2) -> bool: return _dessus(p) == cle, manifest, _rng))
	# Les cases peintes (éditeur de carte du mode test), par-dessus le sol d'origine.
	carte_peinte = CartePeinte.new(self)
	carte_peinte.process_mode = Node.PROCESS_MODE_ALWAYS   # on peint pendant que le monde est arrêté
	monde.add_child(carte_peinte)


## Ce qui est dessiné tout en haut à cet endroit : "chemin:<nom>", le nom
## d'une zone, ou "" pour le fond.
func _dessus(p: Vector2) -> String:
	for i in range(chemins.size() - 1, -1, -1):
		var c: Dictionary = chemins[i]
		if Sol.distance_ligne(p, c["points"]) < c["largeur"] / 2.0:
			return "chemin:" + c["nom"]
	var noms := zones.keys()
	for i in range(noms.size() - 1, -1, -1):
		var z: Dictionary = zones[noms[i]]
		if z["sol"] != null and _dans_zone(noms[i], p):
			return noms[i]
	return ""


func _dans_zone(nom: String, p: Vector2) -> bool:
	var z: Dictionary = zones[nom]
	return z["boite"].has_point(p) and Geometry2D.is_point_in_polygon(p, z["poly"])


## "remplir" : arbres, buissons, fleurs posés au hasard dans une zone
## ("herbe" = en dehors de toutes les zones), loin des chemins et des autres objets.
func _remplir() -> void:
	var taille := _taille()
	for r in donnees.get("remplir", []):
		var zone: String = r["zone"]
		var b: Rect2 = Rect2(Vector2.ZERO, taille) if zone == "herbe" else zones[zone]["boite"]
		var ecart: float = r.get("ecart", 250.0)
		var poses := 0
		var essais := 0
		while poses < int(r["nombre"]) and essais < int(r["nombre"]) * 40:
			essais += 1
			var p := Vector2(_rng.randf_range(b.position.x, b.end.x), _rng.randf_range(b.position.y, b.end.y))
			if zone == "herbe":
				if not _hors_des_zones(p):
					continue
			elif not _dans_zone(zone, p):
				continue
			if not _loin_des_chemins(p, 90.0) or not _loin_des_objets(p, ecart):
				continue
			var textures: Array = r["textures"]
			var o := {"texture": textures[_rng.randi() % textures.size()], "x": p.x, "y": p.y,
				"type": "decor", "flip": r.get("flip", false) and _rng.randf() < 0.5}
			var objet := _creer_objet(o)
			objet.set_meta("rempli", true)   # caché sur l'eau peinte (scripts/carte_peinte.gd)
			tri.add_child(objet)
			_places.append(p)
			poses += 1


func _hors_des_zones(p: Vector2) -> bool:
	for nom in zones:
		if _dans_zone(nom, p):
			return false
	return true


func _loin_des_chemins(p: Vector2, marge: float) -> bool:
	for c in chemins:
		if Sol.distance_ligne(p, c["points"]) < c["largeur"] / 2.0 + marge:
			return false
	return true


func _loin_des_objets(p: Vector2, ecart: float) -> bool:
	for q in _places:
		if p.distance_squared_to(q) < ecart * ecart:
			return false
	return true


## Le nom unique d'un objet du monde (pour se souvenir de ceux que kasso a cassés).
func cle_objet(o: Node2D) -> String:
	var dessin := _dessin_d_origine(o)
	var nom: String = dessin.get_basename() if dessin != "" else String(o.name)
	return "%s@%d,%d" % [nom, roundi(o.position.x), roundi(o.position.y)]


func _creer_objet(o: Dictionary) -> Node2D:
	var chemin: String = o["texture"]
	# Les monstres, Meurtue et les animaux bougent tout seuls (scripts/qui_bouge.gd).
	var bouge: bool = o["type"] == "personnage" and QuiBouge.genre_de(chemin) != "" \
		and not o.get("immobile", false)
	var racine: Node2D = QuiBouge.new() if bouge else Node2D.new()
	racine.name = chemin.get_file().get_basename()
	racine.position = Vector2(o["x"], o["y"])   # = les pieds de l'objet
	if o.has("tresor"):
		racine.set_meta("tresor", o["tresor"])   # un coffre caché qui donne quelque chose

	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = load("res://assets/" + chemin)
	sprite.centered = false
	var pieds := Vector2(manifest[chemin]["pieds"][0], manifest[chemin]["pieds"][1])
	sprite.flip_h = o.get("flip", false)
	if sprite.flip_h:
		pieds.x = sprite.texture.get_width() - pieds.x
	sprite.offset = -pieds
	racine.add_child(sprite)

	match o["type"]:
		"batiment":
			# Sans "bloque", on bloque le bas du dessin.
			var t := sprite.texture.get_size()
			var b: Array = o.get("bloque", [-t.x * 0.45, -t.y * 0.25, t.x * 0.9, t.y * 0.25])
			racine.add_child(_obstacle_rect("Bloque", Rect2(b[0], b[1], b[2], b[3])))
		"personnage":
			var corps := _obstacle_personnage("Bloque", sprite.texture.get_size())
			if bouge:
				# Il bouge : c'est lui-même qui bloque (CharacterBody2D), avec la même forme.
				var forme: CollisionShape2D = corps.get_child(0)
				corps.remove_child(forme)
				corps.free()
				racine.add_child(forme)
				racine.preparer(self, chemin, sprite, forme)
			else:
				racine.add_child(corps)
		_:
			pass   # décor : on passe devant ou derrière
	return racine


func _obstacle_rect(nom: String, r: Rect2) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var forme := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	forme.shape = rect
	forme.position = r.position + r.size / 2.0
	corps.add_child(forme)
	return corps


## Zone qui bloque autour d'un personnage : une ovale couchée qui couvre
## le bas de son corps (on ne peut plus marcher « dans » le dessin).
const PERSO_LARGEUR := 0.90   # part de la largeur du dessin
const PERSO_HAUTEUR := 0.50   # part de la hauteur du dessin

func _obstacle_personnage(nom: String, taille_dessin: Vector2) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var forme := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	var largeur := taille_dessin.x * PERSO_LARGEUR
	var hauteur := taille_dessin.y * PERSO_HAUTEUR
	# Capsule couchée : on la tourne de 90°, donc « height » = la largeur.
	capsule.radius = hauteur / 2.0
	capsule.height = maxf(largeur, hauteur)
	forme.shape = capsule
	forme.rotation = PI / 2.0
	forme.position = Vector2(0, -hauteur * 0.30)   # dépasse un peu sous les pieds
	corps.add_child(forme)
	return corps


func _obstacle_polygone(nom: String, points: PackedVector2Array) -> StaticBody2D:
	var corps := StaticBody2D.new()
	corps.name = nom
	var poly := CollisionPolygon2D.new()
	poly.polygon = points
	corps.add_child(poly)
	return corps


func _zone(nom: String, r: Rect2, quand_on_entre: Callable) -> Area2D:
	var zone := Area2D.new()
	zone.name = nom
	var forme := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	forme.shape = rect
	forme.position = r.position + r.size / 2.0
	zone.add_child(forme)
	zone.body_entered.connect(func(corps: Node2D) -> void:
		if corps == joueur:
			quand_on_entre.call())
	return zone


# ---------------------------------------------------------------- maison

func _creer_interieur() -> void:
	interieur = Node2D.new()
	interieur.name = "Interieur"
	interieur.position = Vector2(0, -5000)   # loin du monde
	interieur.visible = false
	add_child(interieur)

	var piece := Sprite2D.new()
	piece.texture = load("res://assets/interieur/rez_de_chaussee.png")
	piece.centered = false
	interieur.add_child(piece)
	var t := piece.texture.get_size()

	var e := 100.0
	var coffre := Sprite2D.new()
	coffre.name = "Coffre"
	coffre.texture = load("res://assets/decor/coffre.png")
	coffre.position = COFFRE
	coffre.offset = Vector2(0, -coffre.texture.get_height() / 2.0)
	interieur.add_child(coffre)
	interieur.add_child(_obstacle_rect("MurHaut", Rect2(0, -e, t.x, e + 120)))   # le haut du dessin
	interieur.add_child(_obstacle_rect("MurBas", Rect2(0, t.y, t.x, e)))
	interieur.add_child(_obstacle_rect("MurGauche", Rect2(-e, 0, e, t.y)))
	interieur.add_child(_obstacle_rect("MurDroite", Rect2(t.x, 0, e, t.y)))

	# Sortie : en redescendant tout en bas de la pièce.
	interieur.add_child(_zone("Sortie", Rect2(0, t.y - 40, t.x, 40), _sortir_maison))
	# L'escalier (en haut à gauche du dessin d'Elena) : on monte à l'étage.
	interieur.add_child(_zone("Escalier", ESCALIER_REZ, monter))

	var cam := Camera2D.new()
	cam.name = "CameraPiece"
	cam.position = t / 2.0
	interieur.add_child(cam)
	_creer_etage()


## L'étage (2ᵉ dessin d'Elena) : l'escalier à gauche, le lit, le four (pour cuire le poisson,
## choix d'Elena), le frigo et le congélateur, la cheminée, le tapis, la table. On redescend par l'escalier.
const ESCALIER_REZ := Rect2(40, 120, 230, 110)
const ARRIVEE_REZ := Vector2(330, 340)
const ESCALIER_ETAGE := Rect2(170, 505, 190, 70)
const ARRIVEE_ETAGE := Vector2(450, 820)
const FOUR := Vector2(870, 600)
func _creer_etage() -> void:
	etage = Node2D.new()
	etage.name = "Etage"
	etage.position = Vector2(0, -10000)
	etage.visible = false
	add_child(etage)
	var piece := Sprite2D.new()
	piece.texture = load("res://assets/interieur/etage.png")
	piece.centered = false
	etage.add_child(piece)
	var t := piece.texture.get_size()
	var e := 100.0
	etage.add_child(_obstacle_rect("MurHaut", Rect2(0, -e, t.x, e + 505)))   # les meubles, contre le mur
	etage.add_child(_obstacle_rect("MurBas", Rect2(0, t.y, t.x, e)))
	etage.add_child(_obstacle_rect("MurGauche", Rect2(-e, 0, e, t.y)))
	etage.add_child(_obstacle_rect("MurDroite", Rect2(t.x, 0, e, t.y)))
	etage.add_child(_zone("Escalier", ESCALIER_ETAGE, descendre))
	var cam := Camera2D.new()
	cam.name = "CameraPiece"
	cam.position = t / 2.0
	etage.add_child(cam)


func monter() -> void:
	if _en_transition or not _dans_maison or a_l_etage:
		return
	await _fondu_noir()
	_mettre_a_l_etage()
	await _fondu_clair()
	if potions:
		potions.dire("L'étage ! Le four est là : A pour cuire ton poisson.")


func _mettre_a_l_etage() -> void:
	a_l_etage = true
	interieur.visible = false
	etage.visible = true
	joueur.reparent(etage, false)
	joueur.position = ARRIVEE_ETAGE
	(etage.get_node("CameraPiece") as Camera2D).make_current()


func descendre() -> void:
	if _en_transition or not a_l_etage:
		return
	await _fondu_noir()
	a_l_etage = false
	etage.visible = false
	interieur.visible = true
	joueur.reparent(interieur, false)
	joueur.position = ARRIVEE_REZ
	(interieur.get_node("CameraPiece") as Camera2D).make_current()
	await _fondu_clair()


## Le piece où est le joueur dans la maison (rez-de-chaussée ou étage).
func piece_actuelle() -> Node2D:
	return etage if a_l_etage else interieur


## Le four de l'étage (choix d'Elena) : tous les poissons du sac deviennent des saumons grillés.
func cuire() -> String:
	var n: int = Partie.sac.get("poisson", 0)
	var t := ""
	if n == 0:
		t = "Le four est chaud, mais tu n'as pas de poisson. Va pêcher !"
	else:
		Partie.sac.erase("poisson")
		Partie.ajouter_ingredient("saumon_grille", n)
		t = "Miam ! %d saumon%s grillé%s !" % [n, "s" if n > 1 else "", "s" if n > 1 else ""]
		if ingredients_monde:
			ingredients_monde.montrer_au_dessus("saumon_grille", "objets/nourriture/saumon_grille.png", 0.0, "+%d" % n)
	if potions:
		potions.dire(t)
	return t


func _entrer_maison() -> void:
	if _en_transition or _dans_maison:
		return
	await _fondu_noir()
	_mettre_dans_maison()
	await _fondu_clair()


## Dans la maison, sans fondu (aussi quand on reprend une partie sauvegardée dans la maison).
func _mettre_dans_maison() -> void:
	if joueur.assis_sur:
		joueur.lever(false)
	_dans_maison = true
	a_l_etage = false
	etage.visible = false
	monde.visible = false
	monde.process_mode = Node.PROCESS_MODE_DISABLED
	interieur.visible = true
	joueur.reparent(interieur, false)
	var t: Vector2 = (interieur.get_node("CameraPiece") as Camera2D).position * 2.0
	joueur.position = Vector2(t.x * 0.5, t.y - 140)
	joueur.camera.enabled = false
	(interieur.get_node("CameraPiece") as Camera2D).make_current()
	_a_sauver = true
	if _vol_a_dire != "" and potions:
		potions.dire(_vol_a_dire)
		_vol_a_dire = ""


func _sortir_maison() -> void:
	if _en_transition or not _dans_maison:
		return
	await _fondu_noir()
	_dans_maison = false
	interieur.visible = false
	monde.visible = true
	monde.process_mode = Node.PROCESS_MODE_INHERIT
	_placer_joueur_dehors(Vector2(donnees["porte"][0], donnees["porte"][1] + 110))
	await _fondu_clair()


# ---------------------------------------------------------------- joueur

func _creer_joueur(nom: String) -> void:
	joueur = preload("res://scenes/joueur.tscn").instantiate()
	tri.add_child(joueur)
	joueur.choisir(nom, manifest)
	var taille := _taille()
	joueur.camera.limit_left = 0
	joueur.camera.limit_top = 0
	joueur.camera.limit_right = int(taille.x)
	joueur.camera.limit_bottom = int(taille.y)


func _placer_joueur_dehors(position_pieds: Vector2) -> void:
	if joueur.assis_sur:
		joueur.lever(false)
	if joueur.get_parent() != tri:
		joueur.reparent(tri, false)
	joueur.position = position_pieds
	joueur.camera.enabled = true
	joueur.camera.make_current()
	joueur.camera.reset_smoothing()


# ---------------------------------------------------------------- fondu au noir

func _creer_fondu() -> void:
	var calque := CanvasLayer.new()
	calque.layer = 10
	add_child(calque)
	fondu = ColorRect.new()
	fondu.color = Color.BLACK
	fondu.modulate.a = 0.0
	fondu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondu.set_anchors_preset(Control.PRESET_FULL_RECT)
	calque.add_child(fondu)
	aide = Label.new()
	aide.text = "ZQSD : bouger  •  E : ramasser  •  B : taper  •  X : boire, manger  •  Y : lancer  •  P : pêcher  •  Tab : personnage"
	if Godmode.actif:
		aide.text += "  •  F1 : test"
	# La version (écrite par la CI dans data/version.json) : pour savoir si le navigateur a la dernière.
	if FileAccess.file_exists("res://data/version.json"):
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://data/version.json"))
		if v is Dictionary:
			aide.text += "  •  version %s (%s)" % [v.get("version", "?"), v.get("date", "")]
	aide.position = Vector2(24, 20)
	aide.add_theme_font_size_override("font_size", 26)
	aide.add_theme_color_override("font_color", Color.WHITE)
	aide.add_theme_color_override("font_outline_color", Color.BLACK)
	aide.add_theme_constant_override("outline_size", 6)
	calque.add_child(aide)

	# Ce qui reste affiché pendant le jeu (sous le fondu au noir).
	var hud := CanvasLayer.new()
	hud.name = "Affichage"
	hud.layer = 5
	add_child(hud)
	hud.add_child(Horloge.new())
	bandeau = Label.new()
	bandeau.name = "Bandeau"
	bandeau.visible = Godmode.actif
	bandeau.position = Vector2(24, 62)
	bandeau.add_theme_font_size_override("font_size", 22)
	bandeau.add_theme_color_override("font_color", Color.WHITE)
	bandeau.add_theme_color_override("font_outline_color", Color.BLACK)
	bandeau.add_theme_constant_override("outline_size", 6)
	hud.add_child(bandeau)
	aide.text += "  •  M : carte"

	# Le sac et ce qu'il contient, en haut à gauche.
	var sac := TextureRect.new()
	sac.texture = load("res://assets/interface/sac.png")
	sac.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sac.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sac.position = Vector2(20, 100)
	sac.size = Vector2(70, 72)
	hud.add_child(sac)
	_sac_nombre = TexteElena.new()
	_sac_nombre.couleurs = PackedStringArray(["jaune"])
	_sac_nombre.taille = 40.0
	_sac_nombre.contour = 4.0
	_sac_nombre.position = Vector2(96, 112)
	hud.add_child(_sac_nombre)
	Partie.change.connect(_montrer_sac)
	_montrer_sac()

	# Les boutons pause et plein écran, en haut à droite (sous l'horloge), dans un cercle.
	# Pause = deux barres : deux « l » minuscules d'Elena (son « I » majuscule a un point).
	# Plein écran = quatre « V » d'Elena tournés vers les coins, collés en carré.
	# Carte = un « M » d'Elena (provisoire).
	for b in [[_symbole_carte(), basculer_carte], [_symbole_pause(), mettre_en_pause], [_symbole_plein_ecran(), basculer_plein_ecran]]:
		var rond := _bouton_rond(b[0])
		_boutons_haut.append(rond)
		rond.gui_input.connect(func(ev: InputEvent) -> void:
			if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) \
					or (ev is InputEventScreenTouch and ev.pressed):
				b[1].call())
		hud.add_child(rond)

	# Le joystick et les boutons X Y A B, sur tablette et téléphone.
	var tactile := CommandesTactiles.new()
	tactile.name = "CommandesTactiles"
	tactile.visible = DisplayServer.is_touchscreen_available()
	add_child(tactile)


const RAYON_BOUTON_HAUT := 38.0


## Un rond jaune (cercle de l'ordinateur, en attendant celui d'Elena) avec un symbole au milieu.
func _bouton_rond(symbole: Control) -> Control:
	var rond := Control.new()
	rond.size = Vector2.ONE * RAYON_BOUTON_HAUT * 2.0
	rond.mouse_filter = Control.MOUSE_FILTER_STOP
	var jaune: Color = CommandesTactiles.couleur("jaune")
	rond.draw.connect(func() -> void:
		var c := rond.size / 2.0
		rond.draw_circle(c, RAYON_BOUTON_HAUT, Color(jaune, 0.2))
		rond.draw_arc(c, RAYON_BOUTON_HAUT - 3.0, 0, TAU, 64, Color(0.1, 0.1, 0.12, 0.6), 9.0, true)
		rond.draw_arc(c, RAYON_BOUTON_HAUT - 3.0, 0, TAU, 64, jaune, 5.0, true))
	symbole.position = (rond.size - symbole.size) / 2.0
	symbole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(symbole)
	return rond


func _symbole_carte() -> Control:
	var t = TexteElena.new()
	t.couleurs = PackedStringArray(["jaune"])
	t.taille = 34.0
	t.contour = 3.0
	t.texte = "M"
	return t


## « l l » : deux barres séparées par un espace.
func _symbole_pause() -> Control:
	var t = TexteElena.new()
	t.couleurs = PackedStringArray(["jaune"])
	t.taille = 34.0
	t.contour = 3.0
	t.texte = "l l"
	return t


## Quatre « V » : chacun pointe vers un coin, comme le symbole plein écran.
func _symbole_plein_ecran() -> Control:
	var boite := Control.new()
	boite.size = Vector2(44, 44)
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for coin in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var v = TexteElena.new()
		v.couleurs = PackedStringArray(["jaune"])
		v.taille = 17.0
		v.contour = 2.5
		v.texte = "V"
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.pivot_offset = v.size / 2.0
		# Le V d'Elena est étroit : on l'élargit pour qu'il fasse un coin carré (angle droit).
		v.scale = Vector2(1.3, 0.9)
		v.rotation = Vector2(0, 1).angle_to(coin)   # la pointe du V (en bas) vers le coin
		v.position = boite.size / 2.0 + coin * 12.0 - v.size / 2.0
		boite.add_child(v)
	return boite


func _fondu_noir() -> void:
	_en_transition = true
	var t := create_tween()
	t.tween_property(fondu, "modulate:a", 1.0, DUREE_FONDU)
	await t.finished


func _fondu_clair() -> void:
	var t := create_tween()
	t.tween_property(fondu, "modulate:a", 0.0, DUREE_FONDU)
	await t.finished
	_en_transition = false


func _montrer_sac() -> void:
	var n := 0
	for id in Partie.sac:
		n += Partie.sac[id]
	_sac_nombre.texte = "×%d" % n


# ---------------------------------------------------------------- mode test

func _texte_bandeau() -> String:
	var c := ("%.1f" % Partie.coeurs).replace(".0", "").replace(".", ",")
	return "Cœurs %s/%d   Sac %d   Coffre %d   Potions %d   Pages %d/%d   Chapeaux %d   Points %d" % [
		c, int(Partie.coeurs_max), _total(Partie.sac), _total(Partie.coffre), _total(Partie.potions),
		Partie.pages.size(), Partie.recettes.size(), Partie.chapeaux, Partie.points]


func _total(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += d[k]
	return n


## Bouton A : faire l'action de l'endroit où on est (pour l'instant : la table).
## Plus tard : ramasser, parler aux gentils, s'asseoir…
func agir() -> void:
	if not _dans_maison:
		var pv := page_volee_proche()
		if pv != "":
			reprendre_page(pv)
		elif tresor_proche():
			ouvrir_tresor(tresor_proche())
		elif echanges and echanges.marchand_proche():
			echanges.echanger()   # une baie contre un indice (choix d'Elena)
		elif ingredients_monde and ingredients_monde.ramasser_le_plus_proche() != "":
			pass
		elif siege_proche():
			joueur.asseoir(siege_proche())   # s'asseoir (choix d'Elena)
		elif peche and peche.a_la_canne():
			peche.pecher()   # A au bord de l'eau pêche aussi (tablette : pas de touche P)
		return
	if a_l_etage:
		if joueur.position.distance_to(FOUR) < 260.0:
			cuire()
		return
	if joueur.position.distance_to(COFFRE) < 230.0:
		var n: int = Partie.vider_sac_dans_coffre()
		if ingredients_monde:
			ingredients_monde._bulle("Rien dans le sac" if n == 0 else "+%d dans le coffre" % n, interieur.to_global(COFFRE) - Vector2(140, 0))
	elif TABLE.grow(160).has_point(joueur.position):
		ouvrir_table()


# ---------------------------------------------------------------- le coffre caché

## Le coffre caché derrière le mur de briques (choix d'Elena) : on casse le mur avec kasso,
## puis A sur le coffre donne le 6ᵉ chapeau (une seule fois, gardé dans Partie.chapeaux_pris).
const PORTEE_TRESOR := 100.0   # tout près : le mur de devant empêche d'y arriver

func tresor_proche() -> Node2D:
	if joueur == null or tri == null:
		return null
	for o in tri.get_children():
		if o.has_meta("tresor") and o.global_position.distance_to(joueur.global_position) < PORTEE_TRESOR:
			return o
	return null


func cle_tresor(o: Node2D) -> String:
	return "tresor@" + cle_objet(o)


func ouvrir_tresor(o: Node2D) -> String:
	var t := "Le coffre est vide."
	if not cle_tresor(o) in Partie.chapeaux_pris:
		Partie.chapeaux_pris.append(cle_tresor(o))
		match String(o.get_meta("tresor")):
			"chapeau":
				Partie.chapeaux += 1
				t = "Tu as trouvé un chapeau dans le coffre ! Rends-le à un gentil."
				if ingredients_monde:
					ingredients_monde.montrer_au_dessus("chapeau", Echanges.CHAPEAU)
		Partie.change.emit()
	if potions:
		potions.dire(t, 5.0)
	return t


func mettre_en_pause() -> void:
	if get_tree().paused:
		return
	sauver_la_partie()
	add_child(EcranPause.new())


# ---------------------------------------------------------------- les monstres

const PORTEE_COUP := 240.0      # on tape un monstre à moins de ça (de pieds à pieds)
const ENTRE_DEUX_COUPS := 0.35  # secondes
var _dernier_coup := -10.0


# ---------------------------------------------------------------- plouf : les nénuphars

## L'eau est sur sa propre couche de collisions (COUCHE_EAU) : sur un chemin de nénuphars,
## le joueur ne la voit plus et marche sur l'eau ; s'il en sort dans l'eau, il revient
## sur le chemin. Les monstres, eux, voient toujours l'eau.
const COUCHE_EAU := 2
const ECART_NENUPHAR := 110.0
const LARGEUR_CHEMIN := 85.0    ## de chaque côté de la ligne des nénuphars
const LONGUEUR_PLOUF := 900.0
var _nenuphars: Node2D
var _derniere_bonne_place := Vector2.INF


## Plouf lancée vers `ou` : des nénuphars sur l'eau, du joueur jusqu'au bout du lancer
## (et un peu plus loin). Renvoie combien de nénuphars on a posés.
func poser_nenuphars(depart: Vector2, ou: Vector2) -> int:
	var dir := (ou - depart).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var premier := Vector2.INF
	var dernier := Vector2.INF
	var d := 40.0
	while d <= LONGUEUR_PLOUF:
		var p := depart + dir * d
		if peche and peche._dans_l_eau(p):
			if premier == Vector2.INF:
				premier = p
			dernier = p
		elif premier != Vector2.INF:
			break   # on est arrivé de l'autre côté
		d += ECART_NENUPHAR / 2.0
	if premier == Vector2.INF:
		return 0
	# Le chemin commence sur le bord, pour pouvoir monter dessus.
	var a := premier - dir * ECART_NENUPHAR
	var b := dernier + dir * (ECART_NENUPHAR * 0.5)
	Partie.nenuphars.append([a.x, a.y, b.x, b.y])
	_a_sauver = true
	return _dessiner_nenuphars(a, b)


func _dessiner_nenuphars(a: Vector2, b: Vector2) -> int:
	if _nenuphars == null:
		_nenuphars = Node2D.new()
		_nenuphars.name = "Nenuphars"
		monde.add_child(_nenuphars)
		monde.move_child(_nenuphars, tri.get_index())   # sur l'eau, sous les personnages
	var tex: Texture2D = load("res://assets/decor/nenuphar.png")
	var n := int(a.distance_to(b) / ECART_NENUPHAR) + 1
	for k in n:
		var s := Sprite2D.new()
		s.texture = tex
		s.scale = Vector2.ONE * (130.0 / tex.get_width())
		s.position = a.lerp(b, float(k) / maxi(1, n - 1)) + Vector2(0, -20)
		s.rotation = randf_range(-0.4, 0.4)
		s.flip_h = k % 2 == 1
		_nenuphars.add_child(s)
	return n


func sur_les_nenuphars(p: Vector2) -> bool:
	for n in Partie.nenuphars:
		var q := Geometry2D.get_closest_point_to_segment(p, Vector2(n[0], n[1]), Vector2(n[2], n[3]))
		if q.distance_to(p) < LARGEUR_CHEMIN:
			return true
	return false


func _marcher_sur_les_nenuphars() -> void:
	if joueur == null or _dans_maison or Partie.nenuphars.is_empty():
		return
	var p := joueur.global_position
	if sur_les_nenuphars(p):
		joueur.collision_mask = 1                 # l'eau ne bloque plus
		_derniere_bonne_place = p
	elif joueur.collision_mask != 1 | COUCHE_EAU:
		if peche and peche._dans_l_eau(p) and _derniere_bonne_place != Vector2.INF:
			joueur.global_position = _derniere_bonne_place   # pas dans l'eau : on revient sur le chemin
		else:
			joueur.collision_mask = 1 | COUCHE_EAU


## Un tronc d'arbre ou un gros caillou tout près, pour s'asseoir dessus (choix d'Elena), ou null.
const SIEGES := ["tronc.png", "rocher.png"]
const PORTEE_SIEGE := 200.0
func siege_proche():
	if joueur == null or _dans_maison:
		return null
	var meilleur = null
	var d_min := PORTEE_SIEGE
	for o in tri.get_children():
		var s := o.get_node_or_null("Sprite") as Sprite2D
		if s == null or s.texture == null or not o.visible or not s.texture.resource_path.get_file() in SIEGES:
			continue
		var d: float = o.global_position.distance_to(joueur.global_position)
		if d < d_min:
			d_min = d
			meilleur = o
	return meilleur


## Le monstre (là, pas battu) le plus proche à portée de coup, ou null.
func monstre_a_portee():
	var meilleur = null
	var d_min := PORTEE_COUP
	for o in tri.get_children():
		if o.get_script() == QuiBouge and o.genre == "monstre" and o.visible:
			var d: float = o.global_position.distance_to(joueur.global_position)
			if d < d_min:
				d_min = d
				meilleur = o
	return meilleur


# ---------------------------------------------------------------- les arbres et Meurtue

const GRIS := preload("res://scripts/gris.gdshader")
var _materiau_gris: ShaderMaterial


func est_un_arbre(o: Node) -> bool:
	return _dessin_d_origine(o).begins_with("arbre_")


func est_un_arbuste(o: Node) -> bool:
	return _dessin_d_origine(o).begins_with("arbuste")


## Le nom du dessin de départ (avant le sucre d'orge ou la barbe à papa de Mailliau).
func _dessin_d_origine(o: Node) -> String:
	if o.has_meta("dessin_origine"):
		return (o.get_meta("dessin_origine")[0] as Texture2D).resource_path.get_file()
	var s := o.get_node_or_null("Sprite") as Sprite2D
	return s.texture.resource_path.get_file() if s != null and s.texture != null else ""


func est_abime(arbre: Node2D) -> bool:
	return Partie.arbres_abimes.has(cle_objet(arbre))


## Meurtue touche un arbre : il devient gris (document du jeu § 8 ; demandé par Elena).
func abimer_arbre(arbre: Node2D) -> void:
	abimer(arbre, "gris")


## Un arbre ou un buisson abîmé par un méchant (document du jeu § 2, les bêtises) :
## "gris" (Meurtue), "sucre" (Mailliau, sucre d'orge), "barbe" (Mailliau, barbe à papa).
func abimer(o: Node2D, etat: String) -> void:
	if est_abime(o):
		return
	Partie.arbres_abimes[cle_objet(o)] = etat
	Partie.change.emit()
	_appliquer_etat(o, etat)


## sylvo répare les arbres : ils retrouvent leurs couleurs. Renvoie combien.
func reparer_arbres(ou: Vector2, rayon: float) -> int:
	return _reparer(ou, rayon, est_un_arbre)


## florie répare les buissons (et le jardin, voir reparer_jardin).
func reparer_buissons(ou: Vector2, rayon: float) -> int:
	return _reparer(ou, rayon, est_un_arbuste)


func _reparer(ou: Vector2, rayon: float, sorte: Callable) -> int:
	var n := 0
	for o in tri.get_children():
		if sorte.call(o) and est_abime(o) and o.global_position.distance_to(ou) < rayon:
			Partie.arbres_abimes.erase(cle_objet(o))
			_appliquer_etat(o, "")
			n += 1
	if n > 0:
		Partie.change.emit()
	return n


var _materiaux := {}
## Mailliau : les dessins d'Elena de l'arbre en sucre d'orge et du buisson en barbe à papa,
## à la même hauteur que le dessin d'origine. Meurtue : le dessin d'origine en gris (shader).
const DESSIN_ABIME := {"sucre": "decor/sucre_dorge.png", "barbe": "decor/barbe_a_papa.png"}


func _appliquer_etat(o: Node2D, etat: String) -> void:
	var s := o.get_node("Sprite") as Sprite2D
	if not o.has_meta("dessin_origine"):
		o.set_meta("dessin_origine", [s.texture, s.offset, s.scale])
	var origine: Array = o.get_meta("dessin_origine")
	if DESSIN_ABIME.has(etat):
		var chemin: String = DESSIN_ABIME[etat]
		s.texture = load("res://assets/" + chemin)
		var k: float = (origine[0] as Texture2D).get_height() * (origine[2] as Vector2).y / s.texture.get_height()
		s.scale = Vector2(k, k)
		var pieds := Vector2(manifest[chemin]["pieds"][0], manifest[chemin]["pieds"][1])
		if s.flip_h:
			pieds.x = s.texture.get_width() - pieds.x
		s.offset = -pieds
		s.material = null
		return
	s.texture = origine[0]
	s.offset = origine[1]
	s.scale = origine[2]
	var mode: int = {"gris": 0}.get(etat, -1)
	if mode >= 0 and not _materiaux.has(mode):
		var mat := ShaderMaterial.new()
		mat.shader = GRIS
		mat.set_shader_parameter("mode", mode)
		_materiaux[mode] = mat
	(o.get_node("Sprite") as Sprite2D).material = _materiaux.get(mode, null)


# ---------------------------------------------------------------- le jardin (Meurtue)

const JARDIN_NUIT := 15.0     # secondes dans la maison, la nuit, avant que Meurtue casse le jardin
var _dans_maison_la_nuit := 0.0
var _jardin_gris: Polygon2D
var _dire_jardin := false


## Le jardin (zone « jardin » et ses carottes et fraises) : là où Meurtue casse tout.
func rect_jardin() -> Rect2:
	var r := Rect2()
	if zones.has("jardin"):
		r = zones["jardin"]["boite"]
	for e in donnees.get("ingredients", []):
		if e["id"] in ["carotte", "fraise"] and e.has("rect"):
			var x: Array = e["rect"]
			r = r.merge(Rect2(x[0], x[1], x[2] - x[0], x[3] - x[1])) if r.has_area() else Rect2(x[0], x[1], x[2] - x[0], x[3] - x[1])
	return r


func _surveiller_le_jardin(delta: float) -> void:
	if _dans_maison and Partie.est_la_nuit() and not Partie.jardin_casse and not Partie.a_effet("gardou"):
		_dans_maison_la_nuit += delta * Partie.vitesse_temps
		if _dans_maison_la_nuit > JARDIN_NUIT:
			casser_jardin()
			_dire_jardin = true
	elif not _dans_maison:
		_dans_maison_la_nuit = 0.0
		if _dire_jardin and potions:
			_dire_jardin = false
			potions.dire("Meurtue a cassé ton jardin pendant que tu étais dans la maison ! Florie le répare.")


func casser_jardin() -> void:
	Partie.jardin_casse = true
	Partie.change.emit()
	_creer_jardin_casse()


## florie lancée sur le jardin : il repousse.
func reparer_jardin(ou: Vector2, rayon: float) -> bool:
	if not Partie.jardin_casse or rect_jardin().grow(rayon).has_point(ou) == false:
		return false
	Partie.jardin_casse = false
	Partie.change.emit()
	_creer_jardin_casse()
	return true


func _creer_jardin_casse() -> void:
	if _jardin_gris == null:
		_jardin_gris = Polygon2D.new()
		_jardin_gris.name = "JardinCasse"
		var r := rect_jardin()
		_jardin_gris.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		_jardin_gris.color = Color(0.25, 0.22, 0.2, 0.55)
		monde.add_child(_jardin_gris)
		monde.move_child(_jardin_gris, tri.get_index())   # sous les objets
	_jardin_gris.visible = Partie.jardin_casse


# ---------------------------------------------------------------- les rochers de Caibu

const ROCHERS_MAX := 8


## Caibu pose un rocher (dessin d'Elena) pour bloquer le chemin. kasso le casse.
func poser_rocher(p: Vector2) -> Node2D:
	if Partie.rochers_caibu.size() >= ROCHERS_MAX or _bloque_ici(p):
		return null
	Partie.rochers_caibu.append([roundi(p.x), roundi(p.y)])
	Partie.change.emit()
	return _creer_rocher(p)


## Caibu pose ses rochers sur le chemin de terre (choix d'Elena) : le point du chemin
## le plus proche de p.
func sur_le_chemin_de_terre(p: Vector2) -> Vector2:
	var meilleur := p
	var d_min := INF
	for c in chemins:
		if c["bloque"] or c["sol"] != "terre":
			continue
		var pts: Array = c["points"]
		for i in pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			if q.distance_squared_to(p) < d_min:
				d_min = q.distance_squared_to(p)
				meilleur = q
	return meilleur


func _creer_rocher(p: Vector2) -> Node2D:
	var r := _creer_objet({"texture": "decor/obstacles/rocher.png", "x": p.x, "y": p.y, "type": "batiment"})
	r.set_meta("caibu", [roundi(p.x), roundi(p.y)])
	tri.add_child(r)
	return r


## kasso casse un rocher de Caibu : il ne revient pas.
func casser_rocher_caibu(r: Node2D) -> void:
	Partie.rochers_caibu.erase(r.get_meta("caibu"))
	Partie.change.emit()
	r.queue_free()


## La nuit, Meurtue laisse des monstres en plus : MONSTRES_EN_PLUS_LA_NUIT de chaque,
## autour de chez eux. Le matin, ils s'en vont. (Ils ne sont pas sauvegardés.)
func _monstres_de_la_nuit(nuit: bool) -> void:
	_nuit_avec_monstres = nuit
	if not nuit:
		for o in tri.get_children():
			if o.get_script() == QuiBouge and o.de_nuit:
				o.queue_free()
		return
	for o in donnees.get("objets", []):
		if o.get("type") != "personnage" or QuiBouge.genre_de(o["texture"]) != "monstre":
			continue
		var places: Array = [Vector2(o["x"], o["y"])]
		for k in MONSTRES_EN_PLUS_LA_NUIT:
			var copie: Dictionary = o.duplicate()
			var p = _place_libre(Vector2(o["x"], o["y"]), TAU * (k + 0.5) / MONSTRES_EN_PLUS_LA_NUIT + 0.7, places)
			if p == null:
				continue
			places.append(p)
			copie["x"] = p.x
			copie["y"] = p.y
			var m := _creer_objet(copie)
			m.name = "%s_nuit_%d" % [m.name, k]
			m.de_nuit = true
			tri.add_child(m)


## Une place pour un monstre de la nuit autour de `centre` : pas dans l'eau ni dans un
## obstacle, et loin des autres (deux monstres l'un dans l'autre se repoussent très fort :
## c'est comme ça que les copies de Goutu partaient jusqu'à la plage en sautant).
func _place_libre(centre: Vector2, angle: float, autres: Array):
	for essai in 16:
		var a := angle + essai * TAU / 7.0
		var r := 320.0 + (essai / 7) * 160.0
		var p := centre + Vector2.from_angle(a) * r
		if not Rect2(Vector2(150, 150), _taille() - Vector2(300, 300)).has_point(p) or _bloque_ici(p):
			continue
		var loin := true
		for q in autres:
			if p.distance_to(q) < 260.0:
				loin = false
				break
		if loin:
			return p
	return null


func _bloque_ici(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	for r in monde.get_world_2d().direct_space_state.intersect_point(q, 4):
		if r["collider"] is StaticBody2D:
			return true
	return false


## L'ours (le gentil, pas un monstre) est-il tout près ?
func ours_a_portee() -> bool:
	var o = tri.get_node_or_null("ours")
	return o != null and o.global_position.distance_to(joueur.global_position) < PORTEE_COUP + 60.0


## Une caresse à l'ours (Y, choix d'Elena) : il est content (des cœurs au-dessus de lui).
## On ne fait jamais de mal aux animaux.
func caresser_ours() -> String:
	var o = tri.get_node_or_null("ours")
	if o == null:
		return ""
	if _ours_dort_message():
		return _ours_dort_message()
	_ours_content(o)
	if joueur.has_method("caresser"):
		joueur.caresser(o.global_position)   # le dessin d'Elena : le joueur qui caresse
	var message := "L'ours est content ! Appuie sur B pour lui demander du miel."
	if potions:
		potions.dire(message)
	return message


func _ours_dort_message() -> String:
	if not Partie.ours_dort():
		return ""
	var t := "L'ours dort (c'est Scorpio !). Attends demain matin, ou réveille-le avec savora."
	if potions:
		potions.dire(t)
	return t


## Demander du miel à l'ours (B, choix d'Elena) : deux fois par jour (Partie.MIEL_PAR_JOUR).
func demander_miel() -> String:
	var o = tri.get_node_or_null("ours")
	if o == null:
		return ""
	if Partie.ours_dort():
		return _ours_dort_message()
	_ours_content(o)
	var message := ""
	if Partie.prendre_miel_ours():
		Partie.ajouter_ingredient("miel")
		if ingredients_monde:
			ingredients_monde.montrer_au_dessus("miel")
		message = "L'ours est content : il te donne du miel !"
	else:
		message = "L'ours est content, mais il n'a plus de miel. Reviens demain !"
	if potions:
		potions.dire(message)
	return message


## Scorpio endort l'ours (choix d'Elena) : il dort jusqu'au matin suivant, ou savora.
func endormir_ours() -> void:
	Partie.ours_dort_jusqua = Partie.jours + 1
	Partie.change.emit()


func reveiller_ours() -> void:
	Partie.ours_dort_jusqua = -1
	Partie.change.emit()


## Les dessins de l'ours (choix d'Elena) : assis quand il ne fait rien ; debout quand on
## vient tout près (pour le caresser) ; content (cœurs et miel) juste après une caresse ou
## le miel, puis assis un moment ; dans son lit quand Scorpio l'endort (avec les Zzz d'Elena).
const OURS_CONTENT := 2500    # ms (de vraies secondes)
const OURS_ASSIS_APRES := 2500
var _ours_content_jusqua := -1
var _ours_assis_jusqua := -1


func _montrer_ours_endormi() -> void:
	var o = tri.get_node_or_null("ours")
	if o == null:
		return
	var maintenant := Time.get_ticks_msec()
	var dessin := "ours_assis"
	if Partie.ours_dort():
		dessin = "ours_dort"
	elif maintenant < _ours_content_jusqua:
		dessin = "ours_content"
	elif maintenant < _ours_assis_jusqua:
		dessin = "ours_assis"
	elif joueur and not _dans_maison and o.global_position.distance_to(joueur.global_position) < PORTEE_COUP + 200.0:
		dessin = "ours"
	var chemin := "personnages/gentils/%s.png" % dessin
	var s := o.get_node("Sprite") as Sprite2D
	if s.texture.resource_path != "res://assets/" + chemin:
		s.texture = load("res://assets/" + chemin)
		s.offset = -Vector2(manifest[chemin]["pieds"][0], manifest[chemin]["pieds"][1])


func _ours_content(_o: Node2D) -> void:
	_ours_content_jusqua = Time.get_ticks_msec() + OURS_CONTENT
	_ours_assis_jusqua = _ours_content_jusqua + OURS_ASSIS_APRES
	_montrer_ours_endormi()


func ours_normal(_o: Node2D = null) -> void:
	_ours_content_jusqua = -1
	_ours_assis_jusqua = -1
	_montrer_ours_endormi()


## Trois petits cœurs (dessin d'Elena) qui montent au-dessus de quelqu'un.
func _coeurs_contents(qui: Node2D) -> void:
	var haut: float = (qui.get_node("Sprite") as Sprite2D).texture.get_height()
	for k in 3:
		var c := Sprite2D.new()
		c.texture = load("res://assets/interface/coeur_plein.png")
		c.scale = Vector2.ONE * (44.0 / c.texture.get_height())
		c.position = Vector2((k - 1) * 50.0, -haut - 10.0)
		c.z_index = 60
		c.z_as_relative = false
		qui.add_child(c)
		var tw := c.create_tween()
		tw.tween_interval(k * 0.15)
		tw.tween_property(c, "position:y", c.position.y - 90.0, 0.9)
		tw.parallel().tween_property(c, "modulate:a", 0.0, 0.9)
		tw.tween_callback(c.queue_free)


## Le joueur se penche d'un coup dans une direction (le geste de taper).
func _elan(vers: Vector2) -> void:
	if vers.x != 0.0:
		joueur.sprite.flip_h = vers.x < 0.0
	var dx := signf(vers.x) if vers.x != 0.0 else (1.0 if not joueur.sprite.flip_h else -1.0)
	var tw: Tween = joueur.sprite.create_tween()
	tw.tween_property(joueur.sprite, "position:x", dx * 30.0, 0.08)
	tw.tween_property(joueur.sprite, "position:x", 0.0, 0.12)


## Un coup (B) : un cœur de moins pour le monstre, deux avec tapou (« coups 2 fois plus forts »).
func taper(m) -> void:
	if Partie.temps - _dernier_coup < ENTRE_DEUX_COUPS:
		return
	_dernier_coup = Partie.temps
	# Le joueur se penche vers le monstre (petit élan).
	_elan((m.global_position - joueur.global_position).normalized())
	var message: String = m.frapper(2 if Partie.a_effet("tapou") else 1, joueur.global_position)
	if message != "" and potions:
		potions.dire(message)

## Un monstre touche le joueur : un demi-cœur de moins (document du jeu § 7),
## puis PROTECTION secondes sans en perdre d'autre. Plus de cœurs : on se réveille à la maison.
func touche_par_un_monstre(monstre) -> void:
	blesser(0.5, monstre)


## Le joueur perd des cœurs (pas pendant la protection, ni avec bouclo ou en mode invincible).
## Plus de cœurs : on se réveille à la maison. Renvoie vrai s'il a perdu quelque chose.
## Si c'est un petit monstre qui nous enlève le dernier cœur, il vole une page du livre (choix d'Elena).
func blesser(combien: float, qui = null) -> bool:
	if Partie.temps < _protege_jusqua or _en_transition or _dans_maison:
		return false
	_protege_jusqua = Partie.temps + PROTECTION
	var avant := Partie.coeurs
	Partie.perdre_coeur(combien)
	if Partie.coeurs < avant and Partie.coeurs <= 0.0:
		var vol := ""
		if qui != null and "genre" in qui and qui.genre == "monstre" and not (arene and arene.actif):
			vol = voler_une_page(qui.nom)
		_se_reveiller_a_la_maison(vol)
	return Partie.coeurs < avant


## Plus de cœurs (document du jeu § 7) : on se réveille chez soi, sans rien perdre.
## (Le lit est à l'étage, qu'on ne peut pas encore visiter : en attendant, au rez-de-chaussée.)
func _se_reveiller_a_la_maison(vol := "") -> void:
	await _fondu_noir()
	if arene and arene.actif:
		arene.perdu()
		vol = "Meurtue t'a battu. Tu peux réessayer !"
	Partie.coeurs = Partie.coeurs_max
	Partie.change.emit()
	_mettre_dans_maison()
	await _fondu_clair()
	if potions:
		potions.dire(("Tu te réveilles à la maison. " + vol).strip_edges())


# ---------------------------------------------------------------- pages volées

## La nuit, si on n'est pas à la maison pendant PAGE_NUIT secondes, un monstre vient voler
## une page du livre (une fois par nuit ; choix d'Elena). On le découvre en rentrant.
const PAGE_NUIT := 90.0
var _dehors_la_nuit := 0.0
var _vol_a_dire := ""


func _surveiller_les_pages(delta: float) -> void:
	if not Partie.est_la_nuit():
		_dehors_la_nuit = 0.0
		return
	if _dans_maison or Partie.page_volee_nuit == Partie.nuits or (arene and arene.actif):
		return
	_dehors_la_nuit += delta * Partie.vitesse_temps
	if _dehors_la_nuit > PAGE_NUIT:
		voler_la_nuit()


## Un monstre (au hasard, parmi ceux qui sont là) vole une page dans la maison.
func voler_la_nuit() -> String:
	Partie.page_volee_nuit = Partie.nuits
	var noms: Array = []
	for o in tri.get_children():
		if "genre" in o and o.genre == "monstre" and not o.de_nuit and o.visible and o.nom not in noms:
			noms.append(o.nom)
	if noms.is_empty():
		return ""
	var nom: String = noms[randi() % noms.size()]
	var p := Partie.voler_page(nom)
	if p == "":
		return ""
	_vol_a_dire = "Pendant que tu n'étais pas à la maison, %s a volé la page de %s dans le livre ! Elle est devant la maison de Meurtue." % [nom.capitalize(), p]
	return _vol_a_dire


## Le monstre `nom` vole une page : renvoie la phrase à dire (ou "" s'il n'y a rien à voler).
func voler_une_page(nom: String) -> String:
	var p := Partie.voler_page(nom)
	if p == "":
		return ""
	return "%s t'a volé la page de %s ! Elle est devant la maison de Meurtue." % [nom.capitalize(), p]


## Les pages volées sont par terre devant la maison de Meurtue (choix d'Elena) :
## le papier d'Elena, et A pour la reprendre.
const PAGES_DEVANT_MEURTUE := Vector2(1440, 2230)
const PORTEE_PAPIER := 130.0
var _papiers := {}   # page -> Node2D


func _rafraichir_papiers() -> void:
	for p in _papiers.keys():
		if not Partie.pages_volees.has(p):
			_papiers[p].queue_free()
			_papiers.erase(p)
	for p in Partie.pages_volees:
		if not _papiers.has(p):
			_papiers[p] = _creer_papier(p)
		# Rangés devant la porte, toujours à la même place pour la même page (25 places).
		var k: int = maxi(0, Partie.recettes.keys().find(p))
		_papiers[p].position = PAGES_DEVANT_MEURTUE + Vector2(((k % 5) - 2) * 120.0, (k / 5) * 90.0)
		var pres: bool = _papiers[p].position.distance_to(joueur.global_position) < PORTEE_PAPIER and not _dans_maison
		_papiers[p].get_node("A").visible = pres


func _creer_papier(page: String) -> Node2D:
	var n := Node2D.new()
	n.name = "PageVolee_" + page
	var s := Sprite2D.new()
	s.texture = load("res://assets/objets/papiers/papier_monstre.png")
	var t := s.texture.get_size()
	var k := 80.0 / maxf(t.x, t.y)
	s.scale = Vector2(k, k)
	s.offset = Vector2(0, -t.y / 2.0)
	n.add_child(s)
	var a := TexteElena.new()
	a.name = "A"
	a.couleurs = PackedStringArray(["vert"])
	a.taille = 40.0
	a.contour = 4.0
	a.texte = "A"
	a.position = Vector2(-12, -150)
	a.visible = false
	n.add_child(a)
	tri.add_child(n)
	return n


## La page volée la plus proche (à portée de A), ou "".
func page_volee_proche() -> String:
	if _dans_maison or joueur == null:
		return ""
	for p in _papiers:
		if _papiers[p].position.distance_to(joueur.global_position) < PORTEE_PAPIER:
			return p
	return ""


func reprendre_page(p: String) -> void:
	Partie.donner_page(p)
	if ingredients_monde:
		ingredients_monde.montrer_au_dessus("page", "objets/papiers/papier_monstre.png", 0.0, p)
	if potions:
		potions.dire("Tu as repris ta page : %s !" % p)
	_rafraichir_papiers()


# ---------------------------------------------------------------- sauvegarde

## La sauvegarde se fait toute seule : peu après chaque changement, toutes les
## SAUVER_TOUTES_LES secondes, à la pause, et quand on quitte la page ou l'onglet.
func _sauvegarde_auto(delta: float) -> void:
	_depuis_sauvegarde += delta
	if (_a_sauver and _depuis_sauvegarde > 1.0) or _depuis_sauvegarde > SAUVER_TOUTES_LES:
		sauver_la_partie()


func _marquer_a_sauver() -> void:
	_a_sauver = true


func sauver_la_partie() -> void:
	if joueur == null or not Partie.sauvegarde_active:
		return
	Partie.dans_maison = _dans_maison
	if arene and arene.actif:
		Partie.position_joueur = Vector2(donnees["porte"][0], donnees["porte"][1] + 110)   # pas dans l'arène
	elif not _dans_maison and not carte_ouverte:
		Partie.position_joueur = joueur.global_position
	elif _dans_maison:
		Partie.position_joueur = Vector2(donnees["porte"][0], donnees["porte"][1] + 110)   # en sortant
	Partie.sauver()
	_a_sauver = false
	_depuis_sauvegarde = 0.0


## « Nouvelle partie » (dans la pause) : on efface tout et on recommence au début.
func nouvelle_partie() -> void:
	Partie.nouvelle_partie()
	Partie.effacer_sauvegarde()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Plein écran : on y entre et on en sort avec le même bouton (ou F11).
## Sur le Web, le navigateur ne l'accepte qu'après un clic ou une touche.
func basculer_plein_ecran() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## L'écran de la table (fabriquer les potions). Le jeu est en pause pendant ce temps.
func ouvrir_table() -> void:
	if get_node_or_null("EcranTable"):
		return
	var e := EcranTable.new()
	e.name = "EcranTable"
	add_child(e)


func _creer_carte() -> void:
	var taille := _taille()
	_camera_carte = Camera2D.new()
	_camera_carte.name = "CameraCarte"
	_camera_carte.position = taille / 2.0
	_camera_carte.enabled = false
	monde.add_child(_camera_carte)

	_brouillard = Node2D.new()
	_brouillard.name = "Brouillard"
	_brouillard.z_index = 99
	_brouillard.z_as_relative = false
	_brouillard.visible = false
	_brouillard.draw.connect(_dessiner_brouillard)
	monde.add_child(_brouillard)
	decouvrir_autour(Vector2(donnees["porte"][0], donnees["porte"][1]))

	_etiquettes = Node2D.new()
	_etiquettes.name = "Etiquettes"
	_etiquettes.z_index = 100
	_etiquettes.visible = false
	monde.add_child(_etiquettes)
	for nom in donnees.get("lieux", {}):
		var l: Array = donnees["lieux"][nom]
		var e := Label.new()
		e.text = nom
		e.add_theme_font_size_override("font_size", 190)
		e.add_theme_color_override("font_color", Color.WHITE)
		e.add_theme_color_override("font_outline_color", Color.BLACK)
		e.add_theme_constant_override("outline_size", 40)
		e.position = Vector2(l[0], l[1]) - Vector2(nom.length() * 48.0, 260)
		e.set_meta("lieu", Vector2(l[0], l[1]))
		_etiquettes.add_child(e)

	_marqueur = Polygon2D.new()
	_marqueur.name = "Marqueur"
	var rond := PackedVector2Array()
	for k in 24:
		rond.append(Vector2.from_angle(TAU * k / 24) * 170.0)
	_marqueur.polygon = rond
	_marqueur.color = Color(1.0, 0.15, 0.15)
	_marqueur.z_index = 100
	_marqueur.z_as_relative = false
	_marqueur.visible = false
	monde.add_child(_marqueur)


## Mode test : voir tout le monde d'un coup (touche M).
## La carte (M ou le rond « M ») : tout le monde d'un coup, sauf ce qu'on n'a pas encore
## découvert (le brouillard). Le monde s'arrête pendant qu'on la regarde. Depuis la maison,
## on la voit sans sortir.
func basculer_carte() -> void:
	if not carte_ouverte and arene and arene.actif:
		return   # pas de carte dans l'arène
	carte_ouverte = not carte_ouverte
	_etiquettes.visible = carte_ouverte
	_marqueur.visible = carte_ouverte
	_brouillard.visible = carte_ouverte
	if carte_ouverte:
		_marqueur.position = Vector2(donnees["porte"][0], donnees["porte"][1]) if _dans_maison else joueur.global_position
		for e in _etiquettes.get_children():
			e.visible = Godmode.actif or est_decouvert(e.get_meta("lieu"))
		_brouillard.queue_redraw()
		monde.visible = true
		interieur.visible = false
		etage.visible = false
		monde.process_mode = Node.PROCESS_MODE_DISABLED   # les monstres attendent
	else:
		monde.visible = not _dans_maison
		interieur.visible = _dans_maison and not a_l_etage
		etage.visible = _dans_maison and a_l_etage
		monde.process_mode = Node.PROCESS_MODE_DISABLED if _dans_maison else Node.PROCESS_MODE_INHERIT
	if carte_ouverte:
		var vue := get_viewport_rect().size
		var taille := _taille()
		var z := minf(vue.x / taille.x, vue.y / taille.y) * 0.97
		_camera_carte.zoom = Vector2(z, z)
		_camera_carte.enabled = true
		_camera_carte.make_current()
	else:
		_camera_carte.enabled = false
		if _dans_maison:
			(piece_actuelle().get_node("CameraPiece") as Camera2D).make_current()
		else:
			joueur.camera.make_current()
			joueur.camera.reset_smoothing()


# ---------------------------------------------------------------- la carte à découvrir

## Choix d'Elena : au début, la carte ne montre que la maison ; ce qu'on n'a pas vu est caché.
## Seulement autour de soi (comme Zelda) : les cases à moins de RAYON_DECOUVERTE du joueur.
## En attendant le dessin des nuages d'Elena, le brouillard est une couleur unie.
const CASE_CARTE := 480.0
const RAYON_DECOUVERTE := 1100.0
const COULEUR_BROUILLARD := Color(0.16, 0.17, 0.22)
var _brouillard: Node2D


func _cases_carte() -> Vector2i:
	var t := _taille()
	return Vector2i(ceili(t.x / CASE_CARTE), ceili(t.y / CASE_CARTE))


func est_decouvert(p: Vector2) -> bool:
	var n := _cases_carte()
	var c := Vector2i(clampi(int(p.x / CASE_CARTE), 0, n.x - 1), clampi(int(p.y / CASE_CARTE), 0, n.y - 1))
	return Partie.decouvert.has(c.y * n.x + c.x)


func decouvrir_autour(p: Vector2) -> void:
	var n := _cases_carte()
	var r := int(ceil(RAYON_DECOUVERTE / CASE_CARTE))
	var c0 := Vector2i(int(p.x / CASE_CARTE), int(p.y / CASE_CARTE))
	var nouveau := false
	for y in range(maxi(0, c0.y - r), mini(n.y, c0.y + r + 1)):
		for x in range(maxi(0, c0.x - r), mini(n.x, c0.x + r + 1)):
			var centre := (Vector2(x, y) + Vector2(0.5, 0.5)) * CASE_CARTE
			var i := y * n.x + x
			if not Partie.decouvert.has(i) and centre.distance_to(p) < RAYON_DECOUVERTE:
				Partie.decouvert[i] = true
				nouveau = true
	if nouveau:
		_a_sauver = true


## Mode test : toute la carte d'un coup.
func decouvrir_tout() -> void:
	var n := _cases_carte()
	for i in n.x * n.y:
		Partie.decouvert[i] = true
	_a_sauver = true
	if _brouillard:
		_brouillard.queue_redraw()


func _dessiner_brouillard() -> void:
	var n := _cases_carte()
	for y in n.y:
		for x in n.x:
			if not Partie.decouvert.has(y * n.x + x):
				# Un peu plus grand pour ne pas voir de traits entre les cases.
				_brouillard.draw_rect(Rect2(Vector2(x, y) * CASE_CARTE - Vector2(2, 2), Vector2.ONE * (CASE_CARTE + 4)), COULEUR_BROUILLARD)


## Mode test : emmener le joueur à un endroit du monde.
func aller_a(p: Vector2) -> void:
	if _dans_maison:
		_quitter_maison_directement()
	_placer_joueur_dehors(p)
	if carte_ouverte:
		basculer_carte()


func aller_au_lieu(nom: String) -> void:
	var l: Array = donnees["lieux"][nom]
	aller_a(Vector2(l[0], l[1]))


func _quitter_maison_directement() -> void:
	_dans_maison = false
	a_l_etage = false
	etage.visible = false
	interieur.visible = false
	monde.visible = true
	monde.process_mode = Node.PROCESS_MODE_INHERIT
	_placer_joueur_dehors(Vector2(donnees["porte"][0], donnees["porte"][1] + 110))


# ---------------------------------------------------------------- outils

func _lire_json(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	var resultat = JSON.parse_string(texte)
	if resultat == null:
		push_error("Impossible de lire " + chemin)
		return {}
	return resultat
