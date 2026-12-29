extends CanvasLayer
## L'écran de la table : on y fabrique les potions (document du jeu § 5).
##
## - À gauche, le livre fermé (sa page de garde). Un clic l'ouvre en grand :
##   la liste des potions à gauche, la recette choisie à droite, et « Choisir ».
## - Au milieu, la fiole vide et ses 4 ronds : les ingrédients de la recette
##   choisie y sont en gris ; un clic sur un ingrédient le met dans la fiole.
## - À droite, une page avec tous les ingrédients et combien on en a.
## Quand les 4 ingrédients sont dans la fiole, la potion est faite (Partie.fabriquer).
## Le jeu est en pause pendant qu'on est à la table. Échap ou « Fermer » pour partir.

signal ferme

const TexteElena := preload("res://scripts/texte_elena.gd")
const COULEUR_CATEGORIE := {"mort": "orange", "vie": "bleu_nuit", "force": "violet",
	"vitesse": "bleu", "intelligence": "rose"}
const ORDRE_CATEGORIES := ["mort", "vie", "force", "vitesse", "intelligence"]
const TITRE := ["vert", "rose", "bleu", "jaune", "rouge", "violet", "orange", "vert_fonce"]
const CASE := Vector2(150, 128)      ## une case de la grille des ingrédients
const ICONE := Vector2(100, 74)      ## la place d'un ingrédient dans sa case

var recette := ""                    ## la potion choisie dans le livre
var dans_la_fiole: Array = [false, false, false, false]
var message := ""                    ## le dernier message affiché (pour les tests)

var _ronds: Array[TextureRect] = []
var _cases := {}                     ## identifiant -> {icone, nombre}
var _titre_fiole
var _message
var _livre: Control                  ## le livre ouvert (par-dessus)
var _page_recette: Control
var _choisie_dans_le_livre := ""
var _cadre: Control                  ## l'écran dessiné pour 1920 × 1080, centré sur le vrai écran
var _cadre_livre: Control


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_construire()
	Partie.change.connect(_rafraichir)
	_rafraichir()


func _exit_tree() -> void:
	get_tree().paused = false


## Centrer l'écran (dessiné pour 1920 × 1080) sur le vrai écran, plus large ou plus haut.
func _process(_delta: float) -> void:
	var decalage := (get_viewport().get_visible_rect().size - Vector2(1920, 1080)) / 2.0
	_cadre.position = decalage
	_cadre_livre.position = decalage


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE) \
			or event.is_action_pressed("retour"):
		get_viewport().set_input_as_handled()
		if _livre.visible:
			fermer_livre()
		else:
			fermer()


func fermer() -> void:
	ferme.emit()
	queue_free()


# ---------------------------------------------------------------- construction

