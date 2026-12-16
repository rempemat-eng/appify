extends GdUnitTestSuite
## A lab only. Two perpendicular flumes with the real wheel prompt, low solids
## and Bramble. Step time by hand except where the test measures real movement.

const LAB := preload("res://test/fixtures/sluice_lab.tscn")

var _lab: Node2D
var _wide: Sluice
var _narrow: Sluice
var _player: Player
var _before := {}

func before_test() -> void:
	_before = {"data": SaveGame.data, "busy": Dialogue.busy}
	SaveGame.data = SaveGame.fresh()
	Dialogue.busy = false
	_lab = auto_free(LAB.instantiate())
	add_child(_lab)
	_wide = _lab.get_node("Wide")
	_narrow = _lab.get_node("Narrow")
	_player = _lab.get_node("Player")
	_player.use_mouse_aim = false
	await _ticks(3)

func after_test() -> void:
	Input.action_release("interact")
	Input.action_release("move_right")
	SaveGame.data = _before.data
	Dialogue.busy = _before.busy

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _drain(s: Sluice) -> void:
	s.wheel.interact()
	s.step(s.wind_time)
	assert_bool(s.dry()).is_true()
	assert_int(s.solid.collision_layer).is_equal(0)

func _rusher(at: Vector2) -> SliceEnemy:
	var enemy := SliceEnemy.new()
	enemy.position = at
	_lab.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy

func _probe(body: PhysicsBody2D, at: Vector2, mask: int) -> void:
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	body.add_child(shape)
	body.position = at
	body.collision_layer = Arrow.ENEMIES
	body.collision_mask = mask
	_lab.add_child(body)

func test_a_mask_zero_boss_and_a_non_character_neither_move_nor_hold_the_lane_open() -> void:
	var s := _wide
	_drain(s)
	var at := s.current.lane_rect().position + Vector2(30, 90)
	var boss := CharacterBody2D.new()
	_probe(boss, at, 0)
	_probe(StaticBody2D.new(), at + Vector2(0, 60), Arrow.WALLS)
	_player.global_position = s.current.lane_rect().get_center()
	await _ticks(2)
	s.reopen()
	await _ticks(1)
	assert_int(s.solid.collision_layer).is_equal(0)
	await _ticks(20)
	assert_vector(boss.global_position).is_equal(at)
	assert_float(_player.global_position.x - 9.0).is_greater_equal(s.current.lane_rect().end.x)
	assert_int(s.solid.collision_layer).is_equal(17)
	s.step(s.stiff_time)
	assert_bool(s.wheel.usable()).is_true()

func test_each_wheel_has_a_low_foot_outside_the_lane_that_stops_a_walk() -> void:
	for s: Sluice in [_wide, _narrow]:
		var foot := s.wheel.global_position
		_player.global_position = foot + Vector2.DOWN * 36.0
		await _ticks(1)
		var hit := _player.move_and_collide(Vector2.UP * 60.0)
		assert_object(hit).is_not_null()
		if hit == null:
			continue
		var body := hit.get_collider() as StaticBody2D
		assert_int(body.collision_layer).is_equal(17)
		var box := Impact.box_of(body)
		assert_vector(box.position).is_equal(foot - Vector2(12, 12))
		assert_vector(box.size).is_equal(Vector2(24, 12))
		assert_bool(box.intersects(s.current.lane_rect())).is_false()
		assert_str(Impact.ground_at(s.get_world_2d().direct_space_state, box.get_center())).is_equal("low")

func test_a_flight_ending_over_the_flume_meets_water_only_while_running() -> void:
	var s := _wide
	var at := s.current.lane_rect().get_center()
	var space := s.get_world_2d().direct_space_state
	assert_str(Impact.ground_at(space, at)).is_equal("water")
	_drain(s)
	await _ticks(1)
	assert_str(Impact.ground_at(space, at)).is_equal("ground")
	s.reopen()
	await _ticks(2)
	assert_str(Impact.ground_at(space, at)).is_equal("water")

func test_infinite_dry_time_cannot_poison_the_tell_clock() -> void:
	var s := _wide
	s.dry_time = 20.0
	s.dry_time = INF
	assert_float(s.dry_time).is_equal(20.0)
	_drain(s)
	s.step(18.0)
	assert_bool(is_finite(s.current.clock)).is_true()
	assert_float(s.current.tell_progress()).is_equal_approx(0.5, 0.001)

func _watch_water(s: Sluice) -> Array[String]:
	var events: Array[String] = []
	s.dried.connect(func() -> void: events.append("dry"))
	s.refilled.connect(func() -> void: events.append("full"))
	return events

