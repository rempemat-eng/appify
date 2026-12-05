class_name OldFang
extends CharacterBody2D
## Old Fang, the barrow's boss (docs/vision/regions/the-barrow.md; Claude A's reading of 4 Dec 2026, not yet
## Matt's): "the biggest wolf on the moor", who "used to follow the flock at a polite distance", turned wild by a
## splinter of the moor's great shard. He hunts from the dark and the fight is where he lands: he can only be
## hurt while dazzled, and only a lunge that ends in a brazier's light dazzles him. Freed, never killed: at 0
## strength he lies down by the hearth, quiet (`died` is the camp's "freed").
##
## States, stepped by `step(delta)` (also from the tests), with phase 1 / phase 2 timings:
##   asleep    by the hearth, two eyes, until the player is in the arena
##   waking    WAKE_TIME: he gets up (no harm)
##   prowl     PROWL: he paces an arc ORBIT from the player, in the dark and out of every lit circle; seen as eyes
##   howl      HOWL_TELL: before every HOWL_EVERY-th lunge, if a brazier burns: he stops, lifts his head, and the
##             burning brazier nearest the player gutters; at its end that brazier is out and cold for COLD_HOWL.
##             Then he prowls HOWL_AFTER more before the crouch
##   windup    TELL: the crouch. The spot is locked where the player stood as it began; a line runs from him to
##             it and a ring fills there, its edge brightening for the last fifth
##   lunge     LUNGE: he crosses to the spot. 2 hearts to whoever is within BITE_RADIUS of it as he lands
##   dazzled   DAZZLE: the spot was lit as he landed. He stands blinking in the light: the one window he can be
##             hurt in. It ends early if that light goes out
##   recover   RECOVER: the spot was dark. He shakes himself and is gone again
##   roar      ROAR: at PHASE2_AT strength, once: the dazzle ends and every brazier in the hall is out (cold for
##             COLD_ROAR). From then on the timings shorten and he howls before every lunge
##   freed     quiet, for good; the hall's braziers catch and burn steady, and he walks from where he stood to his
##             place by the hearth (REST_WALK at the least, REST_TIME at the most: a plain walk, nothing that
##             flickers, the same under reduced motion) and lies down there
## Where he lies or stands still in the light he has a body (a low solid: feet stop, arrows fly on to him):
## asleep, dazzled and at rest. Bramble walks round him, not over him. Prowling, crouching and lunging he has none.
## Only dazzled, and only to an archer inside the hall, does a hit count; any other arrow glances off
## (enemies/glance.gd). 3 s after the player has left the arena he goes back to the hearth whole
## (HOME_HEAL_TIME, the Thornback's rule of 11 Nov; the clock runs down again while the player is back in). He
## joins the group "enemy" when he wakes and leaves it asleep or freed. One live attack at a time; he takes a
## slot of the shared attack cap (SliceAttackSlots) for his crouch and lunge.
##
## What shows in the dark is drawn unshaded by child nodes (world/dark.gd): Eyes, Tell (the crouch's line and
## ring, only while he crouches or lunges), Howl (the howl and the roar), Dazzle (only while dazzled). Nothing
## blinks; under reduced motion the howl's rings and the dazzle's stars stand still. Stand-in drawing (the
## test build's "unfinished art"); his sounds are the Thornback's cues.

signal died
signal phase_changed(phase: int)
signal telegraph_started(attack: String, seconds: float)
signal landed(spot: Vector2, in_light: bool)
signal howled(brazier: Node)
signal glanced

const DENSITY := 3.0
const MAX_HP := 12
const PHASE2_AT := 6
const WAKE_TIME := 1.2
const PROWL := [2.6, 1.8]
const HOWL_EVERY := [2, 1]
const HOWL_TELL := [1.0, 0.9]
const HOWL_AFTER := 1.6
const TELL := [1.0, 0.8]
const LUNGE := 0.3
const BITE := 2
const BITE_RADIUS := 16.0 * DENSITY
const DAZZLE := [3.2, 2.6]
const RECOVER := 0.7
const ROAR := 1.0
const COLD_HOWL := 8.0
const COLD_ROAR := 3.0
const ORBIT := 64.0 * DENSITY             ## how far from the player he paces
const ORBIT_SPEED := 0.9                  ## radians a second along that arc
const PROWL_SPEED := 110.0 * DENSITY      ## texels a second: how fast he takes his place on it
const LIGHT_MARGIN := 8.0 * DENSITY       ## he keeps this far outside every lit circle while he prowls
const BODY_RADIUS := 12.0 * DENSITY
const HOME_HEAL_TIME := 3.0
const REST_WALK := 60.0 * DENSITY         ## freed, he walks to his rest at this speed at the least ...
const REST_TIME := 2.5                    ## ... and is there after this long at the most
const ARENA_SLACK := 8.0 * DENSITY        ## the floor just inside the arena's walls counts as in it

