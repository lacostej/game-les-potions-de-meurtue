extends Node
## Utiliser les potions (document du jeu § 6) :
## - la rangée de potions en bas de l'écran : on choisit la potion (clic, doigt,
##   touches 1 à 9, ou LB / RB à la manette) ;
## - X la boit, Y la lance (chaque potion se boit ou se lance, comme dans le livre) ;
## - les effets : tout de suite, pendant un moment (avec le temps qui reste affiché),
##   ou pour toujours. Les cœurs s'affichent en haut à gauche.

const TexteElena := preload("res://scripts/texte_elena.gd")
const COULEUR_CATEGORIE := {"mort": "orange", "vie": "bleu_nuit", "force": "violet",
	"vitesse": "bleu", "intelligence": "rose"}
const PORTEE_LANCER := 420.0        ## jusqu'où on lance une potion (pixels)
const RAYON_EFFET := 260.0          ## la taille de la tache quand elle se casse
const CASE := 104.0                 ## une case de la rangée de potions

var main
var lumiere: PointLight2D           ## lumio : une lumière autour du joueur
var _rangee: HBoxContainer
var _defile: ScrollContainer   ## la rangée défile avec la barre quand elle est plus large que l'écran (choix d'Elena)
const BARRE := 28.0            ## l'épaisseur de la barre pour faire défiler
var _coeurs: HBoxContainer
var _effets_texte
var _message
var _message_fin := 0.0


func _init(le_main) -> void:
	main = le_main
	name = "Potions"


func _ready() -> void:
	var hud: CanvasLayer = main.get_node("Affichage")
	_coeurs = HBoxContainer.new()
	_coeurs.position = Vector2(20, 186)
	_coeurs.add_theme_constant_override("separation", 4)
	hud.add_child(_coeurs)
	_rangee = HBoxContainer.new()
	_rangee.name = "RangeePotions"
	_rangee.add_theme_constant_override("separation", 10)
	_defile = ScrollContainer.new()
	_defile.name = "DefilePotions"
	_defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO   # la barre seulement s'il y en a trop
	var barre: HScrollBar = _defile.get_h_scroll_bar()
	barre.custom_minimum_size.y = BARRE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(1, 1, 1, 0.6)
	fond.set_corner_radius_all(14)
	var poignee := StyleBoxFlat.new()
	poignee.bg_color = Color(1.0, 0.85, 0.1)
	poignee.set_corner_radius_all(14)
	barre.add_theme_stylebox_override("scroll", fond)
	barre.add_theme_stylebox_override("grabber", poignee)
	barre.add_theme_stylebox_override("grabber_highlight", poignee)
	barre.add_theme_stylebox_override("grabber_pressed", poignee)
	_defile.add_child(_rangee)
	hud.add_child(_defile)
	_effets_texte = _texte("", ["jaune"], 30.0, 3.0)
	hud.add_child(_effets_texte)
	_message = _texte("", ["jaune"], 40.0, 4.0)
	_message.centre = true
	_message.largeur_max = 1200.0
	hud.add_child(_message)

	lumiere = PointLight2D.new()
	lumiere.name = "Lumio"
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 0.95, 0.75, 1))
	g.gradient.set_color(1, Color(1, 0.95, 0.75, 0))
	lumiere.texture = g
	lumiere.texture_scale = 5.0
	lumiere.energy = 1.2
	lumiere.enabled = false
	main.joueur.add_child(lumiere)

	Partie.change.connect(_rafraichir)
	_rafraichir()


func _unhandled_input(event: InputEvent) -> void:
	if main.carte_ouverte:
		return
	if event.is_action_pressed("boire"):
		utiliser("boire")
	elif event.is_action_pressed("lancer"):
		# Près de l'ours, Y le caresse au lieu de lancer une potion (choix d'Elena).
		if not main._dans_maison and main.ours_a_portee():
			main.caresser_ours()
		else:
			utiliser("lancer")
	elif event.is_action_pressed("potion_suivante"):
		_changer_de_potion(1)
	elif event.is_action_pressed("potion_precedente"):
		_changer_de_potion(-1)
	elif event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		var noms := _noms()
		var i: int = event.physical_keycode - KEY_1
		if i < noms.size():
			Partie.choisir_potion(noms[i])


