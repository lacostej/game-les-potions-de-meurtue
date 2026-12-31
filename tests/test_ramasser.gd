extends SceneTree
## Test automatique : ramasser les ingrédients dans le monde et les ranger au coffre.
##   godot --headless --path . --script res://tests/test_ramasser.gd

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


func _piece(id: String) -> Dictionary:
	for p in main.ingredients_monde.pieces:
		if p["id"] == id:
			return p
	return {}


func _tester() -> void:
	await process_frame
	P = root.get_node("Partie")
	P.nouvelle_partie()
	var im = main.ingredients_monde
	var attendus := 0
	for e in main.donnees["ingredients"]:
		if e.get("sur", "") == "arbuste":   # les baies : une par buisson
			attendus += main.tri.get_children().filter(func(o): return main.est_un_arbuste(o)).size()
		else:
			attendus += int(e["nombre"])
	verifier(im.pieces.size() == attendus, "tous les ingrédients sont posés (%d)" % im.pieces.size())
	var mal := []
	for p in im.pieces:
		var pos: Vector2 = p["noeud"].global_position
		if main._dessus(pos) in ["mer", "lac", "chemin:riviere"] or main._dans_zone("jardin", pos):
			mal.append(p["cle"])
	verifier(mal.is_empty(), "aucun ingrédient dans l'eau ou le jardin %s" % [mal])

	# Ramasser une noisette.
	var n := _piece("noisette")
	main.joueur.global_position = n["noeud"].global_position + Vector2(60, 0)
	await process_frame
	verifier(im._signe.visible, "tout près : le « A » apparaît")
	main.agir()
	verifier(P.sac.get("noisette", 0) == 1 and not n["noeud"].visible, "A : la noisette va dans le sac")
	verifier(main._sac_nombre.texte == "×1", "le sac affiche ×1")
	var dessus = main.joueur.get_node_or_null("Ramasse_noisette")
	verifier(dessus != null and dessus.position.y < -100 and dessus.get_child(1).texture.resource_path.ends_with("noisette.png"),
		"la noisette apparaît au-dessus de la tête du joueur")
	main.agir()
	verifier(P.sac.get("noisette", 0) == 1, "rien d'autre à ramasser ici")
	await create_timer(2.0).timeout
	verifier(main.joueur.get_node_or_null("Ramasse_noisette") == null, "puis elle disparaît")
	P.temps += n["repousse"] + 1.0
	await process_frame
	await process_frame
	verifier(n["noeud"].visible, "la noisette repousse")

	# Nuit et matin.
	var c := _piece("champignon_lumineux")
	P.heure = 100.0
	await process_frame
	verifier(not c["noeud"].visible and _piece("goutte_rosee")["noeud"].visible, "le jour : pas de champignon lumineux ; le matin : la rosée")
	P.heure = P.DUREE_JOUR + 100.0
	await process_frame
	verifier(c["noeud"].visible and not _piece("goutte_rosee")["noeud"].visible, "la nuit : le champignon lumineux brille ; plus de rosée")

	# Lait pourri : dans la montagne ; rosée : au bord du lac (choix d'Elena).
	var lait := _piece("lait_pourri")
	verifier(lait.size() > 0 and main._dans_zone("montagne", lait["noeud"].global_position), "le lait pourri est dans la montagne")
	var rosee := _piece("goutte_rosee")
	verifier(not main._dans_zone("lac", rosee["noeud"].global_position) and rosee["noeud"].global_position.distance_to(main.zones["lac"]["boite"].get_center()) < 2000.0,
		"la rosée est au bord du lac")
	# Les plumes : sur le chemin de terre qui monte à la maison de Meurtue (choix d'Elena).
	for id in ["plume_oiseau", "plume_hibou"]:
		var pl := _piece(id)
		verifier(pl.size() > 0 and absf(pl["noeud"].global_position.x - 1440.0) < 110.0, "%s sur le chemin vers la maison de Meurtue" % id)
	# Bave d'escargot : au bord du lac.
	var b := _piece("bave_escargot")
	verifier(not main._dans_zone("lac", b["noeud"].global_position), "la bave d'escargot est au bord du lac, pas dedans")

	# Ranger au coffre.
	P.ajouter_ingredient("fraise", 2)
	main._entrer_maison()
	await create_timer(1.0).timeout
	main.joueur.position = main.COFFRE + Vector2(0, 120)
	main.agir()
	verifier(P.sac.keys().all(func(id): return id in P.RESTE_DANS_LE_SAC) and P.coffre.get("noisette", 0) == 1 and P.coffre.get("fraise", 0) == 2, "A au coffre : le sac se vide dans le coffre")
	verifier(main.get_node_or_null("EcranTable") == null, "au coffre, A n'ouvre pas la table")
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
