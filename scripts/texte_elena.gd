extends Control
## Écrit un texte avec les lettres dessinées par Elena (assets/lettres/),
## dans les couleurs de sa palette.
##
##   var TexteElena := preload("res://scripts/texte_elena.gd")
##   var t := TexteElena.new()
##   t.couleurs = ["vert", "rose", "bleu"]   # une couleur par lettre, en boucle
##   t.taille = 60                            # hauteur d'une majuscule, en pixels
##   t.contour = 4                            # contour noir (0 = sans)
##   t.texte = "Livre de potions"
##   add_child(t)
##
## Les lettres avec accent (é, è, ê, à, ç, ë, ï…) sont composées : lettre + accent.
## Avec `largeur_max`, le texte passe à la ligne entre les mots ; "\n" force une ligne.

const DOSSIER := "res://assets/lettres/"
const INSECABLE := "\u00a0"   ## espace qui ne coupe pas la ligne
const SHADER := preload("res://scripts/texte_elena.gdshader")
const COMPOSEES := {
	"é": ["e", "aigu"], "è": ["e", "grave"], "ê": ["e", "circonflexe"], "ë": ["e", "trema"],
	"à": ["a", "grave"], "â": ["a", "circonflexe"], "ä": ["a", "trema"],
	"ù": ["u", "grave"], "û": ["u", "circonflexe"], "ü": ["u", "trema"],
	"ô": ["o", "circonflexe"], "ö": ["o", "trema"], "î": ["i", "circonflexe"], "ï": ["i", "trema"],
	"ÿ": ["y", "trema"], "ç": ["c", "cedille"],
	"É": ["E", "aigu"], "È": ["E", "grave"], "Ê": ["E", "circonflexe"], "Ë": ["E", "trema"],
	"À": ["A", "grave"], "Ç": ["C", "cedille"], "Ï": ["I", "trema"], "Ü": ["U", "trema"],
}

@export_multiline var texte := "":
	set(v):
		texte = v
		_refaire()
@export var couleurs: PackedStringArray = ["vert"]:
	set(v):
		couleurs = v
		_refaire()
@export var taille := 60.0:              ## hauteur d'une majuscule, en pixels
	set(v):
		taille = v
		_refaire()
@export var contour := 0.0:              ## épaisseur du contour noir, en pixels (0 = sans)
	set(v):
		contour = v
		_refaire()
@export var largeur_max := 0.0:          ## 0 = pas de retour à la ligne automatique
	set(v):
		largeur_max = v
		_refaire()
@export var centre := false:             ## centrer chaque ligne
	set(v):
		centre = v
		_refaire()
@export var meme_hauteur := false:       ## toutes les majuscules à la même hauteur
	set(v):
		meme_hauteur = v
		_refaire()
@export var interligne := 1.0:
	set(v):
		interligne = v
		_refaire()

var nombre_de_lignes := 0       ## après la mise en page
var inconnus := ""              ## les caractères qu'Elena n'a pas (encore) dessinés

static var _donnees := {}
static var _textures := {}
static var _materiaux := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_refaire()


static func donnees() -> Dictionary:
	if _donnees.is_empty():
		var f := FileAccess.open(DOSSIER + "lettres.json", FileAccess.READ)
		_donnees = JSON.parse_string(f.get_as_text())
	return _donnees


## Les noms des couleurs de la palette d'Elena.
static func palette() -> Array:
	return donnees()["palette"].keys()


static func _texture(fichier: String) -> Texture2D:
	if not _textures.has(fichier):
		_textures[fichier] = load(DOSSIER + fichier)
	return _textures[fichier]


static func _materiau(nom_couleur: String, contour_image: float) -> ShaderMaterial:
	var cle := "%s/%d" % [nom_couleur, roundi(contour_image)]
	if not _materiaux.has(cle):
		var rgb: Array = donnees()["palette"].get(nom_couleur, donnees()["palette"]["vert"])
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("couleur", Color8(rgb[0], rgb[1], rgb[2]))
		m.set_shader_parameter("reference_luminance", donnees()["reference_luminance"])
		m.set_shader_parameter("contour", float(roundi(contour_image)))
		_materiaux[cle] = m
	return _materiaux[cle]


## Ce qui compose un caractère : la lettre, et peut-être un accent.
func _morceaux(c: String) -> Array:
	var d := donnees()
	if COMPOSEES.has(c):
		var base: String = COMPOSEES[c][0]
		return [d["glyphes"][base], COMPOSEES[c][1], base]
	if d["glyphes"].has(c):
		return [d["glyphes"][c], "", c]
	return []


## La largeur d'encre d'un caractère (pour la mise en page), à l'échelle s.
func _avance(c: String, s: float) -> float:
	var m := _morceaux(c)
	if m.is_empty():
		return 0.0
	var e: Array = m[0]["encre"]
	return (e[2] - e[0]) * s * _echelle_lettre(m[2]) + donnees()["interlettre"] * s


func _echelle_lettre(base: String) -> float:
	if not meme_hauteur or base.to_upper() != base or base.to_lower() == base:
		return 1.0
	var e: Array = donnees()["glyphes"][base]["encre"]
	return donnees()["hauteur_majuscule"] / float(e[3] - e[1])


