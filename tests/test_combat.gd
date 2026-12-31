extends SceneTree
## Test automatique du combat (scripts/qui_bouge.gd, scripts/main.gd, scripts/potions.gd) :
##   godot --headless --path . --script res://tests/test_combat.gd -- --godmode
## Vérifie : B tape un monstre tout près (un cœur, deux avec tapou) ; sans cœurs il est battu
## (points, un ingrédient de monstre) ; une potion de mort le bat tout de suite ;
## battu, il revient la nuit suivante ; Goutu ne se tape pas sans plouf ; A ne tape pas (il ramasse).

var main
var P
var QB
var echecs := 0


func _initialize() -> void:
	P = root.get_node("Partie")
	P.nouvelle_partie()
	QB = load("res://scripts/qui_bouge.gd")
	QB.figes = true   # les monstres ne bougent pas pendant le test
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_tester.call_deferred()


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _attendre(secondes: float) -> void:
	await create_timer(secondes, true, true).timeout


## Un coup : le bouton B, comme le joueur (en attendant entre deux coups).
func _taper(action := "retour") -> void:
	main._dernier_coup = -10.0
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	await _attendre(0.05)
	ev = InputEventAction.new()
	ev.action = action
	ev.pressed = false
	root.push_input(ev)
	await _attendre(0.02)


