extends SceneTree
## Test automatique du grand monde (data/monde.json) :
##   godot --headless --path . --script res://tests/test_monde.gd -- --godmode
## Vérifie : les lieux, l'eau qui bloque, la porte, la carte du mode test, le jour et la nuit.

var main
var partie
var frame := 0
var echecs := 0
var depart_lac: Vector2


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _physics_process(_delta: float) -> bool:
	frame += 1
	var j = main.joueur
	match frame:
		5:
			partie = root.get_node("Partie")
			var taille: Vector2 = main._taille()
			verifier(taille == Vector2(11520, 8640), "le monde fait 6 × 8 écrans")
			var mal_places := []
			for nom in main.donnees["lieux"]:
				var l: Array = main.donnees["lieux"][nom]
				var p := Vector2(l[0], l[1])
				if not Rect2(Vector2.ZERO, taille).has_point(p) or main._dessus(p) in ["mer", "lac", "chemin:riviere"]:
					mal_places.append(nom)
			verifier(mal_places.is_empty(), "les lieux sont dans le monde, hors de l'eau %s" % [mal_places])
			verifier(main.tri.get_child_count() > 200, "le monde est rempli (%d objets)" % main.tri.get_child_count())
			# Le lac : on part du lieu « Lac » et on descend vers l'eau.
			main.aller_au_lieu("Lac")
			depart_lac = j.global_position
			Input.action_press("bas")
		200:
			Input.action_release("bas")
			verifier(not main._dans_zone("lac", j.global_position), "le lac bloque le passage (y=%d)" % j.global_position.y)
			verifier(j.global_position.y > depart_lac.y + 40, "on peut marcher jusqu'au bord du lac (%d px)" % (j.global_position.y - depart_lac.y))
			# La porte de la maison.
			j.global_position = Vector2(main.donnees["porte"][0], main.donnees["porte"][1] + 90)
			Input.action_press("haut")
		300:
			Input.action_release("haut")
			verifier(main._dans_maison, "on entre dans la maison par la porte")
			# La carte du mode test, depuis la maison.
			main.basculer_carte()
			verifier(main.carte_ouverte and main._dans_maison, "la carte s'ouvre depuis la maison (on y reste)")
			verifier(main._camera_carte.is_current() and main.monde.visible, "la caméra de la carte montre le monde")
			verifier(main.monde.process_mode == Node.PROCESS_MODE_DISABLED, "le monde s'arrête pendant la carte")
			# La carte à découvrir (choix d'Elena) : au début, seulement autour de la maison.
			var porte := Vector2(main.donnees["porte"][0], main.donnees["porte"][1])
			verifier(main.est_decouvert(porte) and not main.est_decouvert(Vector2(1440, 2150)), "au début : la maison est sur la carte, pas la maison de Meurtue")
			var lieux := {}
			for e in main._etiquettes.get_children():
				lieux[e.text] = e.visible
			verifier(lieux.get("Maison", false) and (root.get_node("Godmode").actif or not lieux.get("Désert", true)), "les noms des lieux pas découverts sont cachés")
			main.basculer_carte()
			verifier(not main.carte_ouverte and main._dans_maison and not main.monde.visible, "on ferme la carte : toujours dans la maison")
			main.basculer_carte()
			main.aller_a(Vector2(6300, 3500))
			verifier(not main.carte_ouverte and j.global_position == Vector2(6300, 3500), "clic sur la carte : on y va")
			verifier(main.monde.process_mode == Node.PROCESS_MODE_INHERIT, "… et le monde repart")
			verifier(j.camera.is_current(), "la caméra suit de nouveau le joueur")
			# Le jour et la nuit.
			partie.heure = 0.0
			verifier(is_equal_approx(partie.clarte(), 1.0), "le matin : plein jour")
			partie.heure = partie.DUREE_JOUR - 60.0
			verifier(partie.clarte() > 0.4 and partie.clarte() < 0.6, "le soir : la lumière baisse")
			root.get_node("Godmode").mettre_nuit()
			verifier(is_equal_approx(partie.clarte(), 0.0), "NUIT : il fait nuit tout de suite")
		302:
			verifier(main.nuit.color.v < 0.7, "la nuit, le monde est plus sombre")
			verifier(main.est_decouvert(Vector2(6300, 3500)), "là où on est allé apparaît sur la carte")
			var avant: int = partie.decouvert.size()
			root.get_node("Godmode").decouvrir_la_carte()
			verifier(partie.decouvert.size() > avant and main.est_decouvert(Vector2(1440, 2150)), "mode test : « Découvrir toute la carte »")
			verifier(partie.vers_dictionnaire()["decouvert"].size() == partie.decouvert.size(), "la carte découverte est sauvegardée")
			root.get_node("Godmode").mettre_jour()
		304:
			verifier(main.nuit.color == Color.WHITE, "JOUR : le monde retrouve ses couleurs")
			verifier(main.bandeau.visible and main.bandeau.text.begins_with("Cœurs"), "le bandeau d'état est affiché")
			print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
			quit(1 if echecs > 0 else 0)
	return false
