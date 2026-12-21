extends SceneTree
## Prend des captures d'écran du monde (pour vérifier à l'œil) :
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/capture.gd -- --godmode <dossier>

var main
var frame := 0
var dossier := "/tmp"
var t0 := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("/"):
			dossier = a
	t0 = Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	print("monde construit en %d ms" % (Time.get_ticks_msec() - t0))


func _capture(nom: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [dossier, nom])
	print("capture " + nom)


func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		20: _capture("1_depart")
		21: main.basculer_carte()
		40: _capture("2_carte")
		41: main.basculer_carte(); main.aller_au_lieu("Lac")
		60: _capture("3_lac")
		61: main.aller_au_lieu("Forêt")
		80: _capture("4_foret")
		81: main.aller_au_lieu("Désert")
		100: _capture("5_desert")
		101: main.aller_au_lieu("Maison"); root.get_node("Godmode").mettre_nuit()
		120: _capture("6_nuit")
		121: root.get_node("Partie").heure = root.get_node("Partie").DUREE_JOUR - 60.0
		140: _capture("7_crepuscule")
		141: main.aller_au_lieu("Plage"); root.get_node("Godmode").mettre_jour()
		160: _capture("8_plage")
		161: main.aller_au_lieu("Montagne")
		180: _capture("9_montagne")
		181:
			var g = root.get_node("Godmode")
			g._menu.visible = true
			g._ajouter_lieux()
			g._rafraichir()
		200: _capture("10_menu")
		201: quit()
	return false
