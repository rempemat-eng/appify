class_name RimeWyrm
extends CharacterBody2D
## The Rime Wyrm, the ice caves' boss (docs/vision/regions/ice-caves.md; Matt, 1 Dec 2026: it burrows,
## dives under the ice, surfaces with a clear tell, freezes patches of floor, and is weak while surfaced).
## A wyrm turned wild by a splinter of the Frostline's great shard; freed, never killed: at 0 strength it
## lies down on the ice, calm (`died` is the camp's "freed").
##
## States, stepped by `step(delta)` (also from the tests), with phase 1 / phase 2 timings:
##   asleep    under the ice at home, until the player is in the arena
##   waking    WAKE_TIME: it breaks out at home, roaring (no harm)
##   surfaced  SURFACED: the one window it can be hurt in; at BREATH_AT it breathes frost: PATCHES patches
##             start creeping in (PATCH_TELL), the first where the player stands, the next beside them
##   dive      DIVE: it sinks
##   under     UNDER: a line of cracks runs under the ice towards the player (UNDER_SPEED)
##   tell      TELL: the spot is locked where the player stood as it began, pushed out of any set rime;
##             a ring of cracks fills there
##   burst     BURST: it breaks out of the ring (2 hearts inside BURST_RADIUS), then surfaced again
##   freed     calm, for good
## A patch that sets costs 1 heart to whoever stands in it as it sets; set, it is rime for RIME_TIME and the
## Wyrm cannot break out through it. Below PHASE2_AT strength the timings shorten and it breathes two
## patches. 3 s after the player has left the arena it sinks home whole (HOME_HEAL_TIME, the Thornback's
## rule of 11 Nov; the clock runs down again while the player is back in, it is not reset by a step in). Only
## surfaced, and only to an archer inside the den, does a hit count; any other arrow glances off
## (enemies/glance.gd) or flies over the ice. Whoever stands on set rime takes no harm from a burst, and a burst
## never comes up through rime (burst_spot). Patches are laid inside the den. Freed, it lies down at home, where
## the zone's calm picture shows it on every later visit (the camp frees its node on load). It joins the group "enemy" when it wakes and leaves it asleep
## or freed. Stand-in drawing (the test build's "unfinished art"); its
## sounds are the Thornback's cues.

signal died
signal phase_changed(phase: int)
signal telegraph_started(attack: String, seconds: float)
signal burst_at(spot: Vector2)
signal patch_set(spot: Vector2)
signal glanced

const DENSITY := 3.0
const MAX_HP := 12
const PHASE2_AT := 6
const WAKE_TIME := 1.2
const SURFACED := [3.6, 3.0]
const BREATH_AT := 1.2
const PATCHES := [1, 2]
const PATCH_TELL := [1.5, 1.2]
const RIME_TIME := 7.0
const THAW := 0.5
const DIVE := 0.5
const UNDER := [1.8, 1.3]
const UNDER_SPEED := 90.0 * DENSITY
const TELL := [1.2, 1.0]
const BURST := 0.2
const BURST_RADIUS := 24.0 * DENSITY
const PATCH_RADIUS := 28.0 * DENSITY
const PATCH_BESIDE := 60.0 * DENSITY      ## the second patch, this far beside the first (two radii and more: never one merged sheet)
const BODY_RADIUS := 16.0 * DENSITY
const HOME_HEAL_TIME := 3.0
const ARENA_SLACK := 8.0 * DENSITY        ## the floor just inside the arena's walls counts as in it

@export var arena := Rect2()   ## texels in the zone; empty = no limit (tests)

