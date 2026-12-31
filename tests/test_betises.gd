extends SceneTree
## Test automatique des bêtises des monstres (scripts/qui_bouge.gd, scripts/main.gd, scripts/potions.gd) :
##   godot --headless --path . --script res://tests/test_betises.gd -- --godmode
## Mailliau : arbres en sucre d'orge, buissons en barbe à papa (sylvo, florie réparent) ;
## Scorpio endort les animaux (savora) ; Meurtue casse le jardin si on reste dans la maison
## la nuit (florie, gardou) ; Caibu pose des rochers sur le chemin de terre (kasso).

var main
var P
var QB
var echecs := 0


func _initialize() -> void:
	P = root.get_node("Partie")
	P.nouvelle_partie()
	QB = load("res://scripts/qui_bouge.gd")
	QB.figes = false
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


func _proche(test: Callable, de: Vector2):
	var meilleur = null
	for o in main.tri.get_children():
		if test.call(o) and (meilleur == null or o.global_position.distance_to(de) < meilleur.global_position.distance_to(de)):
			meilleur = o
	return meilleur


func _tester() -> void:
	await physics_frame
	P.heure = 60.0
	main.aller_a(Vector2(10483, 4900))
	var mailliau = main.tri.get_node("mailliau_debout")

	# Mailliau touche un arbre : sucre d'orge ; un buisson : barbe à papa.
	var arbre = _proche(main.est_un_arbre, mailliau.maison)
	var buisson = _proche(main.est_un_arbuste, mailliau.maison)
	mailliau.global_position = arbre.global_position + Vector2(40, 0)
	await _attendre(0.15)
	verifier(P.arbres_abimes.get(main.cle_objet(arbre), "") == "sucre", "Mailliau change l'arbre en sucre d'orge")
	mailliau.global_position = buisson.global_position + Vector2(40, 0)
	await _attendre(0.15)
	verifier(P.arbres_abimes.get(main.cle_objet(buisson), "") == "barbe", "Mailliau change le buisson en barbe à papa")
	verifier(arbre.get_node("Sprite").texture.resource_path.ends_with("sucre_dorge.png") and buisson.get_node("Sprite").texture.resource_path.ends_with("barbe_a_papa.png"), "on voit les dessins d'Elena : sucre d'orge et barbe à papa")
	verifier(main.est_un_arbre(arbre) and main.est_un_arbuste(buisson), "ils restent un arbre et un buisson")
	verifier(mailliau._betise_a_faire() != Vector2.INF, "Mailliau cherche d'autres arbres et buissons")
	QB.figes = true
	var msg: String = main.potions._effet_lance("sylvo", arbre.global_position)
	verifier(not main.est_abime(arbre), "sylvo répare l'arbre (« %s »)" % msg)
	msg = main.potions._effet_lance("florie", buisson.global_position)
	verifier(not main.est_abime(buisson) and buisson.get_node("Sprite").material == null and buisson.get_node("Sprite").texture.resource_path.ends_with("arbuste.png"), "florie répare le buisson (« %s »)" % msg)
	verifier(arbre.get_node("Sprite").texture.resource_path.get_file().begins_with("arbre_"), "l'arbre retrouve son dessin")
	QB.figes = false

	# Scorpio touche un escargot : il s'endort ; savora le réveille.
	var scorpio = main.tri.get_node("scorpio_debout")
	var escargot = _proche(func(o): return "genre" in o and o.genre == "escargot", scorpio.maison)
	scorpio.global_position = escargot.global_position + Vector2(40, 0)
	await _attendre(0.15)
	verifier(escargot.endormi and escargot.cle() in P.animaux_endormis, "Scorpio endort l'escargot")
	var p0: Vector2 = escargot.global_position
	await _attendre(1.0)
	verifier(escargot.global_position.distance_to(p0) < 1.0 and escargot._zzz.visible, "endormi, il ne bouge plus (Zzz)")
	scorpio.global_position = scorpio.maison
	QB.figes = true
	msg = main.potions._effet_lance("savora", escargot.global_position)
	await _attendre(0.1)
	verifier(not escargot.endormi and not escargot._zzz.visible, "savora réveille l'escargot (« %s »)" % msg)
	QB.figes = false

	# Scorpio endort l'ours : pas de miel ; savora le réveille ; sinon, le lendemain matin.
	var ours = main.tri.get_node("ours")
	var scorpio0 = main.tri.get_node("scorpio_debout")
	scorpio0.global_position = ours.global_position + Vector2(50, 0)
	await _attendre(0.15)
	verifier(P.ours_dort(), "Scorpio endort l'ours")
	scorpio0.global_position = scorpio0.maison
	main.aller_a(ours.global_position + Vector2(-220, 0))
	var miel: int = P.sac.get("miel", 0)
	msg = main.demander_miel()
	verifier(P.sac.get("miel", 0) == miel and "dort" in msg, "il dort : pas de miel (« %s »)" % msg)
	await _attendre(0.1)
	verifier(ours.get_node("Sprite").texture.resource_path.ends_with("ours_dort.png"), "l'ours dort dans son lit (dessin d'Elena, avec les Zzz)")
	QB.figes = true
	msg = main.potions._effet_lance("savora", ours.global_position)
	verifier(not P.ours_dort(), "savora réveille l'ours (« %s »)" % msg)
	main.endormir_ours()
	P.heure = P.DUREE_JOUR + 10.0
	await _attendre(0.05)
	P.heure = 10.0
	await _attendre(0.05)
	verifier(not P.ours_dort(), "le lendemain matin, l'ours se réveille tout seul")
	QB.figes = false

	# Meurtue casse le jardin si on reste dans la maison la nuit ; florie le répare.
	P.heure = P.DUREE_JOUR + 100.0
	main._mettre_dans_maison()
	main._dans_maison_la_nuit = main.JARDIN_NUIT - 0.2
	await _attendre(0.5)
	verifier(P.jardin_casse, "nuit dans la maison : Meurtue casse le jardin")
	var jardin: Array = main.ingredients_monde.pieces.filter(func(p): return p["id"] in ["carotte", "fraise"])
	main._quitter_maison_directement()
	await _attendre(0.2)
	verifier(jardin.all(func(p): return not p["noeud"].visible), "plus de carottes ni de fraises")
	msg = main.potions._effet_lance("florie", main.rect_jardin().get_center())
	await _attendre(0.2)
	verifier(not P.jardin_casse and jardin.any(func(p): return p["noeud"].visible), "florie : le jardin repousse (« %s »)" % msg)
	# Avec gardou, Meurtue ne peut pas casser le jardin.
	P.effets["gardou"] = P.temps + 600.0
	main._mettre_dans_maison()
	main._dans_maison_la_nuit = main.JARDIN_NUIT + 5.0
	await _attendre(0.3)
	verifier(not P.jardin_casse, "avec gardou, le jardin est protégé")
	main._quitter_maison_directement()
	P.effets.clear()
	P.heure = 60.0

	# Caibu pose un rocher sur le chemin de terre ; kasso le casse.
	var caibu = main.tri.get_node("caibu_debout")
	caibu.global_position = caibu.maison
	main.aller_a(caibu.maison + Vector2(300, 0))
	caibu._prochain_rocher = 0.0
	await _attendre(0.3)
	verifier(P.rochers_caibu.size() >= 1, "Caibu pose un rocher pour bloquer le joueur (%d)" % P.rochers_caibu.size())
	var pr: Array = P.rochers_caibu[0]
	var pos_r := Vector2(pr[0], pr[1])
	verifier(main.sur_le_chemin_de_terre(pos_r).distance_to(pos_r) < 2.0, "le rocher est sur le chemin de terre (choix d'Elena)")
	QB.figes = true
	var rocher = _proche(func(o): return o.has_meta("caibu"), main.joueur.global_position)
	msg = main.potions._effet_lance("kasso", rocher.global_position)
	await _attendre(0.1)
	verifier(not is_instance_valid(rocher) or rocher.is_queued_for_deletion(), "kasso casse le rocher (« %s »)" % msg)
	verifier(P.rochers_caibu.size() == 0 or not P.rochers_caibu.has(rocher.get_meta("caibu") if is_instance_valid(rocher) else []), "le rocher cassé ne revient pas")

	# Sauvegarde : tout ça est gardé.
	root.get_node("Godmode").betise_scorpio()
	root.get_node("Godmode").betise_jardin()
	var d: Dictionary = P.vers_dictionnaire()
	var r = JSON.parse_string(JSON.stringify(d))
	P.depuis_dictionnaire(r)
	verifier(P.jardin_casse and P.animaux_endormis.size() >= 3, "les bêtises sont sauvegardées")
	root.get_node("Godmode").tout_reparer()
	await _attendre(0.1)
	verifier(not P.jardin_casse and P.animaux_endormis.is_empty() and P.arbres_abimes.is_empty() and P.rochers_caibu.is_empty(), "mode test : « Tout réparer »")

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