@export var arena := Rect2()              ## texels in the zone; empty = no limit (tests)
@export var rest_at := Vector2.ZERO       ## texels in the zone: where he lies once freed (zero: at home)

var hp := MAX_HP
var phase := 1
var state := "asleep"
var elapsed := 0.0
var freed := false
var at_rest := false          ## freed, and lying in his place by the hearth
var dead := false             ## never true: freed is the end (the play driver reads `dead` and `state`)
var home := Vector2.ZERO
var spot := Vector2.ZERO      ## where the lunge lands (global), locked as the crouch begins
var from := Vector2.ZERO      ## where the lunge starts (global)
var attack_dir := Vector2.ZERO  ## the lunge's direction while he crouches or lunges (the play driver reads it)
var lunges := 0               ## lunges begun in this phase
var howl_target: Brazier
var target: Node2D
var glance_t := 0.0
var slots: SliceAttackSlots
var eyes: Node2D
var tell: Node2D
var howl: Node2D
var dazzle: Node2D
var _prowl_for := 0.0
var _howled := false          ## he has howled in this cycle
var _angle := 0.0
var _turn := 1.0
var _reserved := false
var _hurt_t := 0.0
var _away_t := 0.0
var _clock := 0.0
var _shape: CollisionShape2D
var _body_shape: CollisionShape2D
var _rest_speed := 0.0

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
	var body := StaticBody2D.new()
	body.name = "Body"
	body.collision_layer = 17            # a low solid: feet stop, shots fly over it and meet him (docs/physics.md)
	body.collision_mask = 0
	_body_shape = CollisionShape2D.new()
	_body_shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(54, 12)
	_body_shape.shape = rect
	_body_shape.position = Vector2(0, -6)
	body.add_child(_body_shape)
	add_child(body)
	slots = SliceAttackSlots.new()
	add_child(slots)
	tell = _mark("Tell", _draw_tell, true)
	eyes = _mark("Eyes", _draw_eyes, false)
	howl = _mark("Howl", _draw_howl, false)
	dazzle = _mark("Dazzle", _draw_dazzle, false)
	_set_solid(false)
	_show()

## A child that draws unshaded, so it shows in the dark. `on_floor`: in zone space under everyone (the tell).
func _mark(node_name: String, drawer: Callable, on_floor: bool) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.material = Dark.unshaded()
	if on_floor:
		n.top_level = true
		n.z_index = -4
	n.draw.connect(drawer)
	add_child(n)
	return n

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
	step(delta)
	queue_redraw()
	for n: Node2D in [eyes, tell, howl, dazzle]:
		if n.visible:
			n.queue_redraw()

func _set_solid(on: bool) -> void:
	collision_layer = 4 if on else 0     # awake he stops arrows (they glance, or count while dazzled)

## True while Bramble cannot walk through him: lying by the hearth, or standing dazzled.
func has_body() -> bool:
	return state == "asleep" or state == "dazzled" or (state == "freed" and at_rest)

func _set_body() -> void:
	if _body_shape != null:
		_body_shape.set_deferred("disabled", not has_body())

func phase_index() -> int:
	return clampi(phase - 1, 0, 1)

func _zone_origin() -> Vector2:
	var p := get_parent()
	while p != null and not (p is Zone):
		p = p.get_parent()
	return (p as Node2D).global_position if p is Node2D else Vector2.ZERO

func arena_global() -> Rect2:
	return Rect2(arena.position + _zone_origin(), arena.size)

func rest_global() -> Vector2:
	return home if rest_at == Vector2.ZERO else rest_at + _zone_origin()

func player_in_arena() -> bool:
	if not is_instance_valid(target):
		return false
	if arena.size == Vector2.ZERO:
		return true
	return arena_global().grow(ARENA_SLACK).has_point(target.global_position)

func is_dazzled() -> bool:
	return state == "dazzled"

