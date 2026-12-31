extends Node2D
## Mode test : l'éditeur de carte (« Peindre la carte »).
##
## Le monde est découpé en cases de CASE pixels (96 × 72 cases). Sur la carte (M),
## on choisit un sol (herbe, terre, désert, plage, eau, montagne, magie) et on peint les
## cases comme du pixel art : clic gauche (on peut glisser) = peindre, clic droit = gomme.
## Les cases peintes se dessinent par-dessus le sol d'origine (data/monde.json),
## avec le fond raccordable et les motifs d'Elena.
##  - L'eau bloque. Sur une case d'eau, les arbres, buissons, fleurs (« remplir »)
##    et les ingrédients disparaissent ; ils reviennent si on repeint la case.
##  - Peindre un autre sol sur l'eau d'origine (lac, mer, rivière) permet d'y marcher.
## La carte peinte est gardée dans ce navigateur (user://, FICHIER) d'une partie à l'autre ;
## « Carte d'origine » l'efface.
## Créé par scripts/main.gd (enfant de « Monde », entre le sol et les objets).

const Sol := preload("res://scripts/sol.gd")
const CASE := 120.0
const SOLS := ["herbe", "terre", "desert", "plage", "eau", "montagne", "magie"]
const NOMS := {"herbe": "Herbe", "terre": "Terre", "desert": "Désert", "plage": "Plage", "eau": "Eau",
	"montagne": "Montagne", "magie": "Magie"}
const BLOQUANTS := ["eau"]
const GOMME := ""

static var fichier := "user://carte_peinte.json"   ## les tests en utilisent un autre
## La carte peinte du jeu de base (une carte qu'Elena a peinte et envoyée à Claude) :
## utilisée quand ce navigateur n'a pas encore de carte peinte à lui.
static var de_base := "res://data/carte_peinte.json"

var main                       ## scripts/main.gd
var cases := {}                ## Vector2i -> nom du sol peint
var pinceau := "eau"           ## GOMME = revenir au sol d'origine
var edition := false           ## l'éditeur est ouvert (sur la carte M)
var _textures := {}
var _motifs: Node2D
var _obstacles: StaticBody2D
var _grille: Node2D
var _palette: CanvasLayer
var _boutons := {}             ## nom du sol (ou GOMME) -> Button
var _peint_avec := -1          ## bouton de la souris tenu (-1 = aucun)
var _derniere := Vector2.INF   ## dernière position peinte (pour ne pas laisser de trous)
var _a_change := false


func _init(le_main) -> void:
	main = le_main
	name = "CartePeinte"
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for s in SOLS:
		_textures[s] = load("res://assets/sol/%s/fond.png" % s)


func _ready() -> void:
	_motifs = Node2D.new()
	_motifs.name = "Motifs"
	add_child(_motifs)
	_grille = Node2D.new()
	_grille.name = "Grille"
	_grille.visible = false
	_grille.z_index = 90
	_grille.draw.connect(_dessiner_grille)
	add_child(_grille)


# ---------------------------------------------------------------- les cases

func nb_cases() -> Vector2i:
	var t: Vector2 = main._taille()
	return Vector2i(ceili(t.x / CASE), ceili(t.y / CASE))


func case_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CASE), floori(p.y / CASE))


func rect_de(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * CASE, Vector2(CASE, CASE))


func sol_peint(p: Vector2) -> String:
	return cases.get(case_de(p), GOMME)


## Cet endroit est-il de l'eau peinte ?
func bloque(p: Vector2) -> bool:
	return sol_peint(p) in BLOQUANTS


## Peindre la case sous `p` avec `sol` (GOMME = l'effacer). Renvoie vrai si elle a changé.
func peindre(p: Vector2, sol: String) -> bool:
	var c := case_de(p)
	var n := nb_cases()
	if c.x < 0 or c.y < 0 or c.x >= n.x or c.y >= n.y:
		return false
	if sol == GOMME:
		if not cases.has(c):
			return false
		cases.erase(c)
	else:
		if cases.get(c, GOMME) == sol:
			return false
		cases[c] = sol
	queue_redraw()
	_a_change = true
	return true


