class_name Defs
extends RefCounted
## All static game data: items, buildings, products, campaign, events.
## Balance lives here; the rules that use it live in scripts/sim/.

const DAY := 24.0          ## seconds per in-game day at 1x

# ---------------------------------------------------------------- items ------
const ITEMS := {
	"steel": {"name": "Steel", "price": 300, "raw": true},
	"chemicals": {"name": "Chemicals", "price": 380, "raw": true},
	"electronics": {"name": "Electronics", "price": 1600, "raw": true},
	"parts": {"name": "Machined parts"},
	"explosives": {"name": "Explosives"},
	"castings": {"name": "Heavy castings"},
	"engine": {"name": "Engines"},
}
const RAW := ["steel", "chemicals", "electronics"]

## Finished products. ship: light (by lorry or train), heavy (by train only), sea.
const PRODUCTS := {
	"rifle": {"name": "Service Rifle", "unit": "crates", "price": 5200, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 1, "desc": "Standard infantry rifle, shipped in crates of ten."},
	"ammo": {"name": "Ammunition", "unit": "crates", "price": 2300, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 1, "desc": "Small arms cartridges. Always in demand."},
	"grenade": {"name": "Hand Grenade", "unit": "crates", "price": 5400, "ship": "light", "rail": 1,
		"stats": ["Safety", "Reliability", "Firepower"], "tier": 1, "desc": "Fragmentation grenades for infantry."},
	"shell": {"name": "Artillery Shell", "unit": "pallets", "price": 9800, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 2, "desc": "Heavy high-explosive shells for howitzers."},
	"howitzer": {"name": "Field Howitzer", "unit": "guns", "price": 56000, "ship": "heavy", "rail": 1,
		"stats": ["Range", "Accuracy", "Reliability"], "tier": 2, "desc": "Towed gun. Leaves the factory by rail only."},
	"apc": {"name": "Armoured Carrier", "unit": "vehicles", "price": 92000, "ship": "heavy", "rail": 2,
		"stats": ["Mobility", "Protection", "Firepower"], "tier": 3, "desc": "Eight-wheeled troop carrier."},
	"tank": {"name": "Main Battle Tank", "unit": "vehicles", "price": 175000, "ship": "heavy", "rail": 3,
		"stats": ["Mobility", "Protection", "Firepower"], "tier": 4, "desc": "Heavy armour. Needs a level 3 railway station."},
	"spg": {"name": "Self-Propelled Gun", "unit": "vehicles", "price": 155000, "ship": "heavy", "rail": 3,
		"stats": ["Range", "Mobility", "Protection"], "tier": 4, "desc": "Long-range gun on a tracked hull."},
	"patrol_boat": {"name": "Patrol Boat", "unit": "ships", "price": 480000, "ship": "sea", "rail": 9,
		"stats": ["Speed", "Seakeeping", "Firepower"], "tier": 5, "desc": "Fast coastal craft, launched straight from the slip."},
	"corvette": {"name": "Corvette", "unit": "ships", "price": 1500000, "ship": "sea", "rail": 9,
		"stats": ["Speed", "Protection", "Firepower"], "tier": 5, "desc": "The largest project your yard can take on."},
}
const PRODUCT_ORDER := ["rifle", "ammo", "grenade", "shell", "howitzer", "apc", "tank", "spg", "patrol_boat", "corvette"]
const STAT_BASE := 50
const STAT_STEP := 8
const STAT_MAX := 5

## Build specification, chosen per production line.
const SPECS := {
	"": {"name": "Standard", "icon": "box", "cost": 1.0, "paint": Color(0.34, 0.36, 0.25)},
	"arctic": {"name": "Arctic", "icon": "arctic", "cost": 1.12, "paint": Color(0.86, 0.89, 0.90)},
	"desert": {"name": "Desert", "icon": "desert", "cost": 1.12, "paint": Color(0.80, 0.68, 0.47)},
}
const SPEC_ORDER := ["", "arctic", "desert"]

