extends Node
## Le mode test (autoload « Godmode »).
##
## Il n'existe que :
##  - dans la version Web, si l'adresse contient ?godmode=true ;
##  - quand on lance le jeu depuis l'éditeur Godot (version « debug ») ;
##  - ou avec l'argument de ligne de commande : godot -- --godmode
##
## Quand il est actif : F1 ouvre le menu de test, et les codes de triche
## d'Elena marchent (taper les lettres pendant le jeu).
## Le menu ne fait que modifier l'état de la partie (autoload « Partie »)
## ou appeler la scène en cours (scripts/main.gd).

const CODES := {
	"POTIONS": "tout_donner",     # toutes les pages + 5 de chaque ingrédient
	"VOLE": "basculer_traverser",  # traverser les murs et l'eau
	"NUIT": "mettre_nuit",
	"JOUR": "mettre_jour",
	"COEUR": "coeurs_pleins",
}

var actif := false
var traverser := false    ## le joueur passe à travers tout
var invincible := false   ## on ne perd pas de cœurs
var vue_de_loin := false  ## la caméra dézoome pour voir une grande partie du monde

var _calque: CanvasLayer
var _menu: PanelContainer
var _etat: Label
var _tape := ""
var _colonne: VBoxContainer
var _lieux_ajoutes := false
var _masque_joueur := -1


func _ready() -> void:
	actif = demande()
	if actif:
		print("Mode test actif : F1 pour le menu.")
		_creer_menu()
		Partie.change.connect(_rafraichir)
		if scene_demandee() == "table":
			_ouvrir_table_au_demarrage.call_deferred()


## Le mode test est-il demandé ?
static func demande() -> bool:
	if "--godmode" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web"):
		var recherche = JavaScriptBridge.eval("window.location.search", true)
		return recherche != null and "godmode=true" in String(recherche)
	return OS.is_debug_build()


func _process(_delta: float) -> void:
	if actif and _menu.visible:
		_rafraichir()


func _unhandled_input(event: InputEvent) -> void:
	if not actif or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1:
		_menu.visible = not _menu.visible
		_ajouter_lieux()
		_rafraichir()
		get_viewport().set_input_as_handled()
		return
	# Codes de triche : on garde les dernières lettres tapées.
	var lettre := OS.get_keycode_string(event.keycode)
	if lettre.length() == 1:
		_tape = (_tape + lettre).right(12)
		for code in CODES:
			if _tape.ends_with(code):
				_tape = ""
				call(CODES[code])
				print("Code de triche : " + code)


# ---------------------------------------------------------------- commandes

func tout_donner() -> void:
	toutes_les_pages()
	ingredients_de_chaque(5)


func toutes_les_pages() -> void:
	for nom in Partie.recettes:
		Partie.donner_page(nom)


func pages_du_debut() -> void:
	Partie.pages.clear()
	for p in ["tapou", "pikou"]:
		Partie.pages.append(p)
	Partie.change.emit()


func ingredients_de_chaque(nombre: int) -> void:
	for id in Partie.noms_ingredients:
		Partie.ajouter_ingredient(id, nombre)


func ingredients_du_debut() -> void:
	for nom in ["tapou", "pikou"]:
		for id in Partie.recettes[nom]["ingredients"]:
			Partie.ajouter_ingredient(id, 2)


func vider_sac_et_coffre() -> void:
	Partie.sac.clear()
	Partie.coffre.clear()
	Partie.potions.clear()
	Partie.change.emit()


func coeurs_pleins() -> void:
	Partie.coeurs = Partie.coeurs_max
	Partie.change.emit()


func demi_coeur() -> void:
	Partie.coeurs = 0.5
	Partie.change.emit()


func mettre_jour() -> void:
	Partie.heure = 0.0   # le matin, en plein jour
	Partie.change.emit()


func mettre_nuit() -> void:
	Partie.heure = Partie.DUREE_JOUR   # le début de la nuit (déjà sombre)
	Partie.change.emit()