## The braziers of his hall: every Brazier in the tree that stands in the arena (all of them without one).
func braziers() -> Array[Brazier]:
	var out: Array[Brazier] = []
	if not is_inside_tree():
		return out
	var r := arena_global()
	for b in get_tree().get_nodes_in_group("brazier"):
		if b is Brazier and (b as Brazier).is_inside_tree() and (arena.size == Vector2.ZERO or r.has_point((b as Brazier).global_position)):
			out.append(b)
	return out

## The burning brazier of the hall nearest `at`, or null when none burns.
func nearest_burning(at: Vector2) -> Brazier:
	var best: Brazier = null
	for b in braziers():
		if b.burning() and (best == null or b.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = b
	return best

func lit(at: Vector2) -> bool:
	return is_inside_tree() and Dark.lit(get_tree(), at)

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	delta = maxf(delta, 0.0)
	_clock += delta
	glance_t = maxf(glance_t - delta, 0.0)
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	if freed:
		if not at_rest:
			global_position = global_position.move_toward(rest_global(), _rest_speed * delta)
			if global_position.distance_to(rest_global()) < 0.5:
				global_position = rest_global()
				at_rest = true
				_set_body()
				_show()
		return
	# out of the hall the heal clock runs; back in it runs down again, not to nothing at once, so a step in and
	# out of the doorway never keeps him from healing
	if state == "asleep":
		_away_t = 0.0                # by the hearth there is nothing to walk away from: the clock starts when he wakes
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
				_begin_prowl()
		"prowl":
			_prowl(delta)
			if elapsed >= _prowl_for:
				if _howl_due():
					_start_howl()
				elif slots.acquire(self):
					_reserved = true
					_start_windup()
		"howl":
			if elapsed >= HOWL_TELL[i]:
				_blow_out()
		"windup":
			if elapsed >= TELL[i]:
				_enter("lunge")
				Sound.boss_attack("charge")
		"lunge":
			global_position = from.lerp(spot, clampf(elapsed / LUNGE, 0.0, 1.0))
			if elapsed >= LUNGE:
				_land()
		"dazzled":
			# the light he stands in went out: the dark gives him his eyes back
			if not lit(global_position):
				_enter("recover")
			elif elapsed >= DAZZLE[i]:
				_begin_prowl()
		"recover":
			if elapsed >= RECOVER:
				_begin_prowl()
		"roar":
			if elapsed >= ROAR:
				_begin_prowl()

func _enter(next: String) -> void:
	state = next
	elapsed = 0.0
	_set_solid(next != "asleep" and next != "lunge" and next != "freed")
	# asleep by the hearth he is no fight yet (the play driver, a rest's fight test): awake, he is an enemy
	if next == "asleep" or next == "freed":
		remove_from_group("enemy")
	elif not is_in_group("enemy"):
		add_to_group("enemy")
	if next != "windup" and next != "lunge":
		attack_dir = Vector2.ZERO
	_set_body()
	_show()

func _show() -> void:
	if eyes == null:
		return
	eyes.visible = state != "freed"
	tell.visible = state == "windup" or state == "lunge"
	howl.visible = state == "howl" or state == "roar"
	dazzle.visible = state == "dazzled"
	for n: Node2D in [eyes, tell, howl, dazzle]:
		n.queue_redraw()
	queue_redraw()

func _go_home() -> void:
	_release_slot()
	_away_t = 0.0
	global_position = home
	hp = MAX_HP
	phase = 1
	lunges = 0
	_enter("asleep")

# --- the prowl ---------------------------------------------------------------------------------------
## A new cycle: he paces the other way this time.
func _begin_prowl() -> void:
	_release_slot()
	_howled = false
	_prowl_for = PROWL[phase_index()]
	_turn = -_turn
	_take_bearing()
	_enter("prowl")

func _take_bearing() -> void:
	if is_instance_valid(target) and global_position.distance_to(target.global_position) > 1.0:
		_angle = (global_position - target.global_position).angle()

## True where he may pace: inside the arena and out of every circle that burns or is catching.
func prowl_ok(at: Vector2) -> bool:
	if arena.size != Vector2.ZERO and not arena_global().grow(-BODY_RADIUS).has_point(at):
		return false
	for b in braziers():
		if b.state != "out" and at.distance_to(b.global_position) < b.radius + LIGHT_MARGIN:
			return false
	return true

func _prowl(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var centre := target.global_position
	var next := _angle + _turn * ORBIT_SPEED * delta
	if prowl_ok(centre + Vector2.from_angle(next) * ORBIT):
		_angle = next
	else:
		# the arc ends here (a wall, a light): he turns and paces back
		_turn = -_turn
		var back := _angle + _turn * ORBIT_SPEED * delta
		if prowl_ok(centre + Vector2.from_angle(back) * ORBIT):
			_angle = back
	var want := centre + Vector2.from_angle(_angle) * ORBIT
	if not prowl_ok(want):
		want = _dark_spot_near(want)
	global_position = global_position.move_toward(want, PROWL_SPEED * delta)

## The place nearest `at` he may pace (rings round it, 12 texels apart); `at` kept in the arena when there is none.
func _dark_spot_near(at: Vector2) -> Vector2:
	var r := 12.0
	while r <= 420.0:
		var best := Vector2.INF
		for j in 16:
			var q := at + Vector2.from_angle(TAU * float(j) / 16.0) * r
			if prowl_ok(q) and (best == Vector2.INF or q.distance_to(global_position) < best.distance_to(global_position)):
				best = q
		if best != Vector2.INF:
			return best
		r += 12.0
	return _in_arena(at, BODY_RADIUS)

## `at` kept `inset` texels inside the arena (unchanged without one).
func _in_arena(at: Vector2, inset: float) -> Vector2:
	if arena.size == Vector2.ZERO:
		return at
	var r := arena_global().grow(-inset)
	return Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))