func _construire() -> void:
	var fond := ColorRect.new()
	fond.color = Color(0, 0, 0, 0.85)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	_cadre = Control.new()
	_cadre.size = Vector2(1920, 1080)
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cadre)

	# Le livre fermé, avec son titre.
	var garde := _image("res://assets/interface/livre_page_de_garde.png", Vector2(70, 200), 620.0)
	var titre = _texte("LIVRE DE\nPOTIONS", TITRE, 46.0, 4.0)
	titre.centre = true
	titre.position = garde.position + Vector2((garde.size.x - titre.size.x) / 2.0, garde.size.y * 0.13)
	_cadre.add_child(titre)
	_cliquable(garde, ouvrir_livre)
	var aide = _texte("Clique pour ouvrir", ["jaune"], 30.0, 3.0)
	aide.position = garde.position + Vector2((garde.size.x - aide.size.x) / 2.0, garde.size.y + 14.0)
	_cadre.add_child(aide)

	# La fiole et ses 4 ronds.
	_image("res://assets/interface/fiole_vide.png", Vector2(690, 230), 380.0)
	_titre_fiole = _texte("", ["jaune"], 64.0, 4.0)
	_titre_fiole.position = Vector2(700, 110)
	_cadre.add_child(_titre_fiole)
	for i in 4:
		var rond := Panel.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.97, 0.96, 0.93, 0.92)   # comme du papier : on voit les ingrédients
		style.border_color = Color(0.55, 0.55, 0.6)
		style.set_border_width_all(4)
		style.set_corner_radius_all(52)
		rond.add_theme_stylebox_override("panel", style)
		rond.position = Vector2(640 + i * 118, 680)
		rond.size = Vector2(104, 104)
		_cadre.add_child(rond)
		var icone := TextureRect.new()
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.position = Vector2(14, 14)
		icone.size = Vector2(76, 76)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rond.add_child(icone)
		_ronds.append(icone)
		_cliquable(rond, retirer.bind(i))
	_message = _texte("", ["jaune"], 34.0, 3.0)
	_message.largeur_max = 520.0
	_message.centre = true
	_cadre.add_child(_message)

	# La page des ingrédients : la page de droite du livre ouvert d'Elena.
	var livre_tex: Texture2D = load("res://assets/interface/livre_ouvert.png")
	var page := AtlasTexture.new()
	page.atlas = livre_tex
	page.region = Rect2(800, 0, livre_tex.get_width() - 800, livre_tex.get_height())
	var page_rect := _image_tex(page, Vector2(1150, 30), 1020.0)
	var t_ing = _texte("Mes ingrédients", ["bleu_nuit"], 44.0)
	t_ing.position = page_rect.position + Vector2((page_rect.size.x - t_ing.size.x) / 2.0 - 20.0, 70)
	_cadre.add_child(t_ing)
	var ids: Array = Partie.noms_ingredients.keys()
	for n in ids.size():
		var id: String = ids[n]
		var case := Control.new()
		case.position = page_rect.position + Vector2(70, 175) + Vector2(n % 4, floori(n / 4.0)) * CASE
		case.size = CASE
		_cadre.add_child(case)
		var icone := TextureRect.new()
		icone.texture = load("res://assets/objets/ingredients/%s.png" % id)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.position = Vector2((CASE.x - ICONE.x) / 2.0, 4)
		icone.size = ICONE
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case.add_child(icone)
		var nombre = _texte("", ["noir"], 26.0)
		case.add_child(nombre)
		_cases[id] = {"case": case, "icone": icone, "nombre": nombre}
		_cliquable(case, cliquer_ingredient.bind(id))

	var fermer_t = _texte("Fermer", ["jaune"], 34.0, 3.0)
	fermer_t.position = Vector2(30, 24)
	_cadre.add_child(fermer_t)
	_cliquable(fermer_t, fermer)

	_construire_livre()
	_afficher_message("Ouvre le livre pour choisir une potion.")


func _construire_livre() -> void:
	_livre = Control.new()
	_livre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_livre.visible = false
	add_child(_livre)
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.55)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_livre.add_child(voile)
	_cliquable(voile, fermer_livre)
	_cadre_livre = Control.new()
	_cadre_livre.size = Vector2(1920, 1080)
	_cadre_livre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_livre.add_child(_cadre_livre)
	var tex: Texture2D = load("res://assets/interface/livre_ouvert.png")
	var livre := TextureRect.new()
	livre.texture = tex
	livre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	livre.stretch_mode = TextureRect.STRETCH_SCALE
	livre.size = tex.get_size() * 0.97
	livre.position = Vector2((1920 - livre.size.x) / 2.0, 20)
	livre.mouse_filter = Control.MOUSE_FILTER_STOP   # un clic sur le livre ne le ferme pas
	_cadre_livre.add_child(livre)
	var o := livre.position

	# Page de gauche : toutes les potions, en deux colonnes.
	var t = _texte("Mes potions", ["bleu_nuit"], 46.0)
	t.position = o + Vector2(110, 60)
	_cadre_livre.add_child(t)
	var rang := 0
	for categorie in ORDRE_CATEGORIES:
		for nom in Partie.recettes:
			if Partie.recettes[nom]["categorie"] != categorie:
				continue
			var colonne := floori(rang / 13.0)
			var ligne := rang % 13
			var p := o + Vector2(100 + colonne * 340, 150 + ligne * 62)
			var entree := Control.new()
			entree.name = "Entree_" + nom
			entree.position = p
			entree.size = Vector2(320, 58)
			_cadre_livre.add_child(entree)
			var flacon := TextureRect.new()
			flacon.texture = load("res://assets/objets/potions/%s.png" % categorie)
			flacon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			flacon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			flacon.size = Vector2(44, 50)
			flacon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			entree.add_child(flacon)
			var n = _texte(nom, [COULEUR_CATEGORIE[categorie]], 30.0)
			n.name = "Nom"
			n.position = Vector2(54, 4)
			entree.add_child(n)
			_cliquable(entree, voir_recette.bind(nom))
			rang += 1

	# Page de droite : la recette (refaite à chaque choix).
	_page_recette = Control.new()
	_page_recette.position = o + Vector2(860, 60)
	_cadre_livre.add_child(_page_recette)

	var f = _texte("Fermer", ["jaune"], 34.0, 3.0)
	f.position = Vector2(1760, 24)
	_cadre_livre.add_child(f)
	_cliquable(f, fermer_livre)


