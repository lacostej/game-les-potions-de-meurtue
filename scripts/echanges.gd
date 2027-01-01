extends Node2D
## Les échanges (idée d'Elena) : près de l'oiseau ou du hibou, une grosse bulle apparaît
## au-dessus de lui : baies ➜ ampoule. Les gentils (Noï, Casrol, Labo, Cascoutau, Patata,
## Plana) ne veulent pas de baies mais leur chapeau (choix d'Elena) : chapeau ➜ page.
## Avec A, on lui donne 3 baies (choix d'Elena) et il donne un indice (l'ampoule) : où trouver un ingrédient
## qui nous manque. Les baies se ramassent sur les buissons avec A (ingredients_monde.gd).
## Créé par scripts/main.gd (enfant de « Monde »).

const TexteElena := preload("res://scripts/texte_elena.gd")
const MARCHANDS := ["oiseau", "hibou", "noi", "casrol", "labo", "cascoutau", "patata", "plana"]
const ANIMAUX := ["oiseau", "hibou"]       ## eux veulent des baies
const CHAPEAU := "objets/chapeau_noir.png"
const PAGE := "objets/papiers/papier_monstre.png"
const PORTEE := 260.0          ## distance (de pieds à pieds) pour que la bulle apparaisse
const BAIE := "objets/nourriture/baies.png"
const BAIES_PAR_INDICE := 3   ## choix d'Elena

## Où trouver chaque ingrédient (document du jeu § 6, « Où trouver les ingrédients »).
const OU := {
	"carotte": "dans ton jardin", "fraise": "dans ton jardin",
	"fleur_bleue": "dans le pré aux fleurs",
	"goutte_rosee": "au bord du lac, le matin",
	"noisette": "dans la forêt", "racine_tordue": "dans la forêt", "ortie": "dans la forêt",
	"champignon_noir": "dans la forêt", "champignon_lumineux": "dans la forêt, la nuit",
	"bave_escargot": "au bord du lac",
	"caillou": "sur la plage",
	"trefle": "dans la montagne", "corne_chevre": "dans la montagne", "lait_pourri": "dans la montagne",
	"piment": "dans le désert", "moustache_leopard": "dans le désert",
	"feuille_argentee": "dans la zone magique", "mousse_lune": "dans la zone magique, la nuit",
	"plume_oiseau": "sur le chemin de terre de la maison de Meurtue",
	"plume_hibou": "sur le chemin de terre de la maison de Meurtue",
	"miel": "chez l'ours : demande-lui du miel avec B",
	"oeil_araignee": "sur les monstres que tu bats", "poil_monstre": "sur les monstres que tu bats",
	"dent_monstre": "sur les monstres que tu bats",
}

var main
var proche: Node2D = null      ## le marchand tout près (ou null)
var _bulle: Node2D
var _bulle_chapeau: Node2D
var _bulle_canne: Node2D     ## Plana : chapeau ➜ canne à pêche


func _init(le_main) -> void:
	main = le_main
	name = "Echanges"


## Un gentil qui a retrouvé son chapeau le met sur sa tête (choix d'Elena). Noï est déjà
## dessiné avec le sien.
const DEJA_UN_CHAPEAU := ["noi"]
func mettre_les_chapeaux() -> void:
	for nom in Partie.gentils_contents:
		var o = main.tri.get_node_or_null(nom)
		if o == null or nom in DEJA_UN_CHAPEAU:
			continue
		var s := o.get_node("Sprite") as Sprite2D
		if s.has_node("Chapeau"):
			continue
		var c := Sprite2D.new()
		c.name = "Chapeau"
		c.texture = load("res://assets/" + CHAPEAU)
		c.offset = Vector2(0, -c.texture.get_height() / 2.0)
		c.scale = Vector2.ONE * clampf(s.texture.get_width() * 0.5 / c.texture.get_width(), 0.5, 1.4)
		c.position = Vector2(0, s.offset.y + 25.0)   # en haut du dessin (l'origine est aux pieds)
		s.add_child(c)


