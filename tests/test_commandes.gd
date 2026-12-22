extends SceneTree
## Test automatique des commandes : boutons, pause, joystick et boutons à l'écran.
##   godot --headless --path . --script res://tests/test_commandes.gd

var echecs := 0
var main


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.fichier_donnees = "res://data/ecran_test.json"
	root.add_child(main)
	current_scene = main
	_tester.call_deferred()


func _touche(code: int, appuye := true) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = appuye
	Input.parse_input_event(ev)


func _tester() -> void:
	await process_frame
	for a in ["agir", "retour", "boire", "lancer", "pause", "plein_ecran"]:
		verifier(InputMap.has_action(a), "l'action « %s » existe" % a)
	# Pause avec P, reprise avec P.
	_touche(KEY_P); _touche(KEY_P, false)
	await process_frame
	verifier(paused and main.get_node_or_null("EcranPause") != null, "P met le jeu en pause")
	_touche(KEY_P); _touche(KEY_P, false)
	await process_frame
	await process_frame
	verifier(not paused and main.get_node_or_null("EcranPause") == null, "P reprend le jeu")
	# A près de la table : l'écran de la table s'ouvre.
	main._entrer_maison()
	await create_timer(1.0).timeout
	main.joueur.position = Vector2(main.TABLE.get_center().x, main.TABLE.end.y + 100)
	main.agir()
	await process_frame
	verifier(main.get_node_or_null("EcranTable") != null, "A près de la table ouvre l'écran de la table")
	_touche(KEY_ESCAPE); _touche(KEY_ESCAPE, false)
	await process_frame
	await process_frame
	verifier(main.get_node_or_null("EcranTable") == null and not paused, "B (Échap) ferme la table")
	# Le joystick et les boutons à l'écran (souris sur PC).
	var t = main.get_node("CommandesTactiles")
	t.visible = true
	t._toucher(-1, t.centre_joystick, true)
	t._glisser(-1, t.centre_joystick + Vector2(t.RAYON_JOYSTICK, 0))
	verifier(Input.is_action_pressed("droite") and not Input.is_action_pressed("gauche"), "joystick vers la droite : « droite »")
	t._glisser(-1, t.centre_joystick + Vector2(0, -t.RAYON_JOYSTICK * 0.1))
	verifier(not Input.is_action_pressed("haut"), "petit mouvement : rien (zone morte)")
	t._toucher(-1, t.centre_joystick, false)
	verifier(not Input.is_action_pressed("droite") and t.boule == Vector2.ZERO, "on lâche le joystick : on s'arrête")
	t._toucher(3, t._positions["X"], true)
	verifier(Input.is_action_pressed("boire"), "bouton X : « boire »")
	t._toucher(3, t._positions["X"], false)
	verifier(not Input.is_action_pressed("boire"), "on lâche X")
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