func test_hold_shuts_for_good_from_running_or_during_the_tell() -> void:
	for s: Sluice in [_wide, _narrow]:
		var events := _watch_water(s)
		if s == _narrow:
			_drain(s)
			s.step(10.0)
			assert_bool(s.water_rect().has_area()).is_true()
		s.hold()
		s.hold()
		s.reopen()
		s.wheel.interact()
		s.step(3600.0)
		s.hide()
		s.show()
		await _ticks(3)
		assert_bool(s.dry()).is_true()
		assert_bool(s.passable()).is_true()
		assert_bool(s.wheel.usable()).is_false()
		assert_float(s.left).is_equal(0.0)
		assert_float(s.current.clock).is_equal(0.0)
		assert_bool(s.current.visible).is_false()
		assert_bool(s.water_rect().has_area()).is_false()
		assert_array(events).is_equal(["dry"])

func test_signals_track_real_changes_of_water_only() -> void:
	var s := _wide
	var events := _watch_water(s)
	s.wheel.interact()
	s.step(0.6)
	s.reopen()
	s.step(0.1)
	s.step(s.stiff_time)
	assert_array(events).is_empty()
	assert_bool(s.passable()).is_false()
	_drain(s)
	s.step(11.9)
	assert_bool(s.passable()).is_true()
	assert_bool(s.current.visible).is_true()
	assert_array(events).is_equal(["dry"])
	s.step(0.2)
	s.step(s.stiff_time)
	assert_bool(s.passable()).is_false()
	assert_array(events).is_equal(["dry", "full"])
	_drain(s)
	s.reopen()
	s.step(0.1)
	assert_array(events).is_equal(["dry", "full", "dry", "full"])

func test_wheel_takes_one_wind_then_a_full_dry_window_then_goes_stiff() -> void:
	var s := _wide
	assert_str(_lab.get_node("Tag").text).is_equal(TestBuild.TAG_UNFINISHED)
	assert_bool(TestBuild.zones().has("sluice_lab")).is_false()
	assert_bool(s.wheel.usable()).is_true()
	assert_str(s.wheel.verb).is_equal("Wind")
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_int(s.solid.collision_mask).is_equal(0)
	assert_bool(Arrow.is_low(s.solid)).is_true()
	s.wheel.interact()
	s.step(1.1)
	assert_bool(s.dry()).is_false()
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_bool(s.wheel.usable()).is_false()
	s.wheel.interact()
	s.step(0.11)
	assert_bool(s.dry()).is_true()
	assert_int(s.solid.collision_layer).is_equal(0)
	s.step(7.99)
	assert_float(s.current.tell_progress()).is_equal(0.0)
	s.wheel.interact()
	s.step(4.0)
	assert_bool(s.dry()).is_true()
	assert_float(s.current.tell_progress()).is_greater(0.99)
	s.step(0.02)
	assert_bool(s.dry()).is_false()
	assert_int(s.solid.collision_layer).is_equal(17)
	s.step(2.99)
	assert_bool(s.wheel.usable()).is_false()
	s.wheel.interact()
	s.step(0.02)
	assert_bool(s.wheel.usable()).is_true()
	_drain(s)

func test_bramble_walks_from_the_wheel_across_the_widest_flume_before_the_tell() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(_player.focus).is_same(_wide.wheel)
	assert_str(_lab.get_node("Hud").shown_text().prompt).is_equal("Wind")
	assert_str(_player.character).is_equal("bramble")
	assert_dict(SaveGame.data.gear.tiers).is_empty()
	assert_float(_player.walk_speed).is_equal(_player.sprite.walk_speed())
	assert_float(_wide.lane.x).is_greater(_narrow.lane.y)
	var start := _player.global_position
	var finish := _wide.current.lane_rect().end.x + 12.0
	var seconds := (finish - start.x) / _player.walk_speed
	assert_float(seconds).is_less(_wide.dry_time - _wide.tell_time)
	Input.action_press("interact")
	await _ticks(2)
	Input.action_release("interact")
	assert_bool(_wide.wheel.usable()).is_false()
	await _ticks(ceili(_wide.wind_time * Engine.physics_ticks_per_second))
	assert_bool(_wide.dry()).is_true()
	assert_object(_player.focus).is_null()
	assert_str(_lab.get_node("Hud").shown_text().prompt).is_empty()
	Input.action_press("move_right")
	await _ticks(ceili(seconds * Engine.physics_ticks_per_second) + 2)
	Input.action_release("move_right")
	assert_float(_player.global_position.x).is_greater_equal(finish)
	assert_float(_player.global_position.y).is_equal(start.y)
	assert_int(_player.roll_charges).is_equal(Player.ROLL_CHARGES)
	assert_float(_wide.left).is_greater(_wide.tell_time)
	print("Sluice walk %.1f texels at %.2f/s, %.2f s dry left" % [
		_player.global_position.x - start.x, _player.walk_speed, _wide.left])

