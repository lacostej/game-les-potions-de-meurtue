extends CharacterBody2D
## Le personnage du joueur : se déplace dans toutes les directions,
## se retourne (miroir) et sautille quand il court.

const VITESSE := 320.0
const SAUTILLE_HAUTEUR := 7.0      # pixels
const SAUTILLE_FREQUENCE := 8.0    # sautillements par seconde

var personnage := "feuille"        # "feuille" ou "pasteque"
var _textures := {}
var _pieds := {}
var _temps := 0.0
var vitesse_bonus := 1.0           # la potion zoum : 2 fois plus vite
var regard := Vector2.RIGHT        # la dernière direction (pour lancer une potion)

@onready var sprite: Sprite2D = $Sprite
@onready var camera: Camera2D = $Camera


func choisir(nom: String, manifest: Dictionary) -> void:
	personnage = nom
	for pose in ["debout", "court", "assis", "caresse"]:
		var chemin := "personnages/joueur/%s_%s.png" % [nom, pose]
		if not manifest.has(chemin):
			continue
		_textures[pose] = load("res://assets/" + chemin)
		var p: Array = manifest[chemin]["pieds"]
		_pieds[pose] = Vector2(p[0], p[1])
	_montrer("debout")


func _montrer(pose: String) -> void:
	sprite.texture = _textures[pose]
	# Les pieds du dessin sont sur l'origine du nœud (pour le tri par profondeur).
	var pieds: Vector2 = _pieds[pose]
	if sprite.flip_h:
		pieds.x = sprite.texture.get_width() - pieds.x
	sprite.offset = -pieds


## S'asseoir sur un tronc d'arbre ou un gros caillou (choix d'Elena) : le dessin « assis »
## d'Elena, posé sur le siège. On se relève en bougeant (ou avec B).
var assis_sur: Node2D = null
var _avant_assis := Vector2.ZERO
func _enter_tree() -> void:
	collision_mask = 1 | 2   # le décor et l'eau (main.COUCHE_EAU)


func asseoir(siege: Node2D) -> void:
	if assis_sur:
		return
	assis_sur = siege
	_avant_assis = global_position
	$Pieds.set_deferred("disabled", true)
	global_position = siege.global_position + Vector2(0, 4)   # juste devant (tri par profondeur)
	_montrer("assis")
	var s := siege.get_node("Sprite") as Sprite2D
	sprite.position.y = -s.texture.get_height() * s.scale.y * 0.5


func lever(revenir := true) -> void:
	if assis_sur == null:
		return
	assis_sur = null
	if revenir:
		global_position = _avant_assis
	$Pieds.set_deferred("disabled", false)
	sprite.position.y = 0.0
	_montrer("debout")


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("gauche", "droite", "haut", "bas")
	if assis_sur:
		if direction != Vector2.ZERO or not is_instance_valid(assis_sur):
			lever()
		else:
			return
	velocity = direction * VITESSE * vitesse_bonus
	if direction != Vector2.ZERO:
		regard = direction.normalized()
	move_and_slide()

	if direction.x != 0.0:
		# Les dessins regardent vers la droite : miroir quand on va à gauche.
		sprite.flip_h = direction.x < 0.0

	if direction != Vector2.ZERO:
		_caresse_jusqua = -1
		_temps += delta
		_montrer("court")
		sprite.position.y = -absf(sin(_temps * PI * SAUTILLE_FREQUENCE)) * SAUTILLE_HAUTEUR
	else:
		_temps = 0.0
		_montrer("caresse" if Time.get_ticks_msec() < _caresse_jusqua and _textures.has("caresse") else "debout")
		sprite.position.y = 0.0


## Caresser l'ours (dessins d'Elena « caresser avec Y ») : un moment, le bras vers lui.
## Sur les dessins, le bras levé est à gauche : miroir si l'ours est à droite.
var _caresse_jusqua := -1
func caresser(vers: Vector2) -> void:
	_caresse_jusqua = Time.get_ticks_msec() + 1200
	sprite.flip_h = vers.x > global_position.x
	if _textures.has("caresse"):
		_montrer("caresse")