func basculer_temps_rapide() -> void:
	Partie.vitesse_temps = 1.0 if Partie.vitesse_temps > 1.0 else 30.0
	Partie.change.emit()


func basculer_traverser() -> void:
	traverser = not traverser
	var j = _joueur()
	if j:
		if traverser:
			_masque_joueur = j.collision_mask
			j.collision_mask = 0
		elif _masque_joueur >= 0:
			j.collision_mask = _masque_joueur
	_rafraichir()


func basculer_invincible() -> void:
	invincible = not invincible
	_rafraichir()


func basculer_vue_de_loin() -> void:
	vue_de_loin = not vue_de_loin
	var j = _joueur()
	if j:
		j.camera.zoom = Vector2(0.3, 0.3) if vue_de_loin else Vector2.ONE
	_rafraichir()


func aller_dans_la_maison() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("_entrer_maison"):
		scene._entrer_maison()


func aller_dehors() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("_sortir_maison"):
		scene._sortir_maison()


func decouvrir_la_carte() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("decouvrir_tout"):
		scene.decouvrir_tout()


func basculer_carte() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("basculer_carte"):
		scene.basculer_carte()


## L'éditeur de carte : peindre les sols case par case sur la carte (scripts/carte_peinte.gd).
func peindre_la_carte() -> void:
	var scene := get_tree().current_scene
	if scene and "carte_peinte" in scene and scene.carte_peinte:
		_menu.visible = false
		scene.carte_peinte.ouvrir_editeur()


## Oublier la carte peinte et revenir à celle de data/monde.json.
## Télécharge la carte peinte (carte_peinte.json) pour l'envoyer à Claude (demandé par Elena).
func envoyer_la_carte() -> void:
	var scene := get_tree().current_scene
	if scene and "carte_peinte" in scene and scene.carte_peinte:
		scene.carte_peinte.exporter()


func carte_d_origine() -> void:
	var scene := get_tree().current_scene
	if scene and "carte_peinte" in scene and scene.carte_peinte:
		scene.carte_peinte.carte_d_origine()


## Mode test : l'écran de la table (fabriquer les potions), par-dessus le jeu.
## Aussi avec ?godmode=true&scene=table dans l'adresse, ou -- --godmode --scene=table.
func ouvrir_table() -> void:
	_menu.visible = false
	var scene := get_tree().current_scene
	if scene and scene.has_method("ouvrir_table"):
		scene.ouvrir_table()
	else:
		get_tree().root.add_child(load("res://scripts/ecran_table.gd").new())


func _ouvrir_table_au_demarrage() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	ouvrir_table()


func basculer_tactile() -> void:
	var t := get_tree().current_scene.get_node_or_null("CommandesTactiles")
	if t:
		t.visible = not t.visible


func mettre_pause() -> void:
	_menu.visible = false
	if get_tree().current_scene.has_method("mettre_en_pause"):
		get_tree().current_scene.mettre_en_pause()


func plein_ecran() -> void:
	if get_tree().current_scene.has_method("basculer_plein_ecran"):
		get_tree().current_scene.basculer_plein_ecran()


func donner_potions() -> void:
	for nom in Partie.recettes:
		Partie.ajouter_potion(nom, 3)


func finir_effets() -> void:
	Partie.effets.clear()
	Partie.change.emit()


func montrer_credits() -> void:
	_menu.visible = false
	get_tree().root.add_child(load("res://scripts/ecran_credits.gd").new())


func tout_repousse() -> void:
	var im = get_tree().current_scene.get("ingredients_monde")
	if im:
		im.tout_faire_repousser()


func donner_tapou() -> void:
	for id in Partie.recettes["tapou"]["ingredients"]:
		Partie.ajouter_ingredient(id, 2)


static func scene_demandee() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			return a.substr(8)
	if OS.has_feature("web"):
		var recherche = JavaScriptBridge.eval("window.location.search", true)
		if recherche != null:
			for morceau in String(recherche).trim_prefix("?").split("&"):
				if morceau.begins_with("scene="):
					return morceau.substr(6)
	return ""


