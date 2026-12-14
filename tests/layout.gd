class_name TestLayout
extends RefCounted
## The plant of the campaign bot and the demo factory: streets and the places of the buildings beside them.

const STREETS := {
	"main": [Vector2(-150, 52), Vector2(-108, 36), Vector2(-50, 22), Vector2(34, 26), Vector2(100, 22), Vector2(164, 30)],
	"north": [Vector2(-133, 46), Vector2(-138, -20), Vector2(-132, -96), Vector2(-92, -141), Vector2(-20, -143), Vector2(26, -112), Vector2(34, -40), Vector2(34, 26)],
	"south": [Vector2(-100, 34), Vector2(-108, 82), Vector2(-74, 119), Vector2(10, 124), Vector2(100, 120), Vector2(152, 92), Vector2(164, 30), Vector2(160, -32)],
}
const SITES := {
	"y1": ["raw_yard", -103, 4], "ms": ["machine_shop", -56, -4], "sa": ["small_arms", -8, -2], "td": ["truck_depot", -188, 62],
	"y2": ["raw_yard", -64, 150], "cp": ["chem_plant", 6, 156], "wh": ["warehouse", -58, 52], "mu": ["munitions", 58, 54],
	"y3": ["raw_yard", -160, -100], "fo": ["foundry", -76, -112], "ap": ["artillery_plant", -14, -112],
	"y5": ["raw_yard", 62, 152], "ms2": ["machine_shop", 22, 98], "y4": ["raw_yard", -137, 88], "ew": ["engine_works", 112, 49], "va": ["vehicle_assembly", 92, -10],
	"y6": ["raw_yard", 170, 108], "fo2": ["foundry", 112, 148],
}
