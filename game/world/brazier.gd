class_name Brazier
extends Interactable
## A brazier in a dark place (world/dark.gd; the barrow: docs/vision/regions/the-barrow.md). The player lights
## it by interacting (the prompt says "Light": E or the pad's Y, like every prompt), it takes KINDLE
## seconds to catch, burns for `burn` seconds and goes out. Burning, every point within `radius` texels of its
## foot is lit (`lights`), and that circle is what its light draws. For its last LOW seconds it burns low: the
## same circle, dimmer, so the player sees it coming. LOW is longer than the walk to the farthest next brazier
## of any room plus the catch (test/test_the_barrow.gd holds it), so who leaves on the warning arrives in time. Out, it is cold for a while (COLD after burning down,
## longer after a howl blew it out) and cannot be lit until then; a burning one cannot be fed. So light is
## kept by lighting the next brazier, not by standing at one.
##
## Lighting is free and nothing is saved: every brazier is out again when the zone loads, except one whose
## `steady_flag` holds (the hall's, once Old Fang is freed), which burns without end. No dialogue, no quest
## event, no reward. The clock runs in `step` (the tests call it), from _physics_process, so only while the
## zone is in the tree and the game is not paused.
##
## Its bowl is a low solid (layers 1 and 5: feet stop, shots fly over). Under reduced motion the flame and the
## light stand still; burning low is a steady dimmer light. Stand-in drawing (the test build's "unfinished art").

signal caught
signal went_out(blown: bool)

const DENSITY := 3.0
const KINDLE := 1.2             ## seconds from the spark to the flame
const LOW := 6.0                ## its last seconds: burning low
const COLD := 5.0               ## seconds it cannot be lit after burning down
const LOW_ENERGY := 0.66
const WARM := Color("#ffd9a0")
const IRON := Color("#3d3836")
const IRON_LIT := Color("#6b625c")
const FLAME := Color("#ffb347")
const FLAME_CORE := Color("#fff1c2")
const EMBER := Color("#d8542a")
const SMOKE := Color("#8f8a94")
const INK := Color("#1d1512")

@export var radius := 96.0      ## texels: the lit circle round its foot
@export var burn := 20.0        ## seconds alight
@export var steady_flag := ""   ## a save flag from which it burns without end

var state := "out"              ## out, kindling, burning
var left := 0.0                 ## seconds of burning left
var cold_t := 0.0               ## seconds until it can be lit again
var kindle_t := 0.0
var gutter_t := 0.0             ## seconds a howl has marked it for: its flame leans (drawing only)
var steady := false
var clock := 0.0

var _lamp: PointLight2D
var _flame: Node2D
var _embers: Node2D

func _ready() -> void:
	super._ready()
	verb = "Light"
	add_to_group(Dark.GROUP)
	add_to_group("brazier")
	var bowl := StaticBody2D.new()
	bowl.name = "Bowl"
	bowl.collision_layer = 17            # a low solid: feet stop, shots fly over (docs/physics.md)
	bowl.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 18)
	shape.shape = rect
	shape.position = Vector2(0, -9)
	bowl.add_child(shape)
	add_child(bowl)
	_lamp = Dark.lamp(radius, WARM)
	_lamp.name = "Light"
	_lamp.visible = false
	add_child(_lamp)
	_flame = Node2D.new()
	_flame.name = "Flame"
	_flame.material = Dark.unshaded()
	_flame.visible = false
	_flame.draw.connect(_draw_flame)
	add_child(_flame)
	_embers = Node2D.new()
	_embers.name = "Embers"
	_embers.material = Dark.unshaded()
	_embers.visible = false
	_embers.draw.connect(_draw_embers)
	add_child(_embers)
	clock = fmod(position.x * 0.0137, 1.0)      # braziers out of step with each other, the same every run
	if steady_flag != "" and SaveGame.has_flag(steady_flag):
		burn_forever()
	set_physics_process(true)

## Interactable switches the physics step off when the player walks away: a brazier's clock always runs.
func _on_body(body: Node, entered: bool) -> void:
	super._on_body(body, entered)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if not _in_reach.is_empty():
		super._physics_process(delta)
	step(delta)

func burning() -> bool:
	return state == "burning"

## Burning, in its last LOW seconds.
func low() -> bool:
	return state == "burning" and not steady and left <= LOW

func can_light() -> bool:
	return state == "out" and cold_t <= 0.0

## True when `at` (global texels) is in its light.
func lights(at: Vector2) -> bool:
	return state == "burning" and is_inside_tree() and at.distance_to(global_position) <= radius

## Only an unlit brazier that is no longer cold takes the prompt.
func usable() -> bool:
	return super.usable() and can_light()

func interact() -> void:
	kindle()

## Strikes the spark: it catches KINDLE seconds on. False when it burns, is catching or is cold.
func kindle() -> bool:
	if not can_light():
		return false
	state = "kindling"
	kindle_t = 0.0
	Sound.play(&"plate")
	_show()
	return true

## Alight at once (the end of kindling; the tests).
func catch_fire() -> void:
	state = "burning"
	left = burn
	cold_t = 0.0
	_show()
	caught.emit()