func _process(_delta: float) -> void:
	# Les effets qui durent.
	main.joueur.vitesse_bonus = 2.0 if Partie.a_effet("zoum") else 1.0
	lumiere.enabled = Partie.a_effet("lumio")
	var brille := Partie.a_effet("malinou")
	if main.ingredients_monde:
		for p in main.ingredients_monde.pieces:
			p["noeud"].modulate = Color(1.6, 1.6, 1.1) if brille and fmod(Partie.temps, 0.8) < 0.4 else Color.WHITE
	var t := ""
	for nom in Partie.effets:
		if Partie.a_effet(nom):
			var reste := int(Partie.effets[nom] - Partie.temps)
			t += "%s %d:%02d   " % [nom, reste / 60, reste % 60]
	_effets_texte.texte = t.strip_edges()
	var vue: Vector2 = main.get_viewport_rect().size
	_effets_texte.position = Vector2((vue.x - _effets_texte.size.x) / 2.0, vue.y - 220.0)
	if _message.texte != "" and Partie.temps > _message_fin and not get_tree().paused:
		_message.texte = ""
	# Trop de potions pour la largeur de l'écran : la barre jaune en dessous fait défiler la rangée.
	var n := _rangee.get_child_count()
	var largeur: float = n * CASE + maxi(n - 1, 0) * 10.0
	var place: float = vue.x - 80.0
	var tactile = main.get_node_or_null("CommandesTactiles")
	if tactile and tactile.visible:
		place = vue.x - 2.0 * 400.0   # entre le joystick et les boutons X Y A B
	var trop: bool = largeur > place
	_defile.size = Vector2(minf(largeur, place), CASE + 26.0 + (BARRE + 6.0 if trop else 0.0))
	_defile.position = Vector2((vue.x - _defile.size.x) / 2.0, vue.y - 160.0 - (BARRE + 6.0 if trop else 0.0))
	_message.position = Vector2((vue.x - _message.size.x) / 2.0, vue.y - 300.0 - (BARRE if trop else 0.0))
	_montrer_la_choisie()


# ---------------------------------------------------------------- boire, lancer

## X (boire) ou Y (lancer) : utilise la potion choisie. Renvoie le message affiché.
func utiliser(geste: String) -> String:
	var nom := Partie.potion_choisie
	if Partie.NOURRITURE.has(nom):
		if geste != "boire":
			return dire("Ça se mange : bouton X !")
		return dire(Partie.manger(nom))
	if nom == "" or Partie.potions.get(nom, 0) < 1:
		return dire("Tu n'as pas de potion. Fabrique-en à la table !")
	var r: Dictionary = Partie.recettes[nom]
	if r["usage"] != geste:
		return dire("%s se %s : bouton %s !" % [nom, "boit" if r["usage"] == "boire" else "lance",
			"X" if r["usage"] == "boire" else "Y"])
	Partie.prendre_potion(nom)
	if geste == "boire":
		return dire(_boire(nom))
	_lancer(nom)
	return dire("")


func _boire(nom: String) -> String:
	match nom:
		"viau":
			Partie.coeurs = minf(Partie.coeurs + 2.0, Partie.coeurs_max)
			Partie.change.emit()
			return "+2 cœurs !"
		"douçou":
			Partie.coeurs = Partie.coeurs_max
			Partie.change.emit()
			return "Tous tes cœurs !"
		"tictac":
			main.aller_a(Vector2(main.donnees["depart"][0], main.donnees["depart"][1]))
			return "Hop, à la maison !"
		"costo", "bavardo":
			if nom not in Partie.pouvoirs:
				Partie.pouvoirs.append(nom)
			return {"costo": "Ton sac est plus grand pour toujours !",
				"bavardo": "Tu comprends les animaux pour toujours ! Va voir l'oiseau, le hibou ou l'ours."}[nom]
	# Les potions qui durent un moment : zoum, lumio, tapou, forcho, bouclo, malinou, pista.
	Partie.effets[nom] = Partie.temps + Partie.duree_en_secondes(nom)
	Partie.change.emit()
	return Partie.recettes[nom]["texte"] + " !"


## Lancer : la fiole vole devant le joueur, puis se casse et fait son effet.
func _lancer(nom: String) -> void:
	var r: Dictionary = Partie.recettes[nom]
	var depart: Vector2 = main.joueur.global_position + Vector2(0, -60)
	var arrivee: Vector2 = main.joueur.global_position + main.joueur.regard * PORTEE_LANCER
	var fiole := Sprite2D.new()
	fiole.texture = load("res://assets/objets/potions/%s.png" % r["categorie"])
	fiole.scale = Vector2.ONE * (70.0 / fiole.texture.get_height())
	fiole.z_index = 40
	fiole.global_position = depart
	main.monde.add_child(fiole)
	var tw := fiole.create_tween()
	tw.tween_method(func(t: float) -> void:
		fiole.global_position = depart.lerp(arrivee, t) + Vector2(0, -sin(t * PI) * 140.0)
		fiole.rotation = t * TAU * 1.5, 0.0, 1.0, 0.55)
	tw.tween_callback(func() -> void:
		fiole.queue_free()
		_tache(arrivee, COULEUR_CATEGORIE[r["categorie"]])
		dire(_effet_lance(nom, arrivee)))


