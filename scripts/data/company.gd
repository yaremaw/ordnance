class_name Company
extends RefCounted
## How a workshop becomes the biggest arms maker of the world. There are no missions: the company grows by itself when it
## has sold enough, is trusted enough and is big enough. Bigger customers, products and buildings come with that.

## need: turnover in all, reputation, workers. scale: how big the sums in events are. loan: what the bank lends in trouble.
const STAGES := [
	{"name": "Workshop", "place": "in the woods", "scale": 0.12, "loan": 25000, "need": {"turnover": 0, "trust": 0, "workers": 0},
		"light": ["Hunters' Union", "Forestry Office", "Night Watch Cooperative", "Sports Shooting Club", "Timber Depot Guard"], "heavy": [],
		"text": "The state plant closed in 1991. You bought what nobody wanted: a few sheds, a cracked road and a gate that no longer shuts."},
	{"name": "Local Company", "place": "in the region", "scale": 0.3, "loan": 70000, "need": {"turnover": 120000, "trust": 32, "workers": 18},
		"light": ["Regional Police", "Railway Guard", "Forest Rangers", "City Prison Service", "Bank Couriers"], "heavy": [],
		"text": "People in the region know your name now. The police have asked for a price list, and you can afford proper workshops."},
	{"name": "National Supplier", "place": "in the country", "scale": 1.0, "loan": 250000, "need": {"turnover": 1500000, "trust": 48, "workers": 70},
		"light": ["Ministry of Defence", "Border Guard", "National Guard", "Mountain Brigade"], "heavy": ["Artillery Command", "Army Procurement"],
		"text": "The army writes to you, not the other way round. It wants shells and guns, and the old railway can be opened again."},
	{"name": "Continental Power", "place": "on the continent", "scale": 2.0, "loan": 800000, "need": {"turnover": 12000000, "trust": 65, "workers": 180},
		"light": ["Ministry of Defence", "Northern Alliance", "Alpine Federation", "Coastal Republic"], "heavy": ["Mechanised Corps", "Northern Alliance", "Alpine Federation"],
		"text": "No factory on the continent delivers more. Your halls are big enough for armoured vehicles."},
	{"name": "World Leader", "place": "in the world", "scale": 4.0, "loan": 2000000, "need": {"turnover": 60000000, "trust": 82, "workers": 350},
		"light": ["Pacific Union", "Desert Kingdom", "Northern Alliance", "Southern Federation"], "heavy": ["Pacific Union", "Desert Kingdom", "Southern Federation", "Armoured Brigade"],
		"text": "From a shed in the woods to the first name in the trade. Tanks with your plate on them drive on every continent."},
]
## What is neither a building nor a product, and when it comes.
const OTHERS := {"zone": 1, "specs": 2}

static var size := 0        ## stage of the running game, for texts that have no Sim at hand


## The size a company needs for something.
static func stage_of(id: String) -> int:
	if id == "hq" or id == "site_office":
		return 0
	if Defs.BUILDINGS.has(id):
		return int(Defs.BUILDINGS[id].stage)
	if Defs.PRODUCTS.has(id):
		return int(Defs.PRODUCTS[id].stage)
	return int(OTHERS.get(id, 0))


## Buildings and products that come with a stage.
static func opens(stage: int) -> Array:
	var out := []
	for p: String in Defs.PRODUCT_ORDER:
		if stage_of(p) == stage:
			out.append(p)
	for c: String in Defs.BUILD_ORDER:
		for id: String in Defs.BUILD_ORDER[c]:
			if c != "range" and stage_of(id) == stage:
				out.append(id)
	for id: String in OTHERS:
		if OTHERS[id] == stage:
			out.append(id)
	return out


static func role_of(id: String) -> String:
	return Defs.BUILDINGS[id].get("role", id)


## The building of a role that fits the company now: the biggest it can have, otherwise the first that will come.
static func pick(role: String, recipe := "") -> String:
	var best := role
	var top := -1
	var first := 99
	for id: String in Defs.BUILDINGS:
		if role_of(id) != role or (recipe != "" and not recipe in Defs.BUILDINGS[id].get("recipes", [])):
			continue
		var st := int(Defs.BUILDINGS[id].stage)
		if st <= size and st > top:
			top = st
			best = id
		elif top < 0 and st < first:
			first = st
			best = id
	return best
