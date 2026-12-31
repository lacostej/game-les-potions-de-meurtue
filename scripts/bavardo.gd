extends Node2D
## La potion bavardo (document du jeu § 6) : quand on l'a bue, on comprend les animaux pour
## toujours. L'oiseau, le hibou, l'ours et l'escargot parlent (choix d'Elena) : près d'eux, ce qu'ils
## disent s'écrit au-dessus de leur tête avec les lettres d'Elena. Ils préviennent aussi
## (choix d'Elena) : Meurtue qui arrive, un monstre tout près, une page volée. Un animal
## endormi par Scorpio parle quand même, en rêvant (choix d'Elena) : « Zzz... ... Zzz ».
## L'ours qui dort rêve de miel (choix d'Elena) : « Zzzz..... du miel ........ Zzzzzz »,
## avec la bulle blanche d'Elena pleine de cœurs et de miel, même sans bavardo.
## Créé par scripts/main.gd (enfant de « Monde »).

const TexteElena := preload("res://scripts/texte_elena.gd")
const PARLEURS := ["oiseau", "hibou", "ours", "escargot"]
const PORTEE := 450.0           ## à cette distance (pieds à pieds), l'animal parle
const MEURTUE_PROCHE := 1600.0  ## il prévient si Meurtue est à moins de ça du joueur
const MONSTRE_PROCHE := 900.0
const CHANGE_TOUS_LES := 5.0    ## secondes avant de dire autre chose
const REVE_OURS := "Zzzz..... du miel ........ Zzzzzz"   ## les mots d'Elena
const LARGEUR_BULLE := 340.0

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
var bulle_reve: Node2D          ## la bulle de l'ours qui dort : cœurs et miel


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
	bulle_reve = _creer_bulle_reve()
	add_child(bulle_reve)


## La bulle vide d'Elena, avec ses cœurs autour de son pot de miel.
## Son origine est la pointe (en bas à gauche du dessin).
func _creer_bulle_reve() -> Node2D:
	var bulle := Node2D.new()
	bulle.name = "BulleReve"
	bulle.z_index = 71
	bulle.z_as_relative = false
	bulle.visible = false
	var fond := Sprite2D.new()
	fond.name = "Fond"
	fond.texture = load("res://assets/interface/bulle.png")
	var k := LARGEUR_BULLE / fond.texture.get_width()
	fond.scale = Vector2(k, k)
	fond.centered = false
	var t := fond.texture.get_size() * k
	fond.position = Vector2(-0.08 * t.x, -t.y)
	bulle.add_child(fond)
	var milieu := Vector2(fond.position.x + t.x * 0.5, fond.position.y + t.y * 0.42)
	for e in [["interface/coeur_plein.png", 44.0, Vector2(-105, -25)], ["interface/coeur_plein.png", 34.0, Vector2(-85, 38)],
			["objets/ingredients/miel.png", 95.0, Vector2(0, 0)],
			["interface/coeur_plein.png", 44.0, Vector2(105, -25)], ["interface/coeur_plein.png", 34.0, Vector2(85, 38)]]:
		var s := Sprite2D.new()
		s.texture = load("res://assets/" + e[0])
		s.scale = Vector2.ONE * (e[1] / s.texture.get_height())
		s.position = milieu + e[2]
		bulle.add_child(s)
	return bulle


func actif() -> bool:
	return "bavardo" in Partie.pouvoirs


func _process(_delta: float) -> void:
	for nom in PARLEURS:
		var t = _textes[nom]
		var porteur: Node2D = t.get_parent()
		var o = animal(nom)
		if nom == "ours":
			bulle_reve.visible = false
		if o == null or not o.visible or main.joueur == null or main._dans_maison \
				or main.carte_ouverte or o.global_position.distance_to(main.joueur.global_position) > PORTEE:
			porteur.visible = false
			_dit.erase(nom)
			continue
		var reve: bool = nom == "ours" and Partie.ours_dort()
		if not actif() and not reve:
			porteur.visible = false
			continue
		var phrase: String = REVE_OURS if reve else ce_que_dit(nom)
		if phrase != t.texte:
			t.texte = phrase
		porteur.visible = true
		var haut: float = (o.get_node("Sprite") as Sprite2D).texture.get_height() * o.get_node("Sprite").scale.y
		if reve:
			# la bulle au-dessus de sa tête, ses mots sous ses pieds
			bulle_reve.visible = true
			# à droite de sa tête (au-dessus, elle sortirait de l'écran) : la pointe vers lui
			var sp: Sprite2D = o.get_node("Sprite")
			var r: Rect2 = sp.get_global_transform() * sp.get_rect()
			var h_bulle: float = bulle_reve.get_node("Fond").texture.get_height() * bulle_reve.get_node("Fond").scale.y
			bulle_reve.global_position = Vector2(r.end.x - 40.0, r.position.y + 0.75 * h_bulle)
			porteur.global_position = o.global_position + Vector2(-t.size.x / 2.0, 30.0)
		elif main.echanges and main.echanges.proche == o:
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