## Mode test : une page qui montre les lettres d'Elena (scripts/texte_elena.gd).
var _essai_lettres: CanvasLayer

func basculer_essai_lettres() -> void:
	if _essai_lettres:
		_essai_lettres.queue_free()
		_essai_lettres = null
		return
	var TexteElena := load("res://scripts/texte_elena.gd")
	_essai_lettres = CanvasLayer.new()
	_essai_lettres.layer = 15
	add_child(_essai_lettres)
	var fond := ColorRect.new()
	fond.color = Color(0.95, 0.94, 0.9)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_essai_lettres.add_child(fond)
	var essais := [
		["LIVRE DE POTIONS", ["vert", "rose", "bleu", "jaune", "rouge", "violet", "orange", "vert_fonce"], 70.0, 5.0],
		["Livre de potions", ["bleu_nuit"], 60.0, 0.0],
		["ABCDEFGHIJKLMNOPQRSTUVWXYZ", ["vert"], 40.0, 0.0],
		["abcdefghijklmnopqrstuvwxyz 0123456789", ["bleu"], 40.0, 0.0],
		["é è ê ë à â ù ô î ï ç É À Ç ! ? : . , ' - + × ÷ %", ["violet"], 40.0, 0.0],
		["Il fait nuit ! Encore 9 min.", ["noir"], 40.0, 0.0],
		["Forêt  Pré  Désert  Lac", ["vert", "rose", "bleu", "orange"], 50.0, 4.0],
	]
	var y := 120.0
	for e in essais:
		var t = TexteElena.new()
		t.couleurs = PackedStringArray(e[1])
		t.taille = e[2]
		t.contour = e[3]
		t.texte = e[0]
		t.position = Vector2(60, y)
		_essai_lettres.add_child(t)
		y += t.size.y + 10.0
	var t2 = TexteElena.new()
	t2.couleurs = PackedStringArray(["vert_fonce"])
	t2.taille = 34.0
	t2.largeur_max = 760.0
	t2.texte = "Lancer : fait apparaître un chemin de nénuphars sur l'eau. Il reste pour toujours !"
	t2.position = Vector2(1080, 120)
	_essai_lettres.add_child(t2)


## Les monstres, Meurtue et les animaux s'arrêtent (ou repartent) : scripts/qui_bouge.gd.
func basculer_personnages() -> void:
	var qb = load("res://scripts/qui_bouge.gd")
	qb.figes = not qb.figes


## Se mettre près de Goutu pour le voir se promener et poursuivre.
func aller_voir_goutu() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene and scene.tri:
		var g = scene.tri.get_node_or_null("goutu_debout")
		if g:
			scene.aller_a(g.global_position + Vector2(-700, 0))


## La fin du jeu (choix d'Elena : battre Meurtue = fini) ; le vrai combat dans l'arène viendra plus tard.
func battre_meurtue() -> void:
	_menu.visible = false
	var scene := get_tree().current_scene
	if scene == null or not ("arene" in scene) or scene.arene == null:
		return
	if Partie.potions.is_empty():
		donner_potions()   # il faut des potions pour le combat
	scene.arene.entrer()


## Un monstre vole une page dans la maison (comme la nuit quand on n'y est pas).
func monstre_vole_page() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("voler_la_nuit"):
		var t: String = scene.voler_la_nuit()
		if scene.potions:
			scene.potions.dire(t if t != "" else "Il n'y a pas de page à voler (tapou et pikou sont protégées).")
			scene._vol_a_dire = ""


## Battre le monstre le plus proche (comme s'il n'avait plus de cœurs).
func monstre_ko() -> void:
	var scene := get_tree().current_scene
	if scene == null or not ("tri" in scene) or scene.tri == null:
		return
	var meilleur = null
	for o in scene.tri.get_children():
		if "genre" in o and o.genre == "monstre" and o.visible:
			if meilleur == null or o.global_position.distance_to(scene.joueur.global_position) \
					< meilleur.global_position.distance_to(scene.joueur.global_position):
				meilleur = o
	if meilleur:
		meilleur.battre()


