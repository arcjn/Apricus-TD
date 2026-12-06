@tool

extends Node2D

@export var color := Color8(175, 197, 116):
	set(value):
		color = value
		queue_redraw()

const CELL := 80.0
const STRIPES := [[0,9], [12,18], [21,24]]
const SIDES := {Vector2.RIGHT: 0.0, Vector2.DOWN: 90.0, Vector2.LEFT: 180.0, Vector2.UP: 270.0}

var _angle := 0.0

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_process(Engine.is_editor_hint())
	_update.call_deferred()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	_update()

func _update():
	var a := _check_side()
	if a != _angle:
		_angle = a
		queue_redraw() # _draw() is called again

# this function gives us the angle where we want the stripes to be drawn
func _check_side() -> float:
	var me: Vector2 = get_parent().global_position
	for t in get_tree().get_nodes_in_group("Path"):
		var d: Vector2 = (t.global_position - me) / CELL
		if d.round() in SIDES and d.length() < 1.1:
			return SIDES[d.round()]
	return _angle

# this function the stripes are redrawn
func _draw():
	draw_set_transform(Vector2(CELL, CELL) / 2, deg_to_rad(_angle))
	for s in STRIPES:
		draw_rect(Rect2(s[0] - CELL/2, -CELL / 2, s[1] - s[0], CELL), color)
