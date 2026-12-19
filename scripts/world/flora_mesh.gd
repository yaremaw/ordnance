class_name FloraMesh
extends RefCounted
## Builds the trees and bushes of FloraRules.KINDS: a trunk with branches, and many small twigs with leaves from flora.png.
## A twig is no flat picture: its card is folded along the stalk, boughs and ferns also bend over towards their tip.
## All levels of one kind share one list of twigs and branches, sorted so that any first part of it still is a whole crown.
## The coarser meshes are only shorter. tree.gdshader shrinks the surplus twigs and lets the others grow before a shorter
## mesh takes over, so the change itself cannot be seen.
## UV: place in the picture. UV2: how far the wind moves it (plus 2: grows less), light and shade. CUSTOM0: middle of the
## twig or branch, and its rank 0..1; below zero for wood (-1 - rank).

const LEVELS: Array[float] = [1.0, 0.5, 0.28]   ## share of the twigs, the same in tree.gdshader
const SOFT := 0.15

static var _made := {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var c0 := PackedFloat32Array()
var ix := PackedInt32Array()
var share := 1.0
var r := RandomNumberGenerator.new()


static func mesh(kind: int, level := 0) -> ArrayMesh:
	var key := Vector2i(kind, level)
	if not _made.has(key):
		var m := FloraMesh.new()
		m.share = LEVELS[level]
		m._build(FloraRules.KINDS[kind])
		_made[key] = m._commit()
	return _made[key]


func _commit() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


func _out(rank: float) -> bool:
	return rank >= share * (1.0 + SOFT)


## A tapering, bent piece of wood. rank 0 is always there.
func _wood(pts: Array, r0: float, r1: float, sides: int, rank: float, bark := 0, shade := Vector2(0.75, 0.5), low := 0.0) -> void:
	if _out(rank):
		return
	var k := pts.size()
	if share < 0.4:
		sides = mini(sides, 4)
	var first := v.size()
	var at := Vector2(0.125 * (bark % 2), 0.0) + (Vector2(-0.25, 0.5) if bark > 1 else Vector2.ZERO)
	for i in k:
		var p: Vector3 = pts[i]
		var along: Vector3 = (pts[mini(i + 1, k - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var x := along.cross(Vector3(0.31, 0.1, 0.94)).normalized()
		var z := x.cross(along)
		var t := float(i) / (k - 1)
		var rad := lerpf(r0, r1, t) * (1.0 if rank > 0.0 else 1.75 if i == 0 else 1.12 if i == 1 else 1.0)
		for s in sides + 1:
			var a := TAU * s / sides
			var d := x * cos(a) + z * sin(a)
			v.append(p + d * rad * (1.0 if rank > 0.0 or i > 0 else 1.0 + 0.28 * sin(a * 3.0)))   # the roots begin
			n.append(d)
			uv.append(Vector2(0.755 + 0.115 * s / sides, 0.495 if i % 2 == 0 else 0.255) + at)
			uv2.append(Vector2(0.0, lerpf(shade.x, shade.y, smoothstep(low - 0.5, low + 2.0, p.y) if low > 0.0 else t)))
			c0.append_array([p.x, p.y, p.z, -1.0 - rank])
	for i in k - 1:
		for s in sides:
			var a := first + i * (sides + 1) + s
			var b := a + sides + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1])


## A twig: from its foot p towards along, with its upper side to face. fold: how far the edges hang down, arch: the tip.
## The light comes as if the whole crown were one round body, with a little of the twig's own.
func _twig(p: Vector3, along: Vector3, face: Vector3, size: float, tile: int, rank: float, round_: Vector3, light: float, sway: float, fold := 0.22, arch := 0.0, wide := 1.0) -> void:
	var flip := r.randf() < 0.5
	if FloraRules.LIKE.has(tile):
		tile = FloraRules.LIKE[tile][r.randi() % 2]
	if _out(rank):
		return
	along = along.normalized()
	var side := along.cross(face)
	side = side.normalized() if side.length() > 0.01 else along.cross(Vector3(0.3, 0.2, 0.9)).normalized()
	face = side.cross(along)
	var l := size * 1.414
	var mid := p + along * l * 0.5
	var pts := [[p, Vector2(0, 0), 0.72], [mid - side * l * 0.5 * wide - face * fold * size, Vector2(0, 1), 0.95],
		[p + along * l * (1.0 - arch * 0.25) - face * arch * l * 0.6, Vector2(1, 1), 1.1], [mid + side * l * 0.5 * wide - face * fold * size, Vector2(1, 0), 0.95]]
	if arch > 0.0:
		pts.append([mid, Vector2(0.5, 0.5), 0.95])
	var at := v.size()
	var o := Vector2(tile % 4, tile / 4) * 0.25
	var outer := face * (1.0 if face.dot(mid - round_) > 0.0 else -1.0)
	for q: Array in pts:
		var t: Vector2 = Vector2(q[1].y, q[1].x) if flip else q[1]
		v.append(q[0])
		n.append(((q[0] - round_).normalized() * 0.7 + outer * 0.3 + Vector3(0, 0.3, 0)).normalized())
		uv.append(o + Vector2(0.002 + 0.246 * t.x, 0.248 - 0.246 * t.y))
		uv2.append(Vector2(sway, light * q[2]))
		c0.append_array([mid.x, mid.y, mid.z, -1.0 - rank if tile == FloraRules.Tile.DEAD else rank])
	if arch > 0.0:
		ix.append_array([at, at + 1, at + 4, at + 1, at + 2, at + 4, at + 2, at + 3, at + 4, at + 3, at, at + 4])
	else:   # folded along the stalk
		ix.append_array([at, at + 1, at + 2, at, at + 2, at + 3])


func _dir(up := 0.0) -> Vector3:
	return (Vector3(r.randfn(0, 1), r.randfn(up, 0.8), r.randfn(0, 1)) + Vector3(0, 0.001, 0)).normalized()


func _build(k: Dictionary) -> void:
	r.seed = k.seed
	match k.form:
		"cone":
			_cone(k)
		"bush":
			_bush(k)
		"herb":
			for i: int in k.cards:
				var a := i * 2.39996 + r.randf_range(-0.3, 0.3)
				var d := Vector3(cos(a), 0, sin(a))
				var up := r.randf_range(0.5, 1.3)
				_twig(d * 0.05, d + Vector3(0, up, 0), Vector3.UP - d * 0.3, float(k.size) * r.randf_range(0.75, 1.1), k.tile, fposmod(i * 0.618, 1.0) * 0.9, Vector3(0, -0.6, 0), r.randf_range(0.8, 1.0), 0.6, 0.1, float(k.get("arch", 0.0)), 0.8)
		_:
			_broad(k)


## Broad leaves: a trunk that forks, and cards around a handful of lumps, which give the crown its uneven outline.
func _broad(k: Dictionary) -> void:
	var h: float = k.h
	var crown: float = k.crown
	var low: float = k.low
	var mid := Vector3(0, (h + low) * 0.5, 0)
	var half := (h - low) * 0.5
	var lean := Vector3(r.randfn(0, 1), 0, r.randfn(0, 1)) * 0.25 * float(k.get("lean", 1.0))
	var bark: int = k.get("bark", FloraRules.Bark.BROAD)
	var broken: bool = k.form == "broken"
	var top := h * (0.62 if broken else 0.8)
	var trunk := []
	for i in 7:
		var t := [0.0, 0.07, 0.24, 0.42, 0.6, 0.8, 1.0][i] as float
		trunk.append(Vector3(0, -0.35, 0).lerp(Vector3(0, top, 0), t) + lean * sin(t * 2.6) + Vector3(r.randfn(0, 0.05), 0, r.randfn(0, 0.05)) * h * 0.1 * t)
	var stem: float = k.stem
	_wood(trunk, stem, stem * (0.55 if broken else 0.25), 8, 0.0, bark)
	var lumps: Array[Vector3] = []
	var count: int = k.lumps
	for i in count:
		# spread over a ball, from the middle outwards; a broken tree has them only low on one side
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var a := i * 2.39996 + r.randf_range(-0.35, 0.35)
		var q := sqrt(1.0 - y * y) * r.randf_range(0.5, 0.74)
		if broken:
			a = 0.6 + r.randf_range(-1.2, 1.2)
			y = y * 0.5 - 0.35
		lumps.append(mid + lean * 0.8 + Vector3(cos(a) * q * crown, y * half * 0.68 * float(k.get("flat", 1.0)) + r.randfn(0, 0.1), sin(a) * q * crown))
	for i in count:   # branches, the lowest ones first
		var l := lumps[count - 1 - i]
		var from: Vector3 = trunk[clampi(int((l.y / top) * 5.0 - 0.2), 2, 5)]
		var bend := from.lerp(l, 0.55) + Vector3(0, -0.12 * from.distance_to(l), 0)
		var tip := l + (l - from).normalized() * crown * (0.45 if k.form == "bare" else 0.1)
		_wood([from, bend, tip], stem * 0.42, stem * 0.1, 5, 0.08 + (0.15 if k.form == "bare" else 0.9) * i / count, bark)
	var cards: int = k.cards
	var ball: float = crown * 0.36   # size of a lump
	for i in count * 3:   # the thin branches inside the lumps
		var l := lumps[i % count]
		var d := (_dir(0.3) + (l - mid).normalized() * 0.6).normalized()
		_wood([l - (l - trunk[4]) * 0.2, l + d * ball * 1.3], stem * 0.1, stem * 0.03, 3, 0.3 + 0.7 * i / count / 3.0, bark)
	for i in cards:
		var l := lumps[i % count]
		var size: float = k.size * r.randf_range(0.78, 1.15)
		var rank := float(i) / cards
		var out := ((l - mid) / Vector3(crown, half, crown)).limit_length(1.0)
		if k.form == "bare":
			var d := (out + _dir(0.3) * 0.7).normalized()
			_twig(l + d * 0.2, d, _dir(), size, k.tile, rank, mid, 0.85, 0.3, 0.1)
			continue
		# evenly round the lump, most of them on the side that looks out of the crown
		var d := (_dir(0.1) + out * 0.9).normalized()
		var p := l + d * ball * r.randf_range(-0.35, 0.4)
		var along := (d + Vector3(r.randfn(0, 0.35), r.randfn(float(k.get("hang", 0.0)), 0.3), r.randfn(0, 0.35))).normalized()
		var tip := p + along * size
		var deep := clampf(((tip - mid) / Vector3(crown, half, crown)).length(), 0.0, 1.0)
		var high := clampf((tip.y - low) / (h - low), 0.0, 1.0)
		var face := Vector3(0, 0.6, 0) + (tip - mid).normalized() * 0.6 + _dir() * 0.75
		_twig(p, along, face, size, k.tile, rank, mid - Vector3(0, half * 0.35, 0), (0.5 + 0.28 * deep + 0.34 * high) * r.randf_range(0.85, 1.12), 0.5 + 0.4 * high, 0.22, 0.14)


## Conifers: a tall bare trunk with dead stubs, and above them boughs in uneven layers with air in between: the long old
## ones below hang down, those near the tip reach up.
func _cone(k: Dictionary) -> void:
	var h: float = k.h
	var low: float = k.low
	var crown: float = k.crown
	var stem: float = k.stem
	var boughs := [FloraRules.Tile.BOUGH, FloraRules.Tile.BOUGH2, FloraRules.Tile.BOUGH3]
	var trunk := [Vector3(0, -0.35, 0), Vector3(0, 0.45 + h * 0.015, 0)]
	var rings := 4 if h < 8.0 else 7
	for i in rings:
		var t := float(i + 1) / rings
		trunk.append(Vector3(r.randfn(0, 0.012), 0, r.randfn(0, 0.012)) * h * 0.5 * (1.0 - t) + Vector3(0, lerpf(0.8, h * 0.95, t), 0))
	_wood(trunk, stem, 0.02, 8, 0.0, FloraRules.Bark.FIR, Vector2(0.72, 0.3), low)   # dark between the boughs
	if low > 1.5:   # what is left of the lower branches
		for i in int(low * 2.6):
			var a := i * 2.39996 + r.randf_range(-0.4, 0.4)
			var d := Vector3(cos(a), 0, sin(a))
			var y := low * r.randf_range(0.28, 1.25)
			_twig(Vector3(0, y, 0), d + Vector3(0, r.randf_range(-0.35, 0.1), 0), Vector3.UP + _dir() * 0.7, crown * r.randf_range(0.2, 0.48), FloraRules.Tile.DEAD, 0.25 + 0.6 * r.randf(), Vector3(0, y - 2.0, 0), 1.0, 0.1, 0.1)
	for a in 6:   # the young shoots of the tip
		var d := Vector3(cos(a * 2.4), 0, sin(a * 2.4))
		_twig(Vector3(0, h * (0.9 if a < 3 else 0.86), 0), Vector3.UP + d * (0.1 if a < 3 else 0.75), d, h * (0.065 if a < 3 else 0.05) + 0.12, boughs[a % 2], 0.0, Vector3(0, h * 0.75, 0), 1.0, 2.6, 0.1, 0.0, 0.75)
	var heart := 11
	for a in heart:   # the dark inside, so that the sky does not show between the boughs
		var t := float(a) / heart
		var d := Vector3(cos(a * 2.4), 0, sin(a * 2.4))
		_twig(Vector3(0, lerpf(low * 1.02, h * 0.82, t), 0) - d * crown * 0.2 * (1.0 - t), Vector3.UP + d * 0.5 * crown / (h - low), d, crown * (0.7 - 0.45 * t), boughs[a % 3], 0.0, Vector3(0, h * 0.1, 0), 0.4, 2.1, 0.1)
	var cards: int = k.cards
	var layers := roundi((h - low) / (0.62 if h > 8.0 else 0.36))
	var long_ := PackedFloat32Array()   # no two layers reach equally far
	for i in layers:
		long_.append(r.randf_range(0.72, 1.14))
	for i in cards:
		var spot := 0.5 / cards   # the digits of the number read backwards: any first part is spread evenly up the tree
		var bit := 0.5
		var q := i
		while q > 0:
			spot += bit * (q & 1)
			q >>= 1
			bit *= 0.5
		var t := 1.0 - pow(1.0 - minf(spot, 1.0), 0.8)   # more of them below, where the tree is wide
		var layer := clampi(int(t * layers), 0, layers - 1)
		t = clampf((layer + 0.5 + r.randfn(0, 0.2)) / layers, 0.0, 1.0)
		var l := crown * (pow(1.0 - t, 0.72) + 0.09) * long_[layer] * r.randf_range(0.66, 1.16)
		if low > 1.5:
			l *= lerpf(0.62, 1.0, smoothstep(0.0, 0.2, t))   # below they die off
		var a := i * 2.39996 + r.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var y := low + (h * 0.95 - low) * t
		var down := lerpf(0.52, -0.5, pow(t, 0.8)) + r.randf_range(-0.13, 0.13)
		var tone := (0.74 + 0.34 * t) * r.randf_range(0.8, 1.14)
		var roll := r.randf_range(0.15, 0.8) if i % 3 else r.randf_range(-0.2, 0.2)
		_twig(Vector3(0, y, 0) + out * l * 0.03, out - Vector3(0, down, 0), Vector3.UP + out * 0.35 + Vector3(-out.z, 0, out.x) * roll * (1.0 if i % 2 else -1.0), l * 0.76, boughs[r.randi() % 3], 0.6 * i / cards, Vector3(0, y - l * 0.7, 0), tone, 2.3 + 0.4 * t, 0.3, 0.2)


func _bush(k: Dictionary) -> void:
	var cards: int = k.cards
	var h: float = k.h
	var crown: float = k.crown
	var stems := 7
	for i in stems:
		var a := i * 2.39996
		var d := Vector3(cos(a), 0, sin(a)) * crown * (0.25 + 0.3 * r.randf())
		_wood([d * 0.15 - Vector3(0, 0.1, 0), d * 0.6 + Vector3(0, h * 0.4, 0), d + Vector3(0, h * 0.78, 0)], 0.028, 0.008, 4, 0.1 + 0.9 * i / stems)
	for i in cards:
		var a := i * 2.39996 + r.randf_range(-0.3, 0.3)
		var t := (i + 0.5) / cards
		var size: float = k.size * r.randf_range(0.8, 1.15)
		var d := Vector3(cos(a), 0, sin(a))
		# the foot lies on an egg inside the bush, the twig looks outwards and up
		var y := r.randf_range(0.04, 0.9)
		var q := sqrt(maxf(0.05, 1.0 - pow(absf(y - 0.35) / 0.68, 2.0))) * lerpf(0.35, 1.0, sqrt(t))
		var p := d * maxf(0.04, crown * q - size * 0.75) + Vector3(0, maxf(0.0, h * y - size * 0.45), 0)
		var along := d * (1.0 - y * 0.55) + Vector3(0, 0.5 + 0.7 * y, 0) + _dir() * 0.3
		var tip := p + along.normalized() * size * 1.3
		_twig(p, along, d + Vector3(0, 0.9, 0) + _dir() * 0.5, size, k.tile, fposmod(i * 0.618, 1.0), Vector3(0, -0.1, 0), (0.5 + 0.2 * clampf(Geo.v2(tip).length() / crown, 0, 1) + 0.34 * clampf(tip.y / h, 0, 1)) * r.randf_range(0.88, 1.1), 0.5)