const RECIPES := {
	"parts": {"in": {"steel": 2}, "out": 1, "time": 1.5},
	"explosives": {"in": {"chemicals": 2}, "out": 1, "time": 1.8},
	"castings": {"in": {"steel": 3}, "out": 1, "time": 1.7},
	"engine": {"in": {"castings": 2, "parts": 3}, "out": 1, "time": 9.0},
	"rifle": {"in": {"parts": 2}, "out": 1, "time": 3.2},
	"ammo": {"in": {"steel": 1, "explosives": 1}, "out": 2, "time": 4.4},
	"grenade": {"in": {"parts": 1, "explosives": 1}, "out": 1, "time": 4.4},
	"shell": {"in": {"castings": 1, "explosives": 2}, "out": 1, "time": 5.0},
	"howitzer": {"in": {"castings": 4, "parts": 6}, "out": 1, "time": 18.0},
	"apc": {"in": {"engine": 1, "castings": 6, "parts": 4, "electronics": 2}, "out": 1, "time": 24.0},
	"tank": {"in": {"engine": 2, "castings": 10, "parts": 6, "electronics": 4}, "out": 1, "time": 36.0},
	"spg": {"in": {"engine": 1, "castings": 9, "parts": 8, "electronics": 4}, "out": 1, "time": 34.0},
	"patrol_boat": {"in": {"engine": 3, "castings": 16, "parts": 10, "electronics": 6}, "out": 1, "time": 80.0},
	"corvette": {"in": {"engine": 6, "castings": 32, "parts": 18, "electronics": 14}, "out": 1, "time": 130.0},
}

