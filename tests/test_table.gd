extends SceneTree
## Test automatique de l'écran de la table (fabriquer les potions) :
##   godot --headless --path . --script res://tests/test_table.gd

var echecs := 0


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _initialize() -> void:
	_tester.call_deferred()


func _tester() -> void:
	var partie = root.get_node("Partie")
	partie.nouvelle_partie()
	var e = load("res://scripts/ecran_table.gd").new()
	root.add_child(e)
	await process_frame
	verifier(paused, "le jeu est en pause à la table")
	verifier(e._cases.size() == 24, "24 ingrédients sur la page")
	# Les ingrédients tiennent dans leur case, et les cases ne se chevauchent pas.
	var rects := []
	var trop_grand := []
	for id in e._cases:
		var icone: TextureRect = e._cases[id]["icone"]
		var t: Vector2 = icone.texture.get_size()
		var s := minf(icone.size.x / t.x, icone.size.y / t.y)
		if t.x * s > e.ICONE.x + 0.5 or t.y * s > e.ICONE.y + 0.5:
			trop_grand.append(id)
		rects.append(Rect2(e._cases[id]["case"].position, e.CASE))
	var chevauche := false
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].grow(-1).intersects(rects[j].grow(-1)):
				chevauche = true
	verifier(trop_grand.is_empty() and not chevauche, "chaque ingrédient tient dans sa case, sans chevauchement %s" % [trop_grand])
	var largeur_page: float = 1020.0 * (1600 - 800) / 1064.0
	var derniere: Rect2 = rects[rects.size() - 1]
	verifier(derniere.end.x < 1150 + largeur_page and derniere.end.y < 1050, "la grille tient sur la page")

	e.cliquer_ingredient("carotte")
	verifier(e.message.begins_with("Choisis"), "sans recette : « Choisis d'abord une potion »")
	verifier(not e.choisir("sylvo"), "sylvo : la page manque, on ne peut pas la choisir")
	e.ouvrir_livre()
	verifier(e._livre.visible, "un clic sur le livre l'ouvre")
	e.voir_recette("tapou")
	verifier(e.choisir("tapou") and e.recette == "tapou" and not e._livre.visible, "choisir tapou referme le livre")
	e.cliquer_ingredient("carotte")
	verifier(e.message == "Tu n'en as plus !", "sans carotte : « Tu n'en as plus »")
	for id in partie.recettes["tapou"]["ingredients"]:
		partie.ajouter_ingredient(id, 1)
	e.cliquer_ingredient("piment")
	verifier(e.message == "Pas dans la recette !", "le piment n'est pas dans tapou")
	e.cliquer_ingredient("carotte")
	e.cliquer_ingredient("carotte")
	verifier(e.message == "Il est déjà dans la fiole.", "une seule carotte dans tapou")
	e.retirer(0)
	verifier(not e.dans_la_fiole[0], "on peut ressortir un ingrédient de la fiole")
	for id in partie.recettes["tapou"]["ingredients"]:
		e.cliquer_ingredient(id)
	verifier(partie.potions.get("tapou", 0) == 1, "les 4 ingrédients : une potion tapou est faite")
	verifier(partie.combien("carotte") == 0 and e.dans_la_fiole == [false, false, false, false], "les ingrédients sont utilisés, la fiole est vide")
	# Sur un écran plus large, l'écran de la table reste centré.
	root.content_scale_size = Vector2i(1920, 1080)
	root.size = Vector2i(2400, 1080)
	await process_frame
	await process_frame
	verifier(absf(e._cadre.position.x - 240.0) < 1.0 and absf(e._cadre_livre.position.x - 240.0) < 1.0, "écran 2400 de large : la table est centrée (%s)" % e._cadre.position)
	root.size = Vector2i(1920, 1080)
	e.fermer()
	await process_frame
	verifier(not paused, "en partant de la table, le jeu reprend")
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
