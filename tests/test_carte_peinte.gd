extends SceneTree
## Test automatique de l'éditeur de carte du mode test (scripts/carte_peinte.gd) :
##   godot --headless --path . --script res://tests/test_carte_peinte.gd -- --godmode
## Vérifie : peindre de l'eau bloque, les arbres disparaissent dans l'eau peinte,
## repeindre le lac permet d'y marcher, la carte est gardée d'une partie à l'autre,
## le pinceau à la souris, et « Carte d'origine ».

const CartePeinte := preload("res://scripts/carte_peinte.gd")
const FICHIER := "user://test_carte_peinte.json"

var main
var frame := 0
var echecs := 0
var p_eau: Vector2
var p_lac: Vector2
var arbre: Node2D


func _initialize() -> void:
	CartePeinte.fichier = FICHIER
	CartePeinte.de_base = "user://test_carte_de_base.json"
	if FileAccess.file_exists(CartePeinte.de_base):
		DirAccess.remove_absolute(CartePeinte.de_base)
	if FileAccess.file_exists(FICHIER):
		DirAccess.remove_absolute(FICHIER)
	_nouveau_main()


func _nouveau_main() -> void:
	if main:
		main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


## Quelque chose bloque-t-il le joueur à cet endroit ?
func bloque_ici(p: Vector2) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	for r in main.monde.get_world_2d().direct_space_state.intersect_point(q, 8):
		var corps = r["collider"]
		if corps is StaticBody2D and corps.name in ["EauPeinte", "Zone_lac"]:
			return true
	return false


func _physics_process(_delta: float) -> bool:
	frame += 1
	var cp = main.carte_peinte
	match frame:
		5:
			verifier(cp != null and cp.cases.is_empty(), "au début, rien n'est peint")
			verifier(cp.nb_cases() == Vector2i(96, 72), "la grille fait 96 × 72 cases de 120 px")
			# De l'eau sur l'herbe, à côté du départ.
			p_eau = Vector2(main.donnees["depart"][0], main.donnees["depart"][1]) + Vector2(600, 0)
			p_eau = cp.rect_de(cp.case_de(p_eau)).get_center()
			cp.peindre(p_eau, "eau")
			# Un arbre posé au hasard : on peint sa case en eau.
			for o in main.tri.get_children():
				if o.has_meta("rempli"):
					arbre = o
					break
			cp.peindre(arbre.position, "eau")
			# Le lac : on peint son centre en herbe.
			p_lac = main.zones["lac"]["boite"].get_center()
			p_lac = cp.rect_de(cp.case_de(p_lac)).get_center()
			cp.peindre(p_lac, "herbe")
			cp.appliquer()
			verifier(FileAccess.file_exists(FICHIER), "la carte peinte est gardée")
		8:
			verifier(bloque_ici(p_eau), "l'eau peinte bloque le passage")
			verifier(not arbre.visible, "l'arbre disparaît dans l'eau peinte")
			verifier(not bloque_ici(p_lac), "le lac repeint en herbe : on peut y marcher")
			var bord: Vector2 = p_lac + Vector2(0, 600)
			verifier(main._dans_zone("lac", bord) and bloque_ici(bord), "le reste du lac bloque toujours")
			verifier(cp.get_child_count() > 0 and cp._motifs.get_child_count() > 0, "les cases peintes ont leurs motifs")
			# On repeint l'arbre en herbe : il revient.
			cp.peindre(arbre.position, "herbe")
			cp.appliquer()
			verifier(arbre.visible, "l'arbre revient sur l'herbe")
			# Une nouvelle partie : la carte peinte est toujours là.
			_nouveau_main()
		12:
			verifier(cp.sol_peint(p_eau) == "eau" and cp.sol_peint(p_lac) == "herbe", "nouvelle partie : la carte peinte est rechargée")
		14:
			verifier(bloque_ici(p_eau) and not bloque_ici(p_lac), "nouvelle partie : l'eau peinte bloque, le lac repeint non")
			# L'éditeur, depuis le menu du mode test, avec la souris.
			root.get_node("Godmode").peindre_la_carte()
			verifier(main.carte_ouverte and cp.edition and cp._palette.visible, "« Peindre la carte » ouvre la carte et la palette")
			cp._boutons["desert"].emit_signal("pressed")
			verifier(cp.pinceau == "desert" and cp._boutons["desert"].button_pressed, "on choisit le désert")
		16:
			var monde_vers_ecran: Transform2D = main.monde.get_viewport().get_canvas_transform()
			var a := Vector2(1200, 4200)
			var b := Vector2(2400, 4200)
			_souris(monde_vers_ecran * a, true)
			_glisser(monde_vers_ecran * b)
			_souris(monde_vers_ecran * b, false)
		18:
			var trous := 0
			for x in range(10, 21):
				if cp.cases.get(Vector2i(x, 35), "") != "desert":
					trous += 1
			verifier(trous == 0, "glisser la souris peint une ligne sans trou (%d trou(s))" % trous)
			var monde_vers_ecran: Transform2D = main.monde.get_viewport().get_canvas_transform()
			var c := Vector2(1800, 4200)
			_souris(monde_vers_ecran * c, true, MOUSE_BUTTON_RIGHT)
			_souris(monde_vers_ecran * c, false, MOUSE_BUTTON_RIGHT)
		20:
			verifier(not cp.cases.has(Vector2i(15, 35)) and cp.cases.has(Vector2i(14, 35)), "clic droit : la gomme")
			verifier(main.joueur.global_position.distance_to(Vector2(1800, 4200)) > 500, "peindre n'emmène pas le joueur")
			# M ferme la carte et l'éditeur.
			main.basculer_carte()
		22:
			verifier(not cp.edition and not cp._palette.visible and not cp._grille.visible, "fermer la carte ferme l'éditeur")
			# « Envoyer à Claude » : la carte peinte dans un fichier (téléchargé sur le Web).
			var t: String = cp.exporter()
			verifier("14,35" in t and FileAccess.file_exists("user://carte_peinte_export.json"), "« Envoyer à Claude » : le fichier de la carte peinte")
			root.get_node("Godmode").carte_d_origine()
			verifier(cp.cases.is_empty() and not FileAccess.file_exists(FICHIER), "« Carte d'origine » efface la carte peinte")
		24:
			verifier(not bloque_ici(p_eau) and bloque_ici(p_lac), "« Carte d'origine » : l'herbe et le lac d'origine reviennent")
			# La carte peinte du jeu de base (data/carte_peinte.json) : utilisée s'il n'y en a pas d'autre.
			var f := FileAccess.open(CartePeinte.de_base, FileAccess.WRITE)
			f.store_string('{"version": 1, "case": 120, "cases": {"3,4": "desert"}}')
			f.close()
			cp.carte_d_origine()
			verifier(cp.cases.get(Vector2i(3, 4), "") == "desert", "la carte peinte du jeu de base est chargée")
			DirAccess.remove_absolute(CartePeinte.de_base)
			print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
			quit(1 if echecs > 0 else 0)
	return false


func _souris(ecran: Vector2, appuye: bool, bouton := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = bouton
	ev.pressed = appuye
	ev.position = ecran
	ev.global_position = ecran
	root.push_input(ev, true)   # position déjà dans l'écran du jeu


func _glisser(ecran: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = ecran
	ev.global_position = ecran
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev, true)   # position déjà dans l'écran du jeu