# ------------------------------------------------------------- buildings ------
## size in metres (width, depth) facing south. mech = short description of its special rule.
const BUILDINGS := {
	"hq": {"name": "Headquarters", "cat": "", "size": Vector2(20, 15), "cost": 0, "workers": 0, "power": 0,
		"desc": "Where the ministry sends its orders.", "mech": ""},
	"raw_yard": {"name": "Raw Materials Yard", "cat": "production", "size": Vector2(40, 28), "cost": 30000, "workers": 4, "power": 2,
		"desc": "Buys steel, chemicals or electronics at the daily market price.", "mech": "Choose what to import. Prices move every day."},
	"machine_shop": {"name": "Machine Shop", "cat": "production", "size": Vector2(40, 24), "cost": 45000, "workers": 8, "power": 6, "recipes": ["parts"],
		"desc": "Turns steel into machined parts.", "mech": "Set the pace. Rushing wears the machines out."},
	"chem_plant": {"name": "Chemical Plant", "cat": "production", "size": Vector2(44, 34), "cost": 65000, "workers": 8, "power": 7, "recipes": ["explosives"],
		"desc": "Turns chemicals into explosives.", "mech": "Hazardous. Keep it away from other buildings, or run it with strict safety."},
	"small_arms": {"name": "Small Arms Plant", "cat": "production", "size": Vector2(40, 24), "cost": 60000, "workers": 10, "power": 5, "recipes": ["rifle"],
		"desc": "Assembles rifles from machined parts.", "mech": "Pick a specification to match orders."},
	"munitions": {"name": "Munitions Plant", "cat": "production", "size": Vector2(44, 28), "cost": 70000, "workers": 10, "power": 5, "recipes": ["ammo", "grenade", "shell"],
		"desc": "Fills cartridges, grenades and later shells.", "mech": "One line, several products. Switching takes retooling time."},
	"foundry": {"name": "Foundry", "cat": "production", "size": Vector2(52, 34), "cost": 110000, "workers": 12, "power": 12, "recipes": ["castings"],
		"desc": "Casts heavy steel pieces for guns and armour.", "mech": "The furnace needs time to heat up. Keep it supplied and it runs at full speed."},
	"artillery_plant": {"name": "Artillery Plant", "cat": "production", "size": Vector2(56, 30), "cost": 150000, "workers": 14, "power": 10, "recipes": ["howitzer"],
		"desc": "Builds field howitzers.", "mech": "Guns are heavy: only a flatbed truck with its crane takes them to the railway station."},
	"engine_works": {"name": "Engine Works", "cat": "production", "size": Vector2(44, 28), "cost": 160000, "workers": 12, "power": 9, "recipes": ["engine"],
		"desc": "Builds engines for vehicles and ships.", "mech": "Set the pace. Rushing wears the machines out."},
	"vehicle_assembly": {"name": "Vehicle Assembly", "cat": "production", "size": Vector2(84, 42), "cost": 420000, "workers": 22, "power": 16, "recipes": ["apc", "tank", "spg"],
		"desc": "Final assembly hall for armoured vehicles.", "mech": "Finished vehicles drive to the railway station by themselves. They need a road to it."},
	"shipyard": {"name": "Shipyard", "cat": "production", "size": Vector2(84, 60), "cost": 1400000, "workers": 34, "power": 22, "recipes": ["patrol_boat", "corvette"], "fixed": true, "limit": 1,
		"desc": "Builds ships on an open slip.", "mech": "Must stand on the coast. Hulls grow in stages, then sail away."},
	"warehouse": {"name": "Warehouse", "cat": "logistics", "size": Vector2(48, 30), "cost": 35000, "workers": 4, "power": 2,
		"desc": "Stores everything and passes it on wherever it is needed.", "mech": "The hub of the factory. Connect producers and consumers to it."},
	"truck_depot": {"name": "Truck Depot", "cat": "logistics", "size": Vector2(42, 32), "cost": 40000, "workers": 4, "power": 1,
		"desc": "Delivers crates by road.", "mech": "Needs a road to the highway. Upgrade for more and bigger lorries."},
	"rail_station": {"name": "Railway Station", "cat": "logistics", "size": Vector2(92, 24), "cost": 140000, "workers": 8, "power": 3, "fixed": true, "limit": 1,
		"desc": "Loads trains. The only way out for guns and vehicles.", "mech": "Must stand beside the track. Upgrade for longer trains and heavier loads."},
	"power_plant": {"name": "Power Plant", "cat": "power", "size": Vector2(52, 36), "cost": 110000, "workers": 5, "power": 0, "supply": 40,
		"desc": "Gas turbine. Feeds every building it is wired to.", "mech": "Boost gives 30% more power for twice the fuel."},
	"housing": {"name": "Worker Housing", "cat": "people", "size": Vector2(15, 15), "cost": 32000, "workers": 0, "power": 0, "beds": 40,
		"desc": "Room for 40 more workers.", "mech": "More beds, more people you can hire."},
	"canteen": {"name": "Canteen", "cat": "people", "size": Vector2(15, 10), "cost": 24000, "workers": 2, "power": 1, "serves": 60,
		"desc": "Warm meals for 60 workers.", "mech": "Raises morale, and morale raises output."},
	"design_bureau": {"name": "Design Bureau", "cat": "people", "size": Vector2(20, 15), "cost": 90000, "workers": 8, "power": 4,
		"desc": "Engineers who improve your models.", "mech": "Produces research points. Spend them on the Designs screen."},
	# proving ground structures: only inside a proving ground
	"firing_line": {"name": "Firing Line", "cat": "range", "size": Vector2(12, 4), "cost": 8000, "workers": 0, "power": 0,
		"desc": "Covered stands for testing small arms.", "mech": "Further from the targets gives better data."},
	"target_row": {"name": "Target Row", "cat": "range", "size": Vector2(12, 4), "cost": 6000, "workers": 0, "power": 0,
		"desc": "Targets in front of an earth berm.", "mech": "Pair it with a firing line."},
	"blast_pit": {"name": "Blast Pit", "cat": "range", "size": Vector2(8, 8), "cost": 9000, "workers": 0, "power": 0,
		"desc": "Sandbag ring for testing grenades.", "mech": ""},
	"arty_pad": {"name": "Artillery Pad", "cat": "range", "size": Vector2(8, 8), "cost": 22000, "workers": 0, "power": 0,
		"desc": "Concrete firing position for heavy guns.", "mech": "Needs a long range to the bunker."},
	"bunker_target": {"name": "Bunker Target", "cat": "range", "size": Vector2(8, 8), "cost": 18000, "workers": 0, "power": 0,
		"desc": "Reinforced target for shells and guns.", "mech": ""},
	"telemetry": {"name": "Telemetry Mast", "cat": "range", "size": Vector2(4, 4), "cost": 26000, "workers": 0, "power": 0,
		"desc": "Cameras and radar track every shot.", "mech": "+25% test data each, up to two."},
	"obstacle_course": {"name": "Obstacle Course", "cat": "range", "size": Vector2(64, 14), "cost": 38000, "workers": 0, "power": 0,
		"desc": "Ramp, logs and water for driving trials.", "mech": "Required for vehicle tests."},
	"hulk_target": {"name": "Armour Target", "cat": "range", "size": Vector2(8, 8), "cost": 24000, "workers": 0, "power": 0,
		"desc": "An old hull to shoot at.", "mech": "Required for tank tests."},
	"sea_target": {"name": "Target Barge", "cat": "range", "size": Vector2(8, 8), "cost": 45000, "workers": 0, "power": 0, "sea": true,
		"desc": "Floating target for naval guns.", "mech": "Extend the proving ground over the water."},
}
const BUILD_ORDER := {
	"production": ["raw_yard", "machine_shop", "small_arms", "chem_plant", "munitions", "foundry", "artillery_plant", "engine_works", "vehicle_assembly", "shipyard"],
	"logistics": ["warehouse", "truck_depot", "rail_station"],
	"power": ["power_plant"],
	"people": ["housing", "canteen", "design_bureau"],
	"range": ["firing_line", "target_row", "blast_pit", "arty_pad", "bunker_target", "telemetry", "obstacle_course", "hulk_target", "sea_target"],
}
const CATEGORIES := [["production", "Production"], ["logistics", "Logistics"], ["power", "Power"], ["people", "People"]]

