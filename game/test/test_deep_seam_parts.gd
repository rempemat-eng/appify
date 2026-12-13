extends GdUnitTestSuite
## The Deep Seam's two new parts (docs/story/act2.md; Matt, 9 Dec 2026: "Yes, build tubs", "Yes, as described"),
## proved on their lab (game/kit/zones/seam_lab.json: a lab, not in data/zones.json nor the test build, opened
## for a run by --try-zone): the coal tub (world/coal_tub.gd) runs its rail to and fro, its touch pushes like a
## gust and costs no heart, it stops arrows and shots both ways and cannot be hurt; the Foreman Engine
## (bosses/foreman_engine.gd) tells its lane long, sticks about 3 s where it misses and is hurt only then, starts
## the cross rails' tubs below half strength, goes home whole when left and is freed at none.

const SAVE := "user://test_deep_seam_parts_save.json"
const DT := 0.05

var _holder: Node2D
var _player: Player

func before_test() -> void:
	SaveGame.reset()
	SaveGame.path = SAVE
	_holder = auto_free(Node2D.new())
	add_child(_holder)
	_player = auto_free(load("res://actors/player.tscn").instantiate())
	_player.input_enabled = false
	Zones.current = null
	Zones.attach(_holder, _player)
	Zones.try_zones(PackedStringArray(["--try-zone=seam_lab"]))

func after_test() -> void:
	Zones.table.erase("seam_lab")
	SaveGame.path = SaveGame.DEFAULT_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Zones.current = null
	Zones.root = null
	SaveGame.reset()

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _lab(spawn := "start") -> Zone:
	assert_bool(Zones.go_to("seam_lab", spawn)).is_true()
	return Zones.current

# --- the lab ---------------------------------------------------------------------------------------
func test_the_lab_is_a_lab_and_in_no_build() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has("seam_lab")).is_false()
	assert_bool(TestBuild.zones().has("seam_lab")).is_false()
	var zone := _lab()
	assert_bool(Zones.is_lab(zone)).is_true()
	assert_bool(Zones.in_lab()).is_true()
	assert_bool(zone.get_node_or_null("Actors/SeamArena/Camp/Engine") is ForemanEngine).is_true()
	assert_bool(zone.get_node_or_null("Actors/TubGallery/TubNear") is CoalTub).is_true()
	assert_bool(zone.get_node_or_null("Actors/SeamArena/CrossTubWest") is CoalTub).is_true()

# --- the coal tub ----------------------------------------------------------------------------------
func _gallery_tub(name := "TubNear") -> CoalTub:
	var zone := _lab()
	var tub := zone.get_node("Actors/TubGallery/" + name) as CoalTub
	tub.set_physics_process(false)            # stepped by hand where a test says so
	tub.target = _player
	_player.global_position = Vector2(480, 1032)
	return tub

func test_a_tub_runs_its_rail_to_and_fro() -> void:
	var tub := _gallery_tub()
	var start := tub.global_position
	assert_float(tub.rail_length()).is_equal_approx(720.0, 0.01)
	assert_float(tub.speed).is_equal(RoadRunner.RUN)                # the road runner's run, with no dart
	var seconds := tub.rail_length() / tub.speed
	var t := 0.0
	while t < seconds + DT:
		tub.step(DT)
		t += DT
		assert_float(tub.global_position.y).is_equal(start.y)        # always on its rail
	assert_float(tub.along).is_equal_approx(tub.rail_length(), 0.01)
	assert_float(tub.global_position.x).is_equal_approx(840.0, 0.01)
	# it stands at the end, then turns back
	for i in int(CoalTub.PAUSE / DT) - 1:
		tub.step(DT)
	assert_float(tub.global_position.x).is_equal_approx(840.0, 0.01)
	for i in 4:
		tub.step(DT)
	assert_float(tub.global_position.x).is_less(840.0)
	assert_float(tub.way).is_equal(-1.0)
	# and back to where it began, in as long again
	var back := 0.0
	while tub.along > 0.0 and back < seconds * 2.0:
		tub.step(DT)
		back += DT
	assert_float(back).is_equal_approx(seconds, 0.3)
	assert_float(tub.global_position.x).is_equal_approx(120.0, 0.01)