# --- the howl ----------------------------------------------------------------------------------------
func _howl_due() -> bool:
	if _howled or (lunges + 1) % int(HOWL_EVERY[phase_index()]) != 0:
		return false
	return is_instance_valid(target) and nearest_burning(target.global_position) != null

func _start_howl() -> void:
	howl_target = nearest_burning(target.global_position)
	_howled = true
	_enter("howl")
	if is_instance_valid(howl_target):
		howl_target.gutter(HOWL_TELL[phase_index()])
	Sound.boss_tell("volley")
	telegraph_started.emit("howl", HOWL_TELL[phase_index()])

func _blow_out() -> void:
	if is_instance_valid(howl_target):
		howl_target.put_out(COLD_HOWL, true)
		howled.emit(howl_target)
	Sound.boss_attack("volley")
	_prowl_for = HOWL_AFTER
	_take_bearing()
	_enter("prowl")

# --- the lunge ---------------------------------------------------------------------------------------
func _start_windup() -> void:
	var at := target.global_position if is_instance_valid(target) else global_position
	spot = _in_arena(at, 0.0)
	from = global_position
	attack_dir = from.direction_to(spot) if from.distance_to(spot) > 1.0 else Vector2.DOWN
	lunges += 1
	_enter("windup")
	Sound.boss_tell("charge")
	telegraph_started.emit("lunge", TELL[phase_index()])

func _land() -> void:
	global_position = spot
	get_tree().call_group("camera_nudge", "nudge", attack_dir)
	if is_instance_valid(target) and target.global_position.distance_to(spot) <= BITE_RADIUS and target.has_method("take_damage"):
		target.take_damage(BITE, attack_dir)
	var in_light := lit(spot)
	_release_slot()
	landed.emit(spot, in_light)
	if in_light:
		_enter("dazzled")
		Sound.play(&"boss_stagger")
	else:
		_enter("recover")

# --- being hit ---------------------------------------------------------------------------------------
## Returns whether the hit counted (false when it glanced off).
func take_hit(amount: int, _dir: Vector2, _knockback: float = 0.0) -> bool:
	if freed or amount <= 0:
		return false
	# only dazzled, and only to an archer inside the hall: from the doorway every arrow glances
	if state != "dazzled" or (is_instance_valid(target) and not player_in_arena()):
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
		_roar()
	return true

## Half his strength gone: he shakes the light off, and his roar puts out every brazier in the hall.
func _roar() -> void:
	phase = 2
	lunges = 0
	_release_slot()
	for b in braziers():
		b.douse(COLD_ROAR)
	_enter("roar")
	Sound.play(&"boss_roar")
	phase_changed.emit(2)
	telegraph_started.emit("roar", ROAR)

func _free() -> void:
	freed = true
	_release_slot()
	state = "freed"
	elapsed = 0.0
	attack_dir = Vector2.ZERO
	# he walks to his place by the hearth, where a later visit's calm picture shows him, and lies down (step)
	at_rest = global_position.distance_to(rest_global()) < 0.5
	_rest_speed = maxf(REST_WALK, global_position.distance_to(rest_global()) / REST_TIME)
	_set_body()
	collision_layer = 0
	remove_from_group("enemy")
	for b in braziers():
		b.burn_forever()                # the hall's braziers catch and burn steady: the dark is over
	_show()
	Sound.play(&"boss_freed")
	died.emit()

