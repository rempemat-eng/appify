class_name Icicle
extends Node2D
## An icicle hanging from the ice caves' roof (docs/vision/regions/ice-caves.md). Hanging, it is drawn
## high above its spot with its shadow on the floor, and nothing collides with it. An arrow whose flight
## passes over its spot (within HIT_RADIUS) brings it down: the arrow stops there, the icicle falls and
## lies as a block of ice, a low solid (layers 1 and 5: it stops feet and gives lee from a draught,
## world/draught.gd, and the player's arrows fly over it). It stays down for the rest of the save (`flag`,
## told to the zone as a restore is, so the game autosaves). Nothing is paid or rewarded.
## Stand-in drawing (the test build's "unfinished art").

signal fell

const HIT_RADIUS := 36.0        ## texels round the spot an arrow must pass over
const HANG := 96.0              ## texels: how high the hanging icicle is drawn above its spot
const FALL_TIME := 0.22
const ICE := Color("#d8ecfa")
const ICE_DARK := Color("#7fa6c8")
const INK := Color("#1d2a3a")
const SHADOW := Color("#1c1426")

@export var flag := ""
@export var block := Vector2(72, 36)      ## texels: the fallen block's footprint, centred on the spot

var down := false
var _fall := 0.0                          ## seconds since it was hit (FALL_TIME: on the floor)
var _body: StaticBody2D
var _shape: CollisionShape2D

func _ready() -> void:
	z_index = 0
	_body = StaticBody2D.new()
	_body.name = "Block"
	_body.collision_layer = 17           # a low solid: feet stop, shots fly over (docs/physics.md)
	_body.collision_mask = 0
	_shape = CollisionShape2D.new()
	_shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = block
	_shape.shape = rect
	_shape.position = Vector2(0, -block.y * 0.5)
	_body.add_child(_shape)
	add_child(_body)
	down = flag != "" and SaveGame.has_flag(flag)
	_fall = FALL_TIME if down else 0.0
	_shape.disabled = not down

func _physics_process(delta: float) -> void:
	if down:
		if _fall < FALL_TIME:
			_fall = minf(_fall + delta, FALL_TIME)
			queue_redraw()
		return
	var host := get_parent()
	if host == null:
		return
	for c in host.get_children():
		if c is Arrow and not c.is_queued_for_deletion() and _passes(c as Node2D):
			c.queue_free()
			bring_down()
			return

## True when the arrow's ground point is over the spot.
func _passes(arrow: Node2D) -> bool:
	var spot := global_position + Vector2(0, -block.y * 0.5)
	return arrow.global_position.distance_to(spot) <= HIT_RADIUS

## Brings it down (an arrow, or a test). Returns false when it was down already.
func bring_down() -> bool:
	if down:
		return false
	down = true
	_fall = 0.0
	_shape.set_deferred("disabled", false)
	if flag != "":
		SaveGame.set_flag(flag)
		Village.changed.emit(flag)
	Sound.play(&"hurdle_break")
	fell.emit()
	queue_redraw()
	return true

func _draw() -> void:
	var w := block.x
	var h := block.y
	if not down or _fall < FALL_TIME:
		# hanging (or falling): its shadow on the floor, the icicle above it
		var k := 0.0 if not down else _fall / FALL_TIME
		var lift := HANG * (1.0 - k)
		draw_set_transform(Vector2(0, -h * 0.5), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, w * 0.32, Color(SHADOW, 0.25 + 0.15 * k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tip := Vector2(0, -h * 0.5 - lift)
		var pts := PackedVector2Array([tip + Vector2(-15, -45), tip + Vector2(15, -45), tip + Vector2(3, -3), tip + Vector2(0, 0), tip + Vector2(-3, -3)])
		draw_colored_polygon(pts, ICE)
		draw_polyline(pts + PackedVector2Array([pts[0]]), INK, 3.0)
		draw_line(tip + Vector2(-6, -42), tip + Vector2(-1, -9), Color.WHITE, 3.0)
		return
	# down: a block of cloudy ice, its top lit from the upper left
	var r := Rect2(-w * 0.5, -h - 15.0, w, h + 15.0)
	draw_rect(Rect2(r.position + Vector2(6, 6), r.size), Color(SHADOW, 0.25))
	draw_rect(r, ICE_DARK)
	draw_rect(Rect2(r.position, Vector2(w, h * 0.7)), ICE)
	draw_rect(r, INK, false, 3.0)
	draw_line(r.position + Vector2(6, 6), r.position + Vector2(w * 0.5, 6), Color.WHITE, 3.0)
