class_name ForemanEngine
extends CharacterBody2D
## The Foreman Engine, act 2's boss at the bottom of the Deep Seam (docs/story/act2.md, "Fights, strand by
## strand"; Matt, 9 Dec 2026: "Yes, as described"): the Company's digging engine, sent down the shaft to cut the
## great shard out and running wild on it. It rolls along the seam's rails in lanes with a long lane tell; when it
## misses, its cutter bites the coal face and it sticks there for STUCK seconds with its boiler door open, and only
## then do arrows hurt it (the rest glance, enemies/glance.gd). Below half strength two coal tubs start on the cross
## rails (world/coal_tub.gd). Strength 12, the Rime Wyrm's. Freed, never killed: at 0 strength the splinter pops
## out of the boiler and the engine winds down (`died` is the camp's "freed"), as FreedCreature plays it for a
## creature, and the tubs run on to their rails' ends and stop.
##
## States, stepped by `step(delta)` (also from the tests), with phase 1 / phase 2 timings:
##   asleep    cold at home, until the player is in the arena
##   waking    WAKE_TIME: its boiler catches, with a roar (no harm)
##   shunt     it runs along the coal face to the end of the lane nearest the player (SHUNT texels a second)
##   tell      LANE_TELL: the lane locks and the whole sweep shows at once. Its rails light from its end to the
##             far face, filling as the tell runs and brightening once for its last fifth
##   roll      ROLL texels a second down the lane to the far face. Whoever it meets on the way (whose body
##             overlaps its body as drawn: `meets`) loses BITE hearts, and it pulls up short (brake): a hit is not
##             a miss. It aims that body: the lane it shunts to is the one whose body would pass nearest the
##             player's (`nearest_lane`), so wherever the player stands the lane it picks would meet them, and only a
##             step out of that lane once it is chosen makes it miss (the audit of #585, 2)
##   stuck     STUCK: it missed, and its cutter has bitten the far coal face. Its boiler door is open: the one
##             window it can be hurt in. Then it shunts again, from that face
##   brake     BRAKE: it pulled up on the one it hit; then back, to the end it came from, and it shunts again
##   back      it backs along the lane at SHUNT to the end it came from (no harm)
##   freed     it winds down: it rolls home at WIND texels a second and stands there cold, for good
## 3 s after the player has left the arena it goes home whole and cold (HOME_HEAL_TIME, the Thornback's rule of
## 11 Nov; the clock runs down again while the player is back in), and its tubs go back where they began,
## standing. Only stuck, and only to an archer inside the arena, does a hit count; any other arrow glances off. It
## joins the group "enemy" when it wakes and leaves it asleep or freed. One live attack at a time: it takes a slot
## of the shared attack cap (SliceAttackSlots) for its tell and roll.
##
## The data a zone gives it: `arena` (texels in the zone, as the Rime Wyrm's), `lanes` (each two points, its two
## ends at the coal faces, in its parent's coordinates, as a road runner's road) and `cross_tubs` (the tubs that
## start below half strength). Its home is where it stands at the start, at a lane's end. Stand-in drawing under
## the test build's "unfinished art" tag; nothing sets an art direction. Its sounds are the Thornback's cues.
## Effects are finite: the lane tell fills and holds, the boiler's steam rises only while it is stuck, and under
## reduced motion the steam stands still.

signal died
signal phase_changed(phase: int)
signal telegraph_started(attack: String, seconds: float)
signal stuck_in_face(at: Vector2)
signal struck(who: Node2D)
signal glanced

const DENSITY := 3.0
const MAX_HP := 12                         ## the Rime Wyrm's
const PHASE2_AT := 6
const WAKE_TIME := 1.2
const SHUNT := [40.0 * DENSITY, 52.0 * DENSITY]
const LANE_TELL := [1.6, 1.3]              ## a long tell: the lane is plain well before it rolls
const ROLL := 200.0 * DENSITY
const STUCK := 3.0                         ## about 3 s (act2.md)
const BRAKE := 0.6
const BITE := 2                            ## hearts, as the Wyrm's burst and Old Fang's bite
## Its body as drawn (texels from its feet; `_draw`): the boiler and the frame BODY_BACK behind, the cutter drum
## BODY_AHEAD ahead, from the boiler's crown BODY_TOP above the feet to the wheels' rims BODY_FOOT below. The
## player's body is the circle PLAYER_R wide, PLAYER_UP above the feet (actors/player.tscn).
const BODY_BACK := 48.0
const BODY_AHEAD := 78.0
const BODY_TOP := 102.0
const BODY_FOOT := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const BODY_RADIUS := 16.0 * DENSITY
const WIND := 20.0 * DENSITY
const HOME_HEAL_TIME := 3.0
const ARENA_SLACK := 8.0 * DENSITY
const ARRIVE := 1.0