func _ready() -> void:
	mettre_les_chapeaux.call_deferred()
	_bulle = _creer_bulle(BAIE, 85.0, "interface/ampoule.png", 100.0)
	_bulle.visible = false
	add_child(_bulle)
	_bulle_chapeau = _creer_bulle(CHAPEAU, 70.0, PAGE, 95.0)
	_bulle_canne = _creer_bulle(CHAPEAU, 70.0, "objets/peche/canne_a_peche.png", 100.0)
	_bulle_canne.name = "BulleCanne"
	_bulle_canne.visible = false
	add_child(_bulle_canne)
	_bulle_chapeau.name = "BulleChapeau"
	_bulle_chapeau.visible = false
	add_child(_bulle_chapeau)


## Qui dort ne fait pas d'échange (choix d'Elena) : l'oiseau et le hibou endormis par
## Scorpio, et les gentils, qui dorment la nuit.
func dort(o) -> bool:
	if o == null:
		return false
	if String(o.name) in ANIMAUX:
		return "endormi" in o and o.endormi
	return Partie.est_la_nuit()


## Les « Zzz » (lettres d'Elena) au-dessus des gentils qui dorment, comme les animaux.
var _zzz := {}
func _montrer_les_zzz() -> void:
	for nom in MARCHANDS:
		if nom in ANIMAUX:
			continue
		var o = main.tri.get_node_or_null(nom) if main.tri else null
		if o == null:
			continue
		if not _zzz.has(nom):
			var z := Node2D.new()
			z.name = "Zzz"
			z.z_index = 50
			z.z_as_relative = false
			var t = load("res://scripts/texte_elena.gd").new()
			t.couleurs = PackedStringArray(["bleu"])
			t.taille = 34.0
			t.contour = 3.0
			t.texte = "Zzz"
			t.position = Vector2(-t.size.x / 2.0, -t.size.y)
			z.add_child(t)
			o.add_child(z)
			_zzz[nom] = z
		var z: Node2D = _zzz[nom]
		z.visible = dort(o)
		if z.visible:
			var haut: float = (o.get_node("Sprite") as Sprite2D).texture.get_height() * o.get_node("Sprite").scale.y
			z.position = Vector2(30.0, -haut - 40.0 - sin(Partie.temps * 2.0) * 8.0)


func _process(_delta: float) -> void:
	_montrer_les_zzz()
	proche = marchand_proche()
	if dort(proche):
		proche = null   # pas de bulle : il dort
	var animal := proche != null and String(proche.name) in ANIMAUX
	var plana := proche != null and String(proche.name) == "plana"
	_bulle.visible = animal
	_bulle_chapeau.visible = proche != null and not animal and not plana
	_bulle_canne.visible = plana
	if proche:
		var haut: float = (proche.get_node("Sprite") as Sprite2D).texture.get_height()
		var b := _bulle if animal else (_bulle_canne if plana else _bulle_chapeau)
		b.global_position = proche.global_position + Vector2(40, -haut - 10.0)


func marchand_proche() -> Node2D:
	if main.joueur == null or main._dans_maison or main.carte_ouverte:
		return null
	var j: Vector2 = main.joueur.global_position
	var meilleur: Node2D = null
	var d_min := PORTEE
	for nom in MARCHANDS:
		var o = main.tri.get_node_or_null(nom)
		if o == null or not o.visible or nom in Partie.gentils_contents:
			continue   # un gentil qui a retrouvé son chapeau ne demande plus rien
		var d: float = o.global_position.distance_to(j)
		if d < d_min:
			d_min = d
			meilleur = o
	return meilleur


## Bouton A près d'un marchand. Renvoie ce qu'on dit au joueur.
func echanger() -> String:
	var m := marchand_proche()
	if m == null:
		return ""
	var t := ""
	if not String(m.name) in ANIMAUX and dort(m):
		t = "Il dort ! Reviens le matin."
		if main.potions:
			main.potions.dire(t)
		return t
	if not String(m.name) in ANIMAUX:
		t = rendre_chapeau(String(m.name))
		if main.potions:
			main.potions.dire(t, 6.0)
		return t
	if "endormi" in m and m.endormi:
		t = "Il dort ! Réveille-le avec savora."
	elif Partie.sac.get("baie", 0) < BAIES_PAR_INDICE:
		t = "Donne-moi %d baies et je te donne un indice ! Tu en as %d. (Ramasse les baies sur les buissons avec A.)" % [BAIES_PAR_INDICE, Partie.sac.get("baie", 0)]
	else:
		Partie.sac["baie"] -= BAIES_PAR_INDICE
		if Partie.sac["baie"] == 0:
			Partie.sac.erase("baie")
		Partie.change.emit()
		t = indice()
		if main.ingredients_monde:
			main.ingredients_monde.montrer_au_dessus("baie", BAIE, 0.0, "-%d" % BAIES_PAR_INDICE)
	if main.potions:
		main.potions.dire(t, 7.0)
	return t


