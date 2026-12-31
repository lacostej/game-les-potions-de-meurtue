extends Node2D
## Les échanges (idée d'Elena) : près de l'oiseau, du hibou ou d'un gentil (Noï, Casrol, Labo,
## Cascoutau, Patata, Plana), une grosse bulle apparaît au-dessus de lui : baies ➜ ampoule.
## Avec A, on lui donne une baie et il donne un indice (l'ampoule) : où trouver un ingrédient
## qui nous manque. Les baies se ramassent sur les buissons avec A (ingredients_monde.gd).
## Créé par scripts/main.gd (enfant de « Monde »).

const TexteElena := preload("res://scripts/texte_elena.gd")
const MARCHANDS := ["oiseau", "hibou", "noi", "casrol", "labo", "cascoutau", "patata", "plana"]
const PORTEE := 260.0          ## distance (de pieds à pieds) pour que la bulle apparaisse
const BAIE := "objets/nourriture/baies.png"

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


func _init(le_main) -> void:
	main = le_main
	name = "Echanges"


func _ready() -> void:
	_bulle = _creer_bulle()
	_bulle.visible = false
	add_child(_bulle)


func _process(_delta: float) -> void:
	proche = marchand_proche()
	_bulle.visible = proche != null
	if proche:
		var haut: float = (proche.get_node("Sprite") as Sprite2D).texture.get_height()
		_bulle.global_position = proche.global_position + Vector2(40, -haut - 10.0)


func marchand_proche() -> Node2D:
	if main.joueur == null or main._dans_maison or main.carte_ouverte:
		return null
	var j: Vector2 = main.joueur.global_position
	var meilleur: Node2D = null
	var d_min := PORTEE
	for nom in MARCHANDS:
		var o = main.tri.get_node_or_null(nom)
		if o == null or not o.visible:
			continue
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
	if "endormi" in m and m.endormi:
		t = "Il dort ! Réveille-le avec savora."
	elif Partie.sac.get("baie", 0) < 1:
		t = "Donne-moi une baie et je te donne un indice ! (Ramasse les baies sur les buissons avec A.)"
	else:
		Partie.sac["baie"] -= 1
		if Partie.sac["baie"] == 0:
			Partie.sac.erase("baie")
		Partie.change.emit()
		t = indice()
		if main.ingredients_monde:
			main.ingredients_monde.montrer_au_dessus("baie", BAIE, 0.0, "-1")
	if main.potions:
		main.potions.dire(t, 7.0)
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


## La bulle (dessins d'Elena) : sa bulle vide, avec ses baies ➜ sa flèche ➜ son ampoule.
## La pointe de la bulle (en bas à gauche) montre celui qui fait l'échange.
const LARGEUR_BULLE := 360.0
func _creer_bulle() -> Node2D:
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
	for e in [["objets/nourriture/baies.png", 85.0, -115.0], ["interface/fleche.png", 40.0, 0.0], ["interface/ampoule.png", 100.0, 110.0]]:
		var s := Sprite2D.new()
		s.texture = load("res://assets/" + e[0])
		s.scale = Vector2.ONE * (e[1] / s.texture.get_height())
		s.position = milieu + Vector2(e[2], 0)
		bulle.add_child(s)
	return bulle