const PACES := [["Careful", 0.8, 0.4], ["Normal", 1.0, 1.0], ["Rush", 1.35, 2.8]]
const WAGES := [["Low", 60, -20.0], ["Fair", 85, 0.0], ["High", 125, 18.0]]
const TRUCKS := [{"count": 3, "cap": 24}, {"count": 5, "cap": 32}, {"count": 7, "cap": 40}]
const TRAINS := [{"wagons": 3, "cap": 24}, {"wagons": 5, "cap": 28}, {"wagons": 8, "cap": 32}]

const CABLE_COST := 25     ## per metre, like the next one
const ROAD_COST := 45
const PYLON_COST := 900
const ZONE_COST := 4       ## per square metre
const HIRE_COST := 400

# -------------------------------------------------------- proving grounds ------
## Permit levels: how big the ground may be and how many structures fit in it.
const PERMITS := [
	{"area": 9000, "slots": 4, "cost": 0, "tier": 1},
	{"area": 18000, "slots": 7, "cost": 60000, "tier": 2},
	{"area": 30000, "slots": 11, "cost": 220000, "tier": 3},
	{"area": 48000, "slots": 16, "cost": 600000, "tier": 5},
]
const ZONE_MIN := 2500     ## square metres
const ZONE_CLEARANCE := 15.0 ## metres between a proving ground and homes or offices
const HAZARD := 18.0       ## reach of an accident at the Chemical Plant
const SPAN := 55.0         ## longest power line between two pylons
const ROAD_REACH := 18.0   ## a building this close to a road is connected to it


## from/to: structures the shot travels between. Distances in metres.
const TESTS := {
	"rifle": {"need": ["firing_line", "target_row"], "min": 40, "ideal": 90, "rp": 14, "time": 14.0},
	"ammo": {"need": ["firing_line", "target_row"], "min": 40, "ideal": 90, "rp": 10, "time": 14.0},
	"grenade": {"need": ["blast_pit"], "min": 0, "ideal": 0, "rp": 12, "time": 12.0},
	"shell": {"need": ["arty_pad", "bunker_target"], "min": 80, "ideal": 140, "rp": 22, "time": 16.0},
	"howitzer": {"need": ["arty_pad", "bunker_target"], "min": 90, "ideal": 160, "rp": 30, "time": 18.0},
	"apc": {"need": ["obstacle_course", "target_row"], "min": 40, "ideal": 90, "rp": 36, "time": 28.0},
	"tank": {"need": ["obstacle_course", "hulk_target"], "min": 80, "ideal": 150, "rp": 48, "time": 30.0},
	"spg": {"need": ["arty_pad", "bunker_target"], "min": 100, "ideal": 180, "rp": 48, "time": 20.0},
	"patrol_boat": {"need": ["sea_target"], "min": 0, "ideal": 0, "rp": 70, "time": 22.0},
	"corvette": {"need": ["sea_target"], "min": 0, "ideal": 0, "rp": 100, "time": 24.0},
}

