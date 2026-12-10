class_name CoalTub
extends AnimatableBody2D
## A coal tub on the Deep Seam's rails (docs/story/act2.md, "The fenced seam: the Deep Seam"; Matt, 9 Dec 2026:
## "Yes, build tubs"). It runs its rail to and fro: the road runner's run (enemies/road_runner.gd, RUN) with no
## dart. It cannot be hurt and has no strength: it is a solid (layer 1, docs/physics.md), so an arrow stops on it
## as on any wall and a creature's shot stops on it too, both ways: moving cover. Its touch pushes the player
## back like a draught's gust (world/draught.gd; Matt, 3 Dec: "None, just pushback"): ground lost, never a heart.
##
##   - The rail is `rail`, points in its parent's coordinates (texels), as a road runner's road is; the tub's
##     feet run along it. Fewer than two points: it stands. A zone lays the rails in its scene or plan.
##   - It turns at each end after standing PAUSE there (`pause`), and starts `start_along` texels along the rail.
##   - `running` false: it stands where it is until `start()` (the Foreman Engine starts the cross rails' tubs
##     below half strength: bosses/foreman_engine.gd). `wind_down()` runs it on to the nearer end of its rail and
##     stops it there; `stop_home()` puts it back where it began, standing.
##   - Whoever touches it: only the player, as with a gust; the shardstruck keep their footing. The player's body
##     within TOUCH of its box is shoved square out of the nearest face of the box at PUSH texels a second for
##     SHOVE seconds, through CharacterBody2D.move_and_collide, so walls stop the shove as they stop a walk. It
##     is never hurt by it (no take_damage). A player pinned in its way between it and a wall turns it back: it
##     never runs through anyone.
## Stand-in drawing under the test build's "unfinished art" tag; nothing sets an art direction. It draws its rail
## under everyone (a child drawn in zone space) and itself as an iron tub heaped with coal. Under reduced motion
## the wheels' spokes stand still; the run and the push are the same.

signal pushed(who: Node2D)
signal turned

const DENSITY := 3.0
const RUN := RoadRunner.RUN            ## the road runner's run, texels a second
const PAUSE := 0.6                     ## seconds it stands at an end before it turns
const LONG := 57.0                     ## texels: the box along the rail
const SHORT := 36.0                    ## texels: the box across it
const TOUCH := 3.0                     ## texels from the box that count as touching it
const PUSH := 450.0                    ## texels a second while the shove lasts: a draught's gust (Draught.push)
const SHOVE := 0.25                    ## seconds a touch shoves for
const PLAYER_UP := 4.0                 ## the player's body circle sits this far above the feet (actors/player.tscn)
const PLAYER_R := 9.0

@export var rail: PackedVector2Array = PackedVector2Array()
@export var running := true
@export var speed := RUN
@export var pause := PAUSE
@export var start_along := 0.0

var along := 0.0          ## how far along the rail it is (texels from the first point)
var way := 1.0            ## +1 towards the last point, -1 towards the first
var wait := 0.0           ## seconds left standing at an end
var shove_t := 0.0        ## seconds left of the shove under way
var shove_dir := Vector2.ZERO
var target: CharacterBody2D
var rails: Node2D         ## the rail, drawn in zone space under everyone
var _points: PackedVector2Array = PackedVector2Array()
var _length := 0.0
var _winding := false
var _spin := 0.0
var _box: RectangleShape2D
var _shape: CollisionShape2D

func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1                  # a solid: feet, arrows and shots stop on it (docs/physics.md)
	collision_mask = 2                   # it only asks whether the player stands in its way
	var host := get_parent() as Node2D
	for p in rail:
		_points.append(host.to_global(p) if host != null else p)
	for i in range(1, _points.size()):
		_length += _points[i - 1].distance_to(_points[i])
	_box = RectangleShape2D.new()
	_box.size = box_size()
	_shape = CollisionShape2D.new()
	_shape.shape = _box
	_shape.position = Vector2(0, -_box.size.y * 0.5)   # the node stands at its feet, the box behind them
	add_child(_shape)
	rails = Node2D.new()
	rails.name = "Rail"
	rails.top_level = true
	rails.z_index = -5
	rails.draw.connect(_draw_rail)
	add_child(rails)
	along = clampf(start_along, 0.0, _length)
	if _points.size() >= 2:
		global_position = point_at(along)