func test_a_tubs_touch_pushes_the_player_back_like_a_gust_and_costs_no_heart() -> void:
	var tub := _gallery_tub()
	tub.set_physics_process(true)
	await _ticks(2)
	# the player stands on the rail ahead of it, a step from its nose
	tub.along = 200.0
	tub.global_position = tub.point_at(tub.along)
	tub.way = 1.0
	tub.wait = 0.0
	var at := tub.global_position + Vector2(CoalTub.LONG * 0.5 + 20.0, 0)
	_player.global_position = at
	var hp := _player.hp
	var pushes := [0]
	tub.pushed.connect(func(_who: Node2D) -> void: pushes[0] += 1)
	await _ticks(40)
	assert_int(pushes[0]).is_greater(0)
	assert_float(_player.global_position.x - at.x).is_greater(40.0)  # ground lost, ahead of it
	assert_int(_player.hp).is_equal(hp)                              # never a heart
	assert_bool(_player.is_invulnerable()).is_false()                # nor the mercy a hurt brings
	assert_bool(tub.box().intersects(Rect2(_player.global_position - Vector2(9, 13), Vector2(18, 18)))).is_false()
	# beside its rail, clear of its box: nothing
	tub.along = 200.0
	tub.global_position = tub.point_at(tub.along)
	var aside := tub.global_position + Vector2(0, 60)
	_player.global_position = aside
	pushes[0] = 0
	tub.running = false
	await _ticks(10)
	assert_int(pushes[0]).is_equal(0)
	assert_float(_player.global_position.distance_to(aside)).is_less(1.0)
	# walked into from the side while it stands, it shoves her square off its face
	_player.global_position = tub.global_position + Vector2(0, 9.0 + CoalTub.PLAYER_UP + 1.0)
	await _ticks(10)
	assert_int(pushes[0]).is_greater(0)
	assert_float(_player.global_position.y - tub.global_position.y).is_greater(40.0)
	assert_int(_player.hp).is_equal(hp)

func test_a_tub_turns_back_from_a_player_pinned_in_its_way() -> void:
	var tub := _gallery_tub()
	var zone := Zones.current
	tub.set_physics_process(true)
	# a wall across the rail, the player against it, the tub coming
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 120)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(600, 840)
	zone.add_child(wall)
	tub.along = 300.0
	tub.global_position = tub.point_at(tub.along)
	tub.way = 1.0
	tub.wait = 0.0
	_player.global_position = Vector2(600 - 12 - 9.5, 840)
	var hp := _player.hp
	var turned := [0]
	tub.turned.connect(func() -> void: turned[0] += 1)
	await _ticks(90)
	assert_int(turned[0]).is_greater(0)
	assert_int(_player.hp).is_equal(hp)
	assert_float(_player.global_position.x).is_greater(600 - 12 - 12.0)   # still where she was, never run through
	assert_float(tub.box().end.x).is_less_equal(_player.global_position.x - 9.0 + 1.0)
	wall.queue_free()

func test_a_tub_stops_arrows_and_shots_both_ways_and_cannot_be_hurt() -> void:
	var tub := _gallery_tub()
	var zone := Zones.current
	tub.running = false
	await _ticks(2)
	assert_bool(tub.is_in_group("enemy")).is_false()
	assert_bool(tub.has_method("take_hit")).is_false()
	assert_bool(tub.has_method("take_damage")).is_false()
	assert_int(tub.collision_layer).is_equal(1)                       # a solid: what stops feet stops shots
	var before := tub.global_position
	# an arrow loosed at it from the south stops on it, well short of the end of its flight
	var arrow: Arrow = load("res://actors/arrow.gd").new()
	zone.actors.add_child(arrow)
	arrow.setup(tub.box().get_center() + Vector2(0, 120), 20.0, Vector2.UP, _player)
	await _ticks(int(Arrow.LIFETIME * 60.0 * 0.5))
	assert_bool(is_instance_valid(arrow)).is_false()
	assert_vector(tub.global_position).is_equal(before)              # unmoved, unhurt: it has no strength to lose
	# a creature's shot from the north at the player behind it stops on it too
	_player.global_position = tub.global_position + Vector2(0, 60)
	var hp := _player.hp
	var shot := SliceEnemyShot.new()
	zone.actors.add_child(shot)
	shot.global_position = tub.global_position + Vector2(0, -CoalTub.SHORT - 90)
	shot.direction = Vector2.DOWN
	await _ticks(int(shot.lifetime * 60.0) + 6)
	assert_bool(is_instance_valid(shot) and not shot.finished).is_false()
	assert_int(_player.hp).is_equal(hp)
	# and with it out of the way the same shot lands: the tub was the cover
	tub.along = 400.0
	tub.global_position = tub.point_at(tub.along)
	await _ticks(2)
	var shot2 := SliceEnemyShot.new()
	zone.actors.add_child(shot2)
	shot2.global_position = before + Vector2(0, -CoalTub.SHORT - 90)
	shot2.direction = Vector2.DOWN
	await _ticks(int(shot2.lifetime * 60.0) + 6)
	assert_int(_player.hp).is_less(hp)

