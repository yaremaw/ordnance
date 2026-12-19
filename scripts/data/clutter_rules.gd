class_name ClutterRules
extends RefCounted
## Numbers of what lies around: stones, logs, scrap, pallets, old machines. The things themselves are made by
## tools/blender/clutter.py, ClutterField places them.

## Settings.v.grass. share: of all things. reach: how far away they are drawn, against the metres in REACH.
const QUALITY: Array[Dictionary] = [
	{"share": 0.45, "reach": 0.55},
	{"share": 0.6, "reach": 0.65},
	{"share": 1.0, "reach": 1.0},
	{"share": 1.0, "reach": 1.6},
]
## Metres after which a thing has shrunk to nothing. It begins at three quarters of that, when it is a few points high.
const REACH := {"pebbles": 60, "rock": 150, "log": 170, "stump": 100, "pallets": 170, "barrels": 150, "tyres": 130, "km_post": 170, "rubble": 140}
const REACH_ELSE := 230

## What nature leaves in the woods, in the groves and in the open, with how often each is taken.
const WOODS := {"log_a": 4, "log_b": 5, "log_c": 4, "stump_a": 6, "stump_b": 5, "rock_a": 4, "rock_b": 3, "rock_c": 4, "rock_d": 3, "pebbles_a": 5, "pebbles_b": 5, "log_pile": 0.5}
const OPEN := {"pebbles_a": 6, "pebbles_b": 6, "pebbles_c": 6, "rock_a": 2, "rock_c": 3, "rock_d": 1.5, "stump_a": 1, "log_b": 0.6}
## Beside the bed of the old railway and beside the road.
const RAILWAY := {"sleepers": 4, "rails": 3, "wheelsets": 2, "relay_box": 2, "drum_b": 1.5, "pebbles_b": 4}
const HIGHWAY := {"log_pile": 2.5, "log_b": 2, "stump_a": 3, "rock_a": 2, "pebbles_a": 4, "pebbles_c": 4}
## In the clearing at the end of the road, where trees have been felled.
const CLEARED := {"stump_a": 6, "stump_b": 5, "log_a": 2, "log_b": 2, "log_pile": 2.5, "pebbles_a": 2, "rock_c": 1.5}

## Beside the walls of the buildings. any: goes with every one of the kind "production" and "logistics".
const YARD := {"pallets_a": 5, "pallets_b": 4, "pallets_c": 2, "barrels_a": 4, "barrels_b": 2, "barrels_c": 2, "drum_a": 1.5, "drum_b": 1, "scrap_bin": 2, "pipes": 1, "rubble_a": 0.6, "tyres": 0.8}
const YARDS := {
	"foundry": {"scrap_a": 6, "scrap_b": 6, "scrap_c": 4, "scrap_bin": 4, "gearbox": 1, "pallets_a": 2, "rubble_b": 2, "barrels_b": 2},
	"machine_shop": {"scrap_bin": 5, "scrap_b": 3, "scrap_c": 4, "gearbox": 2, "pallets_a": 4, "barrels_a": 3, "pipes": 2},
	"engine_works": {"scrap_bin": 4, "gearbox": 3, "barrels_a": 4, "pallets_b": 4, "scrap_c": 2},
	"vehicle_assembly": {"tyres": 5, "scrap_bin": 4, "barrels_a": 4, "pallets_b": 4, "drum_a": 2, "scrap_c": 3, "gearbox": 2},
	"artillery_plant": {"scrap_bin": 4, "pipes": 4, "scrap_c": 4, "pallets_a": 4, "barrels_a": 2},
	"chem_plant": {"barrels_a": 6, "barrels_b": 2, "barrels_c": 6, "pipes": 3, "pallets_a": 3},
	"munitions": {"pallets_a": 5, "pallets_b": 5, "barrels_c": 2, "scrap_bin": 2},
	"power_plant": {"drum_a": 5, "pipes": 4, "boiler": 1, "barrels_a": 2, "slabs": 2},
	"raw_yard": {"scrap_a": 3, "pipes": 4, "scrap_c": 4, "pallets_c": 3, "slabs": 2},
	"truck_depot": {"tyres": 7, "barrels_a": 4, "barrels_b": 2, "pallets_a": 3},
	"boiler_house": {"pipes": 5, "boiler": 1, "barrels_a": 2, "rubble_a": 1, "scrap_bin": 2},
	"repair_shop": {"scrap_bin": 4, "tyres": 4, "gearbox": 3, "barrels_a": 3, "scrap_c": 3},
	"motor_pool": {"tyres": 7, "barrels_a": 4, "barrels_b": 2, "scrap_c": 1},
	"open_store": {"pallets_a": 5, "pallets_c": 3, "pipes": 4, "slabs": 3, "drum_a": 3},
	"substation": {"drum_a": 5, "drum_b": 2, "slabs": 1},
	"loco_shed": {"wheelsets": 4, "sleepers": 3, "barrels_a": 4, "scrap_c": 2, "rails": 2},
	"rail_warehouse": {"pallets_a": 5, "pallets_b": 4, "drum_a": 2, "sleepers": 2},
	"rail_station": {"sleepers": 4, "rails": 2, "pallets_a": 4, "barrels_a": 2, "drum_a": 2},
}

const SITES := 5600        ## places in the land that are tried for what nature leaves
const WOODS_SHARE := 0.75  ## chance in the thick of the woods
const OPEN_SHARE := 0.13
const YARD_STEP := 8.5     ## metres along a wall from one try to the next
const YARD_SHARE := 0.0     ## nothing lies beside the walls: a house stands alone (user, 2026-12-17)
