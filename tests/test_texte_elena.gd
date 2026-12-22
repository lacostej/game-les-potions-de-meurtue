extends SceneTree
## Test automatique de l'outil d'écriture avec les lettres d'Elena :
##   godot --headless --path . --script res://tests/test_texte_elena.gd

var echecs := 0


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _initialize() -> void:
	var TexteElena = load("res://scripts/texte_elena.gd")
	var d: Dictionary = TexteElena.donnees()
	var manquants := []
	for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!?:.,'-+×÷%":
		if not d["glyphes"].has(c) or not ResourceLoader.exists(TexteElena.DOSSIER + d["glyphes"][c]["fichier"]):
			manquants.append(c)
	verifier(manquants.is_empty(), "chaque caractère a son image %s" % [manquants])
	verifier(TexteElena.palette().size() == 12, "la palette a 12 couleurs")

	var t = TexteElena.new()
	root.add_child(t)
	t.taille = 50.0
	t.texte = "Livre"
	verifier(t.get_child_count() == 5 and t.size.x > 100 and t.size.y > 50, "« Livre » : 5 lettres (%s)" % t.size)
	var largeur_50: float = t.size.x
	t.taille = 100.0
	verifier(absf(t.size.x - 2.0 * largeur_50) < 2.0, "deux fois plus grand quand taille double")
	t.texte = "é ç ï"
	verifier(t.get_child_count() == 6 and t.inconnus == "", "é, ç, ï : lettre + accent (6 morceaux)")
	t.texte = "a☺b"
	verifier(t.inconnus == "☺" and t.get_child_count() == 2, "un caractère pas dessiné est sauté")
	t.texte = "un chemin de nénuphars sur l'eau"
	var une_ligne: float = t.size.x
	t.largeur_max = une_ligne / 2.0
	verifier(t.nombre_de_lignes >= 2 and t.size.x <= une_ligne / 2.0 + 1.0, "retour à la ligne avec largeur_max (%d lignes)" % t.nombre_de_lignes)
	t.largeur_max = 0.0
	t.texte = "Il reste pour toujours !"
	t.largeur_max = t.size.x - 5.0
	verifier(t.nombre_de_lignes == 2 and t.inconnus == "", "le ! reste avec le mot d'avant (%d lignes, inconnus «%s»)" % [t.nombre_de_lignes, t.inconnus])
	t.largeur_max = 0.0
	t.texte = "ab\ncd"
	verifier(t.nombre_de_lignes == 2, "\\n fait une nouvelle ligne")
	t.texte = "un texte assez long pour être large"
	var large: float = t.size.x
	t.texte = "court"
	verifier(t.size.x < large / 2.0, "la taille rétrécit quand le texte devient plus court")
	t.couleurs = PackedStringArray(["rose", "bleu"])
	t.texte = "ab"
	var m0: ShaderMaterial = t.get_child(0).material
	var m1: ShaderMaterial = t.get_child(1).material
	verifier(m0.get_shader_parameter("couleur") != m1.get_shader_parameter("couleur"), "une couleur par lettre, en boucle")
	t.contour = 5.0
	t.texte = "a"
	verifier(t.get_child(0).material.get_shader_parameter("contour") > 0.0, "le contour est transmis au shader")
	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
