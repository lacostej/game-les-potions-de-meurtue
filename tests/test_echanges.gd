extends SceneTree
## Les échanges (choix d'Elena) : les baies se ramassent sur les buissons avec A ;
## près de l'oiseau, du hibou ou d'un gentil, une bulle « baies ➜ ampoule » apparaît ;
## A donne une baie et on reçoit un indice.
## godot --headless --path . --script res://tests/test_echanges.gd -- --godmode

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
	await _attendre(0.1)

	# Les baies sur les buissons.
	var baies: Array = main.ingredients_monde.pieces.filter(func(p): return p["id"] == "baie")
	verifier(baies.size() == main.tri.get_children().filter(func(o): return main.est_un_arbuste(o)).size(), "des baies sur tous les buissons (%d)" % baies.size())
	var b: Dictionary = baies[0]
	verifier(main.est_un_arbuste(b["buisson"]) and b["noeud"].position.distance_to(b["buisson"].position) < 60.0, "chaque baie est sur un buisson")
	main.aller_a(b["noeud"].position + Vector2(0, 30))
	await _attendre(0.1)
	main.agir()
	verifier(P.sac.get("baie", 0) == 1, "A ramasse une baie")
	# Un buisson en barbe à papa (Mailliau) n'a plus de baies.
	var b2: Dictionary = baies[1]
	main.abimer(b2["buisson"], "barbe")
	await _attendre(0.05)
	verifier(not b2["noeud"].visible, "buisson en barbe à papa : plus de baies")
	main.reparer_buissons(b2["buisson"].position, 50.0)

	# Près de l'oiseau : la bulle baies ➜ ampoule. A : une baie contre un indice.
	root.get_node("Godmode").aller_voir_oiseau()
	await _attendre(0.1)
	var e = main.echanges
	verifier(e.marchand_proche() != null and e.marchand_proche().name == "oiseau", "l'oiseau est tout près")
	verifier(e._bulle.visible and not e._bulle_chapeau.visible, "la bulle baies ➜ ampoule apparaît")
	verifier(e._bulle.get_node("Fond").texture.resource_path.ends_with("bulle.png"), "c'est la bulle d'Elena")
	P.pages.assign(["tapou", "pikou"])
	var une: String = e.echanger()
	verifier(P.sac.get("baie", 0) == 1 and "3 baies" in une, "une seule baie : il en veut 3 (« %s »)" % une)
	P.ajouter_ingredient("baie", 2)
	main.agir()
	var t: String = e.indice()
	verifier(P.sac.get("baie", 0) == 0, "A : l'oiseau prend les 3 baies")
	verifier(t.begins_with("Indice"), "… et donne un indice (« %s »)" % t)
	var sans: String = e.echanger()
	verifier("baie" in sans, "sans baie, il en demande une (« %s »)" % sans)
	root.get_node("Godmode").donner_baies()
	verifier(P.sac.get("baie", 0) == 10, "mode test : « 10 baies »")

	# Les gentils veulent leur chapeau, pas de baies (choix d'Elena).
	root.get_node("Godmode").aller_voir_noi()
	await _attendre(0.1)
	verifier(e.marchand_proche() != null and e.marchand_proche().name == "noi", "Noï est tout près")
	verifier(e._bulle_chapeau.visible and not e._bulle.visible, "chez Noï : la bulle chapeau ➜ page")
	# La nuit, les gentils dorment : Zzz, pas de bulle, pas d'échange (choix d'Elena).
	P.heure = P.DUREE_JOUR + 120.0
	await _attendre(0.1)
	verifier(P.est_la_nuit() and not e._bulle_chapeau.visible and e._zzz["noi"].visible, "la nuit, Noï dort : Zzz et pas de bulle")
	var dodo: String = e.echanger()
	verifier("dort" in dodo, "il dort : pas d'échange (« %s »)" % dodo)
	P.heure = 60.0
	await _attendre(0.1)
	verifier(e._bulle_chapeau.visible and not e._zzz["noi"].visible, "le matin, il est réveillé")
	var non: String = e.echanger()
	verifier(P.sac.get("baie", 0) == 10 and "chapeau" in non, "sans chapeau : il ne prend pas de baie (« %s »)" % non)
	root.get_node("Godmode").donner_chapeau()
	var pages_avant: int = P.pages.size()
	var oui: String = e.echanger()
	verifier(P.chapeaux == 0 and "noi" in P.gentils_contents and P.pages.size() == pages_avant + 1, "avec le chapeau : Noï est content et donne une page (« %s »)" % oui)
	await _attendre(0.1)
	verifier(not e._bulle_chapeau.visible, "Noï ne demande plus rien")
	# Bavardo (choix d'Elena) : l'oiseau, le hibou et l'ours parlent, préviennent, rêvent.
	var bv = main.bavardo
	root.get_node("Godmode").aller_voir_oiseau()
	await _attendre(0.1)
	var parole: Node2D = bv.get_node("Parole_oiseau")
	verifier(not parole.visible, "sans bavardo, l'oiseau ne parle pas")
	root.get_node("Godmode").basculer_bavardo()
	await _attendre(0.1)
	var dit: String = bv._textes["oiseau"].texte
	verifier(parole.visible and dit != "", "avec bavardo, l'oiseau parle (« %s »)" % dit)
	verifier(bv._textes["oiseau"].inconnus == "", "avec les lettres d'Elena (manque : « %s »)" % bv._textes["oiseau"].inconnus)
	P.pages_volees["zoum"] = "caspied"
	await _attendre(0.1)
	var attendu: String = bv.avertissement()
	verifier(attendu != "" and bv._textes["oiseau"].texte == attendu, "il prévient (« %s »)" % bv._textes["oiseau"].texte)
	P.pages_volees.clear()
	main.tri.get_node("oiseau").endormir()
	await _attendre(0.1)
	verifier(bv._textes["oiseau"].texte.begins_with("Zzz"), "endormi, il parle en rêvant (« %s »)" % bv._textes["oiseau"].texte)
	verifier(not e._bulle.visible and "dort" in e.echanger(), "l'oiseau endormi : pas de bulle, pas d'échange")
	main.tri.get_node("oiseau").reveiller()
	main.aller_a(main.tri.get_node("ours").global_position + Vector2(-250, 40))
	await _attendre(0.1)
	verifier(bv.get_node("Parole_ours").visible, "l'ours parle aussi (« %s »)" % bv._textes["ours"].texte)
	var escargot = main.tri.get_node("escargot")
	main.aller_a(escargot.global_position + Vector2(-250, 40))
	await _attendre(0.1)
	verifier(bv.get_node("Parole_escargot").visible, "l'escargot parle aussi (« %s »)" % bv._textes["escargot"].texte)
	var escargots: Array = main.tri.get_children().filter(func(o): return "genre" in o and o.genre == "escargot")
	main.aller_a(escargots[1].global_position + Vector2(-250, 40))
	await _attendre(0.1)
	verifier(escargots.size() == 2 and bv.get_node("Parole_escargot").visible, "le 2ᵉ escargot parle aussi")
	root.get_node("Godmode").basculer_bavardo()
	await _attendre(0.1)
	verifier(not bv.get_node("Parole_ours").visible, "mode test : bavardo oui / non")

	# L'ours qui dort rêve de miel (choix d'Elena), même sans bavardo.
	main.aller_a(main.tri.get_node("ours").global_position + Vector2(-250, 40))
	await _attendre(0.1)
	verifier(not bv.bulle_reve.visible, "l'ours réveillé : pas de bulle de rêve")
	main.endormir_ours()
	await _attendre(0.1)
	verifier(bv.bulle_reve.visible and bv.get_node("Parole_ours").visible and bv._textes["ours"].texte == bv.REVE_OURS,
		"l'ours qui dort : « %s » et la bulle cœurs + miel" % bv._textes["ours"].texte)
	verifier(bv._textes["ours"].inconnus == "", "avec les lettres d'Elena (manque : « %s »)" % bv._textes["ours"].inconnus)
	main.reveiller_ours()
	await _attendre(0.1)
	verifier(not bv.bulle_reve.visible, "réveillé, il ne rêve plus")

	# Le coffre caché derrière le mur de briques (choix d'Elena) : kasso, puis A = un chapeau.
	root.get_node("Godmode").aller_au_tresor()
	await _attendre(0.1)
	var tresor: Node2D = main.tresor_proche()
	var coffre_cache: Node2D = null
	for o in main.tri.get_children():
		if o.has_meta("tresor"):
			coffre_cache = o
	verifier(coffre_cache != null and tresor == null and P.potions.get("kasso", 0) >= 1, "mode test : devant le mur, avec kasso")
	Input.action_press("haut")
	await _attendre(1.5)
	Input.action_release("haut")
	verifier(main.tresor_proche() == null, "le mur cache le coffre : on ne peut pas l'atteindre (%s)" % str((main.joueur.global_position - coffre_cache.global_position).round()))
	main.potions._effet_lance_monde("kasso", coffre_cache.global_position + Vector2(0, 100))
	await _attendre(0.1)
	Input.action_press("haut")
	await _attendre(1.5)
	Input.action_release("haut")
	verifier(main.tresor_proche() == coffre_cache, "mur cassé : on arrive au coffre (%s)" % str((main.joueur.global_position - coffre_cache.global_position).round()))
	var chapeaux_avant: int = P.chapeaux
	var trouve: String = main.ouvrir_tresor(coffre_cache)
	verifier(P.chapeaux == chapeaux_avant + 1 and "chapeau" in trouve, "A sur le coffre : un chapeau (« %s »)" % trouve)
	verifier("vide" in main.ouvrir_tresor(coffre_cache) and P.chapeaux == chapeaux_avant + 1, "une seule fois")
	verifier(main.cle_tresor(coffre_cache) in P.vers_dictionnaire()["chapeaux_pris"], "c'est sauvegardé")

	# Loin de tout le monde : pas de bulle.
	main.aller_a(Vector2(900, 1200))
	await _attendre(0.1)
	verifier(not e._bulle.visible and not e._bulle_chapeau.visible, "loin : pas de bulle")

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