## Près de l'ours, pour essayer la caresse (B).
func aller_voir_ours() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene and scene.tri and scene.tri.get_node_or_null("ours"):
		scene.aller_a(scene.tri.get_node("ours").global_position + Vector2(-220, 0))


## L'ours a de nouveau du miel tout de suite.
func miel_ours() -> void:
	Partie.miel_ours_donnes = 0
	Partie.miel_ours_jour = Partie.jours
	Partie.change.emit()


## Les arbres autour du joueur deviennent gris, comme si Meurtue était passé.
func abimer_arbres_ici() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("abimer_arbre"):
		for o in scene.tri.get_children():
			if scene.est_un_arbre(o) and o.global_position.distance_to(scene.joueur.global_position) < 700.0:
				scene.abimer_arbre(o)


func betise_mailliau() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("abimer"):
		for o in scene.tri.get_children():
			if o.global_position.distance_to(scene.joueur.global_position) < 700.0:
				if scene.est_un_arbre(o):
					scene.abimer(o, "sucre")
				elif scene.est_un_arbuste(o):
					scene.abimer(o, "barbe")


func betise_scorpio() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene and scene.tri:
		for o in scene.tri.get_children():
			if "genre" in o and o.genre in ["oiseau", "hibou", "escargot"]:
				o.endormir()


func donner_baies() -> void:
	Partie.ajouter_ingredient("baie", 10)


func donner_canne() -> void:
	if not "canne" in Partie.pouvoirs:
		Partie.pouvoirs.append("canne")
	Partie.change.emit()


func donner_poissons() -> void:
	Partie.ajouter_ingredient("poisson", 3)


## Au bord du lac, côté droit (là où on peut pêcher).
func aller_au_lac() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("aller_a"):
		_menu.visible = false
		scene.aller_a(Vector2(5376 + 1190 + 120, 7813))


## Lance plouf vers l'eau la plus proche (un chemin de nénuphars).
func plouf_ici() -> void:
	var scene := get_tree().current_scene
	if scene and "peche" in scene and scene.peche:
		_menu.visible = false
		var p: Vector2 = scene.joueur.global_position
		scene.potions.dire(scene.potions._effet_lance_monde("plouf", scene.peche.point_dans_l_eau(p)))


## Près d'un tronc d'arbre (pour s'asseoir, A).
func aller_au_tronc() -> void:
	var scene := get_tree().current_scene
	if scene == null or not ("tri" in scene):
		return
	for o in scene.tri.get_children():
		var s := o.get_node_or_null("Sprite") as Sprite2D
		if s and s.texture and s.texture.resource_path.ends_with("tronc.png"):
			_menu.visible = false
			scene.aller_a(o.global_position + Vector2(0, 120))
			return


func aller_a_l_etage() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("_mettre_a_l_etage"):
		_menu.visible = false
		if not scene._dans_maison:
			scene._mettre_dans_maison()
		scene._mettre_a_l_etage()


func donner_chapeau() -> void:
	Partie.chapeaux += 1
	Partie.change.emit()


## Devant le mur de briques qui cache le coffre au chapeau (avec une potion kasso).
func aller_au_tresor() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene:
		_menu.visible = false
		for o in scene.tri.get_children():
			if o.has_meta("tresor"):
				Partie.ajouter_potion("kasso")
				scene.aller_a(o.global_position + Vector2(0, 380))
				scene.joueur.regard = Vector2.UP
				return


## Bavardo : on comprend les animaux (ou plus, pour réessayer).
func basculer_bavardo() -> void:
	if "bavardo" in Partie.pouvoirs:
		Partie.pouvoirs.erase("bavardo")
	else:
		Partie.pouvoirs.append("bavardo")
	Partie.change.emit()


func aller_voir_oiseau() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene and scene.tri.get_node_or_null("oiseau"):
		_menu.visible = false
		var o = scene.tri.get_node("oiseau")
		scene.aller_a(o.global_position + Vector2(-180, 40))