func _release_slot() -> void:
	if _reserved and is_instance_valid(slots):
		slots.release(self)
	_reserved = false

func _exit_tree() -> void:
	_release_slot()

# --- the drawing (stand-in) --------------------------------------------------------------------------
const FUR := Color("#5b5766")
const FUR_DARK := Color("#3a3744")
const FUR_LIGHT := Color("#8b8796")
const INK := Color("#17141c")
const EYE := Color("#ffb347")
const EYE_TELL := Color("#fff1c2")
const SHARD := Color("#b49cdc")
const RING := Color("#ffb347")
const RING_LIT := Color("#fff1c2")
const STAR := Color("#fff1c2")

func _still() -> bool:
	return bool(SaveGame.setting("reduced_motion", false))

func _px(p: Vector2) -> Vector2:
	return (p / DENSITY).round() * DENSITY

## The way he looks: along the lunge, towards his rest as he walks to it, else at the player.
func _look() -> Vector2:
	if attack_dir != Vector2.ZERO:
		return attack_dir
	if state == "freed":
		return global_position.direction_to(rest_global()) if not at_rest else Vector2.RIGHT
	if is_instance_valid(target) and target.global_position.distance_to(global_position) > 1.0:
		return global_position.direction_to(target.global_position)
	return Vector2.DOWN

func _side() -> float:
	return -1.0 if _look().x < 0.0 else 1.0

func _lying() -> bool:
	return state == "asleep" or (state == "freed" and at_rest)

func _head() -> Vector2:
	if _lying():
		return Vector2(33.0, -15.0)
	var low := 9.0 if state == "windup" else 0.0
	var up := -9.0 if state == "howl" or state == "roar" else 0.0
	return Vector2(30.0 * _side(), -39.0 + low + up)

