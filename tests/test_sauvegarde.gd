extends SceneTree
## Test automatique de la sauvegarde (scripts/partie.gd, scripts/main.gd, scripts/ecran_pause.gd) :
##   godot --headless --path . --script res://tests/test_sauvegarde.gd
## Vérifie : on quitte et on revient, on retrouve le sac, le coffre, les potions, les pages,
## les cœurs, l'heure, le personnage et sa place (dehors ou dans la maison) ;
## « Nouvelle partie » dans la pause efface tout.

const FICHIER := "user://test_partie.json"

var main
var P
var echecs := 0


func _initialize() -> void:
	P = root.get_node("Partie")
	P.sauvegarde_active = true
	P.fichier = FICHIER
	P.effacer_sauvegarde()
	P.nouvelle_partie()
	_tester.call_deferred()


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


## Quitter la page et la rouvrir : la mémoire est vide, le jeu relit la sauvegarde.
func _rouvrir() -> void:
	if main:
		main.free()
	P.nouvelle_partie()   # comme un navigateur qui recharge la page
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await process_frame


func _tester() -> void:
	await _rouvrir()
	verifier(not P.a_une_sauvegarde() or P.sac.is_empty(), "au début : sac vide")

	# On joue un peu.
	P.ajouter_ingredient("noisette", 3)
	P.coffre["fraise"] = 2
	P.ajouter_potion("zoum", 2)
	P.donner_page("viau")
	P.coeurs = 2.5
	P.heure = 400.0
	P.obstacles_casses.append("test@1,2")
	var arbre_gris := ""
	for o in main.tri.get_children():
		if main.est_un_arbre(o):
			main.abimer_arbre(o)
			arbre_gris = main.cle_objet(o)
			break
	var ici := Vector2(6300, 3500)
	main.aller_a(ici)
	main.sauver_la_partie()
	verifier(P.a_une_sauvegarde(), "la partie est sauvegardée")

	await _rouvrir()
	verifier(P.sac.get("noisette", 0) == 3 and P.coffre.get("fraise", 0) == 2, "on revient : le sac et le coffre sont là")
	verifier(P.potions.get("zoum", 0) == 2 and P.potion_choisie == "zoum", "les potions sont là")
	verifier("viau" in P.pages and "tapou" in P.pages, "les pages du livre sont là")
	verifier(is_equal_approx(P.coeurs, 2.5) and absf(P.heure - 400.0) < 5.0, "les cœurs et l'heure sont là")
	verifier("test@1,2" in P.obstacles_casses, "les murs cassés restent cassés")
	var gris_ok := false
	for o in main.tri.get_children():
		if main.est_un_arbre(o) and main.cle_objet(o) == arbre_gris:
			gris_ok = o.get_node("Sprite").material != null
	verifier(gris_ok, "l'arbre abîmé par Meurtue reste gris")
	verifier(main.joueur.global_position.distance_to(ici) < 2.0, "le joueur est là où on était")
	verifier(main._sac_nombre.texte == "×3", "le sac affiche ×3")

	# Sauvegarde toute seule, peu après un changement.
	P.ajouter_ingredient("carotte")
	await create_timer(1.6).timeout
	var relu = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
	verifier(relu["sac"].get("carotte", 0) == 1, "un ingrédient ramassé est sauvegardé tout seul")

	# Dans la maison, avec la pastèque.
	main._mettre_dans_maison()
	main.joueur.choisir("pasteque", main.manifest)
	P.personnage = "pasteque"
	main.sauver_la_partie()
	await _rouvrir()
	verifier(main._dans_maison and P.dans_maison, "on revient dans la maison")
	verifier(main.joueur.personnage == "pasteque", "avec la pastèque")

	# « Nouvelle partie » dans la pause : « Tu es sûr ? », puis Non, puis Oui.
	main.mettre_en_pause()
	var pause = main.get_node("EcranPause")
	pause.demander_nouvelle_partie()
	verifier(pause._question.visible and not pause._boutons[0].visible, "« Nouvelle partie » demande « Tu es sûr ? »")
	pause.annuler_nouvelle_partie()
	verifier(not pause._question.visible and P.sac.size() > 0, "« Non » : rien n'est effacé")
	pause.demander_nouvelle_partie()
	pause.confirmer_nouvelle_partie()
	await process_frame
	await process_frame
	main = current_scene
	verifier(not paused, "le jeu repart")
	verifier(P.sac.is_empty() and P.potions.is_empty() and P.pages.size() == 2, "« Oui » : tout recommence")
	verifier(main != null and not main._dans_maison and main.joueur.global_position.distance_to(
		Vector2(main.donnees["depart"][0], main.donnees["depart"][1])) < 2.0, "on recommence au départ")
	verifier(not P.a_une_sauvegarde() or JSON.parse_string(FileAccess.get_file_as_string(FICHIER))["sac"].is_empty(),
		"la sauvegarde est effacée")

	P.effacer_sauvegarde()
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
