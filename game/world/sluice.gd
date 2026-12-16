class_name Sluice
extends Node2D
## A wheel beside a flume (docs/story/act3.md). The node is the lane's top left.
## Wind once, cross on dry ground, and watch the water creep back from its head.
## Keep a body width of clear floor along both banks. If a bank is obstructed
## the water keeps pushing against the obstruction, never closing on a body.
## Stand-in drawing under the test build's "unfinished art" tag.

signal dried
signal refilled

enum Phase { RUNNING, WINDING, DRY, REFILLING, STIFF, HELD }

@export var lane := Vector2(180, 420)     ## size in texels
@export var flow := Vector2.DOWN          ## one of the four cardinal directions
@export var wheel_at := Vector2(-60, 210)
@export_range(0.01, 60.0, 0.01, "or_greater") var wind_time := Brazier.KINDLE
@export_range(0.01, 60.0, 0.01, "or_greater") var dry_time := 12.0:
	set(value):
		# Keep the last valid duration. Use hold() for a permanent crossing.
		if is_finite(value) and value > 0.0:
			dry_time = value
@export_range(0.01, 60.0, 0.01, "or_greater") var tell_time := 4.0
@export_range(0.01, 60.0, 0.01, "or_greater") var stiff_time := 3.0

var phase := Phase.RUNNING
var left := 0.0
var wheel: Wheel
var foot: StaticBody2D
var current: Draught
var solid: StaticBody2D
var _query: PhysicsShapeQueryParameters2D

## Leave the shared prompt free to stop processing when the walker steps away.
## The flume keeps running independently of the prompt.
class Wheel extends Interactable:
	func usable() -> bool:
		var sluice := get_parent() as Sluice
		return super.usable() and sluice.phase == Phase.RUNNING and not sluice.passable()

	func interact() -> void:
		if usable():
			(get_parent() as Sluice)._wind()

func _ready() -> void:
	assert(flow in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT])
	z_index = -6
	wheel = Wheel.new()
	wheel.name = "Wheel"
	wheel.position = wheel_at
	wheel.z_as_relative = false
	wheel.verb = "Wind"
	wheel.draw.connect(_draw_wheel)
	add_child(wheel)
	foot = _low_body("Foot", wheel_at + Vector2(0, -6), Vector2(24, 12))

	# Use the draught's lane, tell, streaks and gust speed. Drive its clock here
	# so it cannot blow on a loop or shove the player along the channel.
	current = Draught.new()
	current.name = "Current"
	current.lane = lane
	current.wind = flow
	current.gust = 2.0
	current.streak_colour = Color("#96ebed")
	current.tell_colour = Color("#96f7ff")
	add_child(current)
	current.set_physics_process(false)
	current.z_index = 1

	solid = _low_body("Water", lane * 0.5, lane)
	solid.set_meta("impact_water", true)
	_query = PhysicsShapeQueryParameters2D.new()
	_query.shape = solid.get_node("Shape").shape
	_query.collision_mask = 2 | Arrow.ENEMIES
	visibility_changed.connect(_visibility_changed)
	_visibility_changed()
	_show_flow(0.0)

