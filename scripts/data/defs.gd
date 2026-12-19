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

## Finished products. ship: light (by lorry or train), heavy (by train only).
const PRODUCTS := {
	"rifle": {"name": "Service Rifle", "stage": 0, "unit": "crates", "price": 5200, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 1, "desc": "Standard infantry rifle, shipped in crates of ten."},
	"ammo": {"name": "Ammunition", "stage": 1, "unit": "crates", "price": 2300, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 1, "desc": "Small arms cartridges. Always in demand."},
	"grenade": {"name": "Hand Grenade", "stage": 1, "unit": "crates", "price": 5400, "ship": "light", "rail": 1,
		"stats": ["Safety", "Reliability", "Firepower"], "tier": 1, "desc": "Fragmentation grenades for infantry."},
	"shell": {"name": "Artillery Shell", "stage": 2, "unit": "pallets", "price": 9800, "ship": "light", "rail": 1,
		"stats": ["Accuracy", "Reliability", "Firepower"], "tier": 2, "desc": "Heavy high-explosive shells for howitzers."},
	"howitzer": {"name": "Field Howitzer", "stage": 2, "unit": "guns", "price": 56000, "ship": "heavy", "rail": 1,
		"stats": ["Range", "Accuracy", "Reliability"], "tier": 2, "desc": "D-30, a towed 122 mm gun on three legs. Leaves the factory by rail only."},
	"apc": {"name": "Armoured Carrier", "stage": 3, "unit": "vehicles", "price": 92000, "ship": "heavy", "rail": 2,
		"stats": ["Mobility", "Protection", "Firepower"], "tier": 3, "desc": "BTR-70, an eight-wheeled troop carrier that swims."},
	"ifv": {"name": "Infantry Fighting Vehicle", "stage": 3, "unit": "vehicles", "price": 118000, "ship": "heavy", "rail": 2,
		"stats": ["Mobility", "Protection", "Firepower"], "tier": 3, "desc": "BMP-1. Tracks, a gun and room for eight soldiers."},
	"tank": {"name": "Main Battle Tank", "stage": 4, "unit": "vehicles", "price": 175000, "ship": "heavy", "rail": 3,
		"stats": ["Mobility", "Protection", "Firepower"], "tier": 4, "desc": "T-72. Needs a level 3 railway station."},
	"spg": {"name": "Self-Propelled Gun", "stage": 4, "unit": "vehicles", "price": 155000, "ship": "heavy", "rail": 3,
		"stats": ["Range", "Mobility", "Protection"], "tier": 4, "desc": "2S3 Akatsiya, a 152 mm gun on a tracked hull."},
}
const PRODUCT_ORDER := ["rifle", "ammo", "grenade", "shell", "howitzer", "apc", "ifv", "tank", "spg"]
const STAT_BASE := 50
const STAT_STEP := 8
const STAT_MAX := 5

## Build specification, chosen per production line.
const SPECS := {
	"": {"name": "Standard", "icon": "box", "cost": 1.0, "paint": Color(0.34, 0.36, 0.25)},
	"arctic": {"name": "Arctic", "icon": "arctic", "cost": 1.12, "paint": Color(0.86, 0.89, 0.90)},
	"desert": {"name": "Desert", "icon": "desert", "cost": 1.12, "paint": Color(0.80, 0.68, 0.47)},
	# modifications: only for the product in "of", with a model of their own that is called like them
	"apc_k": {"name": "Command car", "icon": "display", "cost": 1.2, "of": "apc"},
	"ifv_p": {"name": "Guided missile", "icon": "range", "cost": 1.18, "of": "ifv"},
	"tank_b": {"name": "Reactive armour", "icon": "trust", "cost": 1.24, "of": "tank"},
	"tank_p": {"name": "Mine plough", "icon": "wrench", "cost": 1.14, "of": "tank"},
	"spg_m": {"name": "Side skirts", "icon": "trust", "cost": 1.14, "of": "spg"},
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
	"ifv": {"in": {"engine": 1, "castings": 7, "parts": 6, "electronics": 3}, "out": 1, "time": 28.0},
	"tank": {"in": {"engine": 2, "castings": 10, "parts": 6, "electronics": 4}, "out": 1, "time": 36.0},
	"spg": {"in": {"engine": 1, "castings": 9, "parts": 8, "electronics": 4}, "out": 1, "time": 34.0},
}

