extends Sprite2D

signal died(enemy: Node2D, reward: int)
signal reached_end(enemy: Node2D)

@export var max_hp := 30.0
@export var speed := 60
@export var reward := 5
@export var fps := 4.0
@export var face_movement := false
@export var turn_speed := 360.0
@export var bar_height := 20.0

@export var bob_across_path := false

@export var bend_body := false

@export var corner_speed := 0.9
@export var corner_time := 2.0 # duration of running of corner_speed
@export var corner_ease := 0.25

@export var corner_thickness := 1

const CELL := 80.0
const BAR_WIDTH := 24.0
const BOB_STEPS := [0, 1, 2, 1]

var hp: float
var progress := 0.0
var route := PackedVector2Array()
var path_point := Vector2.ZERO
var formation_offset := Vector2.ZERO
var in_flock := false
var _next := 1
var _t := 0.0
var _dead := false
var _shadow_offset := Vector2(1, 1)
var _corners := PackedFloat32Array()
var _cornering := 0.0
var _turns: Array[Vector2] = []
var _sheet: Texture2D
var _shadow_sheet: Texture2D

@onready var shadow: Sprite2D = $shadow


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_shadow_offset = shadow.position
	if get_parent().is_in_group("enemy_cluster"):
		in_flock = true
		formation_offset = position
		_t = randf() * 10.0
	route = level_route(get_tree())
	if route.size() < 2:
		push_warning("%s: no route from path start to path path end in this level" %name)
		set_process(false)
		return
	path_point = route[0]
	global_position = path_point + formation_offset
	var walked := 0.0
	for i in range(1, route.size() - 1):
		walked += route[i].distance_to(route[i - 1])
		if (route[i] - route[i -1]).normalized().dot((route[i + 1] - route[i]).normalized()) < 0.99:
			_corners.append(walked)
	if face_movement:
		rotation = (route[1] - route[0]).angle()
	if bend_body:
		_sheet = texture
		_shadow_sheet = shadow.texture
		texture = null
		shadow.visible = false
		_turns.append(Vector2(0.0, rotation))
	_place_shadow()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_t += delta
	frame = int(_t * fps) % hframes
	if bob_across_path:
		frame = 0
	shadow.frame = frame
	_cornering = _corner_amount(progress)
	_walk(delta)
	if _next >= route.size():
		return
	if face_movement:
		var heading: float = (route[_next] - path_point).angle()
		rotation = rotate_toward(rotation, heading, deg_to_rad(turn_speed) * delta)
		_place_shadow()
		queue_redraw()
		if bob_across_path:
			_bob()
		if bend_body:
			_remember_turn()
			queue_redraw()
			

func _place_shadow():
	shadow.position = _shadow_offset.rotated(-rotation)

func _bob():
	var nudge := Vector2.UP
	if not face_movement:
		var along: Vector2 = (route[_next] - route[_next - 1]).normalized()
		nudge = along.rotated(-PI / 2).round()
	var step: int = BOB_STEPS[int(_t * fps) % BOB_STEPS.size()]
	offset = nudge * step
	shadow.offset = offset

func _walk(delta: float):
	var step: float = speed * lerpf(1.0, corner_speed, _cornering) * delta
	while step > 0.0 and _next < route.size():
		var to: Vector2 = route[_next] - path_point
		var d: float = to.length()
		if d <= step:
			path_point = route[_next]
			step -= d
			progress += d
			_next += 1
		else:
			path_point += to / d * step
			progress += step
			step = 0.0
	if not in_flock:
		global_position = path_point + formation_offset
	if _next >= route.size() and not _dead:
		_dead = true
		reached_end.emit(self)
		queue_free()

func _corner_amount(d: float) -> float:
	var hold: float = speed * corner_speed * corner_time / 3
	var ease_len: float = maxf(speed * corner_ease, 0.001)
	var k := 0.0
	for c in _corners:
		var x: float = absf(d - c)
		k = maxf(k, 1.0 - smoothstep(hold, hold + ease_len, x))
	return k

func take_damage(amount: float) -> void:
	if _dead:
		return
	hp -= amount
	queue_redraw()
	if hp <= 0.0:
		_dead = true
		died.emit(self, reward)
		queue_free()