func aller_voir_noi() -> void:
	var scene := get_tree().current_scene
	if scene and "tri" in scene and scene.tri.get_node_or_null("noi"):
		_menu.visible = false
		scene.aller_a(scene.tri.get_node("noi").global_position + Vector2(-180, 40))


func betise_ours() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("endormir_ours"):
		scene.endormir_ours()


func betise_jardin() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("casser_jardin"):
		scene.casser_jardin()


func betise_caibu() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("poser_rocher"):
		var j = scene.joueur
		scene.poser_rocher(scene.sur_le_chemin_de_terre(j.global_position + (j.regard if j.regard != Vector2.ZERO else Vector2.RIGHT) * 230.0))


## Tout réparer : arbres, buissons, animaux, jardin, rochers de Caibu.
func tout_reparer() -> void:
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method("reparer_arbres"):
		return
	scene.reparer_arbres(scene.joueur.global_position, 1.0e9)
	scene.reparer_buissons(scene.joueur.global_position, 1.0e9)
	for o in scene.tri.get_children():
		if "endormi" in o and o.endormi:
			o.reveiller()
		elif o.has_meta("caibu"):
			scene.casser_rocher_caibu(o)
	Partie.jardin_casse = false
	Partie.ours_dort_jusqua = -1
	scene._creer_jardin_casse()
	Partie.change.emit()


func reparer_tous_les_arbres() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("reparer_arbres"):
		scene.reparer_arbres(scene.joueur.global_position, 1.0e9)


## Les monstres battus reviennent tout de suite.
func monstres_reviennent() -> void:
	Partie.monstres_absents.clear()
	Partie.change.emit()


func nouvelle_partie() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("nouvelle_partie"):
		scene.nouvelle_partie()   # efface aussi la sauvegarde et refait le monde
	else:
		Partie.nouvelle_partie()


func _joueur():
	var scene := get_tree().current_scene
	if scene and "joueur" in scene:
		return scene.joueur
	return null


# ---------------------------------------------------------------- menu