# ------------------------------------------------------------- buildings ------
## size in metres (width, depth) facing south. mech = short description of its special rule.
const BUILDINGS := {
	# ---- the workshop of 1992: sheds and huts. stage: how big the company has to be, see Company.STAGES. role: the big
	# building whose work it does. own: its recipes where they differ. hold: how much material it keeps in front of it.
	"site_office": {"name": "Site Office", "role": "hq", "stage": 9, "cat": "", "size": Vector2(13.0, 9.8), "cost": 0, "workers": 0, "power": 0,
		"desc": "A telephone, a stove and a safe. This is the head office for now.", "mech": ""},
	"supply_shed": {"name": "Supply Shed", "role": "raw_yard", "stage": 0, "cat": "production", "size": Vector2(17.6, 9.6), "cost": 6000, "workers": 2, "power": 4, "flat": true, "lot": 16, "lots": 2, "suppliers": 2,
		"desc": "Buys steel, chemicals or electronics in small lots.", "mech": "Choose what to buy. A lorry of the supplier brings it, prices move every day."},
	"gun_hangar": {"name": "Gunsmiths' Hangar", "role": "small_arms", "stage": 0, "cat": "production", "size": Vector2(17, 13), "cost": 15000, "workers": 8, "power": 12, "flat": true, "hold": 18,
		"recipes": ["rifle"], "own": {"rifle": {"in": {"steel": 3}, "out": 1, "time": 9.0}}, "into": "rifle_works",
		"desc": "Old hands file, fit and stock rifles one by one at wooden benches.", "mech": "Works straight from bar steel. Slow, but it needs no other workshop."},
	"lathe_shop": {"name": "Lathe Shop", "role": "machine_shop", "stage": 1, "cat": "production", "size": Vector2(14, 10.8), "cost": 16000, "workers": 4, "power": 30, "flat": true, "hold": 18,
		"recipes": ["parts"], "own": {"parts": {"in": {"steel": 2}, "out": 1, "time": 4.0}}, "into": "machine_hall",
		"desc": "Four tired lathes that still hold a tolerance. Turns steel into parts.", "mech": "Set the pace. Rushing wears the machines out."},
	"cartridge_shop": {"name": "Cartridge Shop", "role": "munitions", "stage": 1, "cat": "production", "size": Vector2(19.4, 9.6), "cost": 18000, "workers": 7, "power": 15, "flat": true, "hold": 14,
		"recipes": ["ammo"], "own": {"ammo": {"in": {"steel": 1, "explosives": 1}, "out": 2, "time": 10.0}}, "into": "shell_shop",
		"desc": "Hand presses in a row. Loads cartridges from steel and powder.", "mech": "Needs a Powder Hut."},
	"powder_hut": {"name": "Powder Hut", "role": "chem_plant", "stage": 1, "cat": "production", "size": Vector2(14.6, 10.4), "cost": 14000, "workers": 3, "power": 8, "flat": true, "hold": 14, "hazard": 9.0,
		"recipes": ["explosives"], "own": {"explosives": {"in": {"chemicals": 2}, "out": 1, "time": 4.5}}, "into": "chem_plant",
		"desc": "Mixes powder behind earth banks. Nobody smokes here.", "mech": "Hazardous. Leave 9 m to other buildings, or run it with strict safety."},
	"grenade_shop": {"name": "Grenade Shop", "role": "munitions", "stage": 1, "cat": "production", "size": Vector2(12.2, 11.8), "cost": 20000, "workers": 6, "power": 14, "flat": true, "hold": 14,
		"recipes": ["grenade"], "own": {"grenade": {"in": {"parts": 1, "explosives": 1}, "out": 1, "time": 10.0}}, "into": "shell_shop",
		"desc": "Fills grenades and screws in the fuses.", "mech": "Needs a Lathe Shop and a Powder Hut."},
	"forge": {"name": "Forge", "role": "foundry", "stage": 1, "cat": "production", "size": Vector2(16.6, 11), "cost": 24000, "workers": 5, "power": 25, "flat": true, "hold": 18,
		"recipes": ["castings"], "own": {"castings": {"in": {"steel": 3}, "out": 1, "time": 5.5}}, "into": "small_foundry",
		"desc": "A cupola, a drop hammer and a brick stack. Makes the first castings.", "mech": "The furnace needs time to heat up. Keep it supplied."},
	"rifle_works": {"name": "Rifle Works", "role": "small_arms", "stage": 2, "cat": "production", "size": Vector2(25.6, 19), "cost": 75000, "workers": 14, "power": 120, "flat": true, "hold": 40,
		"recipes": ["rifle"], "own": {"rifle": {"in": {"parts": 2}, "out": 1, "time": 4.0}}, "into": "small_arms",
		"desc": "Assembles rifles from parts, from bench to bench.", "mech": "Pick a specification to match orders."},
	"machine_hall": {"name": "Machine Hall", "role": "machine_shop", "stage": 2, "cat": "production", "size": Vector2(34.4, 17.8), "cost": 70000, "workers": 10, "power": 250, "flat": true, "hold": 40,
		"recipes": ["parts"], "own": {"parts": {"in": {"steel": 2}, "out": 1, "time": 1.9}}, "into": "machine_shop",
		"desc": "A sawtooth roof over two rows of machine tools.", "mech": "Set the pace. Rushing wears the machines out."},
	"shell_shop": {"name": "Filling Shop", "role": "munitions", "stage": 2, "cat": "production", "size": Vector2(25.6, 18.4), "cost": 90000, "workers": 12, "power": 160, "flat": true, "hold": 36,
		"recipes": ["ammo", "grenade", "shell"], "own": {"shell": {"in": {"castings": 1, "explosives": 2}, "out": 1, "time": 6.0}}, "into": "munitions",
		"desc": "Fills cartridges, grenades and artillery shells.", "mech": "One line, several products. Switching takes retooling time."},
	"small_foundry": {"name": "Foundry", "role": "foundry", "stage": 2, "cat": "production", "size": Vector2(33.4, 21), "cost": 120000, "workers": 12, "power": 400, "flat": true, "hold": 40,
		"recipes": ["castings"], "own": {"castings": {"in": {"steel": 3}, "out": 1, "time": 2.4}}, "into": "foundry",
		"desc": "Casts heavy pieces for guns, shells and engines.", "mech": "The furnace needs time to heat up. Keep it supplied and it runs at full speed."},
	"motor_workshop": {"name": "Motor Workshop", "role": "engine_works", "stage": 3, "cat": "production", "size": Vector2(27.4, 18.2), "cost": 130000, "workers": 10, "power": 220, "flat": true, "hold": 30,
		"recipes": ["engine"], "own": {"engine": {"in": {"castings": 2, "parts": 3}, "out": 1, "time": 14.0}}, "into": "engine_works",
		"desc": "Builds engines on stands and runs them on a test bench.", "mech": "Set the pace. Rushing wears the machines out."},
	"dispatch_garage": {"name": "Dispatch Garage", "role": "truck_depot", "stage": 0, "cat": "logistics", "size": Vector2(14.2, 11.6), "cost": 9000, "workers": 2, "power": 3, "flat": true, "lorries": {"count": 2, "cap": 12}, "into": "truck_depot",
		"desc": "Two old lorries that take the goods to the customers.", "mech": "Sells what nobody ordered too, at a lower price."},
	"store_shed": {"name": "Store Shed", "role": "open_store", "stage": 0, "cat": "support", "size": Vector2(17, 11), "cost": 5000, "workers": 1, "power": 2, "flat": true,
		"desc": "Shelves, a scale and a storeman with a pencil behind the ear.", "mech": "Workshops within 45 m hold twice as many goods."},
	"diesel_generator": {"name": "Diesel Generator", "role": "power_plant", "stage": 0, "cat": "power", "size": Vector2(6.6, 6.4), "cost": 6000, "workers": 1, "power": 0, "supply": 60, "flat": true, "feeds": 70.0, "fuel": [60, 260], "into": "diesel_station",
		"desc": "An army surplus set in a tin shed. Loud, thirsty, reliable.", "mech": "Feeds everything within 70 m, no power line needed."},
	"diesel_station": {"name": "Diesel Power Station", "role": "power_plant", "stage": 1, "cat": "power", "size": Vector2(14.2, 10.2), "cost": 28000, "workers": 2, "power": 0, "supply": 320, "flat": true, "feeds": 100.0, "fuel": [150, 800], "into": "power_plant",
		"desc": "Three ship's diesels under one roof.", "mech": "Feeds everything within 100 m, no power line needed."},
	"crew_huts": {"name": "Crew Cabins", "role": "housing", "stage": 0, "cat": "people", "size": Vector2(13, 7), "cost": 5000, "workers": 0, "power": 1, "beds": 14, "flat": true,
		"desc": "Site cabins with bunks and a samovar for 14 people.", "mech": "More beds, more people you can hire."},
	"log_house": {"name": "Log House", "role": "housing", "stage": 0, "cat": "people", "size": Vector2(13.0, 9.8), "cost": 12000, "workers": 0, "power": 3, "beds": 24,
		"desc": "Two floors of log rooms with tiled stoves for 24 people.", "mech": "More beds, more people you can hire."},
	"dormitory": {"name": "Dormitory", "role": "housing", "stage": 1, "cat": "people", "size": Vector2(23.4, 11.2), "cost": 30000, "workers": 0, "power": 12, "beds": 60, "flat": true,
		"desc": "Three floors of warm rooms for 60 people.", "mech": "More beds, more people you can hire."},
	"field_kitchen": {"name": "Canteen Hut", "role": "canteen", "stage": 0, "cat": "people", "size": Vector2(5.5, 6.4), "cost": 4000, "workers": 1, "power": 2, "serves": 25, "flat": true,
		"desc": "Soup, bread and tea for 25 workers.", "mech": "Raises morale, and morale raises output."},
	"drawing_office": {"name": "Drawing Office", "role": "design_bureau", "stage": 1, "cat": "people", "size": Vector2(14, 10), "cost": 35000, "workers": 4, "power": 10, "flat": true, "pace": 0.5,
		"desc": "Two floors of drawing boards and strong opinions.", "mech": "Produces research points. Spend them on the Designs screen."},
	"tool_room": {"name": "Tool Room", "role": "repair_shop", "stage": 1, "cat": "support", "size": Vector2(13, 9.2), "cost": 12000, "workers": 2, "power": 8, "flat": true,
		"desc": "Two fitters who can mend anything.", "mech": "Machines within 50 m wear out half as fast."},
	"boiler_hut": {"name": "Boiler Hut", "role": "boiler_house", "stage": 1, "cat": "support", "size": Vector2(13.3, 8.4), "cost": 15000, "workers": 2, "power": 5, "flat": true,
		"desc": "One coal boiler and a thin steel stack.", "mech": "Lay heating pipes from it: every heated building works 10% faster. 4 pipes."},
	"transformer_kiosk": {"name": "Transformer Kiosk", "role": "substation", "stage": 1, "cat": "support", "size": Vector2(4.7, 4.7), "cost": 7000, "workers": 0, "power": 1, "flat": true, "feeds": 70.0,
		"desc": "A narrow brick tower with a humming box in it.", "mech": "Passes power on to everything within 70 m. Stand it in reach of a generator or wire it up."},
	"garage_row": {"name": "Garage Row", "role": "motor_pool", "stage": 1, "cat": "support", "size": Vector2(24.2, 11), "cost": 22000, "workers": 2, "power": 6, "flat": true,
		"desc": "Five boxes, an inspection ramp and the smell of oil.", "mech": "Vehicles of connections within 80 m cost half as much to run."},
	# ---- the big halls of a national company and what comes after
	"hq": {"name": "Head Office", "stage": 9, "cat": "", "size": Vector2(24, 11.4), "cost": 0, "workers": 0, "power": 0,
		"desc": "The seat of the company.", "mech": ""},
	"raw_yard": {"name": "Materials Yard", "stage": 2, "cat": "production", "size": Vector2(51, 22), "cost": 30000, "workers": 4, "power": 200,
		"desc": "Buys steel, chemicals or electronics at the daily market price.", "mech": "Choose what to import. Prices move every day."},
	"machine_shop": {"name": "Machining Plant", "stage": 3, "cat": "production", "size": Vector2(43, 23), "cost": 45000, "workers": 8, "power": 600, "recipes": ["parts"],
		"desc": "Turns steel into machined parts.", "mech": "Set the pace. Rushing wears the machines out."},
	"chem_plant": {"name": "Chemical Plant", "stage": 3, "cat": "production", "size": Vector2(19, 17), "cost": 65000, "workers": 8, "power": 700, "recipes": ["explosives"],
		"desc": "Turns chemicals into explosives.", "mech": "Hazardous. Keep it away from other buildings, or run it with strict safety."},
	"small_arms": {"name": "Small Arms Plant", "stage": 3, "cat": "production", "size": Vector2(45, 21), "cost": 60000, "workers": 10, "power": 500, "recipes": ["rifle"],
		"desc": "Assembles rifles from machined parts.", "mech": "Pick a specification to match orders."},
	"munitions": {"name": "Munitions Plant", "stage": 3, "cat": "production", "size": Vector2(41, 23), "cost": 70000, "workers": 10, "power": 500, "recipes": ["ammo", "grenade", "shell"],
		"desc": "Fills cartridges, grenades and later shells.", "mech": "One line, several products. Switching takes retooling time."},
	"foundry": {"name": "Steel Foundry", "stage": 3, "cat": "production", "size": Vector2(49, 28), "cost": 110000, "workers": 12, "power": 1200, "recipes": ["castings"],
		"desc": "Casts heavy steel pieces for guns and armour.", "mech": "The furnace needs time to heat up. Keep it supplied and it runs at full speed."},
	"artillery_plant": {"name": "Artillery Plant", "stage": 2, "cat": "production", "size": Vector2(57, 25), "cost": 150000, "workers": 14, "power": 1000, "recipes": ["howitzer"],
		"desc": "Builds field howitzers.", "mech": "Guns are heavy: only a flatbed truck with its crane takes them to the railway station."},
	"engine_works": {"name": "Engine Works", "stage": 3, "cat": "production", "size": Vector2(47, 23), "cost": 160000, "workers": 12, "power": 900, "recipes": ["engine"],
		"desc": "Builds engines for armoured vehicles.", "mech": "Set the pace. Rushing wears the machines out."},
	"vehicle_assembly": {"name": "Vehicle Assembly", "stage": 3, "cat": "production", "size": Vector2(93, 39), "cost": 420000, "workers": 22, "power": 1600, "recipes": ["apc", "ifv", "tank", "spg"],
		"desc": "Final assembly hall for armoured vehicles.", "mech": "Finished vehicles drive to the railway station by themselves. They need a road to it."},
	# ---- modules: the shops a big plant needs around its main hall, each a house of its own (user, 2026-12-17)
	"armour_shop": {"name": "Armour Plate Shop", "flat": true, "module_of": "vehicle_assembly", "stage": 3, "cat": "production", "size": Vector2(30, 16), "cost": 38000, "workers": 4, "power": 160,
		"desc": "Cuts, bends and welds the armour plates of the hulls.", "mech": "A module of the Vehicle Assembly: stand it within 60 m of the hall."},
	"wheel_shop": {"name": "Road Wheel Shop", "flat": true, "module_of": "vehicle_assembly", "stage": 3, "cat": "production", "size": Vector2(20, 14), "cost": 26000, "workers": 3, "power": 90,
		"desc": "Presses rubber onto road wheels and fits the hubs.", "mech": "A module of the Vehicle Assembly: stand it within 60 m of the hall."},
	"track_shop": {"name": "Track Shop", "flat": true, "module_of": "vehicle_assembly", "stage": 3, "cat": "production", "size": Vector2(24, 14), "cost": 30000, "workers": 3, "power": 120,
		"desc": "Forges track links and pins them into belts.", "mech": "A module of the Vehicle Assembly: stand it within 60 m of the hall."},
	"turret_shop": {"name": "Turret Shop", "flat": true, "module_of": "vehicle_assembly", "stage": 3, "cat": "production", "size": Vector2(22, 18), "cost": 36000, "workers": 4, "power": 140,
		"desc": "Builds turrets on turning stands under a tall crane.", "mech": "A module of the Vehicle Assembly: stand it within 60 m of the hall."},
	"power_pack_shop": {"name": "Power Pack Shop", "flat": true, "module_of": "vehicle_assembly", "stage": 3, "cat": "production", "size": Vector2(18, 14), "cost": 28000, "workers": 3, "power": 110,
		"desc": "Joins engine, gearbox and cooling into one pack and runs it in a test cell.", "mech": "A module of the Vehicle Assembly: stand it within 60 m of the hall."},
	"barrel_shop": {"name": "Barrel Shop", "flat": true, "module_of": "artillery_plant", "stage": 2, "cat": "production", "size": Vector2(36, 12), "cost": 30000, "workers": 3, "power": 150,
		"desc": "A long hall where barrels are bored, with a tower for hardening them upright.", "mech": "A module of the Artillery Plant: stand it within 60 m of the hall."},
	"carriage_shop": {"name": "Carriage Shop", "flat": true, "module_of": "artillery_plant", "stage": 2, "cat": "production", "size": Vector2(22, 16), "cost": 22000, "workers": 3, "power": 80,
		"desc": "Welds trails, axles and shields of the gun carriages.", "mech": "A module of the Artillery Plant: stand it within 60 m of the hall."},
	"proof_butt": {"name": "Proof Butt", "flat": true, "module_of": "artillery_plant", "stage": 2, "cat": "production", "size": Vector2(22, 12), "cost": 16000, "workers": 2, "power": 20,
		"desc": "Every barrel fires its proof rounds into an earth bank here.", "mech": "A module of the Artillery Plant: stand it within 60 m of the hall."},
	"barrel_mill": {"name": "Barrel Mill", "flat": true, "module_of": "small_arms", "stage": 3, "cat": "production", "size": Vector2(22, 12), "cost": 14000, "workers": 2, "power": 90,
		"desc": "Drills and rifles the barrels.", "mech": "A module of the Small Arms Plant: stand it within 60 m of the hall."},
	"stock_shop": {"name": "Stock Shop", "flat": true, "module_of": "small_arms", "stage": 3, "cat": "production", "size": Vector2(18, 12), "cost": 10000, "workers": 2, "power": 40,
		"desc": "Dries birch and cuts it into rifle stocks.", "mech": "A module of the Small Arms Plant: stand it within 60 m of the hall."},
	"proof_house": {"name": "Proof House", "flat": true, "module_of": "small_arms", "stage": 3, "cat": "production", "size": Vector2(16, 10), "cost": 8000, "workers": 1, "power": 15,
		"desc": "Each rifle fires a proof round down a short tunnel.", "mech": "A module of the Small Arms Plant: stand it within 60 m of the hall."},
	"case_shop": {"name": "Case Press Shop", "flat": true, "module_of": "munitions", "stage": 3, "cat": "production", "size": Vector2(22, 14), "cost": 16000, "workers": 2, "power": 110,
		"desc": "Draws cartridge cases and shell bodies on deep presses.", "mech": "A module of the Munitions Plant: stand it within 60 m of the hall."},
	"powder_magazine": {"name": "Powder Magazine", "flat": true, "module_of": "munitions", "stage": 3, "cat": "production", "size": Vector2(14, 10), "cost": 10000, "workers": 1, "power": 5,
		"desc": "Earth-covered store for powder and fuzes.", "mech": "A module of the Munitions Plant: stand it within 60 m of the hall."},
	"packing_shop": {"name": "Packing Shop", "flat": true, "module_of": "munitions", "stage": 3, "cat": "production", "size": Vector2(18, 12), "cost": 10000, "workers": 2, "power": 30,
		"desc": "Nails rounds into crates and stencils them.", "mech": "A module of the Munitions Plant: stand it within 60 m of the hall."},
	"pattern_shop": {"name": "Pattern Shop", "flat": true, "module_of": "foundry", "stage": 3, "cat": "production", "size": Vector2(18, 12), "cost": 18000, "workers": 2, "power": 40,
		"desc": "Joiners make the wooden patterns for the moulds.", "mech": "A module of the Steel Foundry: stand it within 60 m of the hall."},
	"sand_plant": {"name": "Sand Plant", "flat": true, "module_of": "foundry", "stage": 3, "cat": "production", "size": Vector2(14, 12), "cost": 22000, "workers": 2, "power": 120,
		"desc": "Silos, a bucket elevator and mixers for the moulding sand.", "mech": "A module of the Steel Foundry: stand it within 60 m of the hall."},
	"fettling_shop": {"name": "Fettling Shop", "flat": true, "module_of": "foundry", "stage": 3, "cat": "production", "size": Vector2(22, 14), "cost": 20000, "workers": 3, "power": 140,
		"desc": "Knocks the sand off the castings and grinds them clean.", "mech": "A module of the Steel Foundry: stand it within 60 m of the hall."},
	"acid_plant": {"name": "Acid Plant", "flat": true, "module_of": "chem_plant", "stage": 3, "cat": "production", "size": Vector2(14, 14), "cost": 16000, "workers": 2, "power": 120,
		"desc": "Absorption towers that make nitric acid.", "mech": "A module of the Chemical Plant: stand it within 60 m of the hall."},
	"tank_farm": {"name": "Tank Farm", "flat": true, "module_of": "chem_plant", "stage": 3, "cat": "production", "size": Vector2(20, 14), "cost": 12000, "workers": 1, "power": 20,
		"desc": "Acid and solvent tanks inside a bund wall.", "mech": "A module of the Chemical Plant: stand it within 60 m of the hall."},
	"nitration_house": {"name": "Nitration House", "flat": true, "module_of": "chem_plant", "stage": 3, "cat": "production", "size": Vector2(12, 10), "cost": 14000, "workers": 2, "power": 60, "hazard": 6.0,
		"desc": "A small house behind blast walls where the nitration runs.", "mech": "A module of the Chemical Plant: stand it within 60 m of the hall."},
	"crank_shop": {"name": "Crankshaft Shop", "flat": true, "module_of": "engine_works", "stage": 3, "cat": "production", "size": Vector2(22, 14), "cost": 30000, "workers": 3, "power": 150,
		"desc": "Grinds crankshafts and camshafts.", "mech": "A module of the Engine Works: stand it within 60 m of the hall."},
	"test_cells": {"name": "Engine Test Cells", "flat": true, "module_of": "engine_works", "stage": 3, "cat": "production", "size": Vector2(18, 12), "cost": 26000, "workers": 2, "power": 60,
		"desc": "Every engine runs for an hour on a brake here.", "mech": "A module of the Engine Works: stand it within 60 m of the hall."},
	"heat_treat": {"name": "Heat Treatment Shop", "flat": true, "module_of": "engine_works", "stage": 3, "cat": "production", "size": Vector2(14, 12), "cost": 22000, "workers": 2, "power": 180,
		"desc": "Furnaces and quench tanks that harden the gears and shafts.", "mech": "A module of the Engine Works: stand it within 60 m of the hall."},
	"warehouse": {"name": "Warehouse", "stage": 2, "cat": "logistics", "size": Vector2(59, 28), "cost": 35000, "workers": 4, "power": 200,
		"desc": "Stores everything and passes it on wherever it is needed.", "mech": "The hub of the factory. Connect producers and consumers to it."},
	"truck_depot": {"name": "Truck Depot", "stage": 2, "cat": "logistics", "size": Vector2(50, 17), "cost": 40000, "workers": 4, "power": 100,
		"desc": "Delivers crates by road.", "mech": "Needs a road to the forest road. Upgrade for more and bigger lorries."},
	"rail_platform": {"name": "Goods Platform", "role": "warehouse", "stage": 1, "cat": "logistics", "size": Vector2(26, 8), "cost": 16000, "workers": 1, "power": 0, "rail_stop": true, "flat": true,
		"desc": "A stop of the works railway with a loading ramp.", "mech": "Stands with its back to a track you laid. Connect buildings to it, then connect it to another stop: a train runs between them."},
	"rail_gantry": {"name": "Gantry Crane", "role": "warehouse", "stage": 1, "cat": "logistics", "size": Vector2(24, 12), "cost": 48000, "workers": 2, "power": 80, "rail_stop": true, "heavy": true,
		"desc": "A stop of the works railway with a 32 t gantry crane for guns and vehicles.", "mech": "Stands with its back to a track you laid. Its trains bring flat wagons for heavy loads."},
	"rail_station": {"name": "Railway Station", "stage": 2, "cat": "logistics", "size": Vector2(124, 32), "cost": 140000, "workers": 8, "power": 300, "fixed": true, "limit": 1,
		"desc": "Loads trains. The only way out for guns and vehicles.", "mech": "Must stand beside the track. Upgrade for longer trains and heavier loads."},
	"rail_warehouse": {"name": "Transit Store", "stage": 2, "cat": "logistics", "size": Vector2(64, 24), "cost": 60000, "workers": 4, "power": 200, "fixed": true, "limit": 1,
		"desc": "A second goods shed at the siding.", "mech": "The railway station holds 50% more and loads crates 40% faster. Stands beside the track, within 220 m of the station."},
	"rail_crane": {"name": "Crane Yard", "stage": 2, "cat": "logistics", "size": Vector2(60, 26), "cost": 95000, "workers": 4, "power": 400, "fixed": true, "limit": 1,
		"desc": "A heavy gantry crane over the siding.", "mech": "Guns and vehicles are loaded twice as fast and every train brings one more flat wagon. Stands beside the track, within 220 m of the station."},
	"loco_shed": {"name": "Engine Shed", "stage": 2, "cat": "logistics", "size": Vector2(84, 22), "cost": 80000, "workers": 5, "power": 200, "fixed": true, "limit": 1,
		"desc": "Water, sand, fuel and an inspection pit for the locomotives.", "mech": "The next train follows about 15 seconds sooner. Stands beside the track, within 220 m of the station."},
	"power_plant": {"name": "Power Plant", "stage": 2, "cat": "power", "size": Vector2(43, 26.8), "cost": 110000, "workers": 5, "power": 0, "supply": 4000,
		"desc": "Gas turbine. Feeds every building it is wired to.", "mech": "Boost gives 30% more power for twice the fuel."},
	"housing": {"name": "Worker Housing", "stage": 2, "cat": "people", "size": Vector2(18, 12.8), "cost": 32000, "workers": 0, "power": 0, "beds": 40,
		"desc": "Room for 40 more workers.", "mech": "More beds, more people you can hire."},
	"canteen": {"name": "Works Canteen", "stage": 2, "cat": "people", "size": Vector2(16.2, 9.7), "cost": 24000, "workers": 2, "power": 100, "serves": 60,
		"desc": "Warm meals for 60 workers.", "mech": "Raises morale, and morale raises output."},
	"design_bureau": {"name": "Design Bureau", "stage": 2, "cat": "people", "size": Vector2(19, 11), "cost": 90000, "workers": 8, "power": 400,
		"desc": "Engineers who improve your models.", "mech": "Produces research points. Spend them on the Designs screen."},
	# what helps the halls around it, see SERVICES
	"boiler_house": {"name": "Boiler House", "stage": 2, "cat": "support", "size": Vector2(21, 14), "cost": 60000, "workers": 3, "power": 200,
		"desc": "Coal boilers and a tall stack. Lay heating pipes from it to your halls.", "mech": "Every heated building works 10% faster. 6 pipes, more with each upgrade."},
	"repair_shop": {"name": "Repair Shop", "stage": 2, "cat": "support", "size": Vector2(23, 13), "cost": 45000, "workers": 4, "power": 200,
		"desc": "Fitters, spare parts and a small crane.", "mech": "Machines within 90 m wear out half as fast."},
	"motor_pool": {"name": "Motor Pool Yard", "stage": 2, "cat": "support", "size": Vector2(33, 10.6), "cost": 50000, "workers": 3, "power": 100,
		"desc": "Garages, a wash bay and fuel for everything on wheels.", "mech": "Vehicles of connections within 140 m cost half as much to run."},
	"open_store": {"name": "Open Store", "stage": 2, "cat": "support", "size": Vector2(44, 26), "cost": 35000, "workers": 2, "power": 100,
		"desc": "Gantry crane over a paved yard.", "mech": "Buildings within 35 m hold twice as many goods."},
	"substation": {"name": "Substation", "stage": 2, "cat": "support", "size": Vector2(22, 16), "cost": 40000, "workers": 0, "power": 100,
		"desc": "Transformers and switchgear behind a fence.", "mech": "Wire it up, and every building within 60 m gets power without a line of its own."},
	"water_tower": {"name": "Water Tower", "stage": 1, "cat": "support", "size": Vector2(11, 11), "cost": 25000, "workers": 0, "power": 0,
		"desc": "Pressure for the hydrants, seen from far away.", "mech": "Fires and accidents within 120 m do a third of the damage."},
	"parking": {"name": "Staff Parking", "stage": 1, "cat": "support", "size": Vector2(34, 24), "cost": 15000, "workers": 0, "power": 0,
		"desc": "Cars, a bus stop and bicycle stands.", "mech": "Raises morale by 4, up to two of them."},
	# proving ground structures: only inside a proving ground
	"firing_line": {"name": "Firing Line", "stage": 1, "cat": "range", "size": Vector2(12, 4), "cost": 8000, "workers": 0, "power": 0,
		"desc": "Covered stands for testing small arms.", "mech": "Further from the targets gives better data."},
	"target_row": {"name": "Target Row", "stage": 1, "cat": "range", "size": Vector2(12, 4), "cost": 6000, "workers": 0, "power": 0,
		"desc": "Targets in front of an earth berm.", "mech": "Pair it with a firing line."},
	"blast_pit": {"name": "Blast Pit", "stage": 1, "cat": "range", "size": Vector2(8, 8), "cost": 9000, "workers": 0, "power": 0,
		"desc": "Sandbag ring for testing grenades.", "mech": ""},
	"arty_pad": {"name": "Artillery Pad", "stage": 2, "cat": "range", "size": Vector2(8, 8), "cost": 22000, "workers": 0, "power": 0,
		"desc": "Concrete firing position for heavy guns.", "mech": "Needs a long range to the bunker."},
	"bunker_target": {"name": "Bunker Target", "stage": 2, "cat": "range", "size": Vector2(8, 8), "cost": 18000, "workers": 0, "power": 0,
		"desc": "Reinforced target for shells and guns.", "mech": ""},
	"telemetry": {"name": "Telemetry Mast", "stage": 2, "cat": "range", "size": Vector2(4, 4), "cost": 26000, "workers": 0, "power": 0,
		"desc": "Cameras and radar track every shot.", "mech": "+25% test data each, up to two."},
	"obstacle_course": {"name": "Obstacle Course", "stage": 3, "cat": "range", "size": Vector2(64, 14), "cost": 38000, "workers": 0, "power": 0,
		"desc": "Ramp, logs and water for driving trials.", "mech": "Required for vehicle tests."},
	"hulk_target": {"name": "Armour Target", "stage": 3, "cat": "range", "size": Vector2(8, 8), "cost": 24000, "workers": 0, "power": 0,
		"desc": "An old hull to shoot at.", "mech": "Required for tank tests."},
}
## Help for other buildings. reach: metres from wall to wall. cats: who gets it. fx: see SimWorks.help.
## The modules each big plant needs within MODULE_REACH metres of its main hall before it works.
const MODULES := {
	"vehicle_assembly": ["armour_shop", "wheel_shop", "track_shop", "turret_shop", "power_pack_shop"],
	"artillery_plant": ["barrel_shop", "carriage_shop", "proof_butt"],
	"small_arms": ["barrel_mill", "stock_shop", "proof_house"],
	"munitions": ["case_shop", "powder_magazine", "packing_shop"],
	"foundry": ["pattern_shop", "sand_plant", "fettling_shop"],
	"chem_plant": ["acid_plant", "tank_farm", "nitration_house"],
	"engine_works": ["crank_shop", "test_cells", "heat_treat"],
}
const MODULE_REACH := 60.0

