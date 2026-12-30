extends Node
## L'état de la partie, à un seul endroit (autoload « Partie »).
## Les scènes lisent cet état ; le mode test (Godmode) le modifie ;
## la sauvegarde l'écrit dans un fichier du navigateur (FICHIER, voir « sauvegarde » plus bas).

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
var monstres_absents: Dictionary = {}       ## monstre battu -> temps où il revient (la nuit suivante)
var arbres_abimes: Array[String] = []   ## arbres que Meurtue a rendus gris (main.cle_objet)
const MIEL_PAR_JOUR := 2          ## l'ours donne du miel deux fois par jour (choix d'Elena)
var miel_ours_donnes := 0         ## combien de fois aujourd'hui
var miel_ours_jusqua := 0.0       ## temps du prochain matin : alors, on recompte
var personnage := "feuille"       ## la feuille ou la pastèque
var position_joueur = null        ## Vector2 dehors (null = au départ), gardée par la sauvegarde
var dans_maison := false

## La sauvegarde : un seul fichier, écrit tout seul (scripts/main.gd), relu au démarrage.
## Désactivée quand on lance un script de test (godot --script …), sauf si le test l'active.
const VERSION_SAUVEGARDE := 1
static var fichier := "user://partie.json"
var sauvegarde_active := not ("--script" in OS.get_cmdline_args())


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
	monstres_absents.clear()
	miel_ours_donnes = 0
	miel_ours_jusqua = 0.0
	arbres_abimes.clear()
	personnage = "feuille"
	position_joueur = null
	dans_maison = false
	change.emit()


# ---------------------------------------------------------------- sauvegarde

## Tout ce qu'il faut pour reprendre la partie (pas la vitesse du mode test).
func vers_dictionnaire() -> Dictionary:
	return {
		"version": VERSION_SAUVEGARDE,
		"sac": sac, "coffre": coffre, "potions": potions, "pages": pages,
		"chapeaux": chapeaux, "gentils_contents": gentils_contents, "monstres_battus": monstres_battus,
		"coeurs": coeurs, "coeurs_max": coeurs_max, "points": points,
		"heure": heure, "temps": temps, "ramasses": ramasses, "potion_choisie": potion_choisie,
		"effets": effets, "pouvoirs": pouvoirs, "obstacles_casses": obstacles_casses,
		"monstres_absents": monstres_absents, "miel_ours_donnes": miel_ours_donnes, "miel_ours_jusqua": miel_ours_jusqua,
		"arbres_abimes": arbres_abimes,
		"personnage": personnage, "dans_maison": dans_maison,
		"position_joueur": null if position_joueur == null else [position_joueur.x, position_joueur.y],
	}


func depuis_dictionnaire(d: Dictionary) -> void:
	nouvelle_partie()
	sac = _nombres(d.get("sac", {}))
	coffre = _nombres(d.get("coffre", {}))
	potions = _nombres(d.get("potions", {}))
	pages.assign(d.get("pages", pages))
	chapeaux = int(d.get("chapeaux", 0))
	gentils_contents.assign(d.get("gentils_contents", []))
	monstres_battus = _nombres(d.get("monstres_battus", {}))
	coeurs_max = float(d.get("coeurs_max", COEURS_DEPART))
	coeurs = clampf(float(d.get("coeurs", coeurs_max)), 0.0, coeurs_max)
	points = int(d.get("points", 0))
	heure = float(d.get("heure", 0.0))
	temps = float(d.get("temps", 0.0))
	ramasses = d.get("ramasses", {})
	potion_choisie = String(d.get("potion_choisie", ""))
	if potions.get(potion_choisie, 0) < 1:
		potion_choisie = potions.keys()[0] if potions.size() > 0 else ""
	effets = d.get("effets", {})
	pouvoirs.assign(d.get("pouvoirs", []))
	obstacles_casses.assign(d.get("obstacles_casses", []))
	monstres_absents = d.get("monstres_absents", {})
	miel_ours_donnes = int(d.get("miel_ours_donnes", 0))
	miel_ours_jusqua = float(d.get("miel_ours_jusqua", 0.0))
	arbres_abimes.assign(d.get("arbres_abimes", []))
	personnage = String(d.get("personnage", "feuille"))
	dans_maison = bool(d.get("dans_maison", false))
	var p = d.get("position_joueur")
	position_joueur = Vector2(p[0], p[1]) if p is Array and p.size() == 2 else null
	change.emit()


## Les nombres relus du fichier sont des décimaux : on les remet en entiers.
static func _nombres(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		r[k] = int(d[k])
	return r


func a_une_sauvegarde() -> bool:
	return FileAccess.file_exists(fichier)


func sauver() -> bool:
	if not sauvegarde_active:
		return false
	var f := FileAccess.open(fichier, FileAccess.WRITE)
	if f == null:
		push_warning("Impossible de sauvegarder la partie (%s)." % fichier)
		return false
	f.store_string(JSON.stringify(vers_dictionnaire()))
	f.close()
	return true


## Reprendre la partie sauvegardée. Renvoie false s'il n'y en a pas (ou si elle est illisible).
func charger() -> bool:
	if not sauvegarde_active or not a_une_sauvegarde():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(fichier))
	if not (d is Dictionary) or int(d.get("version", 0)) != VERSION_SAUVEGARDE:
		push_warning("Sauvegarde illisible : on commence une nouvelle partie.")
		return false
	depuis_dictionnaire(d)
	return true


func effacer_sauvegarde() -> void:
	if FileAccess.file_exists(fichier):
		DirAccess.remove_absolute(fichier)


## Combien de secondes avant le début de la prochaine nuit.
func avant_la_nuit() -> float:
	if heure < DUREE_JOUR:
		return DUREE_JOUR - heure
	return DUREE_JOUR + DUREE_NUIT - heure + DUREE_JOUR


## L'ours donne-t-il du miel maintenant ? (MIEL_PAR_JOUR fois par jour.) Si oui, on le compte.
func prendre_miel_ours() -> bool:
	if temps >= miel_ours_jusqua:
		miel_ours_donnes = 0
		miel_ours_jusqua = temps + avant_le_matin()
	if miel_ours_donnes >= MIEL_PAR_JOUR:
		return false
	miel_ours_donnes += 1
	return true


## Combien de secondes avant le prochain matin.
func avant_le_matin() -> float:
	return DUREE_JOUR + DUREE_NUIT - heure


## Des points ; tous les 1000 points, un cœur en plus (document du jeu § 7).
func ajouter_points(n: int) -> void:
	var avant := points / 1000
	points += n
	var gagnes := points / 1000 - avant
	if gagnes > 0:
		coeurs_max += gagnes
		coeurs += gagnes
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
