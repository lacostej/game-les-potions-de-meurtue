extends Node
## L'état de la partie, à un seul endroit (autoload « Partie »).
## Les scènes lisent cet état ; le mode test (Godmode) le modifie ;
## la sauvegarde, plus tard, n'aura qu'à l'écrire dans un fichier.

signal change   ## émis quand quelque chose change (pour rafraîchir l'affichage)

const RECETTES := "res://data/potions.json"
const DUREE_JOUR := 15.0 * 60.0   ## en secondes (document du jeu § 8)
const DUREE_NUIT := 10.0 * 60.0
const COEURS_DEPART := 4.0
const CREPUSCULE := 60.0          ## le soir et le matin, la lumière change pendant 2 × 60 s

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
var temps: float = 0.0            ## secondes de jeu depuis le début de la partie (ne revient jamais à 0)
var ramasses: Dictionary = {}     ## ingrédient ramassé dans le monde -> temps où il repousse
var potion_choisie := ""          ## la potion qu'on va boire (X) ou lancer (Y)
var effets: Dictionary = {}       ## potion en cours d'effet -> temps de fin
var pouvoirs: Array[String] = []  ## les effets « pour toujours » (costo, bavardo)
var obstacles_casses: Array[String] = []   ## murs et rochers cassés par kasso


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
	temps += delta * vitesse_temps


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
	temps = 0.0
	ramasses.clear()
	potion_choisie = ""
	effets.clear()
	pouvoirs.clear()
	obstacles_casses.clear()
	change.emit()


func est_la_nuit() -> bool:
	return heure >= DUREE_JOUR


## La lumière : 1 en plein jour, 0 en pleine nuit. Elle baisse doucement
## pendant les 2 dernières minutes du jour, et remonte pendant les 2 dernières
## minutes de la nuit : le jour commence (heure 0) en pleine lumière.
func clarte() -> float:
	var fondu := 2.0 * CREPUSCULE
	if heure < DUREE_JOUR - fondu:
		return 1.0
	if heure < DUREE_JOUR:
		return (DUREE_JOUR - heure) / fondu
	var fin_nuit := DUREE_JOUR + DUREE_NUIT
	if heure > fin_nuit - fondu:
		return 1.0 - (fin_nuit - heure) / fondu
	return 0.0


func ajouter_ingredient(id: String, nombre := 1) -> void:
	sac[id] = sac.get(id, 0) + nombre
	change.emit()


func donner_page(nom: String) -> void:
	if nom in recettes and nom not in pages:
		pages.append(nom)
		change.emit()


## Ramasser un ingrédient dans le monde : il va dans le sac et repousse plus tard.
func ramasser(cle: String, id: String, repousse_dans: float) -> void:
	ramasses[cle] = temps + repousse_dans
	ajouter_ingredient(id)


func est_ramasse(cle: String) -> bool:
	return ramasses.has(cle) and temps < ramasses[cle]


## Au coffre : tout le sac passe dans le coffre. Renvoie combien d'ingrédients.
func vider_sac_dans_coffre() -> int:
	var n := 0
	for id in sac:
		coffre[id] = coffre.get(id, 0) + sac[id]
		n += sac[id]
	sac.clear()
	change.emit()
	return n


## Une potion fait-elle encore effet ?
func a_effet(nom: String) -> bool:
	return effets.has(nom) and temps < effets[nom]


## Combien de secondes dure l'effet d'une potion (« 1 min », « 30 s », « jusqu'au matin »).
func duree_en_secondes(nom: String) -> float:
	var d: String = recettes[nom]["duree"]
	if d.ends_with("min"):
		return float(d.to_int()) * 60.0
	if d.ends_with("s"):
		return float(d.to_int())
	if d != "":
		# « jusqu'au matin », « une nuit » : jusqu'au prochain matin
		return DUREE_JOUR + DUREE_NUIT - heure
	return 0.0


## Prend une fiole de la potion ; renvoie false s'il n'y en a plus.
func prendre_potion(nom: String) -> bool:
	if potions.get(nom, 0) < 1:
		return false
	potions[nom] -= 1
	if potions[nom] == 0:
		potions.erase(nom)
		if potion_choisie == nom:
			potion_choisie = potions.keys()[0] if potions.size() > 0 else ""
	change.emit()
	return true


func ajouter_potion(nom: String, nombre := 1) -> void:
	potions[nom] = potions.get(nom, 0) + nombre
	if potion_choisie == "":
		potion_choisie = nom
	change.emit()


func choisir_potion(nom: String) -> void:
	if potions.get(nom, 0) > 0:
		potion_choisie = nom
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
	ajouter_potion(nom)
	return true


func perdre_coeur(combien_de_coeurs := 0.5) -> void:
	if (Godmode.actif and Godmode.invincible) or a_effet("bouclo"):
		return
	coeurs = maxf(coeurs - combien_de_coeurs, 0.0)
	change.emit()
