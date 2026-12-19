class_name GrassRules
extends RefCounted
## Numbers of the grass: how much of it on which setting, what grows where, and where nothing may grow.
## GrassField reads them, nothing else has numbers of its own.

## Settings.v.grass. density: clumps per square metre where it grows thickest. reach: metres from the camera to which
## everything, half of it, a fifth and nothing is drawn. fine: metres of the bent blades, near: of those with half the blades,
## beyond it is a quarter. kinds: how many of the plants below. wind: how far the blades bend, 0 = they stand still.
const QUALITY: Array[Dictionary] = [
	{},   # off
	{"density": 3.2, "reach": Vector4(14, 36, 80, 160), "fine": 0.0, "near": 20.0, "kinds": 2, "wind": 0.0, "wind_end": 0.0},
	{"density": 5.5, "reach": Vector4(20, 48, 105, 230), "fine": 13.0, "near": 34.0, "kinds": 5, "wind": 0.75, "wind_end": 75.0},
	{"density": 7.0, "reach": Vector4(34, 80, 170, 360), "fine": 24.0, "near": 60.0, "kinds": 6, "wind": 1.0, "wind_end": 110.0},
]
const HALF := 0.5
const SPARSE := 0.2

## density: share of the clumps that grow. tall: height of the clumps. dry: 0 green .. 1 straw.
## patch: from which to which value of the noise the patches thicken; the further right, the more open ground.
## kinds: how often each plant is taken: turf, tall grass, tuft, stalks with seed, flowers, broad leaves.
const PROFILES := {
	"meadow": {"density": 1.0, "tall": 1.0, "dry": 0.0, "patch": Vector2(0.28, 0.46), "kinds": [6, 6, 3, 1, 1, 0]},
	"dry": {"density": 0.9, "tall": 0.95, "dry": 0.3, "patch": Vector2(0.3, 0.5), "kinds": [5, 4, 2, 4, 1, 0]},
	"roadside": {"density": 1.0, "tall": 0.8, "dry": 0.1, "patch": Vector2(0.28, 0.48), "kinds": [7, 3, 2, 1, 1, 2]},
	"works": {"density": 1.0, "tall": 0.75, "dry": 0.05, "patch": Vector2(0.28, 0.48), "kinds": [8, 2, 2, 1, 1, 2]},
	"woods": {"density": 0.85, "tall": 1.05, "dry": 0.0, "patch": Vector2(0.3, 0.5), "kinds": [4, 5, 5, 0, 0, 3]},
	"neglected": {"density": 1.0, "tall": 1.3, "dry": 0.12, "patch": Vector2(0.26, 0.42), "kinds": [3, 7, 3, 2, 1, 2]},
	"reeds": {"density": 1.0, "tall": 2.3, "dry": 0.75, "patch": Vector2(0.2, 0.4), "kinds": [0, 3, 1, 6, 0, 0]},
	"sedge": {"density": 0.8, "tall": 0.85, "dry": 0.45, "patch": Vector2(0.24, 0.46), "kinds": [2, 6, 6, 2, 0, 0]},   # in the bogs, in tussocks
	"weeds": {"density": 0.3, "tall": 0.75, "dry": 0.2, "patch": Vector2(0.47, 0.6), "kinds": [0, 2, 5, 1, 1, 4]},   # on the gravel beside the walls
}

## The greens of the land, linear. ground.gdshader mixes the same ones, so the gaps between the blades do not show.
const LUSH := Color(0.088, 0.15, 0.037)
const WARM := Color(0.15, 0.196, 0.05)
const STRAW := Color(0.27, 0.235, 0.11)

## Where nothing grows. worn: of the ground mask (buildings 1, yards and bays 0.6-0.7, roads 0.7 with a soft edge).
## The others are metres from the middle of the forest road and the railway, and from the water.
const WORN := 0.38
const WEEDS := 0.8          ## of the mask, up to which weeds grow around buildings
const SHADE := 0.55         ## share of the grass that is missing under thick trees
const ROAD := Geo.ROAD_W + 0.08   ## from the middle of a road
const SHORT := 1.6        ## metres beside roads and yards in which the grass grows up to its full height
const HIGHWAY := Geo.HIGHWAY_W + 0.05
const RAILWAY := Geo.RAIL_W + 0.7
const SHORE := 3.6
const VERGE := 6.0        ## metres beside road and railway that count as roadside
const AROUND := 70.0      ## metres of grass outside the land
const PROVING := 0.9     ## share of the grass that is gone where the proving ground is churned up
