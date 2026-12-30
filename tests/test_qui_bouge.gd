extends SceneTree
## Test automatique des personnages qui bougent (scripts/qui_bouge.gd) :
##   godot --headless --path . --script res://tests/test_qui_bouge.gd -- --godmode
## Vérifie : les monstres se promènent autour de chez eux, poursuivent le joueur qui
## s'approche et le lâchent s'il est loin de chez eux ; Meurtue ne sort que la nuit ;
## l'oiseau vole le jour, le hibou reste posé ; « Arrêter » les fige.

var main
var P
var QB
var echecs := 0


func _initialize() -> void:
	P = root.get_node("Partie")
	P.nouvelle_partie()
	QB = load("res://scripts/qui_bouge.gd")
	QB.figes = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_tester.call_deferred()


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _attendre(secondes: float) -> void:
	await create_timer(secondes, true, true).timeout   # en temps physique


func _tester() -> void:
	await physics_frame
	var caspied = main.tri.get_node("caspied_debout")
	var goutu = main.tri.get_node("goutu_debout")
	var meurtue = main.tri.get_node("debout")
	var oiseau = main.tri.get_node("oiseau")
	var hibou = main.tri.get_node("hibou")
	var noi = main.tri.get_node("noi")
	verifier([caspied, goutu, meurtue, oiseau, hibou].all(func(n): return n.get_script() == QB), "monstres, Meurtue et animaux bougent tout seuls")
	verifier(noi.get_script() != QB, "les gentils restent sur place")

	# On éloigne le joueur et on accélère le temps : les monstres se promènent.
	main.aller_a(Vector2(10483, 4800))
	P.heure = 60.0
	P.vitesse_temps = 4.0
	await _attendre(6.0)
	var loin: float = caspied.global_position.distance_to(caspied.maison)
	verifier(loin > 20.0, "Caspied se promène (%d px de chez lui)" % loin)
	verifier(loin < QB.GENRES["monstre"]["rayon"] + 60.0, "sans trop s'éloigner de chez lui")
	verifier(oiseau.sprite.texture.resource_path.ends_with("oiseau_vole.png") or oiseau.global_position.distance_to(oiseau.maison) > 20.0,
		"l'oiseau a volé, le jour")
	verifier(hibou.global_position.distance_to(hibou.maison) < 1.0 and hibou.sprite.texture.resource_path.ends_with("hibou.png"),
		"le hibou reste posé le jour")
	verifier(not meurtue.visible and meurtue.forme.disabled, "le jour, Meurtue est rentré chez lui")
	P.vitesse_temps = 1.0

	# Le joueur s'approche de Goutu : Goutu le poursuit.
	main.aller_a(goutu.global_position + Vector2(-350, 0))
	await _attendre(0.2)
	var avant: float = goutu.global_position.distance_to(main.joueur.global_position)
	await _attendre(1.0)
	var apres: float = goutu.global_position.distance_to(main.joueur.global_position)
	verifier(apres < avant - 50.0, "Goutu poursuit le joueur (%d → %d px)" % [avant, apres])
	verifier(apres > 60.0, "mais il ne passe pas à travers lui")

	# Goutu touche le joueur : un demi-cœur de moins, puis on est protégé un moment.
	main._protege_jusqua = 0.0
	P.coeurs = 4.0
	main.aller_a(goutu.global_position + Vector2(-150, 0))
	await _attendre(0.5)
	verifier(is_equal_approx(P.coeurs, 3.5), "Goutu nous touche : un demi-cœur de moins (%s)" % P.coeurs)
	await _attendre(1.0)
	verifier(is_equal_approx(P.coeurs, 3.5), "pendant un moment, on ne perd pas d'autre cœur")
	# Plus de cœurs : on se réveille à la maison, cœurs pleins.
	main._protege_jusqua = 0.0
	P.coeurs = 0.5
	main.aller_a(goutu.global_position + Vector2(-150, 0))
	await _attendre(2.0)
	verifier(main._dans_maison and is_equal_approx(P.coeurs, P.coeurs_max), "plus de cœurs : on se réveille à la maison, cœurs pleins")
	main.aller_a(Vector2(10483, 4800))
	main._protege_jusqua = 0.0

	# Loin de chez Goutu, il ne poursuit plus.
	main.aller_a(goutu.maison + Vector2(QB.LAISSE + 200, 0))
	goutu.global_position = main.joueur.global_position + Vector2(-300, 0)
	await _attendre(0.3)
	verifier(not goutu.poursuit, "trop loin de chez lui : Goutu lâche le joueur")

	# La nuit, Meurtue sort.
	P.heure = P.DUREE_JOUR + 100.0
	await _attendre(0.3)
	verifier(meurtue.visible and not meurtue.forme.disabled, "la nuit, Meurtue sort")
	var de_nuit: Array = main.tri.get_children().filter(func(o): return o.get_script() == QB and o.de_nuit)
	verifier(de_nuit.size() == 5 * main.MONSTRES_EN_PLUS_LA_NUIT, "la nuit, des monstres en plus (%d)" % de_nuit.size())
	# En battre un : il disparaît, mais celui de chez lui reste là.
	var un = de_nuit[0]
	var nom_un: String = un.nom
	un.battre()
	await _attendre(0.1)
	verifier(not is_instance_valid(un) and not P.monstres_absents.has(nom_un), "battre un monstre de la nuit ne fait pas partir celui de chez lui")

	# Meurtue touche un arbre : l'arbre devient gris ; sylvo le répare.
	var arbre = null
	for o in main.tri.get_children():
		if main.est_un_arbre(o) and o.global_position.distance_to(meurtue.maison) < 2000.0:
			arbre = o
			break
	meurtue.global_position = arbre.global_position + Vector2(60, 0)
	await _attendre(0.2)
	verifier(main.est_abime(arbre) and arbre.get_node("Sprite").material != null, "Meurtue touche un arbre : il devient gris")
	verifier(main.cle_objet(arbre) in P.arbres_abimes, "l'arbre gris est gardé dans la partie")
	var msg: String = main.potions._effet_lance("sylvo", arbre.global_position)
	verifier(not main.est_abime(arbre) and arbre.get_node("Sprite").material == null, "sylvo : l'arbre retrouve ses couleurs (« %s »)" % msg)
	# Meurtue va de lui-même vers les arbres.
	var cible: Vector2 = meurtue._arbre_a_abimer(2600.0)
	verifier(cible != Vector2.INF, "Meurtue cherche des arbres à abîmer")

	# Meurtue voit le joueur : de loin, il lui lance une potion (un cœur).
	main._protege_jusqua = 0.0
	P.coeurs = 4.0
	meurtue._prochain_lancer = 0.0
	main.aller_a(meurtue.global_position + Vector2(450, 0))
	QB.figes = true   # le joueur ne bouge pas, Meurtue non plus : la potion tombe sur lui
	meurtue.lancer_potion(main.joueur.global_position)
	await _attendre(1.3)
	verifier(is_equal_approx(P.coeurs, 3.0), "la potion de Meurtue fait perdre un cœur (%s)" % P.coeurs)
	QB.figes = false
	# Il poursuit le joueur.
	main._protege_jusqua = 0.0
	main.aller_a(meurtue.global_position + Vector2(500, 0))
	await _attendre(0.2)
	verifier(meurtue.poursuit, "Meurtue poursuit le joueur qu'il voit")
	# S'il le touche : plus de cœurs, on se réveille à la maison.
	main._protege_jusqua = 0.0
	main.aller_a(meurtue.global_position + Vector2(100, 0))
	await _attendre(2.0)
	verifier(main._dans_maison and is_equal_approx(P.coeurs, P.coeurs_max), "Meurtue nous touche : on se réveille à la maison")
	main.aller_a(Vector2(10483, 4800))
	main._protege_jusqua = 0.0

	# Le matin, les monstres de la nuit s'en vont.
	P.heure = 30.0
	await _attendre(0.2)
	var restes: Array = main.tri.get_children().filter(func(o): return o.get_script() == QB and o.de_nuit)
	verifier(restes.is_empty(), "le matin, les monstres de la nuit s'en vont")

	# Arrêter tout le monde (mode test).
	root.get_node("Godmode").basculer_personnages()
	var c0: Vector2 = caspied.global_position
	await _attendre(1.0)
	verifier(QB.figes and caspied.global_position == c0, "« Arrêter » : tout le monde s'arrête")
	root.get_node("Godmode").basculer_personnages()
	verifier(not QB.figes, "et ils repartent")

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