const SERVICES := {
	"boiler_house": {"pipes": 6, "cats": ["production", "logistics", "people"], "fx": {"speed": 0.1, "heat": 1.0}},
	"repair_shop": {"reach": 90.0, "cats": ["production"], "fx": {"care": 0.5}},
	"motor_pool": {"reach": 140.0, "cats": ["production", "logistics"], "fx": {"motor": 0.5}},
	"open_store": {"reach": 35.0, "cats": ["production", "logistics"], "fx": {"store": 1.0}},
	"substation": {"reach": 60.0, "cats": ["production", "logistics", "people", "support"], "fx": {"grid": 1.0}},
	"boiler_hut": {"pipes": 4, "cats": ["production", "logistics", "people"], "fx": {"speed": 0.1, "heat": 1.0}},
	"tool_room": {"reach": 50.0, "cats": ["production"], "fx": {"care": 0.5}},
	"garage_row": {"reach": 80.0, "cats": ["production", "logistics"], "fx": {"motor": 0.5}},
	"store_shed": {"reach": 45.0, "cats": ["production"], "fx": {"store": 1.0}},
	"diesel_generator": {"reach": 70.0, "cats": ["production", "logistics", "people", "support"], "fx": {"grid": 1.0}},
	"diesel_station": {"reach": 100.0, "cats": ["production", "logistics", "people", "support"], "fx": {"grid": 1.0}},
	"transformer_kiosk": {"reach": 70.0, "cats": ["production", "logistics", "people", "support"], "fx": {"grid": 1.0}},
	"water_tower": {"reach": 120.0, "cats": ["production", "logistics", "people", "power", "support"], "fx": {"safe": 0.67}},
}
const PIPE_COST := 120     ## per metre
const PIPE_MOST := 260.0   ## metres

