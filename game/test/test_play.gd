extends GdUnitTestSuite
## Plays the main scene through its real input map: walk to the sign, read it with E through the
## dialogue box, and the quest starts. Uses GdUnit's scene runner (simulated keys, real frames).

const PlayDriver := preload("res://tools/play_driver.gd")
const WalkGrid := preload("res://tools/walk_grid.gd")
const SAVE := "user://test_play_save.json"

func before_test() -> void:
	SaveGame.reset()
	SaveGame.path = SAVE

func after_test() -> void:
	SaveGame.path = SaveGame.DEFAULT_PATH
	# the scene runner frees main.tscn and its zone, but Zones.current kept pointing at it: a suite run after
	# this one that saves and restores Zones.current (test_save's cards) then assigned a freed object. GdUnit's
	# suite order follows the folder listing, and adding a suite (test_camera_framing, 17 Nov) put test_save
	# after this one.
	Zones.current = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

## Frames run unthrottled in headless tests, so wait on physics ticks, not process frames.
func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _press(runner: GdUnitSceneRunner, key: Key) -> void:
	runner.simulate_key_pressed(key)
	await _ticks(3)

func test_fight_rechecks_a_vacated_tub_cell_but_not_through_a_wall() -> void:
	var room: Node2D = auto_free(Node2D.new())
	add_child(room)
	var tub := CoalTub.new()
	tub.rail = PackedVector2Array([Vector2(66, 84), Vector2(168, 84)])
	tub.running = false
	room.add_child(tub)
	var wall := StaticBody2D.new()
	wall.position = Vector2(240, 84)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 192)
	shape.shape = rect
	wall.add_child(shape)
	room.add_child(wall)
	var foe := Node2D.new()
	room.add_child(foe)
	var sealed := Node2D.new()
	sealed.position = Vector2(300, 72)
	room.add_child(sealed)
	await _ticks(2)
	var grid := WalkGrid.new(room.get_world_2d(), Rect2(0, 0, 336, 168))
	var player := Vector2(120, 132)
	var ground := grid.reachable(player)
	foe.position = tub.box().get_center()
	var cell := WalkGrid.cell_of(foe.position)
	assert_bool(ground.has(cell)).is_false()
	assert_bool(grid.is_free(cell)).is_false()
	tub.position = tub.rail[1]
	await _ticks(2)
	var targets := PlayDriver._fight_targets(grid, ground, player, [foe, sealed], true)
	assert_bool(grid.is_free(cell)).is_true()
	assert_bool(ground.has(cell)).is_true()
	assert_array(targets).is_equal([foe])
	assert_bool(grid.is_free(WalkGrid.cell_of(sealed.position))).is_true()
	assert_array(PlayDriver._fight_targets(grid, ground, player, [sealed], true)).is_empty()

func test_foreman_pilot_clears_the_locked_lane_and_holds_until_it_sticks() -> void:
	var engine: ForemanEngine = auto_free(ForemanEngine.new())
	engine.arena = Rect2(144, 288, 672, 336)
	for y: float in [396.0, 507.0, 618.0]:
		engine.lanes.append(PackedVector2Array([Vector2(192, y), Vector2(768, y)]))
	add_child(engine)
	engine.set_physics_process(false)
	for i in engine.lane_count():
		engine.lane = i
		engine.position = Vector2(504, engine.lane_end(i, 0).y)
		var at := engine.position - Vector2(0, 45)
		engine.state = "tell"
		assert_bool(engine.meets(at)).is_true()
		var step := PlayDriver._engine_step(at, engine)
		assert_bool(step != Vector2.ZERO).is_true()
		engine.state = "roll"
		assert_vector(PlayDriver._engine_step(at, engine)).is_equal(step)
		var clear := at + step * 84.0
		assert_bool(engine.arena_global().has_point(clear)).is_true()
		assert_bool(engine.meets(clear)).is_false()
		assert_int(engine.nearest_lane(clear)).is_not_equal(i)
		assert_vector(PlayDriver._engine_step(clear, engine)).is_equal(Vector2.ZERO)
		engine.state = "stuck"
		assert_vector(PlayDriver._engine_step(at, engine)).is_equal(Vector2.ZERO)

func test_read_the_sign_with_e() -> void:
	var runner := scene_runner("res://main.tscn")
	await _ticks(5)
	var player := runner.find_child("Player") as Player
	assert_object(player).is_not_null()
	player.use_mouse_aim = false
	player.global_position = Vector2(372, 1125)  # just south of the stone sign
	await _ticks(5)
	assert_object(player.focus).is_not_null()
	await _press(runner, KEY_E)
	var box := runner.find_child("DialogueBox") as Control
	assert_bool(box.visible).is_true()
	assert_bool(Dialogue.busy).is_true()
	for i in 6:  # finish and advance each line, then close
		if box.visible:
			await _press(runner, KEY_E)
	assert_bool(box.visible).is_false()
	await _ticks(20)
	assert_bool(Dialogue.busy).is_false()
	assert_str(Quests.state("woodland_stones")).is_equal("active")
	assert_bool(FileAccess.file_exists(SAVE)).is_true()  # the quest start autosaved

func test_space_rolls() -> void:
	var runner := scene_runner("res://main.tscn")
	await _ticks(5)
	var player := runner.find_child("Player") as Player
	player.use_mouse_aim = false
	runner.simulate_key_pressed(KEY_SPACE)
	await _ticks(2)
	assert_bool(player.is_rolling()).is_true()
	assert_int(player.roll_charges).is_equal(Player.ROLL_CHARGES - 1)