var hp := MAX_HP
var phase := 1
var state := "asleep"
var elapsed := 0.0
var freed := false
var dead := false             ## never true: freed is the end (the play driver reads `dead` and `state`)
var home := Vector2.ZERO
var spot := Vector2.ZERO      ## where the next burst breaks out (global), locked as the tell begins
var target: Node2D
var patches: Array = []       ## [{at: Vector2 global, t: seconds, set: bool}]
var trail: Array[Vector2] = []  ## the cracks it leaves under the ice (global), newest last
var glance_t := 0.0
var slots: SliceAttackSlots
var marks: Node2D             ## the floor marks (rime, rings, cracks), drawn in zone space under everyone
var _breathed := false
var _struck := false
var _reserved := false
var _hurt_t := 0.0
var _away_t := 0.0
var _shape: CollisionShape2D

func _ready() -> void:
	home = global_position
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_mask = 0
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
	_set_solid(false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
	step(delta)
	queue_redraw()
	marks.queue_redraw()

func _set_solid(on: bool) -> void:
	collision_layer = 4 if on else 0     # surfaced it stops arrows and feet; under, both pass over it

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

func is_surfaced() -> bool:
	return state == "surfaced" or state == "waking" or state == "burst"

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	delta = maxf(delta, 0.0)
	glance_t = maxf(glance_t - delta, 0.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	_step_patches(delta)
	if freed:
		return
	# out of the den the heal clock runs; back in it runs down again, not to nothing at once, so a step in and out
	# of the doorway never keeps it from healing
	if state == "asleep":
		_away_t = 0.0                # asleep there is nothing to walk away from: the clock starts when it wakes (the audit of #564)
	elif is_instance_valid(target) and not player_in_arena():
		_away_t += delta
		if _away_t >= HOME_HEAL_TIME:
			_go_home()
	else:
		_away_t = maxf(_away_t - delta, 0.0)
	elapsed += delta
	var i := phase_index()
	match state:
		"asleep":
			if player_in_arena():
				_enter("waking")
				Sound.play(&"boss_roar")
		"waking":
			if elapsed >= WAKE_TIME:
				_enter("surfaced")
		"surfaced":
			if not _breathed and elapsed >= BREATH_AT:
				_breathed = true
				_breathe()
			if elapsed >= SURFACED[i]:
				_enter("dive")
		"dive":
			if elapsed >= DIVE:
				_enter("under")
		"under":
			if is_instance_valid(target):
				var to := target.global_position - global_position
				if to.length() > 1.0:
					global_position += to.normalized() * minf(UNDER_SPEED * delta, to.length())
				_keep_in_arena()
				if trail.is_empty() or trail[-1].distance_to(global_position) >= 18.0:
					trail.append(global_position)
					if trail.size() > 24:
						trail.pop_front()
			if elapsed >= UNDER[i] and slots.acquire(self):
				_reserved = true
				_start_tell()
		"tell":
			if elapsed >= TELL[i]:
				_burst()
		"burst":
			if elapsed >= BURST:
				_release_slot()
				_enter("surfaced")

func _enter(next: String) -> void:
	state = next
	elapsed = 0.0
	_set_solid(next == "surfaced" or next == "burst")
	# asleep under the ice it is no fight yet (the play driver, a rest's fight test): awake, it is an enemy
	if next == "asleep":
		remove_from_group("enemy")
	elif not is_in_group("enemy"):
		add_to_group("enemy")
	if next == "surfaced":
		_breathed = false
	if next == "under":
		trail.clear()
		trail.append(global_position)

func _go_home() -> void:
	_release_slot()
	_away_t = 0.0
	global_position = home
	hp = MAX_HP
	phase = 1
	trail.clear()
	_enter("asleep")

func _keep_in_arena() -> void:
	if arena.size == Vector2.ZERO:
		return
	var r := arena_global().grow(-BODY_RADIUS)
	global_position = Vector2(clampf(global_position.x, r.position.x, r.end.x), clampf(global_position.y, r.position.y, r.end.y))

# --- the burst ---------------------------------------------------------------------------------------
func _start_tell() -> void:
	var at := target.global_position if is_instance_valid(target) else global_position
	spot = burst_spot(at)
	global_position = spot
	_enter("tell")
	Sound.boss_tell("slam")
	telegraph_started.emit("burst", TELL[phase_index()])

## Where a burst aimed at `at` breaks out: there, unless that is on set rime; then the nearest point to it that is
## on no set patch at all (rings round `at`, 12 texels apart), kept inside the arena. It never comes up through rime.
func burst_spot(at: Vector2) -> Vector2:
	var p := _in_arena(at, BODY_RADIUS)
	if not on_rime(p):
		return p
	var r := 12.0
	while r <= 600.0:
		var best := Vector2.INF
		for j in 24:
			var q := _in_arena(at + Vector2.from_angle(TAU * float(j) / 24.0) * r, BODY_RADIUS)
			if not on_rime(q) and (best == Vector2.INF or q.distance_to(at) < best.distance_to(at)):
				best = q
		if best != Vector2.INF:
			return best
		r += 12.0
	return p

## `at` kept `inset` texels inside the arena (unchanged without one).
func _in_arena(at: Vector2, inset: float) -> Vector2:
	if arena.size == Vector2.ZERO:
		return at
	var r := arena_global().grow(-inset)
	return Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))

