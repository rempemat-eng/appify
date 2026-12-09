class_name RaidDig
extends Node2D
## Creatures that come up mid-lane in a raid (data `surfacing`, a wave's `surfaces`; the diggers, data/test_raids/
## diggers.json, Matt's yes of 9 Dec 2026). world/raid_night.gd makes one when such a wave comes and steps it
## with the night (no clock of its own, nothing while the tree is paused). Its tell is the Rime Wyrm's
## (bosses/rime_wyrm.gd): a line of cracks runs under the ground along the lane, then a ring of cracks fills
## where they will come up, and only then do they surface. The states, by `step(delta)`:
##   waiting  `after` seconds from the wave's card: nothing shows
##   running  `run` seconds: the line of cracks runs along the lane from `from_s` to `at_s` (the Wyrm's under),
##            heard as the Thornback's charge tell (an existing cue: no new sound)
##   tell     `tell` seconds: the line stands and a ring of cracks fills at the spot (the Wyrm's tell)
##   up       they have come up (`step` returns true once, on that step): the night spawns them; the marks fade
##            over FADE seconds and go, or go at once under reduced motion
## Under reduced motion nothing grows: the whole line shows for the run and the whole ring for the tell. Finite
## either way. Nothing is hurt where they come up. A stand-in drawing in the blockout's colours (the test build's
## "unfinished art"): earth-dark cracks and pale spoil on the setts.

const DENSITY := 3.0
const FADE := 0.6
const RING := 20.0 * DENSITY          ## texels: the ring of cracks round the spot
const JAG := 4.0 * DENSITY            ## texels: how far a crack zigzags off the lane
const STEP := 18.0                    ## texels between the line's kinks (the Wyrm's trail)
const CRACK := Color("#2b1e2e")
const SPOIL := Color("#c8b48f")

var night: RaidNight
var creatures: Array = []             ## the roles that come up
var from_s := 0.0                     ## texels along the lane where the line starts
var at_s := 0.0                       ## texels along the lane where they come up
var after := 3.0
var run := 1.8
var tell := 1.2
var spread := 16.0                    ## texels either side of the lane they come up at
var state := "waiting"
var elapsed := 0.0

func _ready() -> void:
	z_as_relative = false
	z_index = -6                      # on the ground, under everyone (the lantern's pool lies at -8)

## Builds one from the raid's `surfacing` table for the roles `roles`, on `night`'s lane.
static func make(on: RaidNight, table: Dictionary, roles: Array) -> RaidDig:
	var d := RaidDig.new()
	d.name = "Dig"
	d.night = on
	d.creatures = roles.duplicate()
	var from: Array = table.get("from", [0, 0])
	var at: Array = table.get("at", [0, 0])
	d.from_s = on.progress(Vector2(float(from[0]), float(from[1])) * DENSITY)
	d.at_s = on.progress(Vector2(float(at[0]), float(at[1])) * DENSITY)
	d.after = float(table.get("after", 3.0))
	d.run = float(table.get("run", 1.8))
	d.tell = float(table.get("tell", 1.2))
	d.spread = float(table.get("spread", 16.0))
	return d

## The spot they come up at (texels, on the lane).
func spot() -> Vector2:
	return night.point_at(at_s)

## True while the tell shows: the line running, then the ring.
func telling() -> bool:
	return state == "running" or state == "tell"

## Seconds from the wave's card until they come up.
func due() -> float:
	return after + run + tell

## Where each one comes up: the first at the spot, the next `spread` texels across the lane to its right as
## the lane runs (Vector2.orthogonal turns left on screen, so minus it: on the diggers' lane, south, away from the
## well, whose stones would stop arrows aimed at a body beside it), then the other side, and so on.
func places() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var across := night.direction_at(at_s).orthogonal()
	for i in creatures.size():
		var side := 0.0 if i == 0 else spread * (-1.0 if i % 2 == 1 else 1.0) * ceilf(i / 2.0)
		out.append(spot() + across * side)
	return out

