extends RefCounted
## Construit le sol du monde à partir de data/monde.json :
## les zones (herbe, eau, désert…), les chemins, et les petits motifs d'Elena
## répartis au hasard (voir assets/README.md).
## Utilisé par scripts/main.gd : `const Sol := preload("res://scripts/sol.gd")`.

const PAS_BORD := 120.0   ## distance entre deux points des bords irréguliers (pixels)
const MAX_MOTIFS := 6000  ## par sol et par zone, pour que le Web reste rapide


## La forme d'une zone, en polygone : "rect" [x0,y0,x1,y1] ou "ellipse" [cx,cy,rx,ry].
## "onde" rend les bords irréguliers (sauf contre le bord du monde).
static func forme(z: Dictionary, taille: Vector2, bruit: FastNoiseLite) -> PackedVector2Array:
	var points := PackedVector2Array()
	if z.has("rect"):
		var r: Array = z["rect"]
		var coins := [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]
		for i in 4:
			var a: Vector2 = coins[i]
			var b: Vector2 = coins[(i + 1) % 4]
			var n := maxi(1, int(a.distance_to(b) / PAS_BORD))
			for k in n:
				points.append(a.lerp(b, float(k) / n))
	elif z.has("ellipse"):
		var e: Array = z["ellipse"]
		var n := maxi(48, int(TAU * maxf(e[2], e[3]) / PAS_BORD))
		for k in n:
			var t := TAU * k / n
			points.append(Vector2(e[0] + cos(t) * e[2], e[1] + sin(t) * e[3]))
	var onde: float = z.get("onde", 0.0)
	if onde <= 0.0:
		return points
	var resultat := PackedVector2Array()
	var nb := points.size()
	for i in nb:
		var p := points[i]
		if _sur_le_bord(p, taille):
			resultat.append(p)
			continue
		var tangente := (points[(i + 1) % nb] - points[(i - 1 + nb) % nb]).normalized()
		var normale := Vector2(tangente.y, -tangente.x)
		var q := p + normale * bruit.get_noise_2d(p.x, p.y) * onde
		resultat.append(Vector2(clampf(q.x, 0, taille.x), clampf(q.y, 0, taille.y)))
	return resultat


static func _sur_le_bord(p: Vector2, taille: Vector2) -> bool:
	return p.x <= 0.5 or p.y <= 0.5 or p.x >= taille.x - 0.5 or p.y >= taille.y - 0.5


## Un sol rempli avec le fond raccordable d'Elena (répété).
static func polygone_de_sol(nom_sol: String, poly: PackedVector2Array) -> Polygon2D:
	var p := Polygon2D.new()
	p.name = "Sol_" + nom_sol
	p.polygon = poly
	p.texture = load("res://assets/sol/%s/fond.png" % nom_sol)
	p.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	return p


## Un chemin (ou une rivière) : la ligne épaissie, remplie avec le fond du sol.
## (Un polygone plutôt qu'une Line2D : le dessin n'est pas étiré dans les virages.)
static func forme_de_ligne(points: PackedVector2Array, largeur: float) -> PackedVector2Array:
	var formes := Geometry2D.offset_polyline(points, largeur / 2.0,
		Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
	return formes[0] if formes.size() > 0 else PackedVector2Array()


## Les petits motifs d'un sol, répartis au hasard là où `accepte(p)` est vrai.
## Un MultiMesh par dessin : des milliers de motifs sans ralentir.
static func motifs(nom_sol: String, boite: Rect2, aire: float, accepte: Callable,
		manifest: Dictionary, rng: RandomNumberGenerator) -> Node2D:
	var racine := Node2D.new()
	racine.name = "Motifs_" + nom_sol
	var info: Dictionary = manifest.get("sol/%s/motifs/" % nom_sol, {})
	if info.is_empty():
		return racine
	var densite: float = info["densite_par_pixel"]
	if nom_sol == "eau":
		densite *= 0.5   # les motifs de l'eau sont un peu trop denses (assets/README.md)
	var total := mini(int(densite * aire), MAX_MOTIFS)
	var nombre: int = info["nombre"]
	var positions := []
	for i in nombre:
		positions.append([])
	var essais := 0
	var places := 0
	while places < total and essais < total * 4:
		essais += 1
		var p := Vector2(rng.randf_range(boite.position.x, boite.end.x), rng.randf_range(boite.position.y, boite.end.y))
		if accepte.call(p):
			positions[rng.randi() % nombre].append(p)
			places += 1
	for i in nombre:
		if positions[i].is_empty():
			continue
		var tex: Texture2D = load("res://assets/sol/%s/motifs/%03d.png" % [nom_sol, i])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.mesh = _carre(tex.get_size())
		mm.instance_count = positions[i].size()
		for k in positions[i].size():
			var miroir := -1.0 if rng.randf() < 0.5 else 1.0
			mm.set_instance_transform_2d(k, Transform2D(0.0, Vector2(miroir, 1.0), 0.0, positions[i][k]))
		var mmi := MultiMeshInstance2D.new()
		mmi.multimesh = mm
		mmi.texture = tex
		racine.add_child(mmi)
	return racine


static func _carre(t: Vector2) -> ArrayMesh:
	var h := t / 2.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func aire(poly: PackedVector2Array) -> float:
	var s := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) / 2.0


static func boite(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


## Distance d'un point à une ligne brisée.
static func distance_ligne(p: Vector2, points: PackedVector2Array) -> float:
	var d := INF
	for i in points.size() - 1:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1])))
	return d


static func longueur(points: PackedVector2Array) -> float:
	var l := 0.0
	for i in points.size() - 1:
		l += points[i].distance_to(points[i + 1])
	return l