func _creer_menu() -> void:
	_calque = CanvasLayer.new()
	_calque.layer = 20
	add_child(_calque)
	_menu = PanelContainer.new()
	_menu.visible = false
	_menu.position = Vector2(20, 110)
	_calque.add_child(_menu)
	var colonne := VBoxContainer.new()
	_colonne = colonne
	_menu.add_child(colonne)

	var titre := Label.new()
	titre.text = "Mode test (F1 pour fermer)"
	colonne.add_child(titre)
	_etat = Label.new()
	colonne.add_child(_etat)

	for ligne in [
		["Livre", [["Toutes les pages", toutes_les_pages], ["Pages du début", pages_du_debut]]],
		["Ingrédients", [["+5 de chaque", ingredients_de_chaque.bind(5)],
			["Ceux du début", ingredients_du_debut], ["Tout vider", vider_sac_et_coffre]]],
		["Cœurs", [["Pleins", coeurs_pleins], ["½ cœur", demi_coeur], ["Invincible", basculer_invincible]]],
		["Temps", [["Jour", mettre_jour], ["Nuit", mettre_nuit], ["×30", basculer_temps_rapide]]],
		["Aller", [["Dans la maison", aller_dans_la_maison], ["Dehors", aller_dehors], ["Carte (M)", basculer_carte]]],
		["Carte", [["Peindre la carte", peindre_la_carte], ["Carte d'origine", carte_d_origine], ["Envoyer la carte peinte à Claude", envoyer_la_carte], ["Découvrir toute la carte", decouvrir_la_carte]]],
		["Joueur", [["Traverser tout", basculer_traverser], ["Vue de loin", basculer_vue_de_loin]]],
		["Partie", [["Nouvelle partie", nouvelle_partie]]],
		["Personnages", [["Arrêter / faire bouger", basculer_personnages], ["Aller voir Goutu", aller_voir_goutu],
			["Battre le monstre le plus proche", monstre_ko], ["Les monstres reviennent", monstres_reviennent],
			["Un monstre vole une page", monstre_vole_page], ["Battre Meurtue", battre_meurtue],
			["Aller voir l'ours", aller_voir_ours], ["L'ours a du miel", miel_ours],
			["Meurtue abîme les arbres ici", abimer_arbres_ici], ["Réparer tous les arbres", reparer_tous_les_arbres]]],
		["Pêche", [["La canne à pêche", donner_canne], ["Aller au bord du lac", aller_au_lac], ["3 poissons", donner_poissons], ["Monter à l'étage", aller_a_l_etage], ["Aller près d'un tronc", aller_au_tronc], ["Plouf vers l'eau", plouf_ici]]],
		["Échanges", [["10 baies", donner_baies], ["Un chapeau", donner_chapeau], ["Aller voir Noï", aller_voir_noi], ["Aller voir l'oiseau", aller_voir_oiseau], ["Bavardo (oui / non)", basculer_bavardo], ["Aller au mur du coffre caché", aller_au_tresor]]],
		["Bêtises", [["Mailliau : sucre d'orge et barbe à papa ici", betise_mailliau], ["Scorpio endort les animaux", betise_scorpio], ["Scorpio endort l'ours", betise_ours],
			["Meurtue casse le jardin", betise_jardin], ["Caibu : un rocher sur le chemin", betise_caibu], ["Tout réparer", tout_reparer]]],
		["Table", [["Écran de la table", ouvrir_table], ["Ingrédients de tapou", donner_tapou], ["Tout repousse", tout_repousse]]],
		["Potions", [["3 de chaque potion", donner_potions], ["Plus d'effets", finir_effets], ["Crédits", montrer_credits]]],
		["Commandes", [["Joystick et boutons X Y A B", basculer_tactile], ["Pause", mettre_pause], ["Plein écran", plein_ecran]]],
		["Lettres", [["Essai des lettres d'Elena", basculer_essai_lettres]]],
	]:
		var rang := HBoxContainer.new()
		var nom := Label.new()
		nom.text = ligne[0]
		nom.custom_minimum_size.x = 130
		rang.add_child(nom)
		for b in ligne[1]:
			var bouton := Button.new()
			bouton.text = b[0]
			bouton.focus_mode = Control.FOCUS_NONE
			bouton.pressed.connect(b[1])
			rang.add_child(bouton)
		colonne.add_child(rang)


## Les lieux du monde (data/monde.json) : un bouton par lieu pour s'y rendre.
func _ajouter_lieux() -> void:
	var scene := get_tree().current_scene
	if _lieux_ajoutes or scene == null or not ("donnees" in scene) or not scene.donnees.has("lieux"):
		return
	_lieux_ajoutes = true
	var grille := GridContainer.new()
	grille.columns = 5
	for nom in scene.donnees["lieux"]:
		var bouton := Button.new()
		bouton.text = nom
		bouton.focus_mode = Control.FOCUS_NONE
		bouton.pressed.connect(func() -> void: get_tree().current_scene.aller_au_lieu(nom))
		grille.add_child(bouton)
	var titre := Label.new()
	titre.text = "Lieux"
	_colonne.add_child(titre)
	_colonne.add_child(grille)


func _rafraichir() -> void:
	if not actif or not _menu.visible:
		return
	var minutes := int(Partie.heure / 60.0)
	_etat.text = "Cœurs %.1f/%.0f   Points %d   %s (minute %d)%s\nPages %d/%d   Ingrédients %d   Potions %d\nTraverser %s   Invincible %s   Vue de loin %s" % [
		Partie.coeurs, Partie.coeurs_max, Partie.points,
		"Nuit" if Partie.est_la_nuit() else "Jour", minutes,
		"  (×%d)" % Partie.vitesse_temps if Partie.vitesse_temps > 1.0 else "",
		Partie.pages.size(), Partie.recettes.size(),
		_total(Partie.sac) + _total(Partie.coffre), _total(Partie.potions),
		_oui(traverser), _oui(invincible), _oui(vue_de_loin)]


func _total(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += d[k]
	return n


func _oui(v: bool) -> String:
	return "oui" if v else "non"