# -------------------------------------------------------------- campaign ------
## goals: kind, arg, n, text, and a short hint on how to do it.
const DIRECTIVES := [
	{"title": "Open the line", "tier": 1, "reward": 80000,
		"brief": "The ministry needs rifles, and your plant is the only one left in the region. Get a first production line running.",
		"goals": [
			{"k": "build", "a": "raw_yard", "n": 1, "t": "Build a Raw Materials Yard", "h": "Build > Production. It buys steel for you."},
			{"k": "build", "a": "machine_shop", "n": 1, "t": "Build a Machine Shop", "h": "It turns steel into machined parts."},
			{"k": "build", "a": "small_arms", "n": 1, "t": "Build a Small Arms Plant", "h": "It turns parts into rifles."},
			{"k": "powered", "a": "", "n": 3, "t": "Wire 3 buildings to power", "h": "Pick Power line and click the Power Plant. Then click the ground to set pylons and a building to connect it."},
			{"k": "route", "a": "", "n": 2, "t": "Connect them with 2 vehicle routes", "h": "Pick Connect. Click the Yard, then the Shop. Then the Shop and the Plant. A forklift comes with each route, and a road if one is missing."},
			{"k": "make", "a": "rifle", "n": 4, "t": "Make 4 crates of rifles", "h": "Speed up time at the top if you like."},
		], "unlock": ["truck_depot", "warehouse", "housing"], "note": "Truck Depot, Warehouse and Worker Housing are now available."},
	{"title": "First delivery", "tier": 1, "reward": 110000,
		"brief": "Rifles in a shed help no one. Set up road transport and send the first crates out.",
		"goals": [
			{"k": "build", "a": "truck_depot", "n": 1, "t": "Build a Truck Depot", "h": "Build > Logistics. Place it near the highway and wire it up."},
			{"k": "road", "a": "", "n": 1, "t": "Connect the depot to the highway", "h": "Pick Road. Click beside the depot, then set bends until you reach the highway in the west."},
			{"k": "deliver", "a": "rifle", "n": 12, "t": "Deliver 12 crates of rifles", "h": "Connect the Small Arms Plant to the depot. Forklifts bring the crates, lorries take them away."},
		], "unlock": ["chem_plant", "munitions", "canteen", "ammo", "grenade"], "note": "You can now make ammunition and grenades."},
	{"title": "Keep them supplied", "tier": 1, "reward": 160000,
		"brief": "Units at the border are running low. They need cartridges and grenades as soon as you can ship them.",
		"goals": [
			{"k": "build", "a": "chem_plant", "n": 1, "t": "Build a Chemical Plant", "h": "Needs its own yard importing chemicals. Keep it 18 m from other buildings."},
			{"k": "build", "a": "munitions", "n": 1, "t": "Build a Munitions Plant", "h": "Feed it explosives and steel for ammunition."},
			{"k": "deliver", "a": "ammo", "n": 30, "t": "Deliver 30 crates of ammunition", "h": "A Warehouse in the middle keeps the routes short and simple."},
			{"k": "deliver", "a": "grenade", "n": 10, "t": "Deliver 10 crates of grenades", "h": "Switch the Munitions Plant to grenades. They need parts and explosives."},
		], "unlock": ["design_bureau", "zone", "firing_line", "target_row", "blast_pit"], "note": "Proving grounds and the Design Bureau are open to you."},
	{"title": "Prove it", "tier": 1, "reward": 220000,
		"brief": "Complaints from the field: the rifle shoots wide. Improve it, test it, and show us the numbers.",
		"goals": [
			{"k": "zone", "a": "", "n": 1, "t": "Mark out a proving ground", "h": "Pick Proving ground and click the corners of an area on free land."},
			{"k": "build", "a": "design_bureau", "n": 1, "t": "Build a Design Bureau", "h": "Build > People. It produces research points."},
			{"k": "test", "a": "rifle", "n": 1, "t": "Test the Service Rifle", "h": "Place a Firing Line and a Target Row inside the ground, 40 m or more apart."},
			{"k": "certify", "a": "", "n": 1, "t": "Certify 1 improvement", "h": "Buy an upgrade on the Designs screen, then test that model again."},
		], "unlock": ["foundry", "artillery_plant", "rail_station", "shell", "howitzer", "arty_pad", "bunker_target", "telemetry", "specs"], "note": "Artillery, the railway and special specifications are unlocked."},
	{"title": "Heavier calibre", "tier": 2, "reward": 380000,
		"brief": "You have earned a bigger job. The artillery corps needs guns, and shells to go with them.",
		"goals": [
			{"k": "build", "a": "foundry", "n": 1, "t": "Build a Foundry", "h": "Casts heavy pieces from steel."},
			{"k": "build", "a": "rail_station", "n": 1, "t": "Build a Railway Station", "h": "It snaps to the track in the north."},
			{"k": "deliver", "a": "shell", "n": 24, "t": "Deliver 24 pallets of shells", "h": "Munitions Plant, with castings and explosives."},
			{"k": "deliver", "a": "howitzer", "n": 4, "t": "Deliver 4 howitzers", "h": "Artillery Plant, with castings and parts. A flatbed truck takes the guns to the Railway Station."},
		], "unlock": ["engine_works", "vehicle_assembly", "apc", "obstacle_course", "hulk_target"], "note": "Vehicle production is unlocked."},
	{"title": "Armoured mobility", "tier": 3, "reward": 650000,
		"brief": "Infantry cannot walk into this war. Put them on wheels, behind steel.",
		"goals": [
			{"k": "build", "a": "engine_works", "n": 1, "t": "Build an Engine Works", "h": "Needs castings and parts."},
			{"k": "build", "a": "vehicle_assembly", "n": 1, "t": "Build a Vehicle Assembly hall", "h": "Needs engines, castings, parts and electronics."},
			{"k": "test", "a": "apc", "n": 1, "t": "Test the Armoured Carrier", "h": "Needs an Obstacle Course and a Target Row."},
			{"k": "deliver", "a": "apc", "n": 4, "t": "Deliver 4 carriers", "h": "The Railway Station must be level 2."},
		], "unlock": ["tank", "spg"], "note": "Tanks and self-propelled guns are unlocked."},
	{"title": "Main battle force", "tier": 4, "reward": 900000,
		"brief": "A new brigade is forming. It has crews and fuel. It does not have tanks.",
		"goals": [
			{"k": "test", "a": "tank", "n": 1, "t": "Test the Main Battle Tank", "h": "Needs an Obstacle Course and an Armour Target, 80 m apart."},
			{"k": "deliver", "a": "tank", "n": 5, "t": "Deliver 5 tanks", "h": "The Railway Station must be level 3."},
			{"k": "deliver", "a": "spg", "n": 2, "t": "Deliver 2 self-propelled guns", "h": "Switch the assembly hall when the tanks are done."},
		], "unlock": ["shipyard", "patrol_boat", "sea_target"], "note": "The coast is yours: build a Shipyard."},
	{"title": "Blue water", "tier": 5, "reward": 1200000,
		"brief": "The navy has lost its yard up north. Yours is the next best coast we have.",
		"goals": [
			{"k": "build", "a": "shipyard", "n": 1, "t": "Build a Shipyard", "h": "It snaps to the coast in the east."},
			{"k": "deliver", "a": "patrol_boat", "n": 2, "t": "Launch 2 patrol boats", "h": "Keep castings and engines flowing to the slip."},
		], "unlock": ["corvette"], "note": "You may now lay down a corvette."},
	{"title": "Flagship", "tier": 5, "reward": 2500000,
		"brief": "One last request, and the whole ministry will come to see it launched.",
		"goals": [
			{"k": "test", "a": "patrol_boat", "n": 1, "t": "Run sea trials for the Patrol Boat", "h": "Extend the proving ground over water and moor a Target Barge."},
			{"k": "deliver", "a": "corvette", "n": 1, "t": "Launch a corvette", "h": "The biggest build of your career."},
		], "unlock": [], "note": "Campaign complete. Contracts keep coming for as long as you like."},
]
const START_UNLOCKS := ["hq", "raw_yard", "machine_shop", "small_arms", "power_plant", "rifle"]

