class_name FloraRules
extends RefCounted
## Numbers of the trees and bushes: how they are built, where they grow, and how much of them is shown on which setting.
## FloraMesh builds the models from KINDS, FloraField plants and shows them.

## Settings.v.grass counts for them too (0 = only the far pictures come earlier, trees never vanish).
## share: of the trees outside the plant. reach: metres from the camera to which a tree has all its twigs, then half of
## them, then 28 %; between the last two numbers every tree changes to its picture. small: metres of ferns and scrub.
const QUALITY: Array[Dictionary] = [
	{"share": 0.55, "reach": Vector4(0, 22, 55, 85), "small": 0.0, "wind": 0.0, "wind_end": 0.0},
	{"share": 0.6, "reach": Vector4(4, 22, 55, 90), "small": 30.0, "wind": 0.0, "wind_end": 0.0},
	{"share": 1.0, "reach": Vector4(8, 26, 64, 100), "small": 45.0, "wind": 1.0, "wind_end": 90.0},
	{"share": 1.0, "reach": Vector4(18, 60, 140, 210), "small": 90.0, "wind": 1.0, "wind_end": 140.0},
]

enum Tile {BROAD, BIRCH, BOUGH, TUFTS, TWIGS, FERN, SHRUB, BARK, BROAD2, BIRCH2, BOUGH2, TUFTS2, BOUGH3, DEAD, BARK2}
## the pictures that a branch may have instead of the first one
const LIKE := {Tile.BROAD: [Tile.BROAD, Tile.BROAD2], Tile.BIRCH: [Tile.BIRCH, Tile.BIRCH2], Tile.TUFTS: [Tile.TUFTS, Tile.TUFTS2]}
enum Bark {FIR, BIRCH, BROAD, PINE}

## Autumn: how many of a kind have turned, and to what. Compared with the green of the kind, as `tone` of FloraField.
## They stand together in patches: TURNED_PATCH times as many there, TURNED_ELSE elsewhere.
const TURNED := {"birch": 0.13, "linden": 0.1, "ash": 0.08, "oak": 0.07, "rowan": 0.22, "young tree": 0.2, "hazel": 0.14, "bush": 0.08, "dense bush": 0.05}
const TURNED_PATCH := 2.4
const TURNED_ELSE := 0.2
const AUTUMN := {
	"yellow": Color(0.185, 0.14, 0.032), "gold": Color(0.18, 0.1, 0.026), "orange": Color(0.17, 0.066, 0.02), "red": Color(0.125, 0.031, 0.018),
}
const TURNS := {"birch": ["yellow", "yellow", "gold"], "linden": ["yellow", "gold"], "ash": ["gold", "yellow"], "oak": ["orange", "gold"], "rowan": ["red", "orange"], "young tree": ["orange", "yellow"], "hazel": ["yellow", "gold"], "bush": ["red", "orange"], "dense bush": ["orange"]}

const OAK := Color(0.08, 0.102, 0.04)
const LINDEN := Color(0.083, 0.115, 0.039)
const ASH := Color(0.072, 0.107, 0.039)
const PALE := Color(0.108, 0.134, 0.047)
const SPRUCE := Color(0.063, 0.111, 0.052)
const YOUNG := Color(0.078, 0.134, 0.047)
const PINE := Color(0.082, 0.118, 0.052)
const GREY := Color(0.3, 0.27, 0.23)