# --- the Foreman Engine ----------------------------------------------------------------------------
const MISS := Vector2(480, 470)       ## in the arena's south strip, below the south lane's body: the lab's one band no roll reaches (bosses/foreman_engine.gd `meets`)
const AWAY := Vector2(480, 1032)      ## the lab's start, out of the arena

func _engine() -> ForemanEngine:
	var zone := _lab()
	var e := zone.get_node("Actors/SeamArena/Camp/Engine") as ForemanEngine
	e.set_physics_process(false)          # stepped by hand below
	e.target = _player
	for t in e.tubs():
		t.set_physics_process(false)
	_player.global_position = AWAY
	return e

func _run(e: ForemanEngine, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		e.step(DT)

## Steps until the engine is in `state`; returns the seconds it took (-1 after `limit`).
func _until(e: ForemanEngine, state: String, limit := 15.0) -> float:
	var t := 0.0
	while e.state != state:
		if t > limit:
			return -1.0
		e.step(DT)
		t += DT
	return t

func _wake(e: ForemanEngine) -> void:
	_player.global_position = MISS
	assert_float(_until(e, "waking", 0.2)).is_greater_equal(0.0)
	assert_float(_until(e, "shunt")).is_equal_approx(ForemanEngine.WAKE_TIME, DT * 1.5)

## Wakes it and lets it miss once: it is stuck in the far face.
func _stuck(e: ForemanEngine) -> void:
	_wake(e)
	assert_float(_until(e, "stuck")).is_greater(0.0)

func test_the_engine_sleeps_cold_until_the_player_is_in_the_arena() -> void:
	var e := _engine()
	_run(e, 2.0)
	assert_str(e.state).is_equal("asleep")
	assert_bool(e.is_in_group("enemy")).is_false()
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP)
	assert_int(ForemanEngine.MAX_HP).is_equal(RimeWyrm.MAX_HP)      # strength 12, the Rime Wyrm's
	_wake(e)
	assert_bool(e.is_in_group("enemy")).is_true()

func test_it_tells_its_lane_long_rolls_and_sticks_about_three_seconds_where_it_misses() -> void:
	var e := _engine()
	_wake(e)
	var lanes := [0]
	e.telegraph_started.connect(func(what: String, seconds: float) -> void:
		assert_str(what).is_equal("lane")
		lanes[0] += 1
		assert_float(seconds).is_greater_equal(1.3))
	assert_float(_until(e, "tell")).is_greater_equal(0.0)
	assert_int(lanes[0]).is_equal(1)
	assert_int(e.lane).is_equal(e.nearest_lane(MISS))
	var from := e.global_position
	# a long tell: the lane locked as it began, whatever the player does
	assert_float(_until(e, "roll")).is_equal_approx(ForemanEngine.LANE_TELL[0], DT * 1.5)
	assert_float(ForemanEngine.LANE_TELL[0]).is_greater_equal(1.5)
	var lane := e.lane
	var far := e.lane_end(lane, 1 - e.side)
	var hp := _player.hp
	assert_float(_until(e, "stuck")).is_equal_approx(from.distance_to(far) / ForemanEngine.ROLL, DT * 1.5)
	assert_vector(e.global_position).is_equal(far)                  # its cutter in the far face
	assert_vector(e.lane_end(lane, e.side)).is_equal(far)            # it stands at that face now
	assert_int(_player.hp).is_equal(hp)                             # it missed her
	# stuck about 3 s, then it shunts again from that face
	assert_float(_until(e, "shunt")).is_equal_approx(ForemanEngine.STUCK, DT * 1.5)
	assert_float(ForemanEngine.STUCK).is_equal_approx(3.0, 0.25)
	assert_float(e.lane_end(e.lane, e.side).x).is_equal(far.x)      # it shunts along the face it bit

func _check_warning_edge(e: ForemanEngine, feet: Vector2, out: Vector2) -> void:
	assert_bool(e.meets(feet)).is_true()
	assert_bool(e.meets(feet + out)).is_false()                     # one texel beyond the warning

