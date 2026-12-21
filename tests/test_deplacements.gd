extends SceneTree
## Test automatique du prototype (sans écran) :
##   godot --headless --path . --script res://tests/test_deplacements.gd
## Vérifie : l'eau bloque, on entre/sort de la maison, le miroir et la pose « court ».

var main
var frame := 0
var echecs := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _physics_process(_delta: float) -> bool:
	frame += 1
	var j = main.joueur
	match frame:
		10:
			Input.action_press("droite")
			Input.action_press("bas")
		30:
			verifier(j.sprite.texture.resource_path.ends_with("_court.png"), "pose « court » quand on bouge")
			verifier(not j.sprite.flip_h, "regarde à droite quand on va à droite")
		400:
			Input.action_release("droite")
			Input.action_release("bas")
			var eau: Array = main.donnees["eau"]
			var gauche_eau := 1e9
			for p in eau:
				gauche_eau = min(gauche_eau, p[0])
			verifier(j.global_position.x < gauche_eau + 40, "l'eau bloque le passage (x=%d)" % j.global_position.x)
		410:
			j.global_position = Vector2(main.donnees["porte"][0], main.donnees["porte"][1] + 90)
			Input.action_press("haut")
		520:
			Input.action_release("haut")
			verifier(main._dans_maison, "on entre dans la maison par la porte")
		530:
			Input.action_press("bas")
		700:
			Input.action_release("bas")
			verifier(not main._dans_maison, "on ressort de la maison par le bas")
		710:
			Input.action_press("gauche")
		725:
			verifier(j.sprite.flip_h, "miroir quand on va à gauche")
			Input.action_release("gauche")
		760:
			verifier(j.sprite.texture.resource_path.ends_with("_debout.png"), "pose « debout » à l'arrêt")
			print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
			quit(1 if echecs > 0 else 0)
	return false