func _draw() -> void:
	var tint := Color.WHITE if _hurt_t <= 0.0 else Color(1.0, 0.8, 0.8)
	var s := _side()
	if _lying():
		# lying down, his nose on his paws
		draw_set_transform(Vector2(3, 3), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 42.0, Color(INK, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-39, 0), Vector2(-33, -21), Vector2(15, -24), Vector2(27, 0)]), FUR * tint)
		draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(21, -21), Vector2(36, -24), Vector2(48, -9), Vector2(48, 0)]), FUR_LIGHT * tint)
		draw_colored_polygon(PackedVector2Array([Vector2(21, -21), Vector2(24, -33), Vector2(30, -24)]), FUR_DARK * tint)
		draw_line(Vector2(-39, 0), Vector2(-51, -6), FUR_DARK * tint, 6.0)
		if state == "freed":
			draw_line(_px(Vector2(33, -15)), _px(Vector2(42, -15)), INK, 3.0)    # his eyes shut
		return
	var crouch := 9.0 if state == "windup" else 0.0
	draw_set_transform(Vector2(3, 3), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 39.0, Color(INK, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# legs, body, neck and head, tail: a big wolf side on, facing the way he looks
	for x: float in [-27.0, -15.0, 15.0, 24.0]:
		draw_line(_px(Vector2(x * s, 0)), _px(Vector2(x * s, -21 + crouch)), FUR_DARK * tint, 6.0)
	draw_colored_polygon(PackedVector2Array([_px(Vector2(-36 * s, -18 + crouch)), _px(Vector2(-30 * s, -42 + crouch)),
		_px(Vector2(24 * s, -45 + crouch)), _px(Vector2(30 * s, -21 + crouch))]), FUR * tint)
	var h := _head()
	draw_colored_polygon(PackedVector2Array([_px(Vector2(15 * s, -42 + crouch)), _px(h + Vector2(-9 * s, -12)), _px(h + Vector2(6 * s, -12)),
		_px(h + Vector2(21 * s, 3)), _px(h + Vector2(6 * s, 9)), _px(Vector2(21 * s, -24 + crouch))]), FUR_LIGHT * tint)
	draw_colored_polygon(PackedVector2Array([_px(h + Vector2(-9 * s, -12)), _px(h + Vector2(-6 * s, -24)), _px(h + Vector2(0, -12))]), FUR_DARK * tint)
	draw_line(_px(Vector2(-36 * s, -36 + crouch)), _px(Vector2(-54 * s, -27 + crouch)), FUR_DARK * tint, 6.0)

## His eyes, and the splinter in his shoulder: what is seen of him in the dark. Pale and wide while he crouches.
func _draw_eyes() -> void:
	if state == "freed":
		return
	var h := _head()
	var s := _side()
	if state == "asleep":
		eyes.draw_rect(Rect2(_px(h + Vector2(0, -3)), Vector2(6, 3)), EYE)
		eyes.draw_rect(Rect2(_px(h + Vector2(9, -3)), Vector2(6, 3)), EYE)
		return
	if state != "dazzled":
		var c := EYE_TELL if state == "windup" or state == "lunge" else EYE
		var tall := 6.0 if state == "windup" or state == "lunge" else 3.0
		eyes.draw_rect(Rect2(_px(h + Vector2(0 if s > 0.0 else -6, -3)), Vector2(6, tall)), c)
		eyes.draw_rect(Rect2(_px(h + Vector2(9 * s + (0 if s > 0.0 else -6), -3)), Vector2(6, tall)), c)
	eyes.draw_rect(Rect2(_px(Vector2(-6 * s, -48)), Vector2(6, 9)), SHARD)
	Glance.draw(eyes, Vector2(0, -78), glance_t)

## The crouch: a broken line from where he crouches to the spot, and a ring at the spot that fills, its edge
## brightening for the last fifth. Drawn on the floor, in zone space.
func _draw_tell() -> void:
	if state != "windup" and state != "lunge":
		return
	var k := 1.0 if state == "lunge" else clampf(elapsed / TELL[phase_index()], 0.0, 1.0)
	var hot := k >= 0.8
	var along := from.direction_to(spot)
	var length := from.distance_to(spot)
	var d := 24.0
	while d < length - BITE_RADIUS:
		tell.draw_line(_px(from + along * d), _px(from + along * minf(d + 12.0, length)), Color(RING_LIT if hot else RING, 0.85), 3.0)
		d += 24.0
	tell.draw_arc(_px(spot), BITE_RADIUS, 0.0, TAU, 40, Color(RING, 0.9), 3.0)
	tell.draw_circle(_px(spot), BITE_RADIUS * k, Color(RING, 0.28))
	tell.draw_arc(_px(spot), maxf(BITE_RADIUS * k, 3.0), 0.0, TAU, 40, Color(RING_LIT, 0.95 if hot else 0.7), 6.0 if hot else 3.0)

## The howl: rings of sound going out from his lifted head (standing still under reduced motion).
func _draw_howl() -> void:
	if state != "howl" and state != "roar":
		return
	var total: float = ROAR if state == "roar" else HOWL_TELL[phase_index()]
	var k := clampf(elapsed / total, 0.0, 1.0)
	var c := _px(_head() + Vector2(12 * _side(), -9))
	for j in 3:
		var r := 15.0 + 18.0 * j + (0.0 if _still() else 18.0 * k)
		var wide := 0.9 if state == "howl" else PI
		howl.draw_arc(c, r, -PI * 0.5 - wide, -PI * 0.5 + wide, 12, Color(EYE_TELL, 0.9 - 0.2 * j), 3.0)

## Dazzled: his eyes screwed shut and three stars round his head (standing still under reduced motion).
func _draw_dazzle() -> void:
	if state != "dazzled":
		return
	var h := _head()
	var s := _side()
	dazzle.draw_line(_px(h + Vector2(0 if s > 0.0 else -6, 0)), _px(h + Vector2(15 * s, 0)), INK, 3.0)
	var turn := 0.0 if _still() else _clock * 3.0
	for j in 3:
		var v := Vector2.from_angle(turn + TAU * float(j) / 3.0)
		var p := _px(h + Vector2(6 * s, -24) + Vector2(v.x * 21.0, v.y * 9.0))
		dazzle.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), STAR)
		dazzle.draw_rect(Rect2(p - Vector2(1.5, 7.5), Vector2(3, 15)), STAR)
		dazzle.draw_rect(Rect2(p - Vector2(7.5, 1.5), Vector2(15, 3)), STAR)
	# how long the light still holds him: a bar that runs down, over his back
	var left := 1.0 - clampf(elapsed / DAZZLE[phase_index()], 0.0, 1.0)
	dazzle.draw_rect(Rect2(_px(Vector2(-21, -66)), Vector2(42, 6)), INK)
	dazzle.draw_rect(Rect2(_px(Vector2(-18, -63)), Vector2(36.0 * left, 3)), STAR)