func test_the_whole_sweep_is_marked_from_lane_lock_through_the_roll_in_both_directions() -> void:
	var e := _engine()
	assert_bool(e.roll_warning().has_area()).is_false()
	_wake(e)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		assert_float(_until(e, "shunt")).is_greater_equal(0.0)
		assert_bool(e.roll_warning().has_area()).is_false()
		assert_float(_until(e, "tell")).is_greater(0.0)
		assert_float(e.elapsed).is_equal(0.0)
		assert_vector(e.facing).is_equal(way)
		var band := e.roll_warning()
		assert_bool(band.has_area()).is_true()
		var walls := e.arena_global()
		var paint := e.warning_on_floor()
		assert_float(paint.position.x).is_equal(walls.position.x)
		assert_float(paint.end.x).is_equal(walls.end.x)
		assert_float(paint.position.y).is_less_equal(band.position.y)
		assert_float(paint.end.y).is_greater_equal(band.end.y)
		# Bring the southern approach up to the track as in the seam. The warning must still reach it.
		var arena := e.arena
		e.arena.size.y = e.global_position.y - walls.position.y
		assert_object(e.warning_on_floor()).is_equal(paint)
		e.arena = arena
		var rear := band.end.x if way == Vector2.LEFT else band.position.x
		var nose := band.position.x if way == Vector2.LEFT else band.end.x
		_check_warning_edge(e, Vector2(rear, band.get_center().y), -way)
		assert_float(_until(e, "roll")).is_greater(0.0)
		assert_object(e.roll_warning()).is_equal(band)
		var far := e.lane_end(e.lane, 1 - e.side)
		e.step(e.global_position.distance_to(far) * 0.5 / ForemanEngine.ROLL)
		assert_object(e.roll_warning()).is_equal(band)                # still marks both ends at mid-roll
		_check_warning_edge(e, Vector2(e.global_position.x, band.position.y), Vector2.UP)
		_check_warning_edge(e, Vector2(e.global_position.x, band.end.y), Vector2.DOWN)
		assert_float(_until(e, "stuck")).is_greater(0.0)
		_check_warning_edge(e, Vector2(nose, band.get_center().y), way)
		assert_bool(e.roll_warning().has_area()).is_false()

func test_only_while_stuck_does_a_hit_count_the_rest_glance() -> void:
	var e := _engine()
	var glances := [0]
	e.glanced.connect(func() -> void: glances[0] += 1)
	_wake(e)
	for state in ["tell", "roll"]:
		assert_float(_until(e, state)).is_greater_equal(0.0)
		assert_bool(e.take_hit(1, Vector2.UP)).is_false()
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP)
	assert_int(glances[0]).is_equal(2)
	assert_float(_until(e, "stuck")).is_greater(0.0)
	assert_bool(e.take_hit(1, Vector2.UP)).is_true()
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP - 1)
	# from outside the arena, even stuck, it glances
	_player.global_position = AWAY
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP - 1)
	assert_int(glances[0]).is_equal(3)
	_player.global_position = MISS
	# out of the window again: glances
	assert_float(_until(e, "shunt")).is_greater(0.0)
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()

func test_a_real_arrow_hurts_it_stuck_and_glances_off_it_rolling() -> void:
	var e := _engine()
	var zone := Zones.current
	_stuck(e)
	var arrow: Arrow = load("res://actors/arrow.gd").new()
	zone.actors.add_child(arrow)
	arrow.setup(e.global_position + Vector2(0, 150), 20.0, Vector2.UP, _player)
	await _ticks(30)
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP - 1)
	assert_float(_until(e, "roll")).is_greater(0.0)
	var glances := [0]
	e.glanced.connect(func() -> void: glances[0] += 1)
	var arrow2: Arrow = load("res://actors/arrow.gd").new()
	zone.actors.add_child(arrow2)
	arrow2.setup(e.global_position + Vector2(0, 100), 20.0, Vector2.UP, _player)
	await _ticks(20)
	assert_int(glances[0]).is_equal(1)
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP - 1)