## Out, and cold for `cold_for` seconds. `blown`: something put it out (Old Fang's howl); else it burnt down.
func put_out(cold_for := COLD, blown := false) -> bool:
	if state == "out" or steady:
		return false
	state = "out"
	left = 0.0
	gutter_t = 0.0
	cold_t = cold_for
	_show()
	went_out.emit(blown)
	return true

## Out if it burns or is catching, and cold for at least `cold_for` seconds whatever it was (Old Fang's roar
## takes the whole hall, lit or not).
func douse(cold_for: float) -> void:
	if steady:
		return
	if state != "out":
		put_out(cold_for, true)
	else:
		cold_t = maxf(cold_t, cold_for)
		_show()

## Marks it for `seconds`: the flame leans and thins, the tell of a howl that will blow it out.
func gutter(seconds: float) -> void:
	gutter_t = seconds
	_show()

## Burns without end from now on (the hall's braziers once Old Fang is freed).
func burn_forever() -> void:
	steady = true
	state = "burning"
	left = burn
	cold_t = 0.0
	gutter_t = 0.0
	_show()

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	delta = maxf(delta, 0.0)
	clock += delta
	var was_cold := cold_t > 0.0
	cold_t = maxf(cold_t - delta, 0.0)
	gutter_t = maxf(gutter_t - delta, 0.0)
	match state:
		"kindling":
			kindle_t += delta
			if kindle_t >= KINDLE:
				catch_fire()
		"burning":
			if not steady:
				left -= delta
				if left <= 0.0:
					put_out(COLD, false)
	if was_cold != (cold_t > 0.0):
		_show()
	_shine()
	if _flame.visible:
		_flame.queue_redraw()
	if _embers.visible:
		_embers.queue_redraw()

func _show() -> void:
	if _lamp == null:
		return
	_lamp.visible = state == "burning"
	_flame.visible = state == "burning"
	_embers.visible = state == "kindling" or (state == "out" and cold_t > 0.0)
	_shine()
	_flame.queue_redraw()
	_embers.queue_redraw()
	queue_redraw()

func _still() -> bool:
	return bool(SaveGame.setting("reduced_motion", false))

## The light's strength: full, or LOW_ENERGY while it burns low; a small flicker unless motion is reduced.
func _shine() -> void:
	if _lamp == null or not _lamp.visible:
		return
	var e := LOW_ENERGY if low() or gutter_t > 0.0 else 1.0
	if not _still():
		e -= 0.05 * float(int(clock * (9.0 if low() else 6.0)) % 2)
	_lamp.energy = e

func _draw() -> void:
	# the stand: three legs and a bowl, drawn in the world (the dark dims it, its own light shows it)
	var iron := IRON_LIT if state == "burning" else IRON
	draw_line(Vector2(-12, 0), Vector2(-6, -24), INK, 5.0)
	draw_line(Vector2(12, 0), Vector2(6, -24), INK, 5.0)
	draw_line(Vector2(0, 3), Vector2(0, -24), INK, 5.0)
	draw_line(Vector2(-12, 0), Vector2(-6, -24), iron, 3.0)
	draw_line(Vector2(12, 0), Vector2(6, -24), iron, 3.0)
	draw_line(Vector2(0, 3), Vector2(0, -24), iron, 3.0)
	draw_rect(Rect2(-18, -33, 36, 12), INK)
	draw_rect(Rect2(-15, -30, 30, 6), iron)

func _draw_flame() -> void:
	# three drawings of the flame; one of them, standing, under reduced motion. Low or guttering: a small flame.
	var f := 0 if _still() else int(clock * 7.0) % 3
	var small := low() or gutter_t > 0.0
	var wobble: float = [0.0, 3.0, -3.0][f]
	var h := (15.0 if small else 27.0) + wobble
	var lean := wobble + (6.0 if gutter_t > 0.0 else 0.0)
	var base := Vector2(0, -30)
	var w := 9.0 if small else 12.0
	_flame.draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(lean, -h)]), FLAME)
	_flame.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.5, 0), base + Vector2(w * 0.5, 0), base + Vector2(lean * 0.5, -h * 0.55)]), FLAME_CORE)
	_flame.draw_rect(Rect2(-12, -30, 24, 3), EMBER)

func _draw_embers() -> void:
	if state == "kindling":
		# sparks climbing as it catches: more of them the nearer the flame (standing under reduced motion)
		var k := clampf(kindle_t / KINDLE, 0.0, 1.0)
		_embers.draw_rect(Rect2(-9, -30, 18, 3), EMBER)
		for j in 1 + int(k * 3.0):
			var up := 6.0 + 6.0 * j if _still() else fmod(clock * 40.0 + j * 9.0, 24.0)
			_embers.draw_rect(Rect2(-6.0 + 6.0 * (j % 3), -33.0 - up, 3, 3), FLAME)
	else:
		# cold: a thread of smoke, thinning until it can be lit again
		var a := clampf(cold_t / COLD, 0.25, 1.0)
		for j in 3:
			var drift := 0.0 if _still() else 3.0 * float((int(clock * 3.0) + j) % 2)
			_embers.draw_rect(Rect2(-3.0 + drift, -39.0 - 9.0 * j, 3, 6), Color(SMOKE, 0.8 * a))