## The box's size: LONG along the rail's first leg, SHORT across it.
func box_size() -> Vector2:
	if rail.size() >= 2 and absf(rail[1].y - rail[0].y) > absf(rail[1].x - rail[0].x):
		return Vector2(SHORT, LONG)
	return Vector2(LONG, SHORT)

func rail_length() -> float:
	return _length

## The box in global texels.
func box() -> Rect2:
	var s := box_size()
	return Rect2(global_position + Vector2(-s.x * 0.5, -s.y), s)

func start() -> void:
	running = true
	_winding = false

## Runs on to the nearer end of its rail and stops there.
func wind_down() -> void:
	if not running:
		return
	_winding = true
	way = -1.0 if along < _length * 0.5 else 1.0

## Back where it began, standing (the Foreman Engine sent home whole).
func stop_home() -> void:
	running = false
	_winding = false
	wait = 0.0
	way = 1.0
	along = clampf(start_along, 0.0, _length)
	if _points.size() >= 2:
		global_position = point_at(along)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	step(delta)
	queue_redraw()
	rails.queue_redraw()

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	delta = maxf(delta, 0.0)
	_shove(delta)
	if not running or _points.size() < 2:
		return
	if wait > 0.0:
		wait = maxf(wait - delta, 0.0)
		return
	var next := clampf(along + way * speed * delta, 0.0, _length)
	var motion := point_at(next) - global_position
	if motion != Vector2.ZERO and _blocked(motion):
		_turn()                          # someone is pinned in its way: it never runs through them
		return
	along = next
	global_position = point_at(along)
	_spin += speed * delta
	if (way > 0.0 and along >= _length) or (way < 0.0 and along <= 0.0):
		if _winding:
			running = false
			_winding = false
			return
		_turn()

func _turn() -> void:
	way = -way
	wait = pause
	turned.emit()

## True when moving by `motion` would run into the player's body (who could not be shoved clear).
func _blocked(motion: Vector2) -> bool:
	if not is_inside_tree():
		return false
	if is_instance_valid(target) and touching(target.global_position, motion.length() + TOUCH):
		_start_shove()
		_shove(0.0)
	return test_move(global_transform, motion)

## True when the player's body at `feet` is within `margin` texels of the box.
func touching(feet: Vector2, margin: float = TOUCH) -> bool:
	var c := feet + Vector2(0, -PLAYER_UP)
	var b := box()
	var nearest := Vector2(clampf(c.x, b.position.x, b.end.x), clampf(c.y, b.position.y, b.end.y))
	return c.distance_to(nearest) <= PLAYER_R + margin

## The way a body at `feet` is shoved: square out of the face of the box nearest it.
func shove_way(feet: Vector2) -> Vector2:
	var c := feet + Vector2(0, -PLAYER_UP)
	var b := box()
	var off := c - b.get_center()
	var k := off / (b.size * 0.5)
	if absf(k.x) >= absf(k.y):
		return Vector2(signf(off.x) if off.x != 0.0 else way, 0.0)
	return Vector2(0.0, signf(off.y) if off.y != 0.0 else 1.0)

func _start_shove() -> void:
	if not is_instance_valid(target):
		return
	shove_dir = shove_way(target.global_position)
	shove_t = SHOVE

