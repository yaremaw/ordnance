class_name Rig
extends RefCounted
## One vehicle on the site: a forklift, a tugger train, a truck, a lorry of the depot or a tank on its way to the train.

const SAVED := ["id", "type", "route", "owner", "slot", "state", "t", "side", "bay", "goal", "face", "load", "key",
	"s", "speed", "trip", "held", "end", "gates", "way", "idle", "fit"]

var id := 0
var type := ""
var route := 0              ## connection it works for, 0 for lorries and armour
var owner := 0              ## depot or assembly hall it belongs to
var slot := 0
var state := "wait"         ## wait, load, drive, unload, away
var t := 0.0                ## seconds left of loading or unloading
var side := 0               ## stands at (or comes from) this end of the connection
var bay := 0
var goal := 0               ## bay it drives to at the other end
var face := 1               ## which way a tugger stands along the wall
var load := []              ## pallets: [key, units]
var key := ""               ## armour: what it is itself
var idle := 0.0             ## seconds it has waited for goods
var fit := 0.0              ## seconds the loading takes altogether, for the animation

# movement, see Traffic
var leg: Leg
var way := []               ## what the leg was made from, to make it again after loading a game
var s := 0.0
var was := 0.0              ## where it was one tick ago, for smooth drawing
var speed := 0.0
var trip := 0
var held := 0               ## first sample still reserved
var end := 0                ## last reserved sample
var gates := {}             ## own sample -> {rig id: [trip, sample it has to leave behind]}
var stuck := 0.0            ## seconds without moving although it wants to
var blocked := []           ## [rig id, its trip, its end]: nothing changes until that one moves on
var after := []             ## [rig id, its trip, sample it has to leave behind]: lets that one go first
var squeeze := 0            ## so many more times it pays no attention to others that stand
var lets := 0               ## rig that it lets go first because that one has waited longer
var wish := []              ## [trip, end, line, squares of the ground it waits for]
var again := 0              ## turn in which it tries the next time
var plea := {}              ## a vehicle that cannot leave its bay: the line it wants, since when and when it last tried
var asked := 0              ## how often it has tried to leave its bay


func total(k := "") -> int:
	var n := 0
	for p: Array in load:
		if k == "" or p[0] == k:
			n += int(p[1])
	return n


func moving() -> bool:
	return state == "drive"


## Position of the fixed axle and heading: Vector3(x, z, heading).
func pose(ahead := 0.0) -> Vector3:
	return leg.pose(minf(s + speed * ahead, leg.length)) if leg else Vector3.ZERO


func to_dict() -> Dictionary:
	var d := {}
	for k: String in SAVED:
		d[k] = get(k)
	return d


static func from_dict(d: Dictionary) -> Rig:
	var r := Rig.new()
	for k: String in SAVED:
		if d.has(k):
			r.set(k, d[k])
	return r
