extends SceneTree
## Test automatique de l'état de la partie et du mode test :
##   godot --headless --path . --script res://tests/test_godmode.gd -- --godmode

var main
var frame := 0
var echecs := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _process(_delta: float) -> bool:
	frame += 1
	if frame != 5:
		return false
	var partie = root.get_node("Partie")
	var godmode = root.get_node("Godmode")

	# Les recettes
	verifier(partie.recettes.size() == 25, "25 recettes chargées")
	var manquants := []
	for nom in partie.recettes:
		for id in partie.recettes[nom]["ingredients"]:
			if not ResourceLoader.exists("res://assets/objets/ingredients/%s.png" % id):
				manquants.append(id)
	verifier(manquants.is_empty(), "chaque ingrédient a son symbole %s" % [manquants])

	# Le début de la partie
	verifier(partie.pages == ["tapou", "pikou"], "au début : pages de tapou et pikou")
	verifier(partie.sac.is_empty() and partie.coffre.is_empty(), "au début : sac et coffre vides")
	verifier(not partie.peut_fabriquer("tapou"), "sans ingrédients, on ne peut pas faire tapou")

	# Le mode test
	verifier(godmode.actif, "le mode test est actif avec --godmode")
	godmode.ingredients_du_debut()
	verifier(partie.fabriquer("tapou") and partie.fabriquer("pikou"), "avec les ingrédients du début : tapou et pikou")
	verifier(not partie.fabriquer("sylvo"), "sans la page, on ne peut pas faire sylvo")
	godmode.tout_donner()
	verifier(partie.pages.size() == 25, "POTIONS : toutes les pages")
	verifier(partie.fabriquer("sylvo"), "avec toutes les pages et les ingrédients : sylvo")
	godmode.mettre_nuit()
	verifier(partie.est_la_nuit(), "mettre la nuit")
	godmode.basculer_invincible()
	partie.perdre_coeur()
	verifier(partie.coeurs == partie.coeurs_max, "invincible : on ne perd pas de cœur")
	godmode.basculer_traverser()
	verifier(main.joueur.collision_mask == 0, "traverser tout : plus de collisions")
	godmode.basculer_traverser()
	verifier(main.joueur.collision_mask != 0, "traverser tout désactivé : collisions revenues")

	print("Résultat : " + ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs else 0)
	return true