func _low_body(label: String, at: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = label
	body.position = at
	body.collision_layer = 0   # first physics step checks for arrivals too
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	add_child(body)
	return body

func _visibility_changed() -> void:
	set_physics_process(is_visible_in_tree() and phase != Phase.HELD)
	foot.collision_layer = (Arrow.WALLS | Arrow.LOW) if is_visible_in_tree() else 0
	if not is_visible_in_tree():
		_suspend_water()

func _notification(what: int) -> void:
	# A Conditional may remove the wall from physics while actors move onto
	# its floor. Make reactivation pass the same clearance check as a refill.
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_EXIT_TREE:
		if is_instance_valid(solid):
			_suspend_water()

func _suspend_water() -> void:
	if not passable():
		solid.collision_layer = 0
		current.hide()
		queue_redraw()

func dry() -> bool:
	return phase == Phase.DRY or phase == Phase.HELD

## Also true while a returning current is waiting at the grate for clear banks.
func passable() -> bool:
	return solid == null or solid.collision_layer == 0

func _wind() -> void:
	phase = Phase.WINDING
	left = wind_time
	Sound.play(&"plate")
	wheel.queue_redraw()

## Shut for good, even against a knock. No clock or approaching current.
func hold() -> void:
	if phase != Phase.HELD:
		_shut(true)

func _shut(permanent: bool) -> void:
	var was_dry := dry()
	phase = Phase.HELD if permanent else Phase.DRY
	left = 0.0 if permanent else dry_time
	if permanent:
		set_physics_process(false)
	if solid != null:
		solid.collision_layer = 0
		current.tell = minf(tell_time, dry_time)
		current.calm = dry_time - current.tell
		_show_flow(0.0)
		wheel.queue_redraw()
		queue_redraw()
	if not was_dry:
		dried.emit()

## Knock the sluice open early. Return collision only from the physics step.
func reopen() -> void:
	if phase != Phase.DRY and phase != Phase.WINDING:
		return
	phase = Phase.REFILLING
	left = 0.0
	_show_flow(0.0)
	wheel.queue_redraw()
	queue_redraw()

func _physics_process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if delta <= 0.0 or phase == Phase.HELD or not is_visible_in_tree() or not can_process():
		return
	left = maxf(left - delta, 0.0)
	match phase:
		Phase.WINDING:
			if left <= 0.0:
				_shut(false)
				return
			wheel.queue_redraw()
		Phase.DRY:
			if left <= 0.0:
				reopen()
		Phase.STIFF:
			if left <= 0.0:
				phase = Phase.RUNNING
				wheel.queue_redraw()

	var was_passable := passable()
	if not dry() and was_passable and _clear_lane(delta):
		solid.collision_layer = Arrow.WALLS | Arrow.LOW
		queue_redraw()
	_show_flow(delta)
	# A knock during winding finds the water already solid.
	if phase == Phase.REFILLING and not passable():
		phase = Phase.STIFF
		left = stiff_time
		if was_passable:
			refilled.emit()

## Check shapes, including a foot circle just clipping the rim. A list of
## overlapping bodies from an Area2D would be a physics frame out of date.
func _occupants() -> Array[CharacterBody2D]:
	var space := get_world_2d().direct_space_state
	_query.transform = solid.global_transform
	# Ignored bodies or several shapes on one actor must never hide the last walker.
	var limit := 32
	var hits := space.intersect_shape(_query, limit)
	while hits.size() == limit:
		limit *= 2
		hits = space.intersect_shape(_query, limit)
	var bodies: Array[CharacterBody2D] = []
	for hit in hits:
		var body := hit.collider as CharacterBody2D
		if body != null and (body.collision_mask & Arrow.WALLS) != 0 and not bodies.has(body):
			bodies.append(body)
	return bodies

func _clear_lane(delta: float) -> bool:
	var across := flow.orthogonal().abs()
	# Advancing the clock across a whole dry window must still leave a
	# physics step between shoves to check whether each body is clear.
	var stride := current.push * minf(delta, get_physics_process_delta_time())
	for body in _occupants():
		# Measure from the feet across the flow, even beside a short end.
		var side := (body.global_position - solid.global_position).dot(across)
		var direction := across if side >= 0.0 else -across
		body.move_and_collide(direction * stride)
	return _occupants().is_empty()

func _show_flow(delta: float) -> void:
	# A held gate has no tell. A blocked refill stops at the grate.
	current.visible = phase == Phase.DRY or not passable()
	if not current.visible:
		current.clock = 0.0
		return
	if dry():
		current.clock = current.calm + current.tell - left
		if left == dry_time or current.clock >= current.calm:
			current.queue_redraw()
			queue_redraw()
	else:
		# Loop only the streaks, never the tell. No idle motion on reduced.
		var full := current.calm + current.tell
		var drift := 0.0 if SaveGame.setting("reduced_motion", false) else delta
		var was_dry := current.clock < full
		current.clock = full + fmod(maxf(0.0, current.clock - full) + drift, current.gust)
		if drift > 0.0 or was_dry:
			current.queue_redraw()

## Reach of the streaks. Only a solid lane has blue water under them.
func water_rect() -> Rect2:
	if not current.visible:
		return Rect2()
	if not dry():
		return Rect2(Vector2.ZERO, lane)
	var extent := lane * flow.orthogonal().abs() + lane * flow.abs() * current.tell_progress()
	return Rect2(lane - extent if flow.x < 0 or flow.y < 0 else Vector2.ZERO, extent)

func _draw_gate(head: Vector2, half: Vector2) -> void:
	# Follow the wheel's bank to the nearer end post of the grate.
	var side := half if (wheel_at - head).dot(half) >= 0.0 else -half
	var post := head + side
	var bend := post + side.normalized() * 15.0
	var rod := PackedVector2Array([wheel_at, bend + flow * (wheel_at - bend).dot(flow), bend, post])
	draw_polyline(rod, UiStyle.INK, 12.0)
	draw_polyline(rod, Color("#aa7548"), 6.0)
	draw_line(head - half, head + half, UiStyle.INK, 12.0)
	draw_line(head - half, head + half, Color("#a68769"), 6.0)
	for i in range(6, int(half.length()) * 2, 15):
		var bolt := head - half + flow.orthogonal().abs() * i
		var size := Vector2(6, 12) if flow.x == 0 else Vector2(12, 6)
		draw_rect(Rect2(bolt - size * 0.5, size), UiStyle.INK)
	for end: Vector2 in [head - half, head + half]:
		draw_rect(Rect2(end - Vector2(6, 6), Vector2(12, 12)), UiStyle.INK)
		draw_rect(Rect2(end - Vector2(3, 3), Vector2(6, 6)), Color("#cf7846"))

func _draw() -> void:
	# Stone lining and the pale lip on either bank sit below the actors.
	var bed := Rect2(Vector2.ZERO, lane)
	var half := lane * flow.orthogonal().abs() * 0.5
	var head := (lane - lane * flow) * 0.5
	draw_rect(bed.grow(6), UiStyle.INK)
	draw_rect(bed.grow(3), Color("#cc9660"))
	draw_rect(bed, Color("#866145"))
	for i in range(30, int(lane.dot(flow.abs())), 30):
		var at := head + flow * i
		draw_line(at - half, at + half, Color("#705038"), 3.0)
	if not passable():
		draw_rect(bed, Color("#20617b"))
	elif not dry():
		var lip := head - flow * 12.0
		draw_line(lip - half, lip + half, Color("#20617b"), 12.0)
		draw_line(lip - half, lip + half, current.streak_colour, 3.0)
	elif water_rect().has_area():
		# The bed stays visible between streaks, even at the end of the tell.
		var front := head + water_rect().size * flow
		draw_line(front - half, front + half, current.tell_colour, 3.0)
	_draw_gate(head, half)

func _draw_wheel() -> void:
	var hub := Vector2(0, -24)
	var rim := Color("#cf7846") if phase == Phase.RUNNING else Color("#886041")
	if phase == Phase.WINDING:
		rim = UiStyle.TITLE
	wheel.draw_rect(Rect2(-12, -24, 24, 27), UiStyle.INK)
	wheel.draw_rect(Rect2(-9, -24, 18, 24), Color("#77624e"))
	wheel.draw_circle(hub, 23.0, UiStyle.INK)
	wheel.draw_circle(hub, 20.0, rim)
	wheel.draw_circle(hub, 15.0, Color("#39333a"))
	var turn := 0.0
	if phase == Phase.WINDING and not SaveGame.setting("reduced_motion", false):
		turn = TAU * (1.0 - left / wind_time)
	for i in 4:
		var spoke := (Vector2.RIGHT.rotated(turn + i * PI / 4.0) * 17.0).round()
		wheel.draw_line(hub - spoke, hub + spoke, rim, 3.0)
	wheel.draw_circle(hub, 6.0, UiStyle.INK)
	wheel.draw_circle(hub, 3.0, UiStyle.TITLE if phase == Phase.RUNNING else UiStyle.DIM)