## Un gentil retrouve son chapeau (document du jeu § 2) : il est content et donne une page
## du livre qu'on n'a pas encore (laquelle, pour chaque gentil : pas encore décidé).
func rendre_chapeau(nom: String) -> String:
	var n: String = {"noi": "Noï"}.get(nom, nom.capitalize())
	if Partie.chapeaux < 1:
		return "%s veut son chapeau, pas de baies ! Meurtue le lui a volé." % n
	Partie.chapeaux -= 1
	Partie.gentils_contents.append(nom)
	mettre_les_chapeaux()
	var manquantes: Array = Partie.recettes.keys().filter(func(p): return p not in Partie.pages and not Partie.pages_volees.has(p))
	var t := "Merci ! %s a retrouvé son chapeau !" % n
	if nom == "plana":
		# Plana donne sa canne à pêche (choix d'Elena).
		if not "canne" in Partie.pouvoirs:
			Partie.pouvoirs.append("canne")
		t += " Elle te donne sa canne à pêche ! Au bord de l'eau, appuie sur P."
		if main.ingredients_monde:
			main.ingredients_monde.montrer_au_dessus("canne", "objets/peche/canne_a_peche.png", 0.0, "+1")
	elif not manquantes.is_empty():
		var page: String = manquantes[randi() % manquantes.size()]
		Partie.donner_page(page)
		t += " Nouvelle page : %s." % page
		if main.ingredients_monde:
			main.ingredients_monde.montrer_au_dessus("page", PAGE, 0.0, page)
	Partie.change.emit()
	return t


## L'indice : où trouver un ingrédient qui nous manque (d'abord pour les pages qu'on a).
func indice() -> String:
	var manquants: Array = []
	for page in Partie.pages:
		for id in Partie.recettes[page]["ingredients"]:
			if Partie.combien(id) == 0 and id not in manquants:
				manquants.append(id)
	if manquants.is_empty():
		for id in OU:
			if Partie.combien(id) == 0:
				manquants.append(id)
	if manquants.is_empty():
		return "Merci ! Tu as déjà de tout !"
	var id: String = manquants[randi() % manquants.size()]
	var nom: String = Partie.noms_ingredients.get(id, id)
	if nom.length() > 0:
		nom = nom[0].to_upper() + nom.substr(1)
	return "Indice : %s, c'est %s." % [nom, OU.get(id, "quelque part dans le monde")]


## La bulle (dessins d'Elena) : sa bulle vide, avec ses baies ➜ sa flèche ➜ son ampoule
## (ou, pour les gentils, son chapeau ➜ sa flèche ➜ son papier de page).
## La pointe de la bulle (en bas à gauche) montre celui qui fait l'échange.
const LARGEUR_BULLE := 360.0
func _creer_bulle(gauche: String, h_gauche: float, droite: String, h_droite: float) -> Node2D:
	var bulle := Node2D.new()
	bulle.name = "Bulle"
	bulle.z_index = 70
	bulle.z_as_relative = false
	var fond := Sprite2D.new()
	fond.name = "Fond"
	fond.texture = load("res://assets/interface/bulle.png")
	var k := LARGEUR_BULLE / fond.texture.get_width()
	fond.scale = Vector2(k, k)
	var t := fond.texture.get_size() * k
	# L'origine de la bulle = la pointe (en bas à gauche du dessin).
	fond.centered = false
	fond.position = Vector2(-0.08 * t.x, -t.y)
	bulle.add_child(fond)
	var milieu := Vector2(fond.position.x + t.x * 0.5, fond.position.y + t.y * 0.42)
	for e in [[gauche, h_gauche, -115.0], ["interface/fleche.png", 40.0, 0.0], [droite, h_droite, 110.0]]:
		var s := Sprite2D.new()
		s.texture = load("res://assets/" + e[0])
		s.scale = Vector2.ONE * (e[1] / s.texture.get_height())
		s.position = milieu + Vector2(e[2], 0)
		bulle.add_child(s)
	return bulle
