extends SceneTree
## Loads film.gd when the singletons of the game are there.


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var n: Node = load("res://videos/source/transmission/film.gd").new()
	root.add_child(n)
	await n.run(self)
	quit()
