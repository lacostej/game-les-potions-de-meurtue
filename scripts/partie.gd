extends Node
## L'état de la partie, à un seul endroit (autoload « Partie »).
## Les scènes lisent cet état ; le mode test (Godmode) le modifie ;
## la sauvegarde, plus tard, n'aura qu'à l'écrire dans un fichier.

signal change   ## émis quand quelque chose change (pour rafraîchir l'affichage)

const RECETTES := "res://data/potions.json"
const DUREE_JOUR := 15.0 * 60.0   ## en secondes (document du jeu § 8)
const DUREE_NUIT := 10.0 * 60.0
const COEURS_DEPART := 4.0

var recettes: Dictionary          ## nom de la potion -> recette (data/potions.json)
var noms_ingredients: Dictionary  ## identifiant -> nom affiché

var sac: Dictionary = {}          ## identifiant d'ingrédient -> nombre
var coffre: Dictionary = {}       ## le coffre à ingrédients de la maison
var potions: Dictionary = {}      ## nom de potion -> nombre de fioles prêtes
var pages: Array[String] = []     ## pages du livre qu'on possède
var chapeaux: int = 0             ## chapeaux récupérés, pas encore rendus
var gentils_contents: Array[String] = []   ## gentils à qui on a rendu le chapeau
var monstres_battus: Dictionary = {}       ## nom -> nombre de fois
var coeurs: float = COEURS_DEPART
var coeurs_max: float = COEURS_DEPART
var points: int = 0
var heure: float = 0.0            ## secondes depuis le début du jour (0 = matin)
var vitesse_temps: float = 1.0    ## le mode test peut accélérer le temps


func _ready() -> void:
	var texte := FileAccess.get_file_as_string(RECETTES)
	var donnees = JSON.parse_string(texte)
	if donnees == null:
		push_error("Impossible de lire " + RECETTES)
		return
	noms_ingredients = donnees["ingredients"]
	for r in donnees["potions"]:
		recettes[r["nom"]] = r
	nouvelle_partie()


func _process(delta: float) -> void:
	heure = fmod(heure + delta * vitesse_temps, DUREE_JOUR + DUREE_NUIT)


## Le début du jeu : livre presque vide (pages de tapou et pikou), coffre vide.
func nouvelle_partie() -> void:
	sac.clear()
	coffre.clear()
	potions.clear()
	pages.clear()
	for p in ["tapou", "pikou"]:
		pages.append(p)
	chapeaux = 0
	gentils_contents.clear()
	monstres_battus.clear()
	coeurs_max = COEURS_DEPART
	coeurs = coeurs_max
	points = 0
	heure = 0.0
	vitesse_temps = 1.0
	change.emit()


func est_la_nuit() -> bool:
	return heure >= DUREE_JOUR


func ajouter_ingredient(id: String, nombre := 1) -> void:
	sac[id] = sac.get(id, 0) + nombre
	change.emit()


func donner_page(nom: String) -> void:
	if nom in recettes and nom not in pages:
		pages.append(nom)
		change.emit()


## Les ingrédients disponibles (sac + coffre), comme à la table.
func combien(id: String) -> int:
	return sac.get(id, 0) + coffre.get(id, 0)


func peut_fabriquer(nom: String) -> bool:
	if nom not in pages:
		return false
	for id in recettes[nom]["ingredients"]:
		if combien(id) < 1:
			return false
	return true


## Fabrique une potion : prend 1 de chaque ingrédient (d'abord dans le coffre).
func fabriquer(nom: String) -> bool:
	if not peut_fabriquer(nom):
		return false
	for id in recettes[nom]["ingredients"]:
		var dans: Dictionary = coffre if coffre.get(id, 0) > 0 else sac
		dans[id] -= 1
		if dans[id] == 0:
			dans.erase(id)
	potions[nom] = potions.get(nom, 0) + 1
	change.emit()
	return true


func perdre_coeur(combien_de_coeurs := 0.5) -> void:
	if Godmode.actif and Godmode.invincible:
		return
	coeurs = maxf(coeurs - combien_de_coeurs, 0.0)
	change.emit()