func _effet_lance(nom: String, ou: Vector2) -> String:
	# Dans l'arène : chaque potion lancée sur Meurtue lui enlève des cœurs (choix d'Elena).
	var a = main.arene
	if a and a.actif and is_instance_valid(a.meurtue) and a.meurtue.global_position.distance_to(ou) < RAYON_EFFET + 60.0:
		var mort: bool = Partie.recettes[nom]["categorie"] == "mort"
		var t: String = a.toucher_meurtue(a.DEGATS_MORT if mort else a.DEGATS)
		_effet_lance_monde(nom, ou)   # les monstres autour sont touchés aussi
		return t
	return _effet_lance_monde(nom, ou)


func _effet_lance_monde(nom: String, ou: Vector2) -> String:
	# Les potions de mort battent tout de suite les monstres touchés (pas Goutu sans plouf).
	if Partie.recettes[nom]["categorie"] == "mort":
		var battus: Array = []
		var proteges: Array = []
		for o in main.tri.get_children():
			if "genre" in o and o.genre == "monstre" and o.visible \
					and o.global_position.distance_to(ou) < RAYON_EFFET:
				if o.battre():
					battus.append(o)
				elif o.protege():
					proteges.append(o.PROTEGES[o.nom])
		if battus.size() == 1:
			return battus[0].message_battu()
		if battus.size() > 1:
			var noms := PackedStringArray()
			for b in battus:
				noms.append(b.nom.capitalize())
			return "Bravo ! Tu as battu %s !" % " et ".join(noms)
		if proteges.size() > 0:
			return proteges[0]
	match nom:
		"plouf":
			# Un chemin de nénuphars sur l'eau (dessin d'Elena), pour toujours.
			var n: int = main.poser_nenuphars(main.joueur.global_position, ou)
			if n == 0:
				return "Plouf ! Lance-la sur l'eau, tout près du bord."
			var t := "Un chemin de nénuphars ! Tu peux marcher sur l'eau."
			if not "plouf" in Partie.pouvoirs:
				Partie.pouvoirs.append("plouf")
				t += " Et maintenant, tu peux battre Goutu !"
			Partie.change.emit()
			return t
		"kasso":
			var casses := 0
			for o in main.tri.get_children():
				var s := o.get_node_or_null("Sprite") as Sprite2D
				if s and s.texture and "/obstacles/" in s.texture.resource_path \
						and o.global_position.distance_to(ou) < RAYON_EFFET:
					if o.has_meta("caibu"):
						main.casser_rocher_caibu(o)
					else:
						Partie.obstacles_casses.append(main.cle_objet(o))
						o.queue_free()
					casses += 1
			return "Crac ! Le chemin est libre." if casses > 0 else "Kasso casse les murs et les rochers : vise-les !"
		"florie":
			var n: int = main.reparer_buissons(ou, RAYON_EFFET)
			var jardin: bool = main.reparer_jardin(ou, RAYON_EFFET)
			if jardin:
				return "Ton jardin repousse !"
			return "Les buissons retrouvent leurs couleurs !" if n > 0 else "Florie répare les buissons et le jardin : vise-les !"
		"savora":
			var n := 0
			for o in main.tri.get_children():
				if "endormi" in o and o.endormi and o.global_position.distance_to(ou) < RAYON_EFFET:
					o.reveiller()
					n += 1
			var ours = main.tri.get_node_or_null("ours")
			if ours and Partie.ours_dort() and ours.global_position.distance_to(ou) < RAYON_EFFET:
				main.reveiller_ours()
				n += 1
			return "Ils se réveillent !" if n > 0 else "Savora réveille les animaux endormis : vise-les !"
		"sylvo":
			var n: int = main.reparer_arbres(ou, RAYON_EFFET)
			return "Les arbres retrouvent leurs couleurs !" if n > 0 else "Sylvo répare les arbres abîmés : vise-les !"
		"gardou":
			Partie.effets[nom] = Partie.temps + Partie.duree_en_secondes(nom)
			Partie.change.emit()
			return "Meurtue ne pourra pas casser le jardin cette nuit."
	# Les autres agiront sur les monstres et la nature quand ils seront dans le jeu.
	return "Splash !"