const CLIENTS := {
	"light": ["Ministry of Defence", "Border Guard", "Territorial Defence", "National Guard", "Mountain Brigade"],
	"heavy": ["Artillery Command", "Mechanised Corps", "Army Procurement", "Armoured Brigade"],
	"sea": ["Naval Command", "Coast Guard"],
}

const DIFFICULTY := {
	"relaxed": {"name": "Relaxed", "money": 900000, "pay": 1.2, "deadline": 1.5, "desc": "More cash, longer deadlines, gentle events."},
	"standard": {"name": "Standard", "money": 550000, "pay": 1.0, "deadline": 1.0, "desc": "The intended experience."},
	"wartime": {"name": "Wartime", "money": 380000, "pay": 0.9, "deadline": 0.75, "desc": "Tight budget and short deadlines."},
}

# ---------------------------------------------------------------- events ------
## fx: money, trust, morale (instant) and mod {key: multiplier} lasting `days`.
## Special fx are handled by name in Sim._apply_fx.
const EVENTS := [
	{"id": "steel_up", "title": "Steel prices jump", "icon": "money", "tier": 1, "w": 10,
		"text": "A mill up north has shut down and every yard in the country is bidding for what is left.",
		"choices": [
			{"t": "Pay the market price", "d": "Steel costs 60% more for 4 days", "fx": {"mod": {"steel": 1.6}, "days": 4, "label": "Steel +60%"}},
			{"t": "Sign a fixed contract", "d": "Pay $30,000 now, steel stays 15% cheaper for 4 days", "fx": {"money": -30000, "mod": {"steel": 0.85}, "days": 4, "label": "Steel -15%"}}]},
	{"id": "strike", "title": "The night shift walks out", "icon": "workers", "tier": 1, "w": 9, "max_morale": 62,
		"text": "Workers have gathered at the gate. They want better pay and say the canteen soup is a war crime.",
		"choices": [
			{"t": "Pay a bonus", "d": "Costs $120 per worker, morale +18", "fx": {"per_worker": -120, "morale": 18}},
			{"t": "Wait it out", "d": "Output halved for 1.5 days", "fx": {"mod": {"speed": 0.5}, "days": 1.5, "label": "Strike"}}]},
	{"id": "rush", "title": "Urgent call from the front", "icon": "contract", "tier": 1, "w": 14,
		"text": "A colonel is on the line. No forms, no committee. Just a number, a date, and double pay.",
		"choices": [
			{"t": "Take the order", "d": "Adds a short contract at double price", "fx": {"rush_order": true}},
			{"t": "Decline politely", "d": "Trust -3", "fx": {"trust": -3}}]},
	{"id": "storm", "title": "Storm over the valley", "icon": "wind", "tier": 1, "w": 8,
		"text": "Gale warnings until the weekend. The highway is a mess and the power lines are swinging.",
		"choices": [
			{"t": "Keep working", "d": "Trucks 50% slower and 20% less power for 2 days", "fx": {"mod": {"truck": 0.5, "power": 0.8}, "days": 2, "label": "Storm"}},
			{"t": "Hire a repair crew", "d": "Pay $22,000, only the trucks are slowed", "fx": {"money": -22000, "mod": {"truck": 0.7}, "days": 2, "label": "Storm"}}]},
	{"id": "inspection", "title": "Surprise inspection", "icon": "trust", "tier": 1, "w": 8,
		"text": "Two men in grey suits are walking through your halls, writing things down.",
		"choices": [
			{"t": "Open every door", "d": "Output -25% for 1 day, trust +6", "fx": {"mod": {"speed": 0.75}, "days": 1, "trust": 6, "label": "Inspection"}},
			{"t": "Offer lunch and a short tour", "d": "Costs $15,000, even odds: trust +4 or -6", "fx": {"money": -15000, "gamble_trust": [4, -6]}}]},
	{"id": "fire", "title": "Fire in the workshop", "icon": "fire", "tier": 1, "w": 8, "needs_building": true,
		"text": "Sparks, an oily rag, and a very bad afternoon. One of your buildings is burning.",
		"choices": [
			{"t": "Call the city brigade", "d": "Pay $25,000, light damage", "fx": {"money": -25000, "damage": 25}},
			{"t": "Use our own extinguishers", "d": "Free, heavy damage", "fx": {"damage": 70, "morale": -5}}]},
	{"id": "engineers", "title": "Engineers looking for work", "icon": "research", "tier": 1, "w": 8, "needs": "design_bureau",
		"text": "A design team left a rival company after an argument about tolerances. They brought their notebooks.",
		"choices": [
			{"t": "Hire them all", "d": "Pay $45,000, research +60% for 5 days", "fx": {"money": -45000, "mod": {"research": 1.6}, "days": 5, "label": "Guest engineers"}},
			{"t": "Buy the notebooks", "d": "Pay $15,000, +15 research points", "fx": {"money": -15000, "rp": 15}}]},
	{"id": "delegation", "title": "Foreign delegation", "icon": "range", "tier": 2, "w": 8, "needs_zone": true,
		"text": "Visitors from an allied country would like to see something go bang. Preferably with a good lunch.",
		"choices": [
			{"t": "Put on a show", "d": "Run any test within 3 days: $90,000 and trust +5", "fx": {"demo": true}},
			{"t": "Send a brochure", "d": "Nothing happens", "fx": {}}]},
	{"id": "rail", "title": "Track repairs", "icon": "train", "tier": 2, "w": 7, "needs": "rail_station",
		"text": "The railway has found a crack in a bridge. It may take them a while to look at it.",
		"choices": [
			{"t": "Wait for the crew", "d": "No trains for 2 days", "fx": {"mod": {"rail": 0.0}, "days": 2, "label": "Railway closed"}},
			{"t": "Send our own welders", "d": "Pay $40,000, trains keep running", "fx": {"money": -40000}}]},
	{"id": "gas", "title": "Gas supply cut", "icon": "power", "tier": 1, "w": 8,
		"text": "Pipeline maintenance, says the operator. The turbines are coughing.",
		"choices": [
			{"t": "Buy gas on the spot market", "d": "Fuel costs three times more for 3 days", "fx": {"mod": {"fuel": 3.0}, "days": 3, "label": "Gas x3"}},
			{"t": "Run on what is left", "d": "Power -35% for 2 days", "fx": {"mod": {"power": 0.65}, "days": 2, "label": "Gas shortage"}}]},
	{"id": "press", "title": "A reporter at the gate", "icon": "camera", "tier": 1, "w": 7,
		"text": "She has a camera, a good memory and a deadline. She wants to talk to your workers.",
		"choices": [
			{"t": "Let her in", "d": "Morale +10, trust -2", "fx": {"morale": 10, "trust": -2}},
			{"t": "Statement only", "d": "Trust +2", "fx": {"trust": 2}}]},
	{"id": "surplus", "title": "Electronics going cheap", "icon": "box", "tier": 3, "w": 8,
		"text": "A factory that made television sets has closed. Its stock has to go this week.",
		"choices": [
			{"t": "Reserve the lot", "d": "Pay $20,000, electronics at half price for 5 days", "fx": {"money": -20000, "mod": {"electronics": 0.5}, "days": 5, "label": "Electronics -50%"}},
			{"t": "Not now", "d": "Nothing happens", "fx": {}}]},
	{"id": "spy", "title": "Drawings have gone missing", "icon": "lock", "tier": 2, "w": 7, "needs": "design_bureau",
		"text": "A folder, a thumb drive and a man nobody remembers hiring. All gone.",
		"choices": [
			{"t": "Tighten security", "d": "Pay $35,000 and morale -4", "fx": {"money": -35000, "morale": -4}},
			{"t": "Report it and move on", "d": "Lose 20 research points, trust -4", "fx": {"rp": -20, "trust": -4}}]},
	{"id": "holiday", "title": "Founders' Day", "icon": "star", "tier": 1, "w": 7,
		"text": "The plant turns seventy. The workers have already hung the bunting.",
		"choices": [
			{"t": "Give everyone the day off", "d": "Output -60% for 1 day, morale +20", "fx": {"mod": {"speed": 0.4}, "days": 1, "morale": 20, "label": "Holiday"}},
			{"t": "Cake, then back to work", "d": "Pay $6,000, morale +5", "fx": {"money": -6000, "morale": 5}}]},
]