## form: how FloraMesh builds it. h: height, crown: radius, low: where the crown begins, cards: twigs with leaves,
## size: of a twig, stem: radius of the trunk. tint: green of the leaves, linear. near: only there close to the camera.
## foot: room that it needs on the ground, if less than its crown: below tall firs stand young trees.
## thin: how much lighter the shadow is. A stand is only a picture of several trees, for the hills far away.
const KINDS: Array[Dictionary] = [
	{"id": "spruce", "form": "cone", "h": 21.0, "crown": 3.3, "low": 5.2, "cards": 215, "stem": 0.3, "foot": 2.2, "tint": SPRUCE, "seed": 3},
	{"id": "spruce2", "form": "cone", "h": 14.0, "crown": 2.9, "low": 1.7, "cards": 180, "stem": 0.2, "tint": SPRUCE, "seed": 8},
	{"id": "young spruce", "form": "cone", "h": 5.0, "crown": 1.5, "low": 0.3, "cards": 110, "stem": 0.07, "foot": 1.0, "tint": YOUNG, "seed": 11},
	{"id": "pine", "form": "broad", "h": 18.0, "crown": 3.2, "flat": 0.9, "low": 9.6, "cards": 185, "size": 1.75, "lumps": 15, "stem": 0.26, "foot": 2.6, "tile": Tile.TUFTS, "bark": Bark.PINE, "tint": PINE, "seed": 21, "lean": 0.5},
	{"id": "oak", "form": "broad", "h": 12.5, "crown": 4.6, "flat": 0.9, "low": 2.8, "cards": 245, "size": 1.8, "lumps": 19, "stem": 0.38, "tile": Tile.BROAD, "tint": OAK, "seed": 5},
	{"id": "linden", "form": "broad", "h": 10.0, "crown": 3.1, "low": 2.1, "cards": 175, "size": 1.5, "lumps": 14, "stem": 0.23, "tile": Tile.BROAD, "tint": LINDEN, "seed": 14},
	{"id": "ash", "form": "broad", "h": 15.5, "crown": 3.6, "low": 3.6, "cards": 225, "size": 1.7, "lumps": 18, "stem": 0.3, "tile": Tile.BROAD, "tint": ASH, "seed": 32},
	{"id": "birch", "form": "broad", "h": 13.0, "crown": 2.4, "low": 3.0, "cards": 180, "size": 1.4, "lumps": 15, "stem": 0.15, "foot": 2.0, "tile": Tile.BIRCH, "bark": Bark.BIRCH, "tint": PALE, "seed": 17, "lean": 0.5, "thin": true, "hang": -0.5},
	{"id": "young tree", "form": "broad", "h": 4.8, "crown": 1.3, "low": 1.2, "cards": 56, "size": 1.15, "lumps": 6, "stem": 0.06, "foot": 1.0, "tile": Tile.BIRCH, "tint": LINDEN, "seed": 23, "thin": true},
	{"id": "rowan", "form": "broad", "h": 6.2, "crown": 2.0, "low": 1.5, "cards": 100, "size": 1.4, "lumps": 9, "stem": 0.1, "foot": 1.5, "tile": Tile.BIRCH, "tint": OAK, "seed": 29},
	{"id": "dead tree", "form": "bare", "h": 10.5, "crown": 2.4, "low": 2.6, "cards": 36, "size": 1.9, "lumps": 8, "stem": 0.2, "tile": Tile.TWIGS, "tint": GREY, "seed": 41, "thin": true},
	{"id": "broken tree", "form": "broken", "h": 7.4, "crown": 2.1, "low": 2.4, "cards": 50, "size": 1.5, "lumps": 6, "stem": 0.27, "tile": Tile.BROAD, "tint": ASH, "seed": 44, "thin": true},
	{"id": "bush", "form": "bush", "h": 1.7, "crown": 1.1, "cards": 44, "size": 1.0, "tile": Tile.SHRUB, "tint": OAK, "seed": 51},
	{"id": "dense bush", "form": "bush", "h": 2.4, "crown": 1.9, "cards": 90, "size": 1.3, "tile": Tile.BROAD, "tint": ASH, "seed": 52},
	{"id": "hazel", "form": "bush", "h": 3.3, "crown": 1.6, "cards": 60, "size": 1.5, "tile": Tile.SHRUB, "tint": LINDEN, "seed": 53},
	{"id": "fern", "form": "herb", "h": 0.85, "crown": 0.5, "cards": 13, "size": 0.7, "tile": Tile.FERN, "tint": Color(0.1, 0.17, 0.045), "seed": 61, "near": true, "arch": 0.42},
	{"id": "scrub", "form": "herb", "h": 1.0, "crown": 0.45, "cards": 9, "size": 0.75, "tile": Tile.SHRUB, "tint": Color(0.16, 0.185, 0.07), "seed": 62, "near": true},
	{"id": "leafy stand", "form": "stand", "of": [4, 5, 6, 7, 5, 4, 9], "h": 15.5, "crown": 8.0, "tint": ASH, "seed": 71},
	{"id": "spruce stand", "form": "stand", "of": [0, 1, 0, 3, 1, 0, 1], "h": 20.5, "crown": 7.0, "tint": SPRUCE, "seed": 72},
	{"id": "mixed stand", "form": "stand", "of": [0, 6, 1, 5, 7, 0, 4], "h": 20.0, "crown": 7.5, "tint": Color(0.085, 0.14, 0.048), "seed": 73},
]


# ------------------------------------------------------------------- where --
const STEP := 4.9            ## metres between the places where a tree may stand
const NEAR := 70.0           ## metres outside the land to which single trees stand, beyond it are stands
const STAND := 15.5          ## metres between those
## Where those stand: from and to metres beyond NEAR, how much further apart, how much bigger.
const RINGS := [[0.0, 300.0, 0.86, 1.0], [300.0, 950.0, 1.5, 1.25], [950.0, 2300.0, 3.0, 1.5]]
const BELOW := 0.5           ## ferns and scrub for each of those places

## What grows where: how often each kind. core: inside the forest, edge: in clearings and along them.
const CORE_DARK := {"spruce": 9.0, "spruce2": 6.0, "pine": 2.2, "birch": 1.1, "rowan": 0.4, "young spruce": 4.0, "dead tree": 0.4}
const CORE_LEAFY := {"birch": 8.0, "ash": 1.0, "pine": 0.5, "spruce": 2.0, "spruce2": 2.0, "young spruce": 2.5, "young tree": 1.0, "rowan": 1.0, "dead tree": 0.3, "broken tree": 0.2}
const EDGE_DARK := {"spruce2": 4.0, "pine": 1.0, "birch": 2.0, "young spruce": 7.0, "rowan": 1.5, "bush": 1.0, "hazel": 1.0}
const EDGE_LEAFY := {"birch": 6.0, "rowan": 3.0, "young tree": 4.0, "young spruce": 3.0, "bush": 2.0, "dense bush": 1.5, "hazel": 2.0}


static func index(id: String) -> int:
	for i in KINDS.size():
		if KINDS[i].id == id:
			return i
	return -1