func on_rime(at: Vector2) -> bool:
	for patch: Dictionary in patches:
		if bool(patch.set) and at.distance_to(patch.at) < PATCH_RADIUS:
			return true
	return false

func _burst() -> void:
	_enter("burst")
	Sound.boss_attack("slam")
	get_tree().call_group("camera_nudge", "nudge", Vector2.UP)
	burst_at.emit(spot)
	# whoever stands on set rime is sheltered from it: it cannot break the frozen floor under them
	if is_instance_valid(target) and target.global_position.distance_to(spot) <= BURST_RADIUS and not on_rime(target.global_position) \
			and target.has_method("take_damage"):
		target.take_damage(2, spot.direction_to(target.global_position))

# --- the breath --------------------------------------------------------------------------------------
func _breathe() -> void:
	if not is_instance_valid(target):
		return
	var first := _in_arena(target.global_position, 0.0)
	var at: Array[Vector2] = [first]
	if PATCHES[phase_index()] > 1:
		var side := (first - global_position).orthogonal().normalized()
		if side == Vector2.ZERO:
			side = Vector2.RIGHT
		# beside her, inside the den and never touching the first: the side with room, else towards the middle
		var inward := (arena_global().get_center() - first).normalized() if arena.size != Vector2.ZERO else -side
		var beside := _in_arena(first + side * PATCH_BESIDE, 0.0)
		for way: Vector2 in [side, -side, inward, inward.orthogonal(), -inward.orthogonal()]:
			var q := _in_arena(first + way * PATCH_BESIDE, 0.0)
			if q.distance_to(first) >= 2.0 * PATCH_RADIUS + 3.0:
				beside = q
				break
		at.append(beside)
	for p in at:
		patches.append({"at": p, "t": 0.0, "set": false})
	Sound.boss_tell("volley")
	telegraph_started.emit("breath", PATCH_TELL[phase_index()])

func _step_patches(delta: float) -> void:
	var keep: Array = []
	for patch: Dictionary in patches:
		patch.t = float(patch.t) + delta
		if not bool(patch.set) and float(patch.t) >= PATCH_TELL[phase_index()]:
			patch.set = true
			patch.t = 0.0
			Sound.boss_attack("volley")
			patch_set.emit(patch.at)
			if is_instance_valid(target) and target.global_position.distance_to(patch.at) <= PATCH_RADIUS and target.has_method("take_damage"):
				target.take_damage(1, (patch.at as Vector2).direction_to(target.global_position))
		if bool(patch.set) and float(patch.t) >= RIME_TIME + THAW:
			continue
		keep.append(patch)
	patches = keep

## At Bramble's walk (78 texels a second) a ring (72 texels) takes 0.92 s to walk out of from its middle against a
## 1.2 s tell, and a patch (84 texels) 1.08 s against a 1.5 s tell: in phase 1 both leave a human's reaction time.
## In phase 2 (1.0 s and 1.2 s) they take a quick start or a roll, or standing on set rime.