func _draw():
	if bend_body and _sheet:
		var sh: Color = shadow.modulate * shadow.self_modulate
		_draw_bent(_shadow_sheet, _shadow_offset, sh)
		_draw_bent(_sheet, Vector2.ZERO, Color.WHITE)
	if hp < max_hp and not _dead:
		draw_set_transform(Vector2.ZERO, -rotation)
		var y: float = -bar_height
		draw_rect(Rect2(-BAR_WIDTH / 2 - 1, y - 1, BAR_WIDTH + 2, 4), Color(0.24, 0.18, 0.25, 0.85))
		draw_rect(Rect2(-BAR_WIDTH / 2, y, BAR_WIDTH * hp / max_hp, 2), Color(0.95, 0.59, 0.55))

func _remember_turn():
	_turns.append(Vector2(progress, rotation))
	var keep: float = progress - float(_sheet.get_width()) / hframes
	while _turns.size() > 2 and _turns[1].x < keep:
		_turns.pop_front()

func _draw_bent(sheet: Texture2D, shift: Vector2, color: Color):
	var fw: int = int(float(sheet.get_width()) / hframes)
	var fh: float = sheet.get_height()
	var half_h: float = fh / 2 * lerpf(1.0, corner_thickness, _cornering)
	var u0: float = float(frame * fw) / sheet.get_width()
	var du: float = 1.0 / sheet.get_width()
	draw_set_transform_matrix(get_global_transform().affine_inverse())
	var half: int = int(fw / 2.0)
	var centres := PackedVector2Array()
	var angles := PackedFloat32Array()
	centres.resize(fw + 1)
	angles.resize(fw + 1)
	var pivot: Vector2 = global_position + shift
	for k in range(half, fw + 1):
		centres[k] = pivot + Vector2.from_angle(rotation) * (k - half)
		angles[k] = rotation
	var i: int = _turns.size() - 1
	var c: Vector2 = pivot
	for k in range(half - 1, -1, -1):
		var s: float = half - k
		var mid := _facing_at(progress - (s - 0.5), i)
		i = int(mid.y)
		c -= Vector2.from_angle(mid.x)
		centres[k] = c
		var at := _facing_at(progress - s, i)
		i = int(at.y)
		angles[k] = at.x
	var colors := PackedColorArray([color, color, color, color])
	for k in fw:
		var n0: Vector2 = Vector2.from_angle(angles[k] + PI / 2) * half_h
		var n1: Vector2 = Vector2.from_angle(angles[k + 1] + PI / 2) * half_h
		var pts := PackedVector2Array([centres[k] - n0, centres[k + 1] + n1, centres[k] + n0])
		var uvs := PackedVector2Array([Vector2(u0 + k * du, 0), Vector2(u0 + (k + 1) * du, 0), Vector2(u0 + (k + 1) * du, 1), Vector2(u0 + k * du, 1)])
		draw_primitive(pts, colors, uvs, sheet)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _facing_at(d: float, from: int) -> Vector2:
	var i: int = mini(from, _turns.size() - 1)
	if d >= _turns[i].x:
		return Vector2(_turns[i].y, i)
	while i > 0 and _turns[i - 1].x > d:
		i = -1
	if i == 0:
		return Vector2(_turns[i].y, 0)
	var a: Vector2 = _turns[i - 1]
	var b: Vector2 = _turns[i]
	var w: float = (d - a.x) / maxf(b.x - a.x, 0.0001)
	return Vector2(lerp_angle(a.y, b.y, w), i)

static func level_route(tree: SceneTree) -> PackedVector2Array:
	var starts: Array = tree.get_nodes_in_group("path_start")
	var ends: Array = tree.get_nodes_in_group("path_end")
	var pts := PackedVector2Array()
	if starts.is_empty() or ends.is_empty():
		return pts
	var half := Vector2(CELL, CELL) / 2
	var cells := {}
	for t in tree.get_nodes_in_group("Path"):
		var centre: Vector2 = t.global_position + half
		cells[Vector2i((centre / CELL).floor())] = centre
	var start := Vector2i(((starts[0].global_position + half) / CELL).floor())
	var goal := Vector2i(((ends[0].global_position + half) / CELL).floor())
	var came :={start: start}
	var queue := [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			break
		for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = cur + d
			if cells.has(n) and not came.has(n):
				came[n] = cur
				queue.append(n)
	if not came.has(goal):
		return pts
	var walk := [goal]
	while walk[0] != start:
		walk.push_front(came[walk[0]])
	for c in walk:
		pts.append(cells[c])
	if pts.size() >= 2:
		pts.insert(0, pts[0] - (pts[1] - pts[0])*0.5)
		var n: int = pts.size()
		pts.append(pts[n-1] + (pts[n-1] - pts[n-2])*0.5)
	return pts