# --------------------------------------------------------------- helpers ------
static func base_of(key: String) -> String:
	return key.get_slice("#", 0)


static func spec_of(key: String) -> String:
	return key.get_slice("#", 1) if key.contains("#") else ""


static func make_key(base: String, spec: String) -> String:
	return base if spec == "" else base + "#" + spec


static func item_name(key: String) -> String:
	var b := base_of(key)
	var n: String = PRODUCTS[b].name if PRODUCTS.has(b) else ITEMS[b].name
	var s := spec_of(key)
	return n if s == "" else "%s (%s)" % [n, SPECS[s].name]


static func is_product(key: String) -> bool:
	return PRODUCTS.has(base_of(key))


static func thumb(id: String) -> Texture2D:
	var p := "res://assets/thumbs/%s.png" % (id if not ITEMS.has(id) else "item_" + id)
	return load(p) if ResourceLoader.exists(p) else null


static func icon(id: String) -> Texture2D:
	return load("res://assets/icons/%s.svg" % id)


static func money(v: float) -> String:
	var a := absf(v)
	var s := "-" if v < 0 else ""
	if a >= 10000000.0:
		return "%s$%.1fM" % [s, a / 1000000.0]
	if a >= 1000000.0:
		return "%s$%.2fM" % [s, a / 1000000.0]
	if a >= 10000.0:
		return "%s$%dK" % [s, int(a / 1000.0)]
	return s + "$" + commas(int(a))


static func commas(v: int) -> String:
	var t := str(absi(v))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("-" if v < 0 else "") + t + out