## Modernisations of a building. share: of its price. fx: see SimWorks.help. The model has the part refit_<id> for each.
const REFITS := {
	"raw_yard": {"store": {"name": "Second crane runway", "desc": "Holds 60% more", "share": 0.5, "fx": {"store": 0.6}}},
	"machine_shop": {"line": {"name": "Numerical control", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"care": {"name": "Dust extraction", "desc": "Machines wear out 40% slower", "share": 0.35, "fx": {"care": 0.4}},
		"store": {"name": "Tool and bar store", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"chem_plant": {"line": {"name": "Third reactor", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"care": {"name": "Blast walls and foam", "desc": "Accidents are 70% less likely", "share": 0.4, "fx": {"calm": 0.7}},
		"store": {"name": "More tanks", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"small_arms": {"line": {"name": "Transfer line", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"store": {"name": "Armoury store", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"munitions": {"line": {"name": "Automatic filling", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"store": {"name": "Earth-covered magazines", "desc": "Holds 60% more", "share": 0.35, "fx": {"store": 0.6}}},
	"foundry": {"line": {"name": "Electric arc furnace", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"care": {"name": "Gas cleaning", "desc": "The furnace heats up twice as fast", "share": 0.35, "fx": {"warm": 1.0}},
		"store": {"name": "Casting yard", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"artillery_plant": {"line": {"name": "Deep-hole drilling", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"store": {"name": "Barrel store", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"engine_works": {"line": {"name": "Flow assembly", "desc": "20% faster, needs 25% more power", "share": 0.6, "fx": {"speed": 0.2, "draw": 0.25}},
		"care": {"name": "Oil cleaning plant", "desc": "Machines wear out 40% slower", "share": 0.35, "fx": {"care": 0.4}},
		"store": {"name": "Block store", "desc": "Holds 60% more", "share": 0.3, "fx": {"store": 0.6}}},
	"vehicle_assembly": {"line": {"name": "Welding automats", "desc": "20% faster, needs 25% more power", "share": 0.5, "fx": {"speed": 0.2, "draw": 0.25}},
		"store": {"name": "Component store", "desc": "Holds 60% more", "share": 0.25, "fx": {"store": 0.6}}},
	"warehouse": {"store": {"name": "Annexe with high racks", "desc": "Holds 60% more", "share": 0.6, "fx": {"store": 0.6}}},
	"power_plant": {"line": {"name": "Third turbine", "desc": "25% more power", "share": 0.5, "fx": {"output": 0.25}},
		"care": {"name": "Heat recovery", "desc": "Burns 25% less fuel", "share": 0.4, "fx": {"fuel": 0.25}}},
	"rail_station": {"line": {"name": "Second gantry crane", "desc": "Loads trains 50% faster, needs 25% more power", "share": 0.5, "fx": {"speed": 0.5, "draw": 0.25}}},
}
const BUILD_ORDER := {
	"production": ["supply_shed", "gun_hangar", "lathe_shop", "powder_hut", "cartridge_shop", "grenade_shop", "forge",
		"raw_yard", "rifle_works", "machine_hall", "shell_shop", "small_foundry", "artillery_plant", "barrel_shop", "carriage_shop", "proof_butt",
		"machine_shop", "small_arms", "barrel_mill", "stock_shop", "proof_house", "chem_plant", "acid_plant", "tank_farm", "nitration_house", "munitions", "case_shop", "powder_magazine", "packing_shop", "foundry", "pattern_shop", "sand_plant", "fettling_shop", "motor_workshop", "engine_works", "crank_shop", "test_cells", "heat_treat", "vehicle_assembly", "armour_shop", "wheel_shop", "track_shop", "turret_shop", "power_pack_shop"],
	"logistics": ["dispatch_garage", "store_shed", "garage_row", "warehouse", "truck_depot", "rail_platform", "rail_gantry", "rail_station", "rail_warehouse", "rail_crane", "loco_shed"],
	"power": ["diesel_generator", "diesel_station", "transformer_kiosk", "power_plant", "substation"],
	"people": ["crew_huts", "log_house", "field_kitchen", "dormitory", "drawing_office", "housing", "canteen", "design_bureau", "parking"],
	"support": ["tool_room", "boiler_hut", "water_tower", "boiler_house", "repair_shop", "motor_pool", "open_store"],
	"range": ["firing_line", "target_row", "blast_pit", "arty_pad", "bunker_target", "telemetry", "obstacle_course", "hulk_target"],
}
const CATEGORIES := [["production", "Production"], ["logistics", "Logistics"], ["power", "Power"], ["people", "People"], ["support", "Support"]]

const PACES := [["Careful", 0.8, 0.4], ["Normal", 1.0, 1.0], ["Rush", 1.35, 2.8]]
const WAGES := [["Low", 60, -20.0], ["Fair", 85, 0.0], ["High", 125, 18.0]]
const TRUCKS := [{"count": 3, "cap": 24}, {"count": 5, "cap": 32}, {"count": 7, "cap": 40}]
const TRAINS := [{"wagons": 3, "cap": 24}, {"wagons": 5, "cap": 28}, {"wagons": 8, "cap": 32}]

const CABLE_COST := 25     ## per metre
const PYLON_COST := 900
const ZONE_COST := 4       ## per square metre

## Surfaces of a road. cost: per metre. wheels, tracks: repairs for every metre a vehicle drives, times its weight (Fleet "load").
## needs: what has to be unlocked first. How fast each vehicle is on them is in Fleet.pace.
const ROADS := {
	"gravel": {"name": "Gravel", "cost": 12, "wheels": 1.2, "tracks": 15.0, "needs": "", "icon": "road_gravel",
		"desc": "Cheap. Forklifts are up to 50% slower on it, and the more traffic, the more repairs."},
	"asphalt": {"name": "Asphalt", "cost": 40, "wheels": 0.15, "tracks": 60.0, "needs": "", "icon": "road_asphalt",
		"desc": "Full speed on wheels, few repairs. Tanks tear it up, and that is expensive."},
	"slabs": {"name": "Concrete slabs", "cost": 140, "wheels": 0.1, "tracks": 1.0, "needs": "vehicle_assembly", "icon": "road_slabs",
		"desc": "Carries tanks at full speed without harm. Wheels are 12% slower over the joints."},
}
const ROAD_ORDER := ["gravel", "asphalt", "slabs"]   ## from the weakest to the strongest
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
const SPAN := 75.0         ## longest power line between two pylons
const ROAD_REACH := 22.0   ## a building this close to a road is connected to it


## from/to: structures the shot travels between. Distances in metres.
const TESTS := {
	"rifle": {"need": ["firing_line", "target_row"], "min": 40, "ideal": 90, "rp": 14, "time": 14.0},
	"ammo": {"need": ["firing_line", "target_row"], "min": 40, "ideal": 90, "rp": 10, "time": 14.0},
	"grenade": {"need": ["blast_pit"], "min": 0, "ideal": 0, "rp": 12, "time": 12.0},
	"shell": {"need": ["arty_pad", "bunker_target"], "min": 80, "ideal": 140, "rp": 22, "time": 16.0},
	"howitzer": {"need": ["arty_pad", "bunker_target"], "min": 90, "ideal": 160, "rp": 30, "time": 18.0},
	"apc": {"need": ["obstacle_course", "target_row"], "min": 40, "ideal": 90, "rp": 36, "time": 28.0},
	"ifv": {"need": ["obstacle_course", "hulk_target"], "min": 60, "ideal": 110, "rp": 40, "time": 28.0},
	"tank": {"need": ["obstacle_course", "hulk_target"], "min": 80, "ideal": 150, "rp": 48, "time": 30.0},
	"spg": {"need": ["arty_pad", "bunker_target"], "min": 100, "ideal": 180, "rp": 48, "time": 20.0},
}

const DIFFICULTY := {
	"relaxed": {"name": "Relaxed", "money": 90000, "pay": 1.2, "deadline": 1.5, "desc": "More cash, longer deadlines, gentle events."},
	"standard": {"name": "Standard", "money": 55000, "pay": 1.0, "deadline": 1.0, "desc": "The intended experience."},
	"wartime": {"name": "Wartime", "money": 35000, "pay": 0.9, "deadline": 0.75, "desc": "Tight budget and short deadlines."},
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
	{"id": "rush", "title": "Urgent call", "icon": "contract", "tier": 1, "w": 14,
		"text": "A colonel is on the line. No forms, no committee. Just a number, a date, and double pay.",
		"choices": [
			{"t": "Take the order", "d": "Adds a short contract at double price", "fx": {"rush_order": true}},
			{"t": "Decline politely", "d": "Reputation -3", "fx": {"trust": -3}}]},
	{"id": "storm", "title": "Storm over the valley", "icon": "wind", "tier": 1, "w": 8,
		"text": "Gale warnings until the weekend. Trees are down on the road and the power lines are swinging.",
		"choices": [
			{"t": "Keep working", "d": "Trucks 50% slower and 20% less power for 2 days", "fx": {"mod": {"truck": 0.5, "power": 0.8}, "days": 2, "label": "Storm"}},
			{"t": "Hire a repair crew", "d": "Pay $22,000, only the trucks are slowed", "fx": {"money": -22000, "mod": {"truck": 0.7}, "days": 2, "label": "Storm"}}]},
	{"id": "inspection", "title": "Surprise inspection", "icon": "trust", "tier": 1, "w": 8,
		"text": "Two men in grey suits are walking through your halls, writing things down.",
		"choices": [
			{"t": "Open every door", "d": "Output -25% for 1 day, reputation +6", "fx": {"mod": {"speed": 0.75}, "days": 1, "trust": 6, "label": "Inspection"}},
			{"t": "Offer lunch and a short tour", "d": "Costs $15,000, even odds: reputation +4 or -6", "fx": {"money": -15000, "gamble_trust": [4, -6]}}]},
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
			{"t": "Put on a show", "d": "Run any test within 3 days: $90,000 and reputation +5", "fx": {"demo": true}},
			{"t": "Send a brochure", "d": "Nothing happens", "fx": {}}]},
	{"id": "rail", "title": "Track repairs", "icon": "train", "tier": 2, "w": 7, "needs": "rail_station",
		"text": "The railway has found a crack in a bridge. It may take them a while to look at it.",
		"choices": [
			{"t": "Wait for the crew", "d": "No trains for 2 days", "fx": {"mod": {"rail": 0.0}, "days": 2, "label": "Railway closed"}},
			{"t": "Send our own welders", "d": "Pay $40,000, trains keep running", "fx": {"money": -40000}}]},
	{"id": "gas", "title": "Fuel runs short", "icon": "power", "tier": 1, "w": 8,
		"text": "The depot has no diesel, says the depot. Perhaps next week. The generators are coughing.",
		"choices": [
			{"t": "Buy from a man with a tanker", "d": "Fuel costs three times more for 3 days", "fx": {"mod": {"fuel": 3.0}, "days": 3, "label": "Fuel x3"}},
			{"t": "Run on what is left", "d": "Power -35% for 2 days", "fx": {"mod": {"power": 0.65}, "days": 2, "label": "Fuel shortage"}}]},
	{"id": "press", "title": "A reporter at the gate", "icon": "camera", "tier": 1, "w": 7,
		"text": "She has a camera, a good memory and a deadline. She wants to talk to your workers.",
		"choices": [
			{"t": "Let her in", "d": "Morale +10, reputation -2", "fx": {"morale": 10, "trust": -2}},
			{"t": "Statement only", "d": "Reputation +2", "fx": {"trust": 2}}]},
	{"id": "surplus", "title": "Electronics going cheap", "icon": "box", "tier": 3, "w": 8,
		"text": "A factory that made television sets has closed. Its stock has to go this week.",
		"choices": [
			{"t": "Reserve the lot", "d": "Pay $20,000, electronics at half price for 5 days", "fx": {"money": -20000, "mod": {"electronics": 0.5}, "days": 5, "label": "Electronics -50%"}},
			{"t": "Not now", "d": "Nothing happens", "fx": {}}]},
	{"id": "spy", "title": "Drawings have gone missing", "icon": "lock", "tier": 2, "w": 7, "needs": "design_bureau",
		"text": "A folder, two floppy disks and a man nobody remembers hiring. All gone.",
		"choices": [
			{"t": "Tighten security", "d": "Pay $35,000 and morale -4", "fx": {"money": -35000, "morale": -4}},
			{"t": "Report it and move on", "d": "Lose 20 research points, reputation -4", "fx": {"rp": -20, "trust": -4}}]},
	{"id": "holiday", "title": "Founders' Day", "icon": "star", "tier": 1, "w": 7,
		"text": "The works has its anniversary. The workers have already hung the bunting.",
		"choices": [
			{"t": "Give everyone the day off", "d": "Output -60% for 1 day, morale +20", "fx": {"mod": {"speed": 0.4}, "days": 1, "morale": 20, "label": "Holiday"}},
			{"t": "Cake, then back to work", "d": "Pay $6,000, morale +5", "fx": {"money": -6000, "morale": 5}}]},
]


# --------------------------------------------------------------- helpers ------
## What a building does with its material: its own recipe, or that of the big halls.
static func recipe(def: Dictionary, key: String) -> Dictionary:
	return def.get("own", {}).get(key, RECIPES.get(key, {}))


## Lorries of a dispatch building: {count, cap}.
static func lorries(def: Dictionary, level: int) -> Dictionary:
	return def.lorries if def.has("lorries") else TRUCKS[level - 1]


## Power for people to read, v in kilowatts.
static func watts(v: float) -> String:
	return "%d kW" % roundi(v) if v < 1000.0 else "%.1f MW" % (v / 1000.0)


static func base_of(key: String) -> String:
	return key.get_slice("#", 0)


static func spec_of(key: String) -> String:
	return key.get_slice("#", 1) if key.contains("#") else ""


static func make_key(base: String, spec: String) -> String:
	return base if spec == "" else base + "#" + spec


## What a line can be set to for a product: finishes for all, modifications for some.
static func specs_for(base: String) -> Array:
	return SPEC_ORDER + SPECS.keys().filter(func(s: String) -> bool: return SPECS[s].get("of", "") == base)


## The model that shows a product: a modification has its own.
static func model_of(key: String) -> String:
	var s := spec_of(key)
	return s if SPECS.has(s) and SPECS[s].has("of") else base_of(key)


## The paint of a product: a finish, or plain green.
static func paint_of(key: String) -> String:
	var s := spec_of(key)
	return "" if SPECS.has(s) and SPECS[s].has("of") else s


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
