extends SceneTree
## Test automatique du combat (scripts/qui_bouge.gd, scripts/main.gd, scripts/potions.gd) :
##   godot --headless --path . --script res://tests/test_combat.gd -- --godmode
## Vérifie : A tape un monstre tout près (un cœur, deux avec tapou) ; sans cœurs il est KO ;
## une potion de mort le bat seulement s'il est KO (points, un ingrédient de monstre) ;
## battu, il revient la nuit suivante ; Goutu ne se tape pas sans plouf ; loin d'un monstre, A ramasse.

var main
var P
var QB
var echecs := 0


func _initialize() -> void:
	P = root.get_node("Partie")
	P.nouvelle_partie()
	QB = load("res://scripts/qui_bouge.gd")
	QB.figes = true   # les monstres ne bougent pas pendant le test
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_tester.call_deferred()


func verifier(condition: bool, message: String) -> void:
	print(("OK     " if condition else "ÉCHEC  ") + message)
	if not condition:
		echecs += 1


func _attendre(secondes: float) -> void:
	await create_timer(secondes, true, true).timeout


## Un coup : A, comme le joueur (en attendant entre deux coups).
func _taper() -> void:
	main._dernier_coup = -10.0
	main.agir()
	await _attendre(0.05)


func _tester() -> void:
	await physics_frame
	var c = main.tri.get_node("caspied_debout")
	P.heure = 60.0
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _attendre(0.1)
	verifier(main.monstre_a_portee() == c, "Caspied est à portée de coup")

	await _taper()
	verifier(c.vie == QB.VIE - 1, "A : Caspied perd un cœur (%d)" % c.vie)
	verifier(c.get_node("Coeurs").visible, "ses cœurs s'affichent au-dessus de lui")
	main.aller_a(c.global_position + Vector2(-180, 0))   # il a reculé
	await _taper()
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _taper()
	verifier(c.vie == 0 and c.est_ko(), "sans cœurs, Caspied est KO")

	# KO : il ne fait pas de mal.
	var coeurs: float = P.coeurs
	QB.figes = false
	main.aller_a(c.global_position + Vector2(-100, 0))
	await _attendre(0.5)
	QB.figes = true
	verifier(is_equal_approx(P.coeurs, coeurs), "KO, il ne nous prend pas de cœur")

	# Une potion de mort sur un monstre qui n'est pas KO : rien.
	var m = main.tri.get_node("mailliau_debout")
	var msg: String = main.potions._effet_lance("pikou", m.global_position)
	verifier(m.visible and "tape" in msg, "pas KO : la potion de mort ne le bat pas (« %s »)" % msg)

	# Une potion de mort sur Caspied KO : battu.
	msg = main.potions._effet_lance("pikou", c.global_position)
	await _attendre(0.1)
	verifier("Bravo" in msg and not c.visible, "potion de mort sur Caspied KO : il est battu (« %s »)" % msg)
	verifier(P.monstres_battus.get("caspied", 0) == 1 and P.points == QB.POINTS, "on gagne des points (%d)" % P.points)
	var butin := 0
	for id in QB.BUTIN:
		butin += P.sac.get(id, 0)
	verifier(butin == 1, "il laisse un ingrédient de monstre")
	verifier(c.forme.disabled, "battu, il ne bloque plus")

	# La nuit suivante, il revient.
	P.temps += P.avant_la_nuit() + 1.0
	P.heure = P.DUREE_JOUR + 1.0
	await _attendre(0.1)
	verifier(c.visible and c.vie == QB.VIE and c.global_position.distance_to(c.maison) < 1.0, "la nuit suivante, Caspied revient chez lui, cœurs pleins")

	# Avec tapou, un coup enlève deux cœurs.
	P.effets["tapou"] = P.temps + 60.0
	main.aller_a(c.global_position + Vector2(-180, 0))
	await _taper()
	verifier(c.vie == QB.VIE - 2, "avec tapou, un coup enlève deux cœurs (%d)" % c.vie)
	P.effets.clear()

	# Goutu : il faut plouf.
	var g = main.tri.get_node("goutu_debout")
	main.aller_a(g.global_position + Vector2(-180, 0))
	await _taper()
	verifier(g.vie == QB.VIE, "Goutu ne se tape pas sans la potion plouf")

	# Loin des monstres, A ramasse comme avant.
	main.aller_a(Vector2(10483, 4800))
	await _attendre(0.1)
	verifier(main.monstre_a_portee() == null, "loin des monstres, A ne tape personne")

	# Mille points : un cœur en plus.
	var maxi: float = P.coeurs_max
	P.ajouter_points(1000)
	verifier(is_equal_approx(P.coeurs_max, maxi + 1.0), "1000 points : un cœur en plus")

	# Mode test : mettre KO le monstre le plus proche.
	main.aller_a(m.global_position + Vector2(-300, 0))
	root.get_node("Godmode").monstre_ko()
	verifier(m.est_ko(), "mode test : « Monstre le plus proche KO »")
	root.get_node("Godmode").monstres_reviennent()
	verifier(P.monstres_absents.is_empty(), "mode test : « Les monstres reviennent »")

	print("Résultat : %s" % ("tout est OK" if echecs == 0 else "%d échec(s)" % echecs))
	quit(1 if echecs > 0 else 0)