## The patches still creeping in (not yet set), for the play driver and the tests.
func creeping() -> Array:
	return patches.filter(func(p: Dictionary) -> bool: return not bool(p.set))

# --- being hit ---------------------------------------------------------------------------------------
## Returns whether the hit counted (false when it glanced off).
func take_hit(amount: int, _dir: Vector2, _knockback: float = 0.0) -> bool:
	if freed or amount <= 0:
		return false
	# only surfaced, and only to an archer inside the den: from the doorway every arrow glances
	if state != "surfaced" or (is_instance_valid(target) and not player_in_arena()):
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
		phase_changed.emit(2)
		Sound.play(&"boss_roar")
	return true

func _free() -> void:
	freed = true
	_release_slot()
	patches.clear()
	trail.clear()
	state = "freed"
	elapsed = 0.0
	global_position = home        # it lies down at home, where a later visit's calm picture shows it
	collision_layer = 0
	remove_from_group("enemy")
	Sound.play(&"boss_freed")
	died.emit()

func _release_slot() -> void:
	if _reserved and is_instance_valid(slots):
		slots.release(self)
	_reserved = false

func _exit_tree() -> void:
	_release_slot()

# --- the drawing (stand-in) --------------------------------------------------------------------------
const ICE := Color("#cfe6f7")
const RIME := Color("#f2f8ff")
const CRACK := Color("#5c7d9c")
const LIT := Color("#ffffff")
const SHADOW := Color("#1c1426")
const BODY := Color("#9fc4e0")
const BODY_DARK := Color("#56789a")
const INK := Color("#1d2a3a")
const SHARD := Color("#927bb2")

func _px(p: Vector2) -> Vector2:
	return (p / DENSITY).round() * DENSITY

func _draw_marks() -> void:
	# rime: set patches as pale discs with a hard edge, thawing ones fading; creeping ones fill from the rim
	for patch: Dictionary in patches:
		var c: Vector2 = patch.at
		if bool(patch.set):
			var fade := 1.0 - clampf((float(patch.t) - RIME_TIME) / THAW, 0.0, 1.0)
			marks.draw_circle(_px(c), PATCH_RADIUS, Color(RIME, 0.55 * fade))
			marks.draw_arc(_px(c), PATCH_RADIUS, 0.0, TAU, 40, Color(CRACK, 0.9 * fade), 3.0)
		else:
			var k := clampf(float(patch.t) / PATCH_TELL[phase_index()], 0.0, 1.0)
			marks.draw_arc(_px(c), PATCH_RADIUS, 0.0, TAU, 40, Color(CRACK, 0.9), 3.0)
			var inner := PATCH_RADIUS * (1.0 - k)
			marks.draw_arc(_px(c), maxf(inner, 3.0), 0.0, TAU, 40, Color(RIME, 0.95 if k >= 0.8 else 0.7), 6.0 if k >= 0.8 else 3.0)
	if freed:
		return
	# the cracks it leaves under the ice
	for j in range(1, trail.size()):
		var a := 0.25 + 0.6 * float(j) / float(trail.size())
		marks.draw_line(_px(trail[j - 1]), _px(trail[j]), Color(CRACK, a), 3.0)
	if state == "tell":
		var k := clampf(elapsed / TELL[phase_index()], 0.0, 1.0)
		var pts := PackedVector2Array()
		for j in 37:
			var r := BURST_RADIUS + (6.0 if j % 3 == 0 else -3.0)
			pts.append(_px(spot + Vector2.from_angle(TAU * float(j) / 36.0) * r))
		marks.draw_polyline(pts, Color(CRACK, 0.9), 3.0)
		for j in 8:
			var v := Vector2.from_angle(TAU * float(j) / 8.0 + 0.3)
			marks.draw_line(_px(spot + v * BURST_RADIUS * 0.4), _px(spot + v * BURST_RADIUS), Color(CRACK, 0.7), 3.0)
		marks.draw_circle(_px(spot), BURST_RADIUS * k, Color(ICE, 0.35))
		marks.draw_arc(_px(spot), BURST_RADIUS * k, 0.0, TAU, 40, Color(LIT, 0.95 if k >= 0.8 else 0.7), 3.0)