func test_a_roll_that_meets_the_player_costs_two_hearts_and_opens_no_window() -> void:
	var e := _engine()
	_wake(e)
	assert_float(_until(e, "tell")).is_greater_equal(0.0)
	var mid := e.lane_end(e.lane, 0).lerp(e.lane_end(e.lane, 1), 0.5)
	_player.global_position = mid                                    # stood in the lit lane
	_player._iframe_t = 0.0
	var hp := _player.hp
	assert_float(_until(e, "brake")).is_greater(0.0)
	assert_bool(e.roll_warning().has_area()).is_false()
	assert_int(_player.hp).is_equal(hp - ForemanEngine.BITE)
	assert_int(ForemanEngine.BITE).is_equal(2)
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()               # no window: a hit is not a miss
	_player.global_position = MISS
	var seen := []
	var t := 0.0
	while e.state != "tell" and t < 8.0:
		e.step(DT)
		t += DT
		if e.state == "back":
			assert_bool(e.roll_warning().has_area()).is_false()
		if not seen.has(e.state):
			seen.append(e.state)
	assert_array(seen).contains(["back", "shunt"])
	assert_array(seen).not_contains(["stuck"])

func test_below_half_strength_the_cross_tubs_start() -> void:
	var e := _engine()
	var tubs := e.tubs()
	assert_int(tubs.size()).is_equal(2)
	for t in tubs:
		assert_bool(t.running).is_false()
	var phases := [0]
	e.phase_changed.connect(func(p: int) -> void: phases[0] = p)
	_stuck(e)
	for i in ForemanEngine.MAX_HP - ForemanEngine.PHASE2_AT - 1:
		e.take_hit(1, Vector2.UP)
	for t in tubs:
		assert_bool(t.running).is_false()                            # above half: still standing
	e.take_hit(1, Vector2.UP)
	assert_int(e.phase).is_equal(2)
	assert_int(phases[0]).is_equal(2)
	for t in tubs:
		assert_bool(t.running).is_true()
		var at := t.global_position
		for i in 10:
			t.step(DT)
		assert_float(t.global_position.distance_to(at)).is_greater(10.0)
		assert_float(t.global_position.x).is_equal(at.x)            # on its cross rail
	# phase 2: a shorter tell, the same stuck window
	assert_float(_until(e, "tell")).is_greater(0.0)
	assert_float(_until(e, "roll")).is_equal_approx(ForemanEngine.LANE_TELL[1], DT * 1.5)

func test_left_it_goes_home_whole_and_its_tubs_stand_where_they_began() -> void:
	var e := _engine()
	_stuck(e)
	for i in ForemanEngine.MAX_HP - ForemanEngine.PHASE2_AT:
		e.take_hit(1, Vector2.UP)
	var tubs := e.tubs()
	for t in tubs:
		t.step(0.5)
	_player.global_position = AWAY
	_run(e, ForemanEngine.HOME_HEAL_TIME + 0.1)
	assert_str(e.state).is_equal("asleep")
	assert_int(e.hp).is_equal(ForemanEngine.MAX_HP)
	assert_int(e.phase).is_equal(1)
	assert_vector(e.global_position).is_equal(e.home)
	for t in tubs:
		assert_bool(t.running).is_false()
		assert_float(t.along).is_equal(0.0)

func test_at_none_it_is_freed_winds_down_and_pays_as_a_boss_once() -> void:
	var e := _engine()
	var freed := [false]
	e.died.connect(func() -> void: freed[0] = true)
	var glint := int(SaveGame.data.glint)
	var tubs := e.tubs()
	# two windows: half in the first, half in the second (the tubs start between)
	_stuck(e)
	for i in ForemanEngine.MAX_HP - ForemanEngine.PHASE2_AT:
		assert_bool(e.take_hit(1, Vector2.UP)).is_true()
	assert_float(_until(e, "roll")).is_greater(0.0)
	assert_float(_until(e, "stuck")).is_greater(0.0)
	for i in ForemanEngine.PHASE2_AT:
		e.take_hit(1, Vector2.UP)
	assert_bool(freed[0]).is_true()
	assert_bool(e.freed).is_true()
	assert_bool(e.dead).is_false()
	assert_str(e.state).is_equal("freed")
	assert_bool(e.roll_warning().has_area()).is_false()
	assert_int(e.hp).is_equal(0)
	assert_bool(e.is_in_group("enemy")).is_false()
	assert_int(e.collision_layer).is_equal(0)
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()
	assert_bool(SaveGame.has_flag("camp_cleared:foreman_engine")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint + GlintCache.fight_glint("boss"))
	# it winds down home and stands cold; its tubs run on to their rails' ends and stop
	_run(e, 12.0)
	assert_vector(e.global_position).is_equal(e.home)
	assert_str(e.state).is_equal("freed")
	for t in tubs:
		for i in 200:
			t.step(DT)
		assert_bool(t.running).is_false()
		assert_bool(is_equal_approx(t.along, 0.0) or is_equal_approx(t.along, t.rail_length())).is_true()