func test_an_arrow_and_an_enemy_shot_cross_in_both_states() -> void:
	var lane := _wide.current.lane_rect()
	for dry in [false, true]:
		if dry:
			_drain(_wide)
		assert_bool(_wide.dry()).is_equal(dry)
		var arrow := Arrow.new()
		_lab.add_child(arrow)
		arrow.setup(lane.position + Vector2(-24, 90), 20.0, Vector2.RIGHT, _player)
		var shot := SliceEnemyShot.new()
		_lab.add_child(shot)
		shot.global_position = lane.end + Vector2(24, -90)
		shot.direction = Vector2.LEFT
		await _ticks(36)
		assert_bool(is_instance_valid(arrow)).is_true()
		assert_float(arrow.global_position.x).is_greater(lane.end.x)
		await _ticks(24)
		assert_bool(is_instance_valid(shot) and not shot.finished).is_true()
		assert_float(shot.global_position.x).is_less(lane.position.x)

func test_a_creature_stops_on_the_same_water_and_crosses_when_dry() -> void:
	var lane := _wide.current.lane_rect()
	var enemy := _rusher(lane.position + Vector2(-36, 120))
	await _ticks(2)
	var hit := enemy.move_and_collide(Vector2.RIGHT * 90.0)
	assert_object(hit).is_not_null()
	assert_object(hit.get_collider()).is_same(_wide.solid)
	assert_float(enemy.global_position.x).is_less(lane.position.x)
	_drain(_wide)
	await _ticks(1)
	assert_object(enemy.move_and_collide(Vector2.RIGHT * (lane.size.x + 42.0))).is_null()
	assert_float(enemy.global_position.x).is_greater(lane.end.x)

func test_return_pushes_opposite_ways_and_waits_for_the_last_body_without_damage() -> void:
	var lane := _wide.current.lane_rect()
	_drain(_wide)
	_player.global_position = lane.get_center() - Vector2(6, 0)
	var enemy := _rusher(lane.get_center() + Vector2(39, 36))
	# These feet are already outside, but the body still clips the rim.
	var edge := _rusher(lane.position + Vector2(-3, 78))
	var hp := _player.hp
	var enemy_hp := enemy.hp
	await _ticks(2)
	var before := _player.global_position
	_wide.step(_wide.left - 0.001)
	assert_vector(_player.global_position).is_equal(before)
	var dt := 1.0 / Engine.physics_ticks_per_second
	_wide.step(dt)
	assert_bool(_wide.dry()).is_false()
	assert_float(before.x - _player.global_position.x).is_equal_approx(450.0 * dt, 0.01)
	assert_bool(_wide.wheel.usable()).is_false()
	for i in 30:
		if _wide.solid.collision_layer != 0:
			break
		await _ticks(1)
	assert_int(_wide.solid.collision_layer).is_equal(17)
	assert_float(_player.global_position.x + 9.0).is_less_equal(lane.position.x)
	assert_float(enemy.global_position.x - 12.0).is_greater_equal(lane.end.x)
	assert_float(edge.global_position.x + 12.0).is_less_equal(lane.position.x)
	assert_int(_player.hp).is_equal(hp)
	assert_int(enemy.hp).is_equal(enemy_hp)
	assert_bool(_player.is_invulnerable()).is_false()
	assert_bool(_wide.wheel.usable()).is_false()

func test_a_longer_hold_can_be_knocked_open_early_across_a_horizontal_lane() -> void:
	var s := _narrow
	s.dry_time = 20.0
	s.wind_time = 0.6
	s.tell_time = 2.0
	s.stiff_time = 1.5
	_drain(s)
	s.step(13.0)
	assert_bool(s.dry()).is_true()
	assert_float(s.current.tell_progress()).is_equal(0.0)
	var lane := s.current.lane_rect()
	_player.global_position = lane.get_center() + Vector2.DOWN * 6.0
	await _ticks(1)
	s.reopen()
	assert_bool(s.dry()).is_false()
	assert_int(s.solid.collision_layer).is_equal(0)
	await _ticks(9)
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_float(_player.global_position.y - Draught.PLAYER_UP - 9.0).is_greater_equal(lane.end.y)
	s.reopen()
	assert_bool(s.wheel.usable()).is_false()
	s.step(1.5)
	assert_bool(s.wheel.usable()).is_true()