## La tache de la potion qui se casse : un rond de sa couleur qui grandit et s'efface.
func _tache(ou: Vector2, nom_couleur: String) -> void:
	var rgb: Array = TexteElena.donnees()["palette"][nom_couleur]
	var rond := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 32:
		pts.append(Vector2.from_angle(TAU * k / 32) * Vector2(1.0, 0.55))
	rond.polygon = pts
	rond.color = Color8(rgb[0], rgb[1], rgb[2], 170)
	rond.global_position = ou
	rond.scale = Vector2.ONE * 20.0
	main.monde.add_child(rond)
	var tw := rond.create_tween()
	tw.tween_property(rond, "scale", Vector2.ONE * RAYON_EFFET, 0.35)
	tw.tween_property(rond, "modulate:a", 0.0, 0.6)
	tw.tween_callback(rond.queue_free)


func dire(t: String, duree := 3.0) -> String:
	_message.texte = t
	var vue: Vector2 = main.get_viewport_rect().size
	_message.position = Vector2((vue.x - _message.size.x) / 2.0, vue.y - 300.0)
	_message_fin = Partie.temps + duree
	return t


# ---------------------------------------------------------------- affichage

func _noms() -> Array:
	var noms: Array = Partie.potions.keys()
	noms.sort()
	for id in Partie.NOURRITURE:
		if Partie.sac.get(id, 0) > 0:
			noms.append(id)   # la nourriture, à la fin de la rangée
	return noms


func _changer_de_potion(sens: int) -> void:
	var noms := _noms()
	if noms.is_empty():
		return
	var i := noms.find(Partie.potion_choisie)
	Partie.choisir_potion(noms[(i + sens + noms.size()) % noms.size()])


func _rafraichir() -> void:
	# Les cœurs : pleins, à moitié, vides.
	for c in _coeurs.get_children():
		c.queue_free()
	for i in int(ceil(Partie.coeurs_max)):
		var reste := Partie.coeurs - i
		var quoi := "plein" if reste >= 1.0 else ("demi" if reste >= 0.5 else "vide")
		var c := TextureRect.new()
		c.texture = load("res://assets/interface/coeur_%s.png" % quoi)
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.custom_minimum_size = Vector2(48, 40)
		_coeurs.add_child(c)
	# La rangée de potions.
	for c in _rangee.get_children():
		_rangee.remove_child(c)
		c.queue_free()
	for nom in _noms():
		var nourriture: bool = Partie.NOURRITURE.has(nom)
		var r: Dictionary = {} if nourriture else Partie.recettes[nom]
		var case := Panel.new()
		case.custom_minimum_size = Vector2(CASE, CASE + 26)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 1, 1, 0.92) if nom == Partie.potion_choisie else Color(1, 1, 1, 0.7)
		style.border_color = Color(1.0, 0.85, 0.1)
		style.set_border_width_all(5 if nom == Partie.potion_choisie else 0)
		style.set_corner_radius_all(14)
		case.add_theme_stylebox_override("panel", style)
		var f := TextureRect.new()
		f.texture = load("res://assets/" + Partie.NOURRITURE[nom]["image"]) if nourriture \
			else load("res://assets/objets/potions/%s.png" % r["categorie"])
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.position = Vector2(8, 6)
		f.size = Vector2(CASE - 16, 62)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case.add_child(f)
		var n = _texte("×%d" % (Partie.sac[nom] if nourriture else Partie.potions[nom]), ["noir"], 22.0)
		n.position = Vector2(CASE - n.size.x - 6, 46)
		case.add_child(n)
		var t = _texte(Partie.NOURRITURE[nom]["nom"] if nourriture else nom, ["orange" if nourriture else COULEUR_CATEGORIE[r["categorie"]]], 22.0)
		if t.size.x > CASE - 8:
			t.taille = 22.0 * (CASE - 8) / t.size.x
		t.position = Vector2((CASE - t.size.x) / 2.0, 80)
		case.add_child(t)
		case.mouse_filter = Control.MOUSE_FILTER_STOP
		case.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				Partie.choisir_potion(nom))
		_rangee.add_child(case)
		if nom == Partie.potion_choisie:
			_a_montrer = case
	_rangee.size = Vector2.ZERO


var _a_montrer: Control = null   ## la potion choisie : la barre va jusqu'à elle (touches 1 à 9, LB / RB)


func _montrer_la_choisie() -> void:
	if _a_montrer and is_instance_valid(_a_montrer) :
		_defile.ensure_control_visible(_a_montrer)
	_a_montrer = null


func _texte(t: String, couleurs: Array, taille: float, contour := 0.0):
	var n = TexteElena.new()
	n.couleurs = PackedStringArray(couleurs)
	n.taille = taille
	n.contour = contour
	n.texte = t
	return n
