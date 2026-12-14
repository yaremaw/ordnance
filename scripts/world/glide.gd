class_name Glide
extends RefCounted
## Smooth movement that looks the same whether a picture takes 10 or 60 ms.

var at: Variant            ## a number or a vector
var speed: Variant


func _init(start: Variant) -> void:
	set_to(start)


func set_to(x: Variant) -> void:
	at = x
	speed = x * 0.0


## Goes to the target without overshooting, starting and stopping softly. stiff: higher is quicker.
func to(target: Variant, stiff: float, dt: float) -> Variant:
	var e := exp(-stiff * dt)
	var d: Variant = at - target
	var s: Variant = (speed + d * stiff) * dt
	at = target + (d + s) * e
	speed = (speed - s * stiff) * e
	return at


## How far something lags behind that moved by step in this picture, when it follows with the given rate.
static func lag(was: Vector3, step: Vector3, rate: float, dt: float) -> Vector3:
	if dt <= 0.0:
		return was
	var e := exp(-rate * dt)
	return was * e + step / (rate * dt) * (1.0 - e)


## Calm trembling after an explosion, -1 to 1 on every axis, the same at every frame rate.
static func tremble(sec: float) -> Vector3:
	return Vector3(sin(sec * 33.0) + sin(sec * 21.0 + 1.0), sin(sec * 29.0 + 2.0) + sin(sec * 37.0), sin(sec * 25.0 + 4.0) + sin(sec * 35.0 + 3.0)) * 0.5