# ---------------------------------------------------------------- actions

func ouvrir_livre() -> void:
	_livre.visible = true
	_rafraichir_livre()
	voir_recette(recette if recette != "" else "")


func fermer_livre() -> void:
	_livre.visible = false


## Montre une recette sur la page de droite du livre ouvert.
func voir_recette(nom: String) -> void:
	for enfant in _page_recette.get_children():
		enfant.queue_free()
	_choisie_dans_le_livre = nom
	if nom == "":
		var t = _texte("Choisis une potion\nsur la page de gauche.", ["gris"], 34.0)
		_page_recette.add_child(t)
		return
	var r: Dictionary = Partie.recettes[nom]
	if nom not in Partie.pages:
		var t = _texte("Cette page a été volée par Meurtue !", ["gris"], 34.0)
		t.largeur_max = 560.0
		_page_recette.add_child(t)
		return
	var titre = _texte(nom, [COULEUR_CATEGORIE[r["categorie"]]], 80.0)
	_page_recette.add_child(titre)
	var flacon := TextureRect.new()
	flacon.texture = load("res://assets/objets/potions/%s.png" % r["categorie"])
	flacon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flacon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flacon.position = Vector2(470, -10)
	flacon.size = Vector2(110, 130)
	_page_recette.add_child(flacon)
	for i in 4:
		var id: String = r["ingredients"][i]
		var icone := TextureRect.new()
		icone.texture = load("res://assets/objets/ingredients/%s.png" % id)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.position = Vector2(i * 140, 180)
		icone.size = Vector2(110, 84)
		if Partie.combien(id) == 0:
			icone.modulate = Color(1, 1, 1, 0.3)   # on n'en a pas
		_page_recette.add_child(icone)
	var lignes := [
		["Boire" if r["usage"] == "boire" else "Lancer", "rouge"],
		[r["duree"], "orange"],
		[r["texte"], "vert_fonce"],
	]
	var y := 310.0
	for l in lignes:
		if l[0] == "":
			continue
		var t = _texte(l[0], [l[1]], 40.0)
		t.largeur_max = 600.0
		t.position = Vector2(0, y)
		_page_recette.add_child(t)
		y += t.size.y + 10.0
	var choisir_t = _texte("Choisir", ["vert"], 52.0, 4.0)
	choisir_t.position = Vector2(300, 760)
	_page_recette.add_child(choisir_t)
	_cliquable(choisir_t, choisir.bind(nom))


## Choisir une recette : ses ingrédients s'affichent en gris dans les ronds.
func choisir(nom: String) -> bool:
	if nom not in Partie.pages:
		_afficher_message("Il manque la page de " + nom + " !")
		return false
	recette = nom
	dans_la_fiole = [false, false, false, false]
	fermer_livre()
	_afficher_message("Mets les 4 ingrédients dans la fiole.")
	_rafraichir()
	return true