## Shoves the player while a shove lasts, and starts one whenever the player touches the tub.
func _shove(delta: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree() or Dialogue.busy:
		shove_t = 0.0
		return
	if target.has_method("is_defeated") and target.is_defeated():
		shove_t = 0.0
		return
	if touching(target.global_position):
		_start_shove()
	if shove_t <= 0.0:
		return
	var dt := delta if delta > 0.0 else 1.0 / 60.0
	target.move_and_collide(shove_dir * PUSH * dt)
	shove_t = maxf(shove_t - delta, 0.0)
	pushed.emit(target)

## The point `s` texels along the rail from its first point (held to its ends).
func point_at(s: float) -> Vector2:
	if _points.is_empty():
		return global_position
	var left := clampf(s, 0.0, _length)
	for i in range(1, _points.size()):
		var leg := _points[i - 1].distance_to(_points[i])
		if left <= leg or i == _points.size() - 1:
			return _points[i - 1].lerp(_points[i], clampf(left / leg, 0.0, 1.0) if leg > 0.0 else 0.0)
		left -= leg
	return _points[_points.size() - 1]

# --- the drawing (stand-in) --------------------------------------------------------------------------
const IRON := Color("#4a4650")
const IRON_LIT := Color("#6d6874")
const IRON_DARK := Color("#2b2830")
const COAL := Color("#1c1a1f")
const COAL_LIT := Color("#3d3a44")
const RAIL := Color("#8a7f78")
const SLEEPER := Color("#5a4636")
const INK := Color("#17141c")

func _px(p: Vector2) -> Vector2:
	return (p / DENSITY).round() * DENSITY

func _draw_rail() -> void:
	if _points.size() < 2:
		return
	var across := SHORT * 0.36
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var side := (b - a).orthogonal().normalized() * across
		var leg := a.distance_to(b)
		var s := 0.0
		while s <= leg:
			var p := a.lerp(b, s / leg) if leg > 0.0 else a
			rails.draw_line(_px(p - side * 1.4), _px(p + side * 1.4), SLEEPER, 6.0)
			s += 24.0
		rails.draw_line(_px(a - side), _px(b - side), RAIL, 3.0)
		rails.draw_line(_px(a + side), _px(b + side), RAIL, 3.0)

func _draw() -> void:
	var s := box_size()
	var w := s.x
	var h := 42.0                        # drawn height of the tub's side
	# contact shadow, then the wheels, the iron side and the coal heaped above it
	draw_rect(Rect2(_px(Vector2(-w * 0.5 + 3, -6)), _px(Vector2(w, 9))), Color(INK, 0.35))
	var still := bool(SaveGame.setting("reduced_motion", false))
	for x: float in [-w * 0.3, w * 0.3]:
		draw_circle(_px(Vector2(x, -6)), 9.0, INK)
		draw_circle(_px(Vector2(x, -6)), 6.0, IRON_DARK)
		var turn := 0.0 if still else _spin / 9.0
		var spoke := Vector2.from_angle(turn) * 6.0
		draw_line(_px(Vector2(x, -6) - spoke), _px(Vector2(x, -6) + spoke), IRON_LIT, 3.0)
	var body := PackedVector2Array([_px(Vector2(-w * 0.5, -h)), _px(Vector2(w * 0.5, -h)),
		_px(Vector2(w * 0.5 - 6, -9)), _px(Vector2(-w * 0.5 + 6, -9))])
	draw_colored_polygon(body, IRON)
	draw_line(body[0], body[1], IRON_LIT, 3.0)                  # the lip, lit from the upper left
	draw_polyline(body + PackedVector2Array([body[0]]), INK, 3.0)
	for x: float in [-w * 0.5 + 9, 0.0, w * 0.5 - 9]:
		draw_rect(Rect2(_px(Vector2(x - 1, -h + 9)), Vector2(3, 3)), IRON_DARK)   # rivets
	var heap := PackedVector2Array([_px(Vector2(-w * 0.5 + 3, -h)), _px(Vector2(-w * 0.2, -h - 12)),
		_px(Vector2(w * 0.15, -h - 15)), _px(Vector2(w * 0.5 - 3, -h))])
	draw_colored_polygon(heap, COAL)
	draw_line(_px(Vector2(-w * 0.2, -h - 12)), _px(Vector2(-w * 0.05, -h - 9)), COAL_LIT, 3.0)
