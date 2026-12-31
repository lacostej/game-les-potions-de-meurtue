extends Node2D
## La potion bavardo (document du jeu § 6) : quand on l'a bue, on comprend les animaux pour
## toujours. L'oiseau, le hibou, l'ours et l'escargot parlent (choix d'Elena) : près d'eux, ce qu'ils
## disent s'écrit au-dessus de leur tête avec les lettres d'Elena. Ils préviennent aussi
## (choix d'Elena) : Meurtue qui arrive, un monstre tout près, une page volée. Un animal
## endormi par Scorpio parle quand même, en rêvant (choix d'Elena) : « Zzz... ... Zzz ».
## Créé par scripts/main.gd (enfant de « Monde »).

const TexteElena := preload("res://scripts/texte_elena.gd")
const PARLEURS := ["oiseau", "hibou", "ours", "escargot"]
const PORTEE := 450.0           ## à cette distance (pieds à pieds), l'animal parle
const MEURTUE_PROCHE := 1600.0  ## il prévient si Meurtue est à moins de ça du joueur
const MONSTRE_PROCHE := 900.0
const CHANGE_TOUS_LES := 5.0    ## secondes avant de dire autre chose

## Ce que dit chaque animal (Elena peut changer ces phrases).
const PHRASES := {
	"oiseau": ["Bonjour ! Il fait beau !", "Cui cui ! J'aime voler au-dessus de la forêt.",
		"Merci de protéger la nature !", "Tu as vu ? Les baies sont sur les buissons."],
	"hibou": ["Hou hou ! La nuit, je vois tout.", "La nuit, des champignons brillent dans la forêt.",
		"Je dors le jour et je vole la nuit.", "Merci de protéger la nature !"],
	"ours": ["Bonjour ! J'aime le miel.", "Ma grotte est ma maison.",
		"Une caresse ? Appuie sur Y !", "Merci de protéger la nature !"],
	"escargot": ["Bonjour... je vais... tout... doucement...", "J'aime le bord du lac.",
		"Ma maison est sur mon dos !", "Merci de protéger la nature !"],
}

var main
var _textes := {}               ## nom de l'animal → TexteElena au-dessus de lui
var _dit := {}                  ## nom → ce qu'il dit maintenant
var _depuis := {}               ## nom → depuis quand (Partie.temps) il le dit
var _numero := {}               ## nom → la prochaine phrase de PHRASES


func _init(le_main) -> void:
	main = le_main
	name = "Bavardo"


func _ready() -> void:
	for nom in PARLEURS:
		var porteur := Node2D.new()
		porteur.name = "Parole_" + nom
		porteur.z_index = 72
		porteur.z_as_relative = false
		porteur.visible = false
		var t = TexteElena.new()
		t.couleurs = PackedStringArray(["jaune"])
		t.taille = 34.0
		t.contour = 5.0
		t.largeur_max = 560.0
		t.centre = true
		porteur.add_child(t)
		add_child(porteur)
		_textes[nom] = t
		_numero[nom] = 0


func actif() -> bool:
	return "bavardo" in Partie.pouvoirs


func _process(_delta: float) -> void:
	for nom in PARLEURS:
		var t = _textes[nom]
		var porteur: Node2D = t.get_parent()
		var o = animal(nom)
		if not actif() or o == null or not o.visible or main.joueur == null or main._dans_maison \
				or main.carte_ouverte or o.global_position.distance_to(main.joueur.global_position) > PORTEE:
			porteur.visible = false
			_dit.erase(nom)
			continue
		var phrase := ce_que_dit(nom)
		if phrase != t.texte:
			t.texte = phrase
		porteur.visible = true
		var haut: float = (o.get_node("Sprite") as Sprite2D).texture.get_height() * o.get_node("Sprite").scale.y
		if main.echanges and main.echanges.proche == o:
			# la bulle des échanges est déjà au-dessus : on écrit sous ses pieds
			porteur.global_position = o.global_position + Vector2(-t.size.x / 2.0, 30.0)
		else:
			porteur.global_position = o.global_position + Vector2(-t.size.x / 2.0, -haut - 30.0 - t.size.y)


## Ce que dit l'animal maintenant : d'abord les avertissements, sinon une de ses phrases
## (une autre toutes les CHANGE_TOUS_LES secondes). En dormant, il rêve tout haut.
func ce_que_dit(nom: String) -> String:
	var phrase := avertissement()
	if phrase == "":
		if not _dit.has(nom) or Partie.temps - _depuis.get(nom, 0.0) > CHANGE_TOUS_LES \
				or _dit[nom] in _avertissements():
			var liste: Array = PHRASES[nom]
			_dit[nom] = liste[_numero[nom] % liste.size()]
			_numero[nom] += 1
			_depuis[nom] = Partie.temps
		phrase = _dit[nom]
	else:
		_dit[nom] = phrase
	if dort(nom):
		phrase = "Zzz... %s ... Zzz" % phrase
	return phrase


func dort(nom: String) -> bool:
	if nom == "ours":
		return Partie.ours_dort()
	var o = animal(nom)
	return o != null and "endormi" in o and o.endormi


## L'animal de cette sorte le plus près du joueur (il y a deux escargots).
func animal(nom: String) -> Node2D:
	if main.tri == null or main.joueur == null:
		return null
	if nom == "ours":
		return main.tri.get_node_or_null("ours")
	var j: Vector2 = main.joueur.global_position
	var meilleur: Node2D = null
	for o in main.tri.get_children():
		if "genre" in o and o.genre == nom and o.visible \
				and (meilleur == null or o.global_position.distance_to(j) < meilleur.global_position.distance_to(j)):
			meilleur = o
	return meilleur


func _avertissements() -> Array:
	return ["Attention ! Meurtue arrive !", "Attention, un monstre !",
		"Un monstre a pris ta page ! Elle est devant la maison de Meurtue."]


## Les animaux préviennent (choix d'Elena).
func avertissement() -> String:
	var j: Vector2 = main.joueur.global_position
	var monstre := false
	for o in main.tri.get_children():
		if not "genre" in o or not o.visible:
			continue
		var d: float = o.global_position.distance_to(j)
		if o.genre == "meurtue" and d < MEURTUE_PROCHE:
			return _avertissements()[0]
		if o.genre == "monstre" and d < MONSTRE_PROCHE:
			monstre = true
	if monstre:
		return _avertissements()[1]
	if not Partie.pages_volees.is_empty():
		return _avertissements()[2]
	return ""