func test_reduced_motion_keeps_the_tell_from_the_head_and_stops_drift() -> void:
	for still in [false, true]:
		SaveGame.data.settings.reduced_motion = still
		for s: Sluice in [_wide, _narrow]:
			var clock := s.current.clock
			s.step(0.25)
			assert_bool(s.current.clock == clock).is_equal(still)
			_drain(s)
			s.step(8.0)
			assert_bool(s.water_rect().has_area()).is_false()
			for fourth: int in [1, 2, 3]:
				s.step(1.0)
				var fraction := fourth / 4.0
				assert_float(s.current.tell_progress()).is_equal_approx(fraction, 0.001)
				var front := s.water_rect()
				if s == _wide:
					assert_vector(front.position).is_equal(Vector2.ZERO)
					assert_vector(front.size).is_equal(Vector2(s.lane.x, s.lane.y * fraction))
				else:
					assert_vector(front.end).is_equal(s.lane)
					assert_vector(front.size).is_equal(Vector2(s.lane.x * fraction, s.lane.y))
				assert_int(s.solid.collision_layer).is_equal(0)
			s.step(1.0)
			s.step(3.0)

func test_inactive_flume_stops_and_checks_for_occupants_on_return() -> void:
	var s := _wide
	_drain(s)
	s.step(10.0)
	var clock := s.current.clock
	s.hide()
	await _ticks(4)
	assert_float(s.current.clock).is_equal(clock)
	assert_float(s.left).is_equal(2.0)
	s.show()
	s.reopen()
	await _ticks(3)
	assert_int(s.solid.collision_layer).is_equal(17)
	s.process_mode = Node.PROCESS_MODE_DISABLED
	var left := s.left
	clock = s.current.clock
	_player.global_position = s.current.lane_rect().get_center()
	var before := _player.global_position
	await _ticks(6)
	assert_float(s.current.clock).is_equal(clock)
	assert_float(s.left).is_equal(left)
	assert_vector(_player.global_position).is_equal(before)
	assert_bool(s.wheel.usable()).is_false()
	s.process_mode = Node.PROCESS_MODE_INHERIT
	await _ticks(1)
	assert_int(s.solid.collision_layer).is_equal(0)
	await _ticks(20)
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_bool(s.current.in_lane(_player.global_position)).is_false()

func test_a_blocked_bank_never_closes_the_solid_on_a_body() -> void:
	var s := _wide
	var events := _watch_water(s)
	var lane := s.current.lane_rect()
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 60)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(lane.position.x - 12, lane.get_center().y)
	_lab.add_child(wall)
	_drain(s)
	_player.global_position = lane.get_center() - Vector2(48, 0)
	await _ticks(2)
	s.reopen()
	await _ticks(20)
	assert_int(s.solid.collision_layer).is_equal(0)
	assert_bool(s.dry()).is_false()
	assert_bool(s.passable()).is_true()
	assert_bool(s.water_rect().has_area()).is_false()
	assert_bool(s.current.visible).is_false()
	assert_array(events).is_equal(["dry"])
	assert_float(_player.global_position.x).is_between(lane.position.x + 9.0, lane.position.x + 10.0)
	assert_bool(s.wheel.usable()).is_false()
	wall.queue_free()
	await _ticks(10)
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_bool(s.passable()).is_false()
	assert_bool(s.current.visible).is_true()
	assert_array(events).is_equal(["dry", "full"])
	assert_float(_player.global_position.x + 9.0).is_less_equal(lane.position.x)
	assert_int(_player.hp).is_equal(_player.max_hp)

func test_the_last_dry_seconds_do_not_count_as_seconds_of_push() -> void:
	var s := _wide
	_drain(s)
	var lane := s.current.lane_rect()
	_player.global_position = lane.get_center() + Vector2(12, 0)
	await _ticks(2)
	s.step(s.left)
	await _ticks(20)
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_float(_player.global_position.x).is_between(lane.end.x + 9.0, lane.end.x + 18.0)

func test_return_catches_a_roll_and_holds_the_nearer_bank() -> void:
	var s := _wide
	_drain(s)
	var lane := s.current.lane_rect()
	_player.global_position = lane.get_center() - Vector2(12, 0)
	await _ticks(1)
	assert_bool(_player.start_roll(Vector2.RIGHT)).is_true()
	s.reopen()
	for i in 45:
		await _ticks(1)
		if s.solid.collision_layer != 0:
			assert_float(_player.global_position.x + 9.0).is_less_equal(lane.position.x)
	assert_int(s.solid.collision_layer).is_equal(17)
	assert_int(_player.hp).is_equal(_player.max_hp)

func test_knocking_the_wheel_open_mid_wind_never_dries_or_locks_the_flume() -> void:
	var s := _wide
	s.wheel.interact()
	s.step(0.6)
	s.reopen()
	s.step(0.1)
	assert_bool(s.wheel.usable()).is_false()
	assert_bool(s.dry()).is_false()
	assert_int(s.solid.collision_layer).is_equal(17)
	s.step(s.stiff_time)
	assert_bool(s.wheel.usable()).is_true()
	assert_int(s.solid.collision_layer).is_equal(17)
