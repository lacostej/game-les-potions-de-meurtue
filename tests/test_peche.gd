extends SceneTree
## La pêche (choix d'Elena) : Plana donne la canne quand on lui rend son chapeau ; P au bord
## de l'eau, on attend sans bouger, le poisson arrive ; four de l'étage : saumon grillé ;
## X pour manger (poisson : 1 cœur, saumon grillé : tous les cœurs).
## godot --headless --path . --script res://tests/test_peche.gd -- --godmode

var echecs := 0
var P
var main


func verifier(ok: bool, quoi: String) -> void:
	print(("OK     " if ok else "ÉCHEC  ") + quoi)
	if not ok:
		echecs += 1


func _attendre(s: float) -> void:
	await create_timer(s, true, true).timeout


func _initialize() -> void:
	P = root.get_node("Partie")
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	main = current_scene
	load("res://scripts/qui_bouge.gd").figes = true
	P.heure = 60.0
	var G = root.get_node("Godmode")
	var pe = main.peche

	# Sans canne : Plana en a une.
	G.aller_au_lac()
	await _attendre(0.1)
	verifier(pe.au_bord_de_l_eau(main.joueur.global_position), "au bord du lac")
	var t: String = pe.pecher()
	verifier(not pe.en_train and "Plana" in t, "sans canne, on ne pêche pas (« %s »)" % t)
	# Plana : chapeau ➜ canne.
	var plana = main.tri.get_node("plana")
	main.aller_a(plana.global_position + Vector2(-180, 40))
	await _attendre(0.1)
	verifier(main.echanges._bulle_canne.visible, "chez Plana : la bulle chapeau ➜ canne")
	G.donner_chapeau()
	t = main.echanges.echanger()
	verifier(pe.a_la_canne() and "canne" in t, "Plana donne sa canne à pêche (« %s »)" % t)
	verifier(plana.get_node_or_null("Sprite/Chapeau") != null, "Plana met son chapeau")

	# Loin de l'eau : pas de pêche.
	main.aller_a(Vector2(6000, 4000))
	await _attendre(0.1)
	pe.pecher()
	verifier(not pe.en_train, "loin de l'eau : pas de pêche")
	# Au bord du lac : P, on attend, le poisson arrive.
	G.aller_au_lac()
	await _attendre(0.1)
	var ev := InputEventAction.new()
	ev.action = "pecher"
	ev.pressed = true
	root.push_input(ev)
	await _attendre(0.05)
	verifier(pe.en_train and main.joueur.get_node_or_null("Canne") != null, "P : on pêche, avec la canne d'Elena")
	var canne: Sprite2D = main.joueur.get_node("Canne")
	var appat: Vector2 = pe.APPAT
	if canne.flip_h:
		appat.x = canne.texture.get_width() - appat.x
	var bout: Vector2 = canne.global_transform * (appat + canne.offset)
	verifier(pe._dans_l_eau(bout), "le bout de la ligne trempe dans l'eau (%s)" % str(bout.round()))
	await _attendre(4.5)
	verifier(not pe.en_train and P.sac.get("poisson", 0) == 1, "on attend… un poisson !")
	# Si on bouge, le poisson s'en va.
	pe.pecher()
	main.joueur.global_position += Vector2(0, 60)
	await _attendre(0.1)
	verifier(not pe.en_train and P.sac.get("poisson", 0) == 1, "si on bouge, pas de poisson")
	# A au bord de l'eau pêche aussi (tablette).
	main.agir()
	verifier(pe.en_train, "A au bord de l'eau : on pêche aussi")
	pe.attraper()

	# Manger (X) : 1 cœur pour le poisson.
	P.coeurs = 1.0
	P.choisir_potion("poisson")
	verifier(P.potion_choisie == "poisson", "le poisson est dans la rangée du bas")
	main.potions.utiliser("boire")
	verifier(P.coeurs == 2.0 and P.sac.get("poisson", 0) == 1, "X : manger le poisson, +1 cœur")
	var lance: String = main.potions.utiliser("lancer")
	verifier("X" in lance, "le poisson ne se lance pas (« %s »)" % lance)

	# Le four de l'étage : saumon grillé.
	G.aller_a_l_etage()
	await _attendre(0.1)
	verifier(main.a_l_etage and main.etage.visible, "l'étage")
	main.joueur.position = main.FOUR + Vector2(0, 60)
	main.agir()
	verifier(P.sac.get("poisson", 0) == 0 and P.sac.get("saumon_grille", 0) == 1, "A au four : un saumon grillé")
	P.coeurs = 0.5
	P.choisir_potion("saumon_grille")
	main.potions.utiliser("boire")
	verifier(P.coeurs == P.coeurs_max, "manger le saumon grillé : tous les cœurs")
	# L'escalier : on redescend, puis on remonte.
	main.descendre()
	await _attendre(1.2)
	verifier(not main.a_l_etage and main.interieur.visible and main._dans_maison, "l'escalier : on redescend")
	main.monter()
	await _attendre(1.2)
	verifier(main.a_l_etage, "… et on remonte")
	# La nourriture reste dans le sac (pas dans le coffre).
	G.donner_poissons()
	P.vider_sac_dans_coffre()
	verifier(P.sac.get("poisson", 0) == 3, "les poissons restent dans le sac")

	# S'asseoir sur un tronc ou un gros caillou (choix d'Elena) ; on se relève en bougeant.
	G.aller_au_tronc()
	await _attendre(0.1)
	var siege = main.siege_proche()
	verifier(siege != null, "un tronc tout près")
	main.agir()
	await _attendre(0.1)
	verifier(main.joueur.assis_sur == siege and main.joueur.sprite.texture.resource_path.ends_with("_assis.png"), "A : on s'assoit dessus (dessin assis d'Elena)")
	Input.action_press("droite")
	await _attendre(0.2)
	Input.action_release("droite")
	verifier(main.joueur.assis_sur == null, "en bougeant, on se relève")
	var cailloux: Array = main.tri.get_children().filter(func(o): return o.get_node_or_null("Sprite") and o.get_node("Sprite").texture and o.get_node("Sprite").texture.resource_path.ends_with("rocher.png"))
	verifier(cailloux.size() >= 8, "des gros cailloux pour s'asseoir (%d)" % cailloux.size())
	main.aller_a(cailloux[0].global_position + Vector2(0, 120))
	await _attendre(0.1)
	main.agir()
	verifier(main.joueur.assis_sur == cailloux[0], "on s'assoit sur un gros caillou")
	main.aller_a(Vector2(6000, 4000))
	verifier(main.joueur.assis_sur == null, "aller ailleurs : on n'est plus assis")

	# Plouf : un chemin de nénuphars sur le lac ; on marche dessus ; Goutu peut être battu.
	var goutu = main.tri.get_node("goutu_debout")
	verifier("plouf" in goutu.frapper(1, main.joueur.global_position), "sans plouf, Goutu ne se tape pas")
	G.aller_au_lac()
	await _attendre(0.1)
	var depart: Vector2 = main.joueur.global_position
	var msg: String = main.potions._effet_lance_monde("plouf", depart + Vector2(-400, 0))
	verifier(P.nenuphars.size() == 1 and main._nenuphars.get_child_count() >= 3, "plouf : un chemin de nénuphars (« %s »)" % msg)
	verifier("plouf" in P.pouvoirs, "maintenant on peut battre Goutu")
	Input.action_press("gauche")
	await _attendre(1.5)
	Input.action_release("gauche")
	var p_eau: Vector2 = main.joueur.global_position
	verifier(main.peche._dans_l_eau(p_eau) and depart.x - p_eau.x > 250.0, "on marche sur les nénuphars, sur l'eau (%s)" % str(p_eau.round()))
	Input.action_press("haut")
	await _attendre(0.8)
	Input.action_release("haut")
	await process_frame
	var n0: Array = P.nenuphars[0]
	var ecart: float = Geometry2D.get_closest_point_to_segment(main.joueur.global_position, Vector2(n0[0], n0[1]), Vector2(n0[2], n0[3])).distance_to(main.joueur.global_position)
	verifier(ecart < main.LARGEUR_CHEMIN + 30.0, "on ne quitte pas le chemin dans l'eau (à %d du chemin)" % ecart)
	goutu.global_position = main.joueur.global_position + Vector2(800, 0)
	goutu.vie = 1
	goutu.frapper(1, main.joueur.global_position)
	verifier(not goutu.visible, "avec plouf, Goutu peut être battu")
	verifier(P.vers_dictionnaire()["nenuphars"].size() == 1, "les nénuphars sont sauvegardés")
	root.get_node("Godmode").monstres_reviennent()

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