@export var arena := Rect2()                                  ## texels in the zone; empty = no limit (tests)
@export var lanes: Array[PackedVector2Array] = []             ## each [end 0, end 1], in the parent's coordinates
@export var cross_tubs: Array[NodePath] = []

var hp := MAX_HP
var phase := 1
var state := "asleep"
var elapsed := 0.0
var freed := false
var dead := false             ## never true: freed is the end (the play driver reads `dead` and `state`)
var home := Vector2.ZERO
var lane := 0                 ## the lane it is on or shunting to
var side := 0                 ## the end of that lane it stands at (0 or 1); it rolls to the other
var facing := Vector2.RIGHT
var target: Node2D
var glance_t := 0.0
var slots: SliceAttackSlots
var marks: Node2D             ## the seam's rails and the lane tell, drawn in zone space under everyone
var _ends: Array = []         ## [[Vector2 global, Vector2 global], ...] per lane
var _home_lane := 0
var _home_side := 0
var _reserved := false
var _hurt_t := 0.0
var _away_t := 0.0
var _shape: CollisionShape2D

func _ready() -> void:
	home = global_position
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_mask = 0
	collision_layer = 4               # it stops arrows (enemy layer, docs/physics.md); feet pass, as a creature's
	_shape = CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = BODY_RADIUS
	_shape.shape = c
	_shape.position = Vector2(0, -6.0 * DENSITY)
	add_child(_shape)
	slots = SliceAttackSlots.new()
	add_child(slots)
	marks = Node2D.new()
	marks.name = "Marks"
	marks.top_level = true
	marks.z_index = -5
	marks.draw.connect(_draw_marks)
	add_child(marks)
	var host := get_parent() as Node2D
	for l in lanes:
		if l.size() >= 2:
			_ends.append([host.to_global(l[0]) if host != null else l[0], host.to_global(l[1]) if host != null else l[1]])
	var best := INF
	for i in _ends.size():
		for s in 2:
			var e: Vector2 = _ends[i][s]
			var d := e.distance_to(home)
			if d < best:
				best = d
				_home_lane = i
				_home_side = s
	lane = _home_lane
	side = _home_side
	facing = _lane_way()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
	step(delta)
	queue_redraw()
	marks.queue_redraw()

func phase_index() -> int:
	return clampi(phase - 1, 0, 1)

func _zone_origin() -> Vector2:
	var p := get_parent()
	while p != null and not (p is Zone):
		p = p.get_parent()
	return (p as Node2D).global_position if p is Node2D else Vector2.ZERO

func arena_global() -> Rect2:
	return Rect2(arena.position + _zone_origin(), arena.size)

func player_in_arena() -> bool:
	if not is_instance_valid(target):
		return false
	if arena.size == Vector2.ZERO:
		return true
	return arena_global().grow(ARENA_SLACK).has_point(target.global_position)

## Lane `i`'s end `s` in global texels.
func lane_end(i: int, s: int) -> Vector2:
	if i < 0 or i >= _ends.size():
		return global_position
	var e: Vector2 = _ends[i][s]
	return e

func lane_count() -> int:
	return _ends.size()

## The lane whose rolling body would pass nearest the body of a player standing at `at` (feet): each lane's line
## raised to the middle of the body as drawn, against the player's body circle's centre.
func nearest_lane(at: Vector2) -> int:
	var best := INF
	var best_i := lane
	var body := at + Vector2(0, -PLAYER_UP)
	var mid := Vector2(0, -(BODY_TOP - BODY_FOOT) * 0.5)
	for i in _ends.size():
		var a: Vector2 = _ends[i][0] + mid
		var b: Vector2 = _ends[i][1] + mid
		var d := body.distance_to(Geometry2D.get_closest_point_to_segment(body, a, b))
		if d < best:
			best = d
			best_i = i
	return best_i

## The way it rolls on its lane now: from the end it stands at to the other.
func _lane_way() -> Vector2:
	if _ends.is_empty():
		return facing
	var w := lane_end(lane, 1 - side) - lane_end(lane, side)
	return w.normalized() if w != Vector2.ZERO else facing