## Peindre en ligne droite de `a` à `b` (quand on glisse vite, on ne saute pas de case).
func peindre_ligne(a: Vector2, b: Vector2, sol: String) -> void:
	var pas := maxi(1, ceili(a.distance_to(b) / (CASE / 2.0)))
	for k in pas + 1:
		peindre(a.lerp(b, float(k) / pas), sol)


# ---------------------------------------------------------------- sauvegarde

func charger() -> void:
	cases.clear()
	if FileAccess.file_exists(fichier):
		_lire(fichier)
	elif FileAccess.file_exists(de_base):
		_lire(de_base)
	queue_redraw()


func _lire(chemin: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if not (d is Dictionary) or int(d.get("case", 0)) != int(CASE):
		push_warning("Carte peinte illisible ou d'une autre taille de case : ignorée.")
		return
	for cle in d.get("cases", {}):
		var xy: PackedStringArray = String(cle).split(",")
		var sol: String = d["cases"][cle]
		if xy.size() == 2 and sol in SOLS:
			cases[Vector2i(int(xy[0]), int(xy[1]))] = sol


func en_texte() -> String:
	var d := {}
	for c in cases:
		d["%d,%d" % [c.x, c.y]] = cases[c]
	return JSON.stringify({"version": 1, "case": int(CASE), "cases": d})


func sauver() -> void:
	var f := FileAccess.open(fichier, FileAccess.WRITE)
	if f == null:
		push_warning("Impossible de garder la carte peinte (%s)." % fichier)
		return
	f.store_string(en_texte())
	f.close()


## « Envoyer la carte à Claude » (demandé par Elena) : télécharge la carte peinte dans un
## fichier carte_peinte.json (sur le Web), à envoyer à Claude pour la mettre dans le jeu de base
## (data/carte_peinte.json). Ailleurs, le fichier est écrit dans user://. Renvoie le texte.
func exporter() -> String:
	var t := en_texte()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(t.to_utf8_buffer(), "carte_peinte.json", "application/json")
	else:
		var f := FileAccess.open("user://carte_peinte_export.json", FileAccess.WRITE)
		if f:
			f.store_string(t)
			f.close()
	DisplayServer.clipboard_set(t)
	return t


## Revenir à la carte d'origine (data/monde.json, et la carte peinte du jeu de base s'il y en a
## une) et oublier la carte peinte de ce navigateur.
func carte_d_origine() -> void:
	if FileAccess.file_exists(fichier):
		DirAccess.remove_absolute(fichier)
	charger()
	appliquer(false)


# ---------------------------------------------------------------- appliquer au monde

## Refait les motifs, ce qui bloque, et cache ou montre les objets.
## Appelé au démarrage, et à chaque fois qu'on relâche le pinceau.
func appliquer(garder := true) -> void:
	_refaire_motifs()
	_refaire_obstacles()
	_montrer_objets()
	if garder:
		sauver()
	_a_change = false


func _refaire_motifs() -> void:
	for enfant in _motifs.get_children():
		enfant.free()
	var graine := int(main.donnees.get("graine", 1))
	var positions := {}        # "sol:index" -> [positions]
	for c in cases:
		var sol: String = cases[c]
		var info: Dictionary = main.manifest.get("sol/%s/motifs/" % sol, {})
		if info.is_empty():
			continue
		var densite: float = info["densite_par_pixel"] * (0.5 if sol == "eau" else 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([graine, c.x, c.y, sol])   # toujours les mêmes motifs pour cette case
		var attendu := densite * CASE * CASE
		var n := int(attendu) + (1 if rng.randf() < attendu - int(attendu) else 0)
		var r := rect_de(c)
		for k in n:
			var cle := "%s:%d" % [sol, rng.randi() % int(info["nombre"])]
			if not positions.has(cle):
				positions[cle] = []
			positions[cle].append([Vector2(rng.randf_range(r.position.x, r.end.x),
				rng.randf_range(r.position.y, r.end.y)), -1.0 if rng.randf() < 0.5 else 1.0])
	for cle in positions:
		var morceaux: PackedStringArray = cle.split(":")
		var tex: Texture2D = load("res://assets/sol/%s/motifs/%03d.png" % [morceaux[0], int(morceaux[1])])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.mesh = Sol._carre(tex.get_size())
		mm.instance_count = positions[cle].size()
		for k in positions[cle].size():
			var pos: Array = positions[cle][k]
			mm.set_instance_transform_2d(k, Transform2D(0.0, Vector2(pos[1], 1.0), 0.0, pos[0]))
		var mmi := MultiMeshInstance2D.new()
		mmi.multimesh = mm
		mmi.texture = tex
		_motifs.add_child(mmi)


## L'eau peinte bloque ; l'eau d'origine repeinte en autre chose ne bloque plus.
## Une zone ou une rivière d'origine qui n'est pas touchée garde sa forme exacte ;
## si on a peint dessus, elle est remplacée par ses cases (sauf les cases repeintes).
func _refaire_obstacles() -> void:
	if _obstacles:
		_obstacles.free()
	var bloquees := {}     # Vector2i -> vrai
	for c in cases:
		if cases[c] in BLOQUANTS:
			bloquees[c] = true
	var n := nb_cases()
	for o in _obstacles_d_origine():
		var poly: PackedVector2Array = o["poly"]
		var boite := Sol.boite(poly)
		var de := case_de(boite.position)
		var a := case_de(boite.end)
		var touchee := false
		var dedans := []
		for y in range(maxi(de.y, 0), mini(a.y, n.y - 1) + 1):
			for x in range(maxi(de.x, 0), mini(a.x, n.x - 1) + 1):
				var c := Vector2i(x, y)
				var r := rect_de(c)
				var centre_dedans := Geometry2D.is_point_in_polygon(r.get_center(), poly)
				if cases.has(c) and not (cases[c] in BLOQUANTS) and _touche(r, poly):
					touchee = true
				elif centre_dedans:
					dedans.append(c)
		o["forme"].disabled = touchee
		if touchee:
			for c in dedans:
				bloquees[c] = true
	_obstacles = StaticBody2D.new()
	_obstacles.name = "EauPeinte"
	_obstacles.collision_layer = 2   # main.COUCHE_EAU : les nénuphars de plouf passent dessus
	# Une ligne de cases bloquées côte à côte = un seul rectangle.
	for y in n.y:
		var x := 0
		while x < n.x:
			if not bloquees.has(Vector2i(x, y)):
				x += 1
				continue
			var debut := x
			while x < n.x and bloquees.has(Vector2i(x, y)):
				x += 1
			var forme := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2((x - debut) * CASE, CASE)
			forme.shape = rect
			forme.position = Vector2(debut * CASE, y * CASE) + rect.size / 2.0
			_obstacles.add_child(forme)
	main.monde.add_child(_obstacles)


## Les obstacles d'origine (zones et chemins qui bloquent, créés par main.gd).
func _obstacles_d_origine() -> Array:
	var liste := []
	for nom in main.zones:
		var corps = main.monde.get_node_or_null("Zone_" + nom)
		if main.zones[nom]["bloque"] and corps:
			liste.append({"poly": main.zones[nom]["poly"], "forme": corps.get_child(0)})
	for c in main.chemins:
		var corps = main.monde.get_node_or_null("Chemin_" + c["nom"])
		if c["bloque"] and corps:
			liste.append({"poly": c["poly"], "forme": corps.get_child(0)})
	return liste


## La case touche-t-elle le polygone ? (centre ou un coin dedans)
func _touche(r: Rect2, poly: PackedVector2Array) -> bool:
	for p in [r.get_center(), r.position + Vector2(2, 2), Vector2(r.end.x - 2, r.position.y + 2),
			r.end - Vector2(2, 2), Vector2(r.position.x + 2, r.end.y - 2)]:
		if Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false


## Les arbres, buissons et fleurs posés au hasard disparaissent dans l'eau peinte.
## (Les ingrédients : voir ingredients_monde.gd, _visible.)
func _montrer_objets() -> void:
	for o in main.tri.get_children():
		if o.has_meta("rempli"):
			o.visible = not bloque(o.position)


# ---------------------------------------------------------------- dessin

func _draw() -> void:
	for c in cases:
		var tex: Texture2D = _textures[cases[c]]
		var r := rect_de(c)
		# La région source = la position dans le monde : le fond se raccorde comme le sol d'origine.
		draw_texture_rect_region(tex, r, r)


func _dessiner_grille() -> void:
	var t: Vector2 = main._taille()
	var n := nb_cases()
	var couleur := Color(1, 1, 1, 0.22)
	var epaisseur := 1.2 / maxf(main._camera_carte.zoom.x, 0.01)   # environ 1 pixel à l'écran
	for x in n.x + 1:
		_grille.draw_line(Vector2(x * CASE, 0), Vector2(x * CASE, t.y), couleur, epaisseur)
	for y in n.y + 1:
		_grille.draw_line(Vector2(0, y * CASE), Vector2(t.x, y * CASE), couleur, epaisseur)


# ---------------------------------------------------------------- l'éditeur

func ouvrir_editeur() -> void:
	if not main.carte_ouverte:
		main.basculer_carte()
	edition = true
	_grille.visible = true
	_grille.queue_redraw()
	if _palette == null:
		_creer_palette()
	_palette.visible = true
	choisir(pinceau)


func fermer_editeur() -> void:
	_fin_du_trait()
	edition = false
	_grille.visible = false
	if _palette:
		_palette.visible = false
	if main.carte_ouverte:
		main.basculer_carte()


func choisir(sol: String) -> void:
	pinceau = sol
	for s in _boutons:
		_boutons[s].button_pressed = s == sol


func _process(_delta: float) -> void:
	# La carte a été fermée autrement (touche M) : on ferme aussi l'éditeur.
	if edition and not main.carte_ouverte:
		_fin_du_trait()
		edition = false
		_grille.visible = false
		_palette.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not edition:
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_peint_avec = event.button_index
			var p := _position_dans_le_monde(event)
			peindre(p, _sol_du_bouton())
			_derniere = p
		elif event.button_index == _peint_avec:
			_fin_du_trait()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _peint_avec != -1:
		var p := _position_dans_le_monde(event)
		peindre_ligne(_derniere, p, _sol_du_bouton())
		_derniere = p
		get_viewport().set_input_as_handled()


func _position_dans_le_monde(event: InputEvent) -> Vector2:
	return to_global(make_input_local(event).position)


func _sol_du_bouton() -> String:
	return GOMME if _peint_avec == MOUSE_BUTTON_RIGHT else pinceau


func _fin_du_trait() -> void:
	_peint_avec = -1
	_derniere = Vector2.INF
	if _a_change:
		appliquer()


func _creer_palette() -> void:
	_palette = CanvasLayer.new()
	_palette.name = "Palette"
	_palette.layer = 19
	add_child(_palette)
	var panneau := PanelContainer.new()
	panneau.position = Vector2(20, 250)   # sous le sac et les cœurs
	_palette.add_child(panneau)
	var colonne := VBoxContainer.new()
	panneau.add_child(colonne)
	var titre := Label.new()
	titre.text = "Peindre la carte\nclic gauche : peindre\nclic droit : gomme"
	colonne.add_child(titre)
	var groupe := ButtonGroup.new()
	for s in SOLS + [GOMME]:
		var b := Button.new()
		b.text = NOMS.get(s, "Gomme")
		b.toggle_mode = true
		b.button_group = groupe
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if s != GOMME:
			var icone := AtlasTexture.new()
			icone.atlas = _textures[s]
			icone.region = Rect2(0, 0, 120, 120)
			b.icon = icone
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 40)
		b.pressed.connect(choisir.bind(s))
		colonne.add_child(b)
		_boutons[s] = b
	var origine := Button.new()
	origine.text = "Carte d'origine"
	origine.focus_mode = Control.FOCUS_NONE
	origine.pressed.connect(carte_d_origine)
	colonne.add_child(origine)
	var envoyer := Button.new()
	envoyer.text = "Envoyer à Claude"
	envoyer.tooltip_text = "Télécharge carte_peinte.json : envoie ce fichier à Claude pour le jeu de base"
	envoyer.focus_mode = Control.FOCUS_NONE
	envoyer.pressed.connect(exporter)
	colonne.add_child(envoyer)
	var fermer := Button.new()
	fermer.text = "Fermer (M)"
	fermer.focus_mode = Control.FOCUS_NONE
	fermer.pressed.connect(fermer_editeur)
	colonne.add_child(fermer)