func _tester() -> void:
	await physics_frame
	var c = main.tri.get_node("caspied_debout")
	P.heure = 60.0
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _attendre(0.1)
	verifier(main.monstre_a_portee() == c, "Caspied est à portée de coup")

	await _taper()
	verifier(c.vie == QB.VIE - 1, "B : Caspied perd un cœur (%d)" % c.vie)
	# A ne tape pas : il sert à ramasser.
	main._dernier_coup = -10.0
	main.agir()
	verifier(c.vie == QB.VIE - 1, "A ne tape pas (il ramasse)")
	verifier(c.get_node("Coeurs").visible, "ses cœurs s'affichent au-dessus de lui")
	main.aller_a(c.global_position + Vector2(-180, 0))   # il a reculé
	await _taper()
	verifier(c.vie == 1 and c.visible, "deux coups : il lui reste un cœur")
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _taper()
	await _attendre(0.1)
	verifier(not c.visible, "trois coups : plus de cœurs, Caspied est battu")
	verifier(P.monstres_battus.get("caspied", 0) == 1 and P.points == QB.POINTS, "on gagne des points (%d)" % P.points)
	var butin := 0
	for id in QB.BUTIN:
		butin += P.sac.get(id, 0)
	verifier(butin == 1, "il laisse un ingrédient de monstre")
	verifier("sylvo" in P.pages and c.derniere_page == "sylvo", "Caspied donne la page de sylvo")
	verifier(c.forme.disabled, "battu, il ne bloque plus")
	verifier(main.monstre_a_portee() == null, "battu, on ne peut plus le taper")

	# Une potion de mort sur un monstre : battu tout de suite, même avec tous ses cœurs.
	var m = main.tri.get_node("mailliau_debout")
	var msg: String = main.potions._effet_lance("pikou", m.global_position)
	await _attendre(0.1)
	verifier("Bravo" in msg and not m.visible, "potion de mort sur Mailliau : battu tout de suite (« %s »)" % msg)
	verifier(m.derniere_page != "" and m.derniere_page in P.pages and "page" in msg, "Mailliau donne une autre page (%s)" % m.derniere_page)
	# Goutu : pas sans plouf, même avec une potion de mort.
	var g = main.tri.get_node("goutu_debout")
	msg = main.potions._effet_lance("pikou", g.global_position)
	verifier(g.visible and "plouf" in msg, "potion de mort sur Goutu : il faut plouf (« %s »)" % msg)

	# Encore le jour : il n'est pas revenu.
	await _attendre(0.1)
	verifier(not c.visible, "le jour, Caspied battu n'est pas encore revenu")
	# La nuit suivante (comme avec le code NUIT : on change juste l'heure), il revient.
	P.heure = P.DUREE_JOUR + 1.0
	await _attendre(0.1)
	verifier(c.visible and c.vie == QB.VIE and c.global_position.distance_to(c.maison) < 1.0, "la nuit suivante, Caspied revient chez lui, cœurs pleins")

	# Avec tapou, un coup enlève deux cœurs.
	P.effets["tapou"] = P.temps + 60.0
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _taper()
	verifier(c.vie == QB.VIE - 2, "avec tapou, un coup enlève deux cœurs (%d)" % c.vie)
	P.effets.clear()

	# Goutu : il faut plouf.
	main.aller_a(g.global_position + Vector2(-180, 0))
	await _taper()
	verifier(g.vie == QB.VIE, "Goutu ne se tape pas sans la potion plouf")

	# Loin des monstres, A ramasse comme avant.
	main.aller_a(Vector2(10483, 4800))
	await _attendre(0.1)
	verifier(main.monstre_a_portee() == null, "loin des monstres, B ne tape personne")

	# L'ours : Y lui fait une caresse ; B lui demande du miel (deux fois par jour).
	var ours = main.tri.get_node("ours")
	main.aller_a(ours.global_position + Vector2(-220, 0))
	await _attendre(0.1)
	var miel: int = P.sac.get("miel", 0)
	await _taper("lancer")
	verifier(P.sac.get("miel", 0) == miel, "Y près de l'ours : une caresse, pas de miel")
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours_content.png"), "la caresse le rend content")
	await _taper()
	verifier(P.sac.get("miel", 0) == miel + 1, "B près de l'ours : on demande du miel, il en donne")
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours_content.png"), "l'ours est content (dessin d'Elena)")
	verifier(main.joueur.sprite.texture.resource_path.get_file().ends_with("_caresse.png"), "le joueur caresse l'ours (dessin d'Elena)")
	P.vitesse_temps = 0.2   # même si le temps du jeu va lentement…
	await _attendre(3.0)
	P.vitesse_temps = 1.0
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours_assis.png"), "… puis il s'assoit un moment")
	await _attendre(2.5)
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours.png"), "… et il se lève : on est tout près")
	main.aller_a(ours.global_position + Vector2(-900, 0))
	await _attendre(0.1)
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours_assis.png"), "quand on s'en va, il est assis")
	main.aller_a(ours.global_position + Vector2(-220, 0))
	await _attendre(0.1)
	await _taper()
	verifier(P.sac.get("miel", 0) == miel + 2, "une deuxième fois")
	await _taper()
	verifier(P.sac.get("miel", 0) == miel + 2, "pas plus de deux fois par jour")
	# Le lendemain (comme avec les codes NUIT puis JOUR).
	P.heure = P.DUREE_JOUR + 10.0
	await _attendre(0.05)
	P.heure = 10.0
	await _attendre(0.05)
	await _taper()
	verifier(P.sac.get("miel", 0) == miel + 3, "le lendemain, encore du miel")

	# Mille points : un cœur en plus.
	var maxi: float = P.coeurs_max
	P.ajouter_points(1000)
	verifier(is_equal_approx(P.coeurs_max, maxi + 1.0), "1000 points : un cœur en plus")

	# La nuit, les monstres en plus ne sont pas les uns dans les autres (bug : Goutu partait à la plage).
	P.heure = P.DUREE_JOUR + 30.0
	await _attendre(0.1)
	var goutus: Array = main.tri.get_children().filter(func(o): return "nom" in o and o.nom == "goutu")
	var serres := false
	for i in goutus.size():
		for k in range(i + 1, goutus.size()):
			if goutus[i].global_position.distance_to(goutus[k].global_position) < 200.0:
				serres = true
	verifier(goutus.size() == 3 and not serres, "la nuit : 3 Goutu, chacun à sa place")
	await _attendre(2.0)
	var loin_de_chez_lui := false
	for gt in goutus:
		if gt.global_position.distance_to(gt.maison) > 900.0:
			loin_de_chez_lui = true
	verifier(not loin_de_chez_lui, "les Goutu de la nuit restent près de chez eux (pas à la plage)")

	# Mode test : battre le monstre le plus proche (de jour : pas de monstres de la nuit).
	P.heure = 60.0
	root.get_node("Godmode").monstres_reviennent()
	await _attendre(0.1)
	main.aller_a(m.global_position + Vector2(-300, 0))
	root.get_node("Godmode").monstre_ko()
	await _attendre(0.1)
	verifier(not m.visible, "mode test : « Battre le monstre le plus proche »")
	root.get_node("Godmode").monstres_reviennent()
	verifier(P.monstres_absents.is_empty(), "mode test : « Les monstres reviennent »")

	# Les chapeaux sont sur la tête des monstres ; battu 5 fois, il donne son chapeau (choix d'Elena).
	P.heure = 60.0
	root.get_node("Godmode").monstres_reviennent()
	await _attendre(0.1)
	var sc = main.tri.get_node("scorpio_debout")
	verifier(sc.get_node("Sprite/Chapeau").visible, "Scorpio porte un chapeau noir")
	P.monstres_battus["scorpio"] = P.BATTRE_POUR_CHAPEAU - 2
	var ch0: int = P.chapeaux
	sc.battre()
	verifier(P.chapeaux == ch0 and "Encore 1 fois" in sc.message_battu(), "4ᵉ fois : pas encore (« %s »)" % sc.message_battu())
	root.get_node("Godmode").monstres_reviennent()
	await _attendre(0.1)
	sc.battre()
	verifier(P.chapeaux == ch0 + 1 and "scorpio" in P.chapeaux_pris and "chapeau" in sc.message_battu(), "5ᵉ fois : il donne son chapeau (« %s »)" % sc.message_battu())
	root.get_node("Godmode").monstres_reviennent()
	await _attendre(0.2)
	verifier(not sc.get_node("Sprite/Chapeau").visible, "il n'a plus de chapeau")
	sc.battre()
	verifier(P.chapeaux == ch0 + 1, "il ne donne son chapeau qu'une fois")
	verifier(P.vers_dictionnaire()["chapeaux_pris"].has("scorpio"), "c'est sauvegardé")
	root.get_node("Godmode").monstres_reviennent()

	# Les monstres volent des pages (choix d'Elena), jamais tapou ni pikou.
	P.pages.assign(["tapou", "pikou"])
	verifier(P.voler_page("caspied") == "", "tapou et pikou ne se volent pas")
	P.pages.assign(["tapou", "pikou", "zoum"])
	# Plus de cœurs à cause d'un monstre : il vole une page.
	var cas = main.tri.get_node("caspied_debout")
	main.aller_a(cas.global_position + Vector2(-400, 0))
	P.coeurs = 0.5
	main._protege_jusqua = -10.0
	main.touche_par_un_monstre(cas)
	verifier("zoum" not in P.pages and P.pages_volees.get("zoum", "") == "caspied", "plus de cœurs : Caspied vole la page de zoum")
	verifier("tapou" in P.pages and "pikou" in P.pages, "tapou et pikou restent dans le livre")
	await _attendre(1.5)
	# Elle est par terre devant la maison de Meurtue : A la reprend.
	main._sortir_maison()
	await _attendre(1.0)
	await _attendre(0.05)
	var papier: Node2D = main._papiers.get("zoum")
	verifier(papier != null and papier.position.distance_to(main.PAGES_DEVANT_MEURTUE) < 400.0, "la page volée est devant la maison de Meurtue")
	cas.battre()
	verifier("zoum" not in P.pages, "battre Caspied ne rend pas la page (elle est chez Meurtue)")
	root.get_node("Godmode").monstres_reviennent()
	QB.figes = true
	main.aller_a(papier.position + Vector2(0, 40))
	await _attendre(0.1)
	verifier(main.page_volee_proche() == "zoum" and papier.get_node("A").visible, "tout près : un « A » au-dessus du papier")
	main.agir()
	await _attendre(0.05)
	verifier("zoum" in P.pages and P.pages_volees.is_empty() and main._papiers.is_empty(), "A : on reprend la page")
	QB.figes = false
	# La nuit, dehors trop longtemps : un monstre vole une page dans la maison (une fois par nuit).
	P.pages.assign(["tapou", "pikou", "zoum", "lumio"])
	P.heure = P.DUREE_JOUR + 10.0
	await _attendre(0.05)
	main._dehors_la_nuit = main.PAGE_NUIT + 1.0
	await _attendre(0.1)
	verifier(P.pages.size() == 3 and P.pages_volees.size() == 1, "la nuit dehors : un monstre vole une page (%s)" % str(P.pages_volees))
	main._dehors_la_nuit = main.PAGE_NUIT + 1.0
	await _attendre(0.1)
	verifier(P.pages.size() == 3, "une seule fois par nuit")
	verifier(main._vol_a_dire != "", "on le découvre en rentrant")
	P.heure = 60.0
	await _attendre(0.05)
	# Sauvegardé.
	var d: Dictionary = P.vers_dictionnaire()
	verifier(d.has("pages_volees") and d["pages_volees"].size() == 1, "les pages volées sont sauvegardées")
	root.get_node("Godmode").monstre_vole_page()
	verifier(P.pages_volees.size() == 2, "mode test : « Un monstre vole une page »")
	# Le combat contre Meurtue (choix d'Elena) : « Battre Meurtue » (mode test) envoie dans l'arène.
	P.heure = 60.0
	await _attendre(0.05)
	var ar = main.arene
	root.get_node("Godmode").battre_meurtue()
	await _attendre(1.6)
	verifier(ar.actif and ar.rect().has_point(main.joueur.global_position), "« Battre Meurtue » : le portail emmène dans l'arène")
	verifier(is_instance_valid(ar.meurtue) and ar.meurtue.visible and ar.vie == 15, "Meurtue est là (même le jour), avec 15 cœurs")
	verifier(ar._calque.visible and ar._barre.get_child_count() == 15, "ses 15 cœurs en haut de l'écran")
	QB.figes = true
	var mp: Vector2 = ar.meurtue.global_position
	var t1: String = main.potions._effet_lance("zoum", mp)
	verifier(ar.vie == 14, "une potion lancée sur Meurtue : un cœur de moins (« %s »)" % t1)
	main.potions._effet_lance("pikou", mp)
	verifier(ar.vie == 11, "une potion de mort : trois cœurs de moins")
	var appele = ar.appeler_un_monstre()
	verifier(appele != null and appele.has_meta("arene") and ar.rect().has_point(appele.global_position), "Meurtue appelle un monstre dans l'arène")
	main.basculer_carte()
	verifier(not main.carte_ouverte, "pas de carte dans l'arène")
	# Perdu : on se réveille à la maison.
	var pages_avant: int = P.pages.size()
	P.coeurs = 0.5
	main._protege_jusqua = -10.0
	main.touche_par_un_monstre(appele)
	await _attendre(1.6)
	verifier(not ar.actif and main._dans_maison and not is_instance_valid(ar.meurtue), "Meurtue nous bat : on se réveille à la maison")
	verifier(P.pages.size() == pages_avant, "dans l'arène, les monstres ne volent pas de pages")
	verifier(main.tri.get_children().filter(func(o): return o.has_meta("arene")).is_empty(), "l'arène est vidée")
	# Gagné : la fin du jeu.
	root.get_node("Godmode").battre_meurtue()
	await _attendre(1.6)
	ar.toucher_meurtue(15)
	await _attendre(1.6)
	var fin = root.get_node_or_null("EcranFin")
	verifier(not ar.actif and fin != null and paused, "Meurtue n'a plus de cœurs : c'est la fin du jeu")
	verifier(main.joueur.global_position.distance_to(Vector2(main.donnees["porte"][0], main.donnees["porte"][1])) < 300.0, "on revient devant la maison")
	if fin:
		fin.fermer()
	await process_frame
	verifier(not paused and root.get_node_or_null("EcranFin") == null, "« Continuer » : on revient au jeu")
	QB.figes = false

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