func _refaire() -> void:
	if not is_inside_tree() and get_child_count() == 0 and texte == "":
		return
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	inconnus = ""
	var d := donnees()
	var s := taille / float(d["hauteur_majuscule"])
	var espace: float = d["espace"] * s

	# 1. Couper en lignes (et en mots si largeur_max).
	var lignes := []
	# En français on met une espace avant ! ? : ; — elle ne doit pas couper la ligne.
	var t := texte
	for signe in ["!", "?", ":", ";"]:
		t = t.replace(" " + signe, INSECABLE + signe)
	for paragraphe in t.split("\n"):
		var ligne := ""
		var largeur := 0.0
		for mot in paragraphe.split(" "):
			var l := 0.0
			for c in mot:
				l += espace if c == INSECABLE else _avance(c, s)
			if ligne != "" and largeur_max > 0.0 and largeur + espace + l > largeur_max:
				lignes.append(ligne)
				ligne = mot
				largeur = l
			else:
				largeur += (espace if ligne != "" else 0.0) + l
				ligne = mot if ligne == "" else ligne + " " + mot
		lignes.append(ligne)
	nombre_de_lignes = lignes.size()

	# 2. Poser les lettres.
	var haut: float = d["hauteur_majuscule"] * 1.35 * s     # place pour les accents
	var bas: float = d["hauteur_minuscule"] * 0.75 * s      # place pour p, q, g, j, y
	var hauteur_ligne := (haut + bas) * interligne
	var largeur_totale := 0.0
	var largeurs := []
	for ligne in lignes:
		var l := 0.0
		for c in ligne:
			l += espace if c == " " or c == INSECABLE else _avance(c, s)
		largeurs.append(l)
		largeur_totale = maxf(largeur_totale, l)
	var k := 0
	for i in lignes.size():
		var x := 0.0
		if centre:
			x = (largeur_totale - largeurs[i]) / 2.0
		var ligne_ecriture: float = haut + i * hauteur_ligne
		for c in lignes[i]:
			if c == " " or c == INSECABLE:
				x += espace
				continue
			var m := _morceaux(c)
			if m.is_empty():
				inconnus += c
				continue
			var nom_couleur: String = couleurs[k % couleurs.size()] if couleurs.size() > 0 else "vert"
			k += 1
			_poser_lettre(m, x, ligne_ecriture, s * _echelle_lettre(m[2]), nom_couleur)
			x += _avance(c, s)
	# Pas de custom_minimum_size : Godot ne le met à jour qu'à l'image suivante,
	# et la taille ne pourrait plus rétrécir quand le texte change.
	size = Vector2(largeur_totale, nombre_de_lignes * hauteur_ligne)


func _poser_lettre(m: Array, x: float, ligne_ecriture: float, s: float, nom_couleur: String) -> void:
	var g: Dictionary = m[0]
	var accent: String = m[1]
	var e: Array = g["encre"]
	var tex := _texture(g["fichier"])
	var haut_image := 0.0
	var haut_encre: float = e[1]
	if accent != "" and accent != "cedille" and m[2] in ["i", "I"]:
		# on enlève le point du i pour mettre l'accent à sa place
		haut_image = e[1] + (e[3] - e[1]) * 0.28
		haut_encre = haut_image
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = Rect2(0, haut_image, tex.get_width(), tex.get_height() - haut_image)
		tex = a
	var origine := Vector2(x - e[0] * s, ligne_ecriture - g["ligne"] * s)
	_rect(tex, origine + Vector2(0, haut_image * s), s, nom_couleur)
	if accent == "":
		return
	var d := donnees()
	var milieu: float = origine.x + (e[0] + e[2]) / 2.0 * s
	if accent == "cedille":
		var v: Dictionary = d["glyphes"][","]
		var sv := s * 0.6
		var ev: Array = v["encre"]
		var pos := Vector2(milieu - (ev[0] + ev[2]) / 2.0 * sv, origine.y + (e[3] - 6) * s - ev[1] * sv)
		_rect(_texture(v["fichier"]), pos, sv, nom_couleur)
		return
	var ac: Dictionary = d["accents"][accent]
	var ea: Array = ac["encre"]
	var minuscule: bool = m[2] == m[2].to_lower()
	var cible: float
	if minuscule:
		cible = maxf(0.55 * (e[2] - e[0]), 0.5 * d["hauteur_minuscule"])
	else:
		cible = maxf(0.7 * (e[2] - e[0]), 0.5 * d["hauteur_majuscule"])
	var sa := s * minf(1.0, cible / float(ea[2] - ea[0]))
	var pos := Vector2(milieu - (ea[0] + ea[2]) / 2.0 * sa, origine.y + (haut_encre - 8.0) * s - ea[3] * sa)
	_rect(_texture(ac["fichier"]), pos, sa, nom_couleur)


func _rect(tex: Texture2D, pos: Vector2, s: float, nom_couleur: String) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = pos
	r.size = tex.get_size() * s
	r.material = _materiau(nom_couleur, contour / s if contour > 0.0 else 0.0)
	add_child(r)