## Moves it on by `delta` seconds. Returns true on the step they come up.
func step(delta: float) -> bool:
	if state == "up":
		return false
	elapsed += maxf(delta, 0.0)
	var left := true
	while left:
		left = false
		match state:
			"waiting":
				if elapsed >= after:
					elapsed -= after
					state = "running"
					Sound.boss_tell("charge")    # the Thornback's run of scuffs and pebbles: something moving under the setts
					left = true
			"running":
				if elapsed >= run:
					elapsed -= run
					state = "tell"
					Sound.boss_tell("slam")      # the Wyrm's: the ring is set, they are coming up
					left = true
			"tell":
				if elapsed >= tell:
					state = "up"
					elapsed = 0.0
					Sound.boss_attack("slam")
					_fade()
					queue_redraw()
					return true
	queue_redraw()
	return false

## The night is over, or begun again: the marks go (at once under reduced motion), nothing comes up.
func clear() -> void:
	if state != "up":
		state = "up"
		creatures.clear()
	_fade()

func _fade() -> void:
	if is_queued_for_deletion():
		return
	if bool(SaveGame.setting("reduced_motion", false)) or not is_inside_tree():
		queue_free()
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, FADE)
	t.tween_callback(queue_free)

# --- the drawing (stand-in) -------------------------------------------------------------------------
func _px(p: Vector2) -> Vector2:
	return (p / DENSITY).round() * DENSITY

## How far along the lane the line's head is (texels): it runs from `from_s` to `at_s` over `run`, or stands
## whole under reduced motion.
func head_s(still: bool) -> float:
	match state:
		"waiting":
			return from_s
		"running":
			return at_s if still else lerpf(from_s, at_s, clampf(elapsed / maxf(run, 0.001), 0.0, 1.0))
	return at_s

## The line's kinks from `from_s` to `to_s`: every STEP texels along the lane, pushed JAG to one side and the
## other in turn (the same kinks every frame).
func kinks(to_s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := from_s
	var i := 0
	while s < to_s:
		var side := night.direction_at(s).orthogonal() * JAG * (0.0 if i == 0 else (1.0 if i % 2 == 1 else -1.0))
		out.append(_px(night.point_at(s) + side))
		s += STEP
		i += 1
	out.append(_px(night.point_at(to_s)))
	return out

func _draw() -> void:
	if night == null or state == "waiting":
		return
	var still := bool(SaveGame.setting("reduced_motion", false))
	var line := kinks(head_s(still))
	for j in range(1, line.size()):
		var a := 0.3 + 0.6 * float(j) / float(line.size())
		draw_line(line[j - 1], line[j], Color(CRACK, a), 3.0)
	if line.size() > 0 and state == "running":
		draw_rect(Rect2(line[line.size() - 1] - Vector2(3, 3), Vector2(6, 6)), Color(SPOIL, 0.9))   # spoil thrown up at the head
	if state == "running":
		return
	var c := spot()
	var k := 1.0 if still or state == "up" else clampf(elapsed / maxf(tell, 0.001), 0.0, 1.0)
	var ring := PackedVector2Array()
	for j in 37:
		var r := RING + (6.0 if j % 3 == 0 else -3.0)
		ring.append(_px(c + Vector2.from_angle(TAU * float(j) / 36.0) * Vector2(r, r * 0.6)))
	draw_polyline(ring, Color(CRACK, 0.9), 3.0)
	for j in 8:
		var v := Vector2.from_angle(TAU * float(j) / 8.0 + 0.3) * Vector2(1.0, 0.6)
		draw_line(_px(c + v * RING * 0.4), _px(c + v * RING), Color(CRACK, 0.7), 3.0)
	draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, RING * k, Color(SPOIL, 0.35))
	draw_arc(Vector2.ZERO, RING * k, 0.0, TAU, 40, Color(SPOIL, 0.95 if k >= 0.8 else 0.7), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
