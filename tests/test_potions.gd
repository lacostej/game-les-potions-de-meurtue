extends SceneTree
## Test automatique : choisir, boire et lancer les potions ; la page des crédits.
##   godot --headless --path . --script res://tests/test_potions.gd

var echecs := 0
var main
var P


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_tester.call_deferred()


func _tester() -> void:
	await process_frame
	P = root.get_node("Partie")
	P.nouvelle_partie()
	var pot = main.potions
	verifier(pot.utiliser("boire").begins_with("Tu n'as pas"), "sans potion : « Tu n'as pas de potion »")
	P.ajouter_potion("viau", 2)
	P.ajouter_potion("zoum")
	P.ajouter_potion("kasso")
	await process_frame
	verifier(P.potion_choisie == "viau" and pot._rangee.get_child_count() == 3, "la rangée montre 3 potions, viau choisie")
	P.coeurs = 1.0
	pot.utiliser("boire")
	verifier(P.coeurs == 3.0 and P.potions["viau"] == 1, "boire viau : +2 cœurs, une fiole en moins")
	P.choisir_potion("kasso")
	verifier(pot.utiliser("boire").contains("bouton Y"), "kasso se lance : le message dit d'appuyer sur Y")
	P.choisir_potion("zoum")
	pot.utiliser("boire")
	await process_frame
	verifier(main.joueur.vitesse_bonus == 2.0, "boire zoum : 2 fois plus vite")
	P.temps += 61.0
	await process_frame
	verifier(main.joueur.vitesse_bonus == 1.0, "après 1 min, zoum s'arrête")
	verifier(not P.potions.has("zoum"), "plus de zoum dans la rangée")
	# Lancer kasso sur le mur.
	var mur: Node2D = null
	for o in main.tri.get_children():
		if o.name == "mur":
			mur = o
	var cle: String = main.cle_objet(mur)
	main.joueur.global_position = mur.global_position + Vector2(-400, 40)
	main.joueur.regard = Vector2.RIGHT
	P.choisir_potion("kasso")
	pot.utiliser("lancer")
	await create_timer(1.0).timeout
	verifier(not is_instance_valid(mur) and cle in P.obstacles_casses, "lancer kasso sur le mur : il est cassé")
	# Les potions qui durent jusqu'au matin, tictac, lumio.
	P.ajouter_potion("lumio")
	P.ajouter_potion("tictac")
	P.heure = P.DUREE_JOUR + 100.0
	P.choisir_potion("lumio")
	pot.utiliser("boire")
	await process_frame
	await process_frame
	verifier(pot.lumiere.enabled and absf(P.effets["lumio"] - P.temps - (P.DUREE_NUIT - 100.0)) < 1.0, "lumio : de la lumière jusqu'au matin")
	main.joueur.global_position = Vector2(2000, 2000)
	P.choisir_potion("tictac")
	pot.utiliser("boire")
	var maison := Vector2(main.donnees["depart"][0], main.donnees["depart"][1])
	verifier(main.joueur.global_position.distance_to(maison) < 5.0, "tictac : retour à la maison")
	# Choisir avec les touches 1 à 9.
	P.ajouter_potion("bouclo")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_1
	ev.pressed = true
	pot._unhandled_input(ev)
	verifier(P.potion_choisie == pot._noms()[0], "la touche 1 choisit la première potion")
	P.choisir_potion("bouclo")
	pot.utiliser("boire")
	P.perdre_coeur(1.0)
	verifier(P.coeurs == 3.0, "bouclo : on ne perd pas de cœur")
	# Les crédits, depuis la pause.
	main.mettre_en_pause()
	await process_frame
	var pause = main.get_node("EcranPause")
	pause.add_child(load("res://scripts/ecran_credits.gd").new())
	await process_frame
	verifier(pause.get_node_or_null("EcranCredits") != null, "la page des crédits s'ouvre depuis la pause")
	var c = pause.get_node("EcranCredits")
	var textes := []
	for n in c._cadre.get_children():
		if "texte" in n:
			textes.append(n.texte)
	verifier("Elena" in textes and "Claude" in textes and "Godot Engine" in textes and ("Anthropic, grâce au dur labeur de l'humanité pendant des milliers d'années." in textes), "les crédits disent Elena, Pappa, Claude et Anthropic")
	verifier(c._cadre.get_children().all(func(n): return not ("inconnus" in n) or n.inconnus == ""), "toutes les lettres des crédits existent")
	# Toutes les potions (Elena : bavardo et bouclo sortaient de l'écran, à gauche) :
	# une barre fait défiler la rangée (choix d'Elena), et la potion choisie est toujours visible.
	paused = false   # les crédits ont mis le jeu en pause
	for nom in P.recettes:
		P.ajouter_potion(nom)
	P.sac["poisson"] = 2
	P.change.emit()
	for i in 3:
		await process_frame
	var vue := Rect2(Vector2.ZERO, main.get_viewport_rect().size)
	verifier(pot._rangee.get_child_count() == P.recettes.size() + 1 and vue.encloses(pot._defile.get_global_rect())
		and pot._defile.get_h_scroll_bar().visible, "toutes les potions : la rangée tient dans l'écran, avec la barre pour défiler")
	for nom in ["bavardo", "zoum", "bouclo"]:
		P.choisir_potion(nom)
		for i in 3:
			await process_frame
		var case: Control = pot._rangee.get_child(pot._noms().find(nom))
		verifier(pot._defile.get_global_rect().encloses(case.get_global_rect()), "on voit %s quand on la choisit" % nom)
	var barre: HScrollBar = pot._defile.get_h_scroll_bar()
	barre.value = barre.min_value
	await process_frame
	verifier(pot._defile.get_global_rect().encloses(pot._rangee.get_child(0).get_global_rect()), "la barre tout à gauche : on voit la 1re potion")
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
