class_name RoadRunner
extends SliceEnemy
## A creature that runs a road to and fro instead of standing at a home: the shepherd's dog on the Brackens
## moor ("He runs the road above the gap, up and back"; docs/vision/regions/brackens.md, Claude A's reading,
## 4 Dec). It adds a run to SliceEnemy, in the pattern of enemies/raid_creature.gd, and changes nothing in it:
##   - "leash" is its run (the state the look walks in): along `road` at RUN, SliceEnemy's approach speed at
##     its run-in pace (RUN_IN: 54 world px a second, a little faster than Bramble's run), turning at each
##     end. Idle hands straight over to it. Its home is where it is on the road, so its leash is measured
##     from the spot where it turned off.
##   - The player within NOTICE of it, with nothing solid between, it darts in: SliceEnemy's own approach at
##     the run-in pace, then the role's own wind-up (windup_time, the tell CreatureLook draws), strike and
##     recovery, under the shared cap of two (SliceAttackSlots). One dart, one tell, one strike.
##   - After the recovery, a chase given up or the leash, it goes back to its run, and keeps to it for RUN_ON
##     seconds before it turns on anyone by nearness again. A hit turns it at once, as a hit wakes any creature.
##   - It is out in the open: it can always be hurt (no glancing for being out of a camp's reach).
##   - Its strength is STRENGTH, the mossback's 8, so that a lone creature on open ground lives to arrive
##     (Matt, 11 Nov, of the mossling: actors/enemy.gd max_hp) and is not freed in one approach with bodkin
##     heads either (arrows of 2). No role's number is changed: a rusher elsewhere is as it was.
##   - No healing on the run; HOME_HEAL_TIME after its target has left its ground (further than LEASH from
##     every point of the road) it is whole again, as a creature is that long after it is home.
## Freed, it plays the camps' freed look (CreatureLook, FreedCreature): freed, not killed. It draws nothing
## of its own, so reduced motion and the finite tells are CreatureLook's.

const RUN := 34.0 * DENSITY * RUN_IN   ## texels a second: SliceEnemy's approach speed (34 px) at its run-in pace
const RUN_ON := 2.0                    ## seconds it keeps to its run after a dart before nearness turns it again
const STRENGTH := 8                    ## the mossback's (SliceEnemy: shield)
const RECOVERY := 0.65                 ## SliceEnemy's recovery after a strike
const AHEAD := 40.0 * DENSITY          ## it steers at the point this far along the road
const END := 4.0 * DENSITY             ## this near an end of the road it turns

## The road it runs, end to end, as points in its parent's coordinates (texels). Fewer than two: it stands.
@export var road: PackedVector2Array = PackedVector2Array()

var along := 0.0          ## how far along the road it is (texels from the first point)
var way := 1.0            ## +1 towards the last point, -1 towards the first
var keep := 0.0           ## seconds left of keeping to the run
var _points: PackedVector2Array = PackedVector2Array()
var _length := 0.0
var _away_t := 0.0

func _ready() -> void:
	super._ready()
	max_hp = STRENGTH
	hp = max_hp
	var host := get_parent() as Node2D
	for p in road:
		_points.append(host.to_global(p) if host != null else p)
	for i in range(1, _points.size()):
		_length += _points[i - 1].distance_to(_points[i])
	along = progress(global_position)
	hsm.active_state_changed.connect(_on_state)

func can_come_for(_at: Vector2) -> bool:
	return true

func _on_state(current: LimboState, previous: LimboState) -> void:
	if str(current.name) != "leash":
		_away_t = 0.0               # off its run: the count to being whole again starts anew when it is back
	elif previous != null and str(previous.name) != "idle":
		keep = RUN_ON               # back from a dart: it runs on before it turns on anyone again

func _update_state(delta: float) -> void:
	if _points.size() < 2:
		super._update_state(delta)
		return
	match state:
		"idle":
			hsm.dispatch(&"leash")
		"leash":
			elapsed += delta
			_run(delta)
		"recover":
			elapsed += delta
			velocity = Vector2.ZERO
			if elapsed >= RECOVERY:
				_cancel_attack()
				hsm.dispatch(&"leash")
		_:
			super._update_state(delta)

func _run(delta: float) -> void:
	home = global_position
	_gave_up = false
	keep = maxf(keep - delta, 0.0)
	along = progress(global_position)
	var here := is_instance_valid(target)
	# whole again once its target has been off its ground for HOME_HEAL_TIME
	if here and distance_to_road(target.global_position) <= LEASH:
		_away_t = 0.0
	else:
		_away_t += delta
		if _away_t >= HOME_HEAL_TIME:
			hp = max_hp
	if here and keep <= 0.0 and _grace <= 0.0 and global_position.distance_to(target.global_position) < NOTICE \
			and EnemySteer.line_clear(self, target.global_position):
		_run_in = true
		hsm.dispatch(&"approach")
		return
	if along >= _length - END:
		way = -1.0
	elif along <= END:
		way = 1.0
	var goal := point_at(along + way * AHEAD)
	var want := global_position.direction_to(goal)
	if want != Vector2.ZERO:
		facing = want
	velocity = steer.direction(self, want, delta, goal) * RUN

## The point `s` texels along the road from its first point (held to its ends).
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

## How far along the road the point of it nearest `at` is.
func progress(at: Vector2) -> float:
	var best := INF
	var best_s := 0.0
	var run := 0.0
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var leg := a.distance_to(b)
		var t := clampf((at - a).dot(b - a) / (leg * leg), 0.0, 1.0) if leg > 0.0 else 0.0
		var d := at.distance_to(a.lerp(b, t))
		if d < best:
			best = d
			best_s = run + t * leg
		run += leg
	return best_s

func distance_to_road(at: Vector2) -> float:
	return at.distance_to(point_at(progress(at))) if _points.size() >= 2 else at.distance_to(global_position)
