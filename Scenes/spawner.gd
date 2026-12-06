extends Node2D

@export var enemy_scene: PackedScene
@export var spawn_times := PackedFloat32Array([1, 3, 5])

var _clock := 0.0
var _times := PackedFloat32Array()
var _next := 0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if enemy_scene == null:
		push_warning("%s: Enemy Scene is empty, nothing will spawn" % name)
		set_process(false)
		return
	_times = spawn_times.duplicate()
	_times.sort()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_clock += delta
	while _next < _times.size() and _clock >= _times[_next]:
		_spawn()
		_next += 1
	if _next >= _times.size():
		set_process(false)


func _spawn() -> void:
	var enemy := enemy_scene.instantiate()
	add_child(enemy) 