## Un clic sur un ingrédient de la page : il va dans la fiole s'il est dans la recette.
func cliquer_ingredient(id: String) -> void:
	if recette == "":
		_afficher_message("Choisis d'abord une potion dans le livre.")
		return
	var ingredients: Array = Partie.recettes[recette]["ingredients"]
	var place := -1
	for i in 4:
		if ingredients[i] == id and not dans_la_fiole[i]:
			place = i
			break
	if place == -1:
		_afficher_message("Pas dans la recette !" if id not in ingredients else "Il est déjà dans la fiole.")
		return
	if _disponible(id) < 1:
		_afficher_message("Tu n'en as plus !")
		return
	dans_la_fiole[place] = true
	if dans_la_fiole.all(func(v: bool) -> bool: return v):
		Partie.fabriquer(recette)
		dans_la_fiole = [false, false, false, false]
		_afficher_message("Potion faite ! Tu as %d %s." % [Partie.potions.get(recette, 0), recette])
	else:
		_afficher_message("")
	_rafraichir()


## Un clic sur un rond plein : l'ingrédient ressort de la fiole.
func retirer(i: int) -> void:
	if recette != "" and dans_la_fiole[i]:
		dans_la_fiole[i] = false
		_rafraichir()


## Combien il en reste, sans compter ceux déjà dans la fiole.
func _disponible(id: String) -> int:
	var n := Partie.combien(id)
	if recette != "":
		var ingredients: Array = Partie.recettes[recette]["ingredients"]
		for i in 4:
			if dans_la_fiole[i] and ingredients[i] == id:
				n -= 1
	return n


# ---------------------------------------------------------------- affichage

func _rafraichir() -> void:
	for id in _cases:
		var c: Dictionary = _cases[id]
		var n := _disponible(id)
		c["icone"].modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.3)
		c["nombre"].couleurs = PackedStringArray(["noir" if n > 0 else "gris"])
		c["nombre"].texte = "×%d" % n
		c["nombre"].position = Vector2((CASE.x - c["nombre"].size.x) / 2.0, ICONE.y + 12.0)
	_titre_fiole.texte = recette
	if recette != "":
		_titre_fiole.position = Vector2(880 - _titre_fiole.size.x / 2.0, 110)
	for i in 4:
		if recette == "":
			_ronds[i].texture = null
			continue
		var id: String = Partie.recettes[recette]["ingredients"][i]
		_ronds[i].texture = load("res://assets/objets/ingredients/%s.png" % id)
		_ronds[i].modulate = Color(1, 1, 1, 1.0) if dans_la_fiole[i] else Color(1, 1, 1, 0.35)
	if _livre and _livre.visible:
		_rafraichir_livre()


func _rafraichir_livre() -> void:
	for nom in Partie.recettes:
		var e := _cadre_livre.get_node_or_null("Entree_" + nom)
		if e:
			var a_la_page: bool = nom in Partie.pages
			e.get_node("Nom").couleurs = PackedStringArray([COULEUR_CATEGORIE[Partie.recettes[nom]["categorie"]] if a_la_page else "gris"])
			e.modulate = Color(1, 1, 1, 1.0 if a_la_page else 0.5)


func _afficher_message(t: String) -> void:
	message = t
	_message.texte = t
	_message.position = Vector2(880 - _message.size.x / 2.0, 820)


# ---------------------------------------------------------------- outils

func _texte(t: String, couleurs: Array, taille: float, contour := 0.0):
	var n = TexteElena.new()
	n.couleurs = PackedStringArray(couleurs)
	n.taille = taille
	n.contour = contour
	n.texte = t
	return n


func _image(chemin: String, pos: Vector2, hauteur: float) -> TextureRect:
	return _image_tex(load(chemin), pos, hauteur)


func _image_tex(tex: Texture2D, pos: Vector2, hauteur: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(tex.get_width() * hauteur / tex.get_height(), hauteur)
	r.position = pos
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cadre.add_child(r)
	return r


## Rend un élément cliquable (souris ou doigt sur une tablette).
func _cliquable(c: Control, action: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			action.call()
			c.accept_event())