func is_stuck() -> bool:
	return state == "stuck"

func tubs() -> Array[CoalTub]:
	var out: Array[CoalTub] = []
	for path in cross_tubs:
		var t := get_node_or_null(path) as CoalTub
		if t != null:
			out.append(t)
	return out

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	delta = maxf(delta, 0.0)
	glance_t = maxf(glance_t - delta, 0.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	elapsed += delta
	if freed:
		_move_to(home, WIND * delta)       # it winds down: rolls home and stands there cold
		return
	# out of the arena the heal clock runs; back in it runs down again, so a step in and out of the doorway never
	# keeps it from healing
	if state == "asleep":
		_away_t = 0.0
	elif is_instance_valid(target) and not player_in_arena():
		_away_t += delta
		if _away_t >= HOME_HEAL_TIME:
			_go_home()
			return
	else:
		_away_t = maxf(_away_t - delta, 0.0)
	var i := phase_index()
	match state:
		"asleep":
			if player_in_arena():
				_enter("waking")
				Sound.play(&"boss_roar")
		"waking":
			if elapsed >= WAKE_TIME:
				_start_shunt()
		"shunt":
			if _move_to(lane_end(lane, side), SHUNT[i] * delta) and slots.acquire(self):
				_reserved = true
				_enter("tell")
				facing = _lane_way()
				Sound.boss_tell("charge")
				telegraph_started.emit("lane", LANE_TELL[i])
		"tell":
			if elapsed >= LANE_TELL[i]:
				_enter("roll")
				Sound.boss_attack("charge")
		"roll":
			var end := lane_end(lane, 1 - side)
			var arrived := _move_to(end, ROLL * delta)
			if _meets_target():
				_strike()
			elif arrived:
				_stick()
		"stuck":
			if elapsed >= STUCK:
				_start_shunt()
		"brake":
			if elapsed >= BRAKE:
				_enter("back")
		"back":
			if _move_to(lane_end(lane, side), SHUNT[i] * delta):
				_start_shunt()

## Moves at most `most` texels towards `to`; true once there.
func _move_to(to: Vector2, most: float) -> bool:
	var d := to - global_position
	if d.length() <= maxf(most, ARRIVE):
		global_position = to
		return true
	global_position += d.normalized() * most
	return false

func _enter(next: String) -> void:
	state = next
	elapsed = 0.0
	if next == "asleep":
		remove_from_group("enemy")
	elif not is_in_group("enemy"):
		add_to_group("enemy")

## It runs along the face it stands at to the end of the lane nearest the player.
func _start_shunt() -> void:
	_release_slot()
	if is_instance_valid(target) and not _ends.is_empty():
		lane = nearest_lane(target.global_position)
	_enter("shunt")

func _meets_target() -> bool:
	return is_instance_valid(target) and meets(target.global_position)

## Its body as drawn, standing at `feet` (global texels) and facing `facing`.
func body_box(feet: Vector2) -> Rect2:
	var ahead := 1.0 if facing.x >= 0.0 else -1.0
	var x0 := feet.x - (BODY_BACK if ahead > 0.0 else BODY_AHEAD)
	var x1 := feet.x + (BODY_AHEAD if ahead > 0.0 else BODY_BACK)
	return Rect2(x0, feet.y - BODY_TOP, x1 - x0, BODY_TOP + BODY_FOOT)

## True when a player standing at `feet` overlaps its body where it stands now.
func meets(feet: Vector2) -> bool:
	var b := body_box(global_position)
	var c := feet + Vector2(0, -PLAYER_UP)
	return c.distance_to(Vector2(clampf(c.x, b.position.x, b.end.x), clampf(c.y, b.position.y, b.end.y))) <= PLAYER_R

func _strike() -> void:
	if target.has_method("take_damage"):
		target.take_damage(BITE, facing)
	struck.emit(target)
	_release_slot()
	_enter("brake")                   # a hit is not a miss: it pulls up short, and no window opens

func _stick() -> void:
	side = 1 - side                   # it stands at the far face now
	_release_slot()
	_enter("stuck")
	Sound.boss_attack("slam")
	get_tree().call_group("camera_nudge", "nudge", facing)
	stuck_in_face.emit(global_position)

func _go_home() -> void:
	_release_slot()
	_away_t = 0.0
	global_position = home
	hp = MAX_HP
	phase = 1
	lane = _home_lane
	side = _home_side
	facing = _lane_way()
	for t in tubs():
		t.stop_home()
	_enter("asleep")

# --- being hit ---------------------------------------------------------------------------------------
## Returns whether the hit counted (false when it glanced off).
func take_hit(amount: int, _dir: Vector2, _knockback: float = 0.0) -> bool:
	if freed or amount <= 0:
		return false
	# only stuck, and only to an archer inside the arena: from the doorway every arrow glances
	if state != "stuck" or (is_instance_valid(target) and not player_in_arena()):
		glance_t = Glance.TIME
		Glance.clink(global_position)
		glanced.emit()
		return false
	hp -= amount
	_hurt_t = 0.2
	if hp <= 0:
		hp = 0
		_free()
	elif hp <= PHASE2_AT and phase == 1:
		phase = 2
		for t in tubs():
			t.start()                 # below half strength the cross rails' tubs start
		phase_changed.emit(2)
		Sound.play(&"boss_roar")
	return true

func _free() -> void:
	freed = true
	_release_slot()
	state = "freed"
	elapsed = 0.0
	collision_layer = 0
	remove_from_group("enemy")
	for t in tubs():
		t.wind_down()
	if not SaveGame.setting("reduced_motion", false):
		FreedCreature.pop_shard(self, Vector2(-BODY_RADIUS * 0.6, -60.0))
	Sound.play(&"boss_freed")
	died.emit()

func _release_slot() -> void:
	if _reserved and is_instance_valid(slots):
		slots.release(self)
	_reserved = false

func _exit_tree() -> void:
	_release_slot()

# --- the drawing (stand-in) --------------------------------------------------------------------------
const RAIL := Color("#8a7f78")
const SLEEPER := Color("#5a4636")
const TELL := Color("#f0c36a")
const LIT := Color("#fff1c9")
const IRON := Color("#55505c")
const IRON_LIT := Color("#7a7482")
const IRON_DARK := Color("#2e2b33")
const BRASS := Color("#b08a4a")
const FIRE := Color("#f08a3a")
const STEAM := Color("#e8e4ea")
const SHADOW := Color("#1c1426")
const INK := Color("#17141c")
const SHARD := Color("#927bb2")

func _px(p: Vector2) -> Vector2:
	return (p / DENSITY).round() * DENSITY

## The bounds of the locked horizontal sweep, in player feet. As in meets(), allow for the body circle
## and its height above the feet. Keep both ends fixed even as the engine rolls away from the first.
func roll_warning() -> Rect2:
	if freed or _ends.is_empty() or (state != "tell" and state != "roll"):
		return Rect2()
	var a := lane_end(lane, side)
	var b := lane_end(lane, 1 - side)
	if a.y != b.y:
		return Rect2()
	var band := body_box(a).merge(body_box(b)).grow(PLAYER_R)
	band.position.y += PLAYER_UP
	return band

## Stop the paint at the coal faces. The approach from the south is open, so keep every row at risk.
func warning_on_floor() -> Rect2:
	var band := roll_warning()
	if not band.has_area():
		return Rect2()
	var lo := (band.position / DENSITY).floor() * DENSITY
	var hi := (band.end / DENSITY).ceil() * DENSITY
	if arena.has_area():
		var walls := arena_global()
		lo.x = maxf(lo.x, walls.position.x)
		hi.x = minf(hi.x, walls.end.x)
	return Rect2(lo, hi - lo)

func _draw_roll_warning(band: Rect2) -> void:
	# Leave the tracks showing through, with short paired notches pointing into the sweep.
	var inner := band.grow_individual(0, -DENSITY, 0, -DENSITY)
	marks.draw_rect(inner, Color(TELL, 0.16))
	for y: float in [band.position.y, band.end.y - DENSITY]:
		marks.draw_rect(Rect2(band.position.x, y, band.size.x, DENSITY), Color(TELL, 0.78))
	var x := band.position.x + 4 * DENSITY
	while x + 2 * DENSITY <= band.end.x:
		marks.draw_rect(Rect2(x, inner.position.y, 2 * DENSITY, DENSITY), Color(LIT, 0.55))
		marks.draw_rect(Rect2(x, inner.end.y - DENSITY, 2 * DENSITY, DENSITY), Color(LIT, 0.55))
		x += 16 * DENSITY

func _draw_marks() -> void:
	# the seam's rails, every lane
	for i in _ends.size():
		var a: Vector2 = _ends[i][0]
		var b: Vector2 = _ends[i][1]
		var side_off := (b - a).orthogonal().normalized() * 12.0
		var leg := a.distance_to(b)
		var s := 0.0
		while s <= leg and leg > 0.0:
			var p := a.lerp(b, s / leg)
			marks.draw_line(_px(p - side_off * 1.5), _px(p + side_off * 1.5), SLEEPER, 6.0)
			s += 24.0
		marks.draw_line(_px(a - side_off), _px(b - side_off), RAIL, 3.0)
		marks.draw_line(_px(a + side_off), _px(b + side_off), RAIL, 3.0)
	var band := warning_on_floor()
	if band.has_area():
		_draw_roll_warning(band)
	if freed or _ends.is_empty():
		return
	# the lane tell: its rails light from its end to the far face, then hold while it rolls
	if state == "tell" or state == "roll":
		var k := 1.0 if state == "roll" else clampf(elapsed / LANE_TELL[phase_index()], 0.0, 1.0)
		var from := lane_end(lane, side)
		var to := from.lerp(lane_end(lane, 1 - side), k)
		var off := (to - from).orthogonal().normalized() * 12.0
		var alpha := 0.95 if k >= 0.8 else 0.6
		marks.draw_line(_px(from - off), _px(to - off), Color(TELL, alpha), 6.0)
		marks.draw_line(_px(from + off), _px(to + off), Color(TELL, alpha), 6.0)
		marks.draw_line(_px(from), _px(to), Color(LIT, alpha * 0.5), 3.0)

func _draw() -> void:
	var calm := freed or state == "asleep"
	var tint := Color.WHITE if _hurt_t <= 0.0 else Color(1.0, 0.8, 0.8)
	var ahead := 1.0 if facing.x >= 0.0 else -1.0
	# contact shadow and wheels
	draw_set_transform(Vector2(6, 3), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, BODY_RADIUS * 1.2, Color(SHADOW, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for x: float in [-30.0, 0.0, 30.0]:
		draw_circle(_px(Vector2(x, -9)), 12.0, INK)
		draw_circle(_px(Vector2(x, -9)), 9.0, IRON_DARK)
	# the frame and the boiler behind it
	var frame := Rect2(_px(Vector2(-48, -54)), Vector2(96, 42))
	draw_rect(frame, IRON * tint)
	draw_rect(Rect2(frame.position, Vector2(frame.size.x, 6)), IRON_LIT * tint)
	draw_rect(frame, INK, false, 3.0)
	var boiler := Vector2(-ahead * 21.0, -75.0)
	draw_circle(_px(boiler), 27.0, INK)
	draw_circle(_px(boiler), 24.0, IRON * tint)
	draw_line(_px(boiler + Vector2(-15, -15)), _px(boiler + Vector2(-3, -21)), IRON_LIT, 3.0)
	# the boiler door: shut, a dark iron plate; open while stuck, the fire and the splinter in it
	var door := Rect2(_px(boiler + Vector2(-9, -6)), Vector2(18, 18))
	if state == "stuck":
		draw_rect(door, FIRE)
		draw_rect(Rect2(_px(boiler + Vector2(-3, -3)), Vector2(6, 9)), SHARD)
		draw_line(_px(boiler + Vector2(-9, -6)), _px(boiler + Vector2(-18, -15)), IRON_DARK, 6.0)   # the door, swung out
	else:
		draw_rect(door, IRON_DARK if calm else BRASS)
	draw_rect(door, INK, false, 3.0)
	# the cutter drum at the front, the way it rolls
	var drum := Vector2(ahead * 57.0, -30.0)
	draw_circle(_px(drum), 21.0, INK)
	draw_circle(_px(drum), 18.0, IRON_DARK)
	for j in 6:
		var v := Vector2.from_angle(TAU * float(j) / 6.0) * 21.0
		draw_rect(Rect2(_px(drum + v - Vector2(3, 3)), Vector2(6, 6)), IRON_LIT)
	# steam while stuck: a few puffs rising from the stack, finite (only in that window); still under reduced motion
	if state == "stuck":
		var still := bool(SaveGame.setting("reduced_motion", false))
		var rise := 0.0 if still else fmod(elapsed * 30.0, 30.0)
		for j in 3:
			draw_circle(_px(boiler + Vector2(-6 + 9 * j, -36 - rise - 12 * j)), 9.0 - 2.0 * j, Color(STEAM, 0.6))
	Glance.draw(self, Vector2(0, -120), glance_t)