func _draw() -> void:
	match state:
		"asleep", "under", "dive", "tell":
			# a long dark shape under the ice
			var a := 0.3 if state == "asleep" else 0.22
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, BODY_RADIUS * 1.6, Color(SHADOW, a))
			draw_circle(Vector2(-BODY_RADIUS * 1.5, 6), BODY_RADIUS, Color(SHADOW, a * 0.8))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if state == "dive":
				_draw_body(1.0 - clampf(elapsed / DIVE, 0.0, 1.0))
		"freed":
			_draw_body(0.35, true)
		_:
			var rise := 1.0
			if state == "waking":
				rise = clampf(elapsed / (WAKE_TIME * 0.5), 0.0, 1.0)
			elif state == "burst":
				rise = clampf(elapsed / BURST, 0.3, 1.0)
			_draw_body(rise)
	Glance.draw(self, Vector2(0, -150), glance_t)

## Its coils and head, `rise` of its height above the ice (0: under, 1: up); `calm` lies it flat.
func _draw_body(rise: float, calm := false) -> void:
	# the hole in the ice and its contact shadow
	draw_set_transform(Vector2(6, 3), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, BODY_RADIUS * 1.5, Color(SHADOW, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var up := -96.0 * rise
	var tint := Color.WHITE if _hurt_t <= 0.0 else Color(1.0, 0.8, 0.8)
	if calm:
		for j in 4:
			var x := -60.0 + 40.0 * j
			draw_circle(_px(Vector2(x, -12)), 21.0, BODY_DARK * tint)
			draw_circle(_px(Vector2(x, -15)), 18.0, BODY * tint)
		draw_circle(_px(Vector2(84, -18)), 24.0, BODY * tint)
		draw_line(_px(Vector2(78, -24)), _px(Vector2(90, -24)), INK, 3.0)
		return
	# two coils out of the ice, the neck rising behind them, the head on top
	draw_circle(_px(Vector2(-36, -12)), 24.0, BODY_DARK * tint)
	draw_circle(_px(Vector2(36, -12)), 24.0, BODY_DARK * tint)
	draw_circle(_px(Vector2(-36, -18)), 21.0, BODY * tint)
	draw_circle(_px(Vector2(36, -18)), 21.0, BODY * tint)
	var neck := PackedVector2Array([_px(Vector2(-18, -6)), _px(Vector2(18, -6)), _px(Vector2(15, up + 12)), _px(Vector2(-15, up + 12))])
	draw_colored_polygon(neck, BODY * tint)
	draw_polyline(neck + PackedVector2Array([neck[0]]), INK, 3.0)
	var head := PackedVector2Array([_px(Vector2(-27, up)), _px(Vector2(27, up)), _px(Vector2(36, up + 15)), _px(Vector2(0, up + 30)), _px(Vector2(-36, up + 15))])
	draw_colored_polygon(head, ICE * tint)
	draw_polyline(head + PackedVector2Array([head[0]]), INK, 3.0)
	draw_rect(Rect2(_px(Vector2(-15, up + 9)), Vector2(6, 6)), INK)
	draw_rect(Rect2(_px(Vector2(9, up + 9)), Vector2(6, 6)), INK)
	draw_rect(Rect2(_px(Vector2(-3, up - 9)), Vector2(6, 9)), SHARD)    # the splinter, between the horns
	draw_line(_px(Vector2(-24, up + 3)), _px(Vector2(-6, up + 3)), LIT, 3.0)
