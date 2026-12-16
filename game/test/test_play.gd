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

## Let GdUnit deliver the driver's keys headless, without running a route or quitting the game.
class FightInput extends PlayDriver:
	var runner: GdUnitSceneRunner

	func key(code: int, down: bool) -> void:
		if down:
			runner.simulate_key_press(code)
		else:
			runner.simulate_key_release(code)

	func _ready() -> void:
		set_process(false)

## Observe the keys the door guard actually sends, rather than its unrounded aim vector.
class DoorInput extends PlayDriver:
	var keys := {}

	func _ready() -> void:
		set_process(false)

	func key(code: int, down: bool) -> void:
		keys[code] = down

	func movement() -> Vector2:
		return Vector2(int(keys.get(KEY_D, false)) - int(keys.get(KEY_A, false)),
			int(keys.get(KEY_S, false)) - int(keys.get(KEY_W, false))).normalized()

func test_door_guard_checks_the_keyboard_dodge_that_can_reach_the_trigger() -> void:
	var room: Zone = auto_free(Zone.new())
	room.bounds = Rect2(0, 0, 1800, 1600)
	var actors := Node2D.new()
	actors.name = "Actors"
	room.add_child(actors)
	add_child(room)
	Zones.current = room
	# The authored woodland ToCrossroads trigger, including its actual transform.
	var door := Door.new()
	door.position = Vector2(951, 1356)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 72)
	shape.shape = rect
	door.add_child(shape)
	room.add_child(door)
	var driver: DoorInput = auto_free(DoorInput.new())
	add_child(driver)
	driver._grid_zone = room
	driver._grid = WalkGrid.new(room.get_world_2d(), room.bounds)
	await _ticks(2)
	var at := Vector2(850, 1280)
	var request := Vector2(0.425, 1)
	var reach := PlayDriver.DODGE_REACH
	var guarded := driver._door_rects()
	assert_int(guarded.size()).is_equal(1)
	# The continuous ray misses even the margin; the same keys cut diagonally into the real trigger.
	assert_bool(driver._door_on_way(at, request, reach, guarded)).is_false()
	driver.hold(request)
	var raw: Array[Rect2] = [shape.global_transform * rect.get_rect()]
	assert_bool(driver._door_on_way(at, driver.movement(), reach, raw)).is_true()
	driver.hold(driver._door_safe(at, request, reach))
	assert_bool(driver._door_on_way(at, driver.movement(), reach, guarded)).is_false()
	assert_bool(driver.movement() != Vector2.ZERO).is_true()
	# A clear direction still uses the same keys, and goto's exact-axis threshold is unchanged.
	driver.hold(driver._door_safe(at, Vector2.LEFT, reach))
	assert_vector(driver.movement()).is_equal(Vector2.LEFT)
	driver.hold(Vector2(1, 3), true)
	assert_vector(driver.movement()).is_equal(Vector2.DOWN)
	driver.hold(Vector2.ZERO)
	assert_vector(driver.movement()).is_equal(Vector2.ZERO)

## Headless Godot has no mouse position. Send the same aim ray on the right stick.
class FangInput extends FightInput:
	func aim_at(world: Vector2) -> void:
		stick((player().global_position + Vector2(0, -8 * Player.DENSITY)).direction_to(world))

	func stick(dir: Vector2) -> void:
		for axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			var motion := InputEventJoypadMotion.new()
			motion.axis = axis
			motion.axis_value = dir.x if axis == JOY_AXIS_RIGHT_X else dir.y
			Input.parse_input_event(motion)

## Headless has no mouse. Observe the real world-to-screen projection at the event boundary;
## this does not substitute the player's aim or claim a displayed mouse playthrough.
class RouteInput extends PlayDriver:
	var motions: Array[Vector2] = []
	var clicks: Array[Vector2] = []

	func _ready() -> void:
		set_process(false)

	func out(_s: String) -> void:
		pass

	func _move_mouse(screen: Vector2) -> void:
		motions.append(screen)

	func click() -> void:
		clicks.append(motions.back())

class StationInput extends RouteInput:
	var foes: Array = []
	var dodges: Array[Vector2] = []

	func enemies() -> Array:
		return foes

	func key(code: int, down: bool) -> void:
		if code == KEY_SPACE and down:
			dodges.append(player().global_position)
		super.key(code, down)

## The same station walk, new wave, dodge and two shots on both drivers.
## Change the fixture on input edges so rendering speed cannot change the trace.
class RaidInput extends RouteInput:
	var pursuer: RaidCreature
	var batter: RaidCreature
	var foes: Array = []
	var inputs: Array[String] = []
	var targets: Array[String] = []

	func enemies() -> Array:
		return foes

	func key(code: int, down: bool) -> void:
		inputs.append(OS.get_keycode_string(code) + ("+" if down else "-"))
		if inputs.size() == 1:
			foes = [pursuer, batter]
		if code == KEY_SPACE and not down:
			pursuer.state = "approach"

	func _defend_target(p: Player, es: Array, guard: Vector2) -> Node2D:
		var target := super._defend_target(p, es, guard)
		if target != null:
			targets.append(target.name)
		return target

	func click() -> void:
		for foe: RaidCreature in foes:
			if motions.back().is_equal_approx(foe.global_position + Vector2(0, -24)):
				inputs.append("shoot " + foe.name)
				foes.erase(foe)
				break
		if foes.is_empty():
			SaveGame.data.raid.state = "won"

## Feed fight() a distant creature, then one in range, then a locked windup.
## Observe the actual key edges without needing a displayed mouse.
class CampInput extends RouteInput:
	var foe: SliceEnemy
	var inputs: Array[String] = []

	func enemies() -> Array:
		return [] if foe == null else [foe]

	func key(code: int, down: bool) -> void:
		inputs.append(OS.get_keycode_string(code) + ("+" if down else "-"))
		if code == KEY_A and down:
			foe.position = player().global_position - Vector2(100, 0)
		if code == KEY_SPACE and down:
			foe = null

	func click() -> void:
		inputs.append("shoot")
		foe.state = "windup"
		foe.facing = Vector2(-0.425, 1).normalized()
		foe.position = player().global_position - foe.facing * 60.0

## Stop after one real walker call, so the old immediate-cancel bug cannot spin in defend.
class GuardInput extends StationInput:
	var stopped_immediately := false
	var walk_frames := 0
	var walked := 0.0
	var destination := Vector2.INF

	func goto(target: Vector2, tol: float, until_zone := "", stop_when := Callable()) -> String:
		destination = target
		stopped_immediately = stop_when.call()
		var frames := Engine.get_physics_frames()
		var from := player().global_position
		var result := await super.goto(target, tol, until_zone, stop_when)
		walk_frames = Engine.get_physics_frames() - frames
		walked = from.distance_to(player().global_position)
		SaveGame.data.raid.state = "lost"
		return result

class QuietRaidNight extends RaidNight:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

func _route_input_room() -> Dictionary:
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = Vector2i(960, 540)
	add_child(viewport)
	var room := Zone.new()
	room.bounds = Rect2(0, 0, 960, 540)
	var actors := Node2D.new()
	actors.name = "Actors"
	room.add_child(actors)
	viewport.add_child(room)
	Zones.current = room
	var p := load("res://actors/player.tscn").instantiate() as Player
	p.position = Vector2(100, 100)
	actors.add_child(p)
	p.set_physics_process(false)
	var driver: RouteInput = auto_free(RouteInput.new())
	add_child(driver)
	return {"viewport": viewport, "room": room, "player": p, "driver": driver}

func test_light_expect_uses_the_players_feet_and_actual_brazier_state() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	var p: Player = f.player
	var pool := LightPool.new()
	pool.name = "Daylight"
	pool.position = p.position
	pool.radius = 6.0
	f.room.add_child(pool)
	assert_bool(Dark.lit(get_tree(), p.global_position + Vector2(0, -8 * Player.DENSITY))).is_false()
	assert_str(driver.expect(["expect", "lit", "yes"])).is_empty()
	assert_str(driver.expect(["expect", "lit", "no"])).is_not_empty()
	p.position += Vector2(24, 0)
	assert_str(driver.expect(["expect", "lit", "no"])).is_empty()
	assert_str(driver.expect(["expect", "lit", "yes"])).is_not_empty()
	var bowl := Brazier.new()
	bowl.name = "Bowl"
	bowl.position = p.position
	f.room.add_child(bowl)
	bowl.set_physics_process(false)
	assert_str(driver.expect(["expect", "burning", "Bowl", "no"])).is_empty()
	bowl.kindle()
	assert_str(driver.expect(["expect", "burning", "Bowl", "yes"])).is_not_empty()
	assert_str(driver.expect(["expect", "burning", "Bowl", "no"])).is_empty()
	bowl.step(Brazier.KINDLE)
	assert_str(driver.expect(["expect", "burning", "Bowl", "yes"])).is_empty()
	assert_str(driver.expect(["expect", "burning", "Bowl", "no"])).is_not_empty()
	assert_str(driver.expect(["expect", "lit", "yes"])).is_empty()
	bowl.douse(Brazier.COLD)
	assert_str(driver.expect(["expect", "burning", "Bowl", "no"])).is_empty()
	assert_str(driver.expect(["expect", "lit", "no"])).is_empty()

func test_light_expect_rejects_invalid_arguments_and_negative_missing_or_wrong_nodes() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	var wrong := LightPool.new()   # it has burning(), but is not a Brazier
	wrong.name = "Wrong"
	f.room.add_child(wrong)
	for args: PackedStringArray in [
		["expect"], ["expect", "lit"], ["expect", "lit", "false"], ["expect", "lit", "YES"], ["expect", "lit", "no", "extra"],
		["expect", "burning"], ["expect", "burning", "Wrong"], ["expect", "burning", "Wrong", "false"],
		["expect", "burning", "Wrong", "no", "extra"], ["expect", "burning", "/root", "no"],
		["expect", "burning", "Wrong:state", "no"], ["expect", "burning", "Missing", "yes"],
		["expect", "burning", "Missing", "no"], ["expect", "burning", "Wrong", "yes"], ["expect", "burning", "Wrong", "no"]]:
		assert_str(driver.expect(args)).is_not_empty()
	f.player.remove_from_group("player")
	assert_str(driver.expect(["expect", "lit", "no"])).is_not_empty()
	assert_str(driver.expect(["expect", "lit", "yes"])).is_not_empty()
	Zones.current = null
	assert_str(driver.expect(["expect", "burning", "Missing", "no"])).is_not_empty()

## Feed the dispatcher just one render callback per six physics ticks (10 FPS).
## Keep the real click duration and observe Space at key-down, before the tap ends.
class TimedInput extends PlayDriver:
	var clicked := -1
	var pressed := -1
	var released := -1

	func _ready() -> void:
		set_process(false)

	func out(_s: String) -> void:
		pass

	func _move_mouse(_screen: Vector2) -> void:
		pass

	func click() -> void:
		clicked = Engine.get_physics_frames()
		await super.click()

	func key(code: int, down: bool) -> void:
		if code == KEY_SPACE:
			if down:
				pressed = Engine.get_physics_frames()
			else:
				released = Engine.get_physics_frames()

	func _finish(_ok: bool, _why: String) -> void:
		_done = true

func test_aimed_click_wait_and_roll_keep_physics_time_on_slow_frames() -> void:
	var room := _route_input_room()
	var tell := Node2D.new()
	tell.name = "Tell"
	room.room.add_child(tell)
	var driver: TimedInput = auto_free(TimedInput.new())
	add_child(driver)
	assert_str(await driver.run("aim 230 120")).is_empty()
	driver._lines = PackedStringArray(["waitfor 8 shown Tell yes", "click", "wait 0.45", "roll"])
	var start := Engine.get_physics_frames()
	for i in 14:
		driver._process(0.1)
		await _ticks(6)
		if driver._done:
			break
	assert_bool(driver._done).is_true()
	# One tick per line change, one for mouse motion, then 60 ms down and up, 100 ms settle, 450 ms wait.
	assert_int(driver.clicked - start).is_equal(2)
	assert_int(driver.pressed - driver.clicked).is_equal(4 + 4 + 6 + 27 + 2)
	assert_int(driver.released - driver.pressed).is_equal(5)

## Aimed commands can fit a whole Space tap between draws. The player must
## read it before the route turns to face the pursuer on the next line.
func test_aimed_roll_spends_a_charge_before_the_route_turns() -> void:
	var f := _route_input_room()
	var p: Player = f.player
	var driver: RouteInput = f.driver
	p.set_physics_process(true)
	assert_str(await driver.run("aim 180 220")).is_empty()
	await get_tree().process_frame
	await get_tree().physics_frame
	assert_str(await driver.run("roll")).is_empty()
	assert_bool(p.is_rolling()).is_true()
	assert_int(p.roll_charges).is_equal(p.max_rolls - 1)
	assert_bool(Input.is_key_pressed(KEY_SPACE)).is_false()
	await get_tree().process_frame

func test_route_aim_holds_its_world_point_during_busy_frames_and_before_each_click() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	var viewport: SubViewport = f.viewport
	var target := Vector2(230, 120)
	assert_str(await driver.run("aim 230 120")).is_empty()
	assert_vector(driver.motions.back()).is_equal(target)
	# Camera movement changes this same viewport canvas transform under a stationary pointer.
	viewport.canvas_transform = Transform2D(0.0, Vector2(-42, 18))
	driver._busy = true
	driver._process(0.016)
	assert_vector(driver.motions.back()).is_equal(viewport.canvas_transform * target)
	viewport.canvas_transform = Transform2D(0.0, Vector2(-66, 21))
	assert_str(await driver.run("click")).is_empty()
	assert_vector(driver.clicks.back()).is_equal(viewport.canvas_transform * target)
	viewport.canvas_transform = Transform2D(0.0, Vector2(-84, 24))
	assert_str(await driver.run("click")).is_empty()
	assert_vector(driver.clicks.back()).is_equal(viewport.canvas_transform * target)

func test_route_aim_relinquishes_combat_hud_and_ui_targets() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	f.player.position = Vector2(60, 124)
	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_to_group("hud")
	f.viewport.add_child(hud)
	var button := Button.new()
	button.position = Vector2(200, 100)
	button.size = Vector2(60, 40)
	hud.add_child(button)
	assert_str(await driver.run("aim 230 120")).is_empty()
	assert_bool(driver._aim_for_fight(Vector2(230, 120))).is_true()
	assert_vector(driver._route_aim).is_equal(Vector2.INF)
	assert_bool(button.get_global_rect().grow(1).has_point(driver.motions.back())).is_false()
	var fight_point: Vector2 = driver.motions.back()
	driver._busy = true
	driver._process(0.016)
	assert_vector(driver.motions.back()).is_equal(fight_point)
	assert_str(await driver.run("aim 230 120")).is_empty()
	assert_str(await driver.press_button("__missing_pilot_light_button__")).is_not_empty()
	assert_vector(driver._route_aim).is_equal(Vector2.INF)
	assert_str(await driver.run("aim 230 120")).is_empty()
	assert_str(await driver.run("pad invalid")).is_not_empty()
	assert_vector(driver._route_aim).is_equal(Vector2.INF)

func test_route_aim_drops_old_scene_player_and_paused_targets() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	for mode in ["zone", "player", "dialogue", "pause", "defeat"]:
		assert_str(await driver.run("aim 230 120")).is_empty()
		var count := driver.motions.size()
		match mode:
			"zone": Zones.current = null
			"player": f.player.remove_from_group("player")
			"dialogue": Dialogue.busy = true
			"pause": get_tree().paused = true
			"defeat": f.player.state = &"defeat"
		driver._refresh_route_aim()
		get_tree().paused = false
		Dialogue.busy = false
		f.player.state = &"idle"
		if not f.player.is_in_group("player"):
			f.player.add_to_group("player")
		Zones.current = f.room
		assert_int(driver.motions.size()).is_equal(count)
		assert_vector(driver._route_aim).is_equal(Vector2.INF)

func test_explicit_aim_while_paused_moves_once_before_a_world_click() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	var viewport: SubViewport = f.viewport
	viewport.canvas_transform = Transform2D(0.0, Vector2(-42, 18))
	# A menu button left the pointer here. The next explicit aim is on the dimmed world.
	driver.motions.append(Vector2(230, 120))
	get_tree().paused = true
	var problem := await driver.run("aim 150 600")
	var count := driver.motions.size()
	var at: Vector2 = driver.motions.back()
	driver._busy = true
	driver._process(0.016)
	var click_problem := await driver.run("click")
	get_tree().paused = false
	assert_str(problem).is_empty()
	assert_str(click_problem).is_empty()
	assert_int(count).is_equal(2)
	assert_vector(at).is_equal(viewport.canvas_transform * Vector2(150, 600))
	assert_vector(driver.clicks.back()).is_equal(at)
	assert_int(driver.motions.size()).is_equal(count)
	assert_vector(driver._route_aim).is_equal(Vector2.INF)

## Main checks the continuous dodge against the door margin before choosing
## keys. Rounding first sends this camp fight south-east instead of south.
func test_ordinary_camp_closes_shoots_and_dodges_as_on_main() -> void:
	var f := _route_input_room()
	var driver: CampInput = auto_free(CampInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(500, 220)
	driver.foe = auto_free(SliceEnemy.new())
	driver.foe.position = Vector2(100, 220)
	driver.foe.state = "approach"
	var door := Door.new()
	door.position = p.position + Vector2(155, 60)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 72)
	shape.shape = rect
	door.add_child(shape)
	f.room.add_child(door)
	assert_bool(Raids.running()).is_false()
	assert_str(await driver.fight(3.0)).is_empty()
	assert_array(driver.inputs).is_equal(["A+", "A-", "shoot", "S+", "Space+", "Space-", "S-"])
	assert_int(driver._door_turns).is_equal(1)

func test_raid_station_inputs_and_target_order_match_the_original_defender() -> void:
	var f := _route_input_room()
	var driver: RaidInput = auto_free(RaidInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(600, 320)
	var lamp := RaidLantern.new()
	lamp.position = Vector2(420, 220)
	lamp.dark = true
	f.room.add_child(lamp)
	driver.pursuer = auto_free(RaidCreature.new())
	driver.pursuer.name = "pursuer"
	driver.pursuer.position = Vector2(600, 255)
	driver.pursuer.facing = Vector2.DOWN
	driver.pursuer.state = "windup"
	driver.batter = auto_free(RaidCreature.new())
	driver.batter.name = "batter"
	driver.batter.position = Vector2(428, 234)
	driver.batter.state = "attack"
	driver.batter.blocker = lamp
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	var post := Vector2(420, 320)
	assert_str(await driver.defend(3.0, post, post)).is_empty()
	assert_array(driver.targets).is_equal(["batter", "batter", "pursuer"])
	assert_array(driver.inputs).is_equal(["A+", "A-", "A+", "Space+", "Space-", "A-", "shoot batter", "shoot pursuer"])

func test_defender_reacts_to_a_new_threat_during_a_station_return() -> void:
	var f := _route_input_room()
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.set_physics_process(true)
	var foe: SliceEnemy = auto_free(SliceEnemy.new())
	foe.state = "windup"
	foe.facing = Vector2.LEFT
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		foe.position = p.global_position + Vector2(80, 0)
		driver.foes = [foe])
	get_tree().create_timer(0.65).timeout.connect(func() -> void: SaveGame.data.raid.state = "lost")
	var started := Time.get_ticks_msec()
	assert_str(await driver.defend(2.0, Vector2(600, 100))).is_empty()
	assert_int(driver.dodges.size()).is_greater(0)
	assert_int(Time.get_ticks_msec() - started).is_less(1500)
	assert_float(p.position.x).is_less(570.0)
	assert_bool(driver._held.get(KEY_D, false)).is_false()

func test_defender_stops_a_station_return_when_the_player_goes_down() -> void:
	var f := _route_input_room()
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.set_physics_process(true)
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		p.state = &"defeat"
		SaveGame.data.raid.state = "lost")
	var started := Time.get_ticks_msec()
	assert_str(await driver.defend(2.0, Vector2(600, 100))).is_empty()
	assert_int(Time.get_ticks_msec() - started).is_less(1500)
	assert_float(p.position.x).is_less(570.0)
	assert_bool(driver._held.get(KEY_D, false)).is_false()

func test_defender_station_walk_keeps_the_outer_guard_with_two_leash_targets() -> void:
	var f := _route_input_room()
	f.room.bounds = Rect2(0, 0, 960, 720)
	var driver: GuardInput = auto_free(GuardInput.new())
	add_child(driver)
	var p: Player = f.player
	p.set_physics_process(true)
	var night: QuietRaidNight = QuietRaidNight.new()
	night.name = "RaidNight"
	f.room.add_child(night)
	night.barricades.append(auto_free(RaidBarricade.new()))
	var a: SliceEnemy = auto_free(SliceEnemy.new())
	var b: SliceEnemy = auto_free(SliceEnemy.new())
	a.position = Vector2(300, 500)
	b.position = Vector2(100, 380)
	a.state = "leash"
	b.state = "leash"
	driver.foes = [a, b]
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.2).timeout.connect(func() -> void: SaveGame.data.raid.state = "lost")
	assert_str(await driver.defend(2.0, Vector2(600, 100), Vector2(100, 600))).is_empty()
	assert_vector(driver.destination).is_equal(Vector2(100, 600))
	assert_bool(driver.stopped_immediately).is_false()
	assert_int(driver.walk_frames).is_greater(0)
	assert_float(driver.walked).is_greater(0.0)
	assert_bool(driver._held.get(KEY_S, false)).is_false()

## The last raiders enter bow range on the far side of the lantern. From there the
## post can cover them. Finish the walk round to the station overlooking the lane.
func test_defender_reaches_the_lantern_station_past_the_first_possible_shot() -> void:
	var f := _route_input_room()
	var driver: GuardInput = auto_free(GuardInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(600, 430)
	p.set_physics_process(true)
	var raider: SliceEnemy = auto_free(SliceEnemy.new())
	raider.position = Vector2(420, 140)
	raider.state = "leash"
	driver.foes = [raider]
	var fallback := Vector2(420, 430)
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	assert_str(await driver.defend(5.0, Vector2(800, 430), fallback)).is_empty()
	assert_vector(driver.destination).is_equal(fallback)
	assert_float(p.position.distance_to(fallback)).is_less_equal(24.0)
	assert_bool(driver._held.get(KEY_A, false)).is_false()

## At 10 FPS a render wait held the diagonal for six physics ticks. At the
## south-east corner of the bench that put the pilot in a blocked grid cell,
## then straight back on the same side of the bench until the lantern fell.
func test_defender_walks_round_the_bench_to_the_lantern_on_slow_frames() -> void:
	var town: Zone = auto_free(load("res://zones/crossroads/crossroads.tscn").instantiate())
	add_child(town)
	Zones.current = town
	var p := load("res://actors/player.tscn").instantiate() as Player
	town.actors.add_child(p)
	p.position = Vector2(1102.744, 1110.381)
	var driver: RouteInput = auto_free(RouteInput.new())
	add_child(driver)
	await get_tree().process_frame
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	# Reproduce the approach 110 seconds into the raid, including its replan cadence.
	driver._f0 = Engine.get_physics_frames() - 110 * Engine.physics_ticks_per_second
	var station := Vector2(1056, 1190)
	await driver._defend_walk(p, station, 24.0, driver.now() + 3.0, Vector2(1056, 960))
	assert_float(p.position.distance_to(station)).is_less_equal(24.0)
	assert_bool(driver._held.get(KEY_S, false)).is_false()
	assert_bool(driver._held.get(KEY_A, false)).is_false()

class LanternInput extends RouteInput:
	var first_keys := {}

	func hold(dir: Vector2, exact := false) -> void:
		super.hold(dir, exact)
		if first_keys.is_empty() and dir != Vector2.ZERO:
			first_keys = _held.duplicate()

## Wolf Moon retry, after the last hurdle falls. Beside the lantern the
## nearest free grid centre is behind us. North then south on slow frames
## returned to exactly the same spot until the lantern was lost.
func test_defender_rounds_the_lantern_from_the_north_east() -> void:
	var town: Zone = auto_free(load("res://zones/crossroads/crossroads.tscn").instantiate())
	add_child(town)
	Zones.current = town
	var p := load("res://actors/player.tscn").instantiate() as Player
	town.actors.add_child(p)
	p.position = Vector2(1091, 942)
	var driver: LanternInput = auto_free(LanternInput.new())
	add_child(driver)
	await get_tree().process_frame
	SaveGame.data.raid.id = "wolf_moon"
	SaveGame.data.raid.state = "running"
	driver._f0 = Engine.get_physics_frames() - int(142.8 * Engine.physics_ticks_per_second)
	var station := Vector2(1056, 1190)
	assert_bool(driver.grid().is_free(WalkGrid.cell_of(p.position))).is_false()
	await driver._defend_walk(p, station, 24.0, driver.now() + 5.0, Vector2(1056, 960))
	# A variable frame can break the loop by chance. Require the first step
	# to clear the east edge too, without waiting for a sidestep.
	assert_bool(driver.first_keys.get(KEY_D, false)).is_true()
	assert_float(p.position.distance_to(station)).is_less_equal(24.0)
	for key: int in [KEY_W, KEY_A, KEY_S, KEY_D]:
		assert_bool(driver._held.get(key, false)).is_false()

## A raider striking a hurdle damages only that hurdle. Even on the same line
## the archer can keep moving to cover the raider at the lantern.
func test_defender_knows_a_hurdle_blow_cannot_hit_the_archer() -> void:
	var driver: StationInput = auto_free(StationInput.new())
	var p: Player = auto_free(Player.new())
	p.position = Vector2(200, 100)
	var batter: RaidCreature = auto_free(RaidCreature.new())
	batter.position = Vector2(100, 100)
	batter.facing = Vector2.RIGHT
	batter.state = "windup"
	batter.blocker = auto_free(RaidBarricade.new())
	batter.blocker.position = Vector2(130, 100)
	var marcher: RaidCreature = auto_free(RaidCreature.new())
	marcher.state = "leash"
	marcher.position = Vector2(440, 100)
	var guard := Vector2(490, 100)
	driver.foes = [batter, marcher]
	# Outside a raid, main treats the closer windup as a threat.
	assert_object(driver._threat(p)).is_same(batter)
	assert_object(driver._defend_target(p, driver.foes, guard)).is_same(batter)
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	assert_object(driver._threat(p)).is_null()
	assert_object(driver._defend_target(p, driver.foes, guard)).is_same(marcher)
	batter.blocker = null
	assert_object(driver._threat(p)).is_same(batter)
	assert_object(driver._defend_target(p, driver.foes, guard)).is_same(batter)

## Wolf Moon: dodging the elite still matters, but shooting it first lets a
## rusher keep hitting the lantern, even while the archer has all five hearts.
func test_defender_covers_the_lantern_while_dodging_a_pursuer() -> void:
	var f := _route_input_room()
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(520, 442)
	var lamp: RaidLantern = auto_free(RaidLantern.new())
	lamp.position = Vector2(420, 220)
	f.room.add_child(lamp)
	var rusher: RaidCreature = auto_free(RaidCreature.new())
	rusher.position = Vector2(400, 238)
	rusher.blocker = lamp
	var elite: RaidCreature = auto_free(RaidCreature.new())
	elite.role = "elite"
	elite.position = Vector2(520, 385)
	elite.facing = Vector2.DOWN
	elite.state = "windup"
	driver.foes = [elite, rusher]
	assert_object(driver._defend_target(p, driver.foes, lamp.position)).is_same(elite)
	SaveGame.data.raid.id = "wolf_moon"
	SaveGame.data.raid.state = "running"
	for phase: String in ["windup", "attack", "recover"]:
		rusher.state = phase
		assert_object(driver._threat(p)).is_same(elite)
		assert_object(driver._defend_target(p, driver.foes, lamp.position)).is_same(rusher)
	rusher.blocker = null
	assert_object(driver._defend_target(p, driver.foes, lamp.position)).is_same(elite)

## A straight attack from the north used to send the pilot east on every
## dodge, all the way to the forge. Both sides are open here.
func test_defender_dodges_back_towards_the_lantern_station() -> void:
	var f := _route_input_room()
	f.room.add_child(RaidLantern.new())
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(620, 320)
	p.set_physics_process(true)
	var foe: RaidCreature = auto_free(RaidCreature.new())
	foe.position = Vector2(620, 255)
	foe.facing = Vector2.DOWN
	foe.state = "approach"
	driver.foes = [foe]
	SaveGame.data.raid.id = "wolf_moon"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.2).timeout.connect(func() -> void: foe.state = "windup")
	get_tree().create_timer(0.6).timeout.connect(func() -> void: SaveGame.data.raid.state = "lost")
	var fallback := Vector2(420, 320)
	assert_str(await driver.defend(2.0, Vector2(200, 180), fallback)).is_empty()
	assert_int(driver.dodges.size()).is_greater(0)
	assert_float(p.position.distance_to(fallback)).is_less(200.0)
	assert_bool(driver._held.get(KEY_A, false)).is_false()

## First Night, last wave. A rusher comes from the south-west while the
## shield batters the lantern. The station is south, the lantern north.
func _cover_dodge(at: Vector2, from: Vector2) -> Array[String]:
	var town: Zone = auto_free(load("res://zones/crossroads/crossroads.tscn").instantiate())
	add_child(town)
	Zones.current = town
	var p := load("res://actors/player.tscn").instantiate() as Player
	town.actors.add_child(p)
	p.position = at
	p.set_physics_process(false)
	var lamp := RaidLantern.new()
	lamp.position = Vector2(1056, 960)
	town.add_child(lamp)
	var driver: RaidInput = auto_free(RaidInput.new())
	add_child(driver)
	driver.pursuer = auto_free(RaidCreature.new())
	driver.pursuer.name = "pursuer"
	driver.pursuer.position = from
	driver.pursuer.facing = from.direction_to(at)
	driver.pursuer.state = "windup"
	driver.batter = auto_free(RaidCreature.new())
	driver.batter.name = "batter"
	driver.batter.position = Vector2(1008, 978)
	driver.batter.state = "windup"
	driver.batter.blocker = lamp
	driver.foes = [driver.pursuer, driver.batter]
	await _ticks(2)
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	var station := Vector2(1056, 1190)
	assert_str(await driver.defend(3.0, station, station)).is_empty()
	return driver.inputs

func test_defender_dodges_toward_a_battered_lantern_instead_of_away_to_the_station() -> void:
	var inputs := await _cover_dodge(Vector2(1110, 1110), Vector2(1063, 1155))
	assert_array(inputs).is_equal(["A+", "W+", "Space+", "Space-", "A-", "W-", "shoot batter", "shoot pursuer"])

func test_defender_dodges_north_past_the_bench_when_the_diagonal_is_blocked() -> void:
	var inputs := await _cover_dodge(Vector2(1136, 1135), Vector2(1089, 1181))
	assert_array(inputs).is_equal(["W+", "Space+", "Space-", "W-", "shoot batter", "shoot pursuer"])

func test_no_dodge_back_at_a_fallback_without_a_lantern() -> void:
	var f := _route_input_room()
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.position = Vector2(620, 320)
	p.set_physics_process(true)
	var foe: SliceEnemy = auto_free(SliceEnemy.new())
	foe.position = Vector2(620, 255)
	foe.facing = Vector2.DOWN
	foe.state = "windup"
	driver.foes = [foe]
	SaveGame.data.raid.id = "wolf_moon"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.4).timeout.connect(func() -> void: SaveGame.data.raid.state = "lost")
	var station := Vector2(420, 320)
	assert_str(await driver.defend(2.0, station, station)).is_empty()
	assert_int(driver.dodges.size()).is_greater(0)
	assert_float(p.position.x).is_greater(620.0)

## Diggers, from the library to Hale. At 10 FPS a six-tick press moved
## 7.81 texels across a six-texel cell and straight back beside the barrel.
func test_goto_walks_past_the_barrel_on_the_way_to_hale() -> void:
	assert_int(SaveGame.load_save("res://tools/routes/diggers.save.json")).is_equal(OK)
	var town: Zone = auto_free(load("res://zones/crossroads/crossroads.tscn").instantiate())
	add_child(town)
	Zones.current = town
	var p := load("res://actors/player.tscn").instantiate() as Player
	town.actors.add_child(p)
	p.position = Vector2(749, 689)
	var driver: RouteInput = auto_free(RouteInput.new())
	add_child(driver)
	await get_tree().process_frame
	driver._f0 = Engine.get_physics_frames() - int(102.4 * Engine.physics_ticks_per_second)
	assert_str(await driver.run("goto 1530 936 10")).is_empty()
	assert_float(p.position.distance_to(Vector2(1530, 936))).is_less_equal(10.0)
	assert_bool(driver._held.get(KEY_S, false)).is_false()
	assert_bool(driver._held.get(KEY_D, false)).is_false()

func test_goto_walks_past_the_last_grid_point_to_a_reachable_target() -> void:
	var f := _route_input_room()
	var driver: RouteInput = f.driver
	var p: Player = f.player
	# Same grid offset as the ice gallery. The last cell centre (105, 99)
	# is already close, but the requested point is still over six texels away.
	p.position = Vector2(102.25, 100)
	p.set_physics_process(true)
	assert_str(await driver.run("goto 108 98 4")).is_empty()
	assert_str(driver.expect(["expect", "at", "108", "98", "6"])).is_empty()
	assert_float(p.position.distance_to(Vector2(108, 98))).is_less_equal(4.0)
	assert_bool(driver._held.get(KEY_D, false)).is_false()

func test_ordinary_goto_keeps_walking_when_a_night_ends() -> void:
	var f := _route_input_room()
	var driver: StationInput = auto_free(StationInput.new())
	add_child(driver)
	var p: Player = f.player
	p.set_physics_process(true)
	SaveGame.data.raid.id = "first_night"
	SaveGame.data.raid.state = "running"
	get_tree().create_timer(0.15).timeout.connect(func() -> void: SaveGame.data.raid.state = "lost")
	assert_str(await driver.goto(Vector2(200, 100), 12.0)).is_empty()
	assert_float(p.position.distance_to(Vector2(200, 100))).is_less_equal(12.0)
	assert_bool(driver._held.get(KEY_D, false)).is_false()

func test_fang_pilot_steps_clear_of_the_locked_spot_without_walking_into_a_bowl() -> void:
	var room: Zone = auto_free(load("res://zones/the_barrow/the_barrow.tscn").instantiate())
	add_child(room)
	await _ticks(2)
	var fang := room.get_node("Actors/OldFangCamp/OldFang") as OldFang
	var grid := WalkGrid.new(room.get_world_2d(), room.bounds)
	fang.spot = room.get_node("Actors/HallBrazierSw").global_position + Vector2(-42, 0)
	# The shortest way towards the middle would run straight into the bowl.
	var reach := OldFang.BITE_RADIUS + 12.0
	assert_bool(grid.clear_line(fang.spot, fang.spot + Vector2.RIGHT * reach)).is_false()
	var step := PlayDriver._fang_step(fang.spot, fang, grid)
	var clear := fang.spot + step * reach
	assert_bool(grid.clear_line(fang.spot, clear)).is_true()
	assert_bool(fang.arena_global().has_point(clear)).is_true()
	assert_float(clear.distance_to(fang.spot)).is_greater(OldFang.BITE_RADIUS)
	assert_vector(PlayDriver._fang_step(fang.spot + step * 24.0, fang, grid)).is_equal(step)
	assert_vector(PlayDriver._fang_step(clear, fang, grid)).is_equal(Vector2.ZERO)

func test_fang_pilot_baits_lit_landings_and_dodges_the_dark_one_after_the_roar(timeout := 240000) -> void:
	SaveGame.set_flag("camp_cleared:barrow_passage")
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	SaveGame.data.settings["reduced_motion"] = true
	var runner := scene_runner("res://zones/the_barrow/the_barrow.tscn")
	var room := runner.scene() as Zone
	Zones.current = room
	var player := load("res://actors/player.tscn").instantiate() as Player
	player.position = Vector2(447, 384)
	room.actors.add_child(player)
	var hearts := 3   # the walk through the chamber can cost two
	player.hp = hearts
	var driver: FangInput = auto_free(FangInput.new())
	driver.runner = runner
	add_child(driver)
	var fang := room.get_node("Actors/OldFangCamp/OldFang") as OldFang
	var dark := []
	var answered := []
	var shots := []
	fang.landed.connect(func(_spot: Vector2, lit: bool) -> void:
		if not lit:
			dark.append([fang.phase, fang.lunges]))
	fang.howled.connect(func(out: Node) -> void:
		for b in fang.braziers():
			if b != out and b.state == "kindling":
				answered.append(fang.phase))
	player.shot_released.connect(func(_a: Node, _f: int) -> void: shots.append(fang.is_dazzled()))
	await _ticks(3)
	# The runner scales both clocks. Each tick still steps 1/60 s of play, while the
	# driver divides its tick count by the higher rate. Allow the route's 120 s of play.
	var speed := 8.0
	runner.set_time_factor(speed)
	var result := await driver.fight(120.0 / speed)
	driver.stick(Vector2.ZERO)
	Input.flush_buffered_events()
	runner.set_time_factor(1.0)
	assert_str(result).is_empty()
	assert_bool(fang.freed).is_true()
	assert_int(player.hp).is_equal(hearts)
	assert_array(dark).is_equal([[2, 1]])
	assert_array(answered).contains([1, 2])
	assert_int(shots.size()).is_greater_equal(OldFang.MAX_HP)
	assert_array(shots).not_contains([false])

## The first bowl's warning sends us to the next. A body in that first light can
## still be hit after a roll, even while the pilot is walking to a cold bowl.
func test_dark_pilot_shoots_an_exposed_body_between_bowls() -> void:
	var f := _route_input_room()
	var driver := f.driver as RouteInput
	var p := f.player as Player
	var first := Brazier.new()
	first.position = p.position + Vector2(150, 0)
	f.room.add_child(first)
	var next := Brazier.new()
	next.position = p.position + Vector2(0, 120)
	f.room.add_child(next)
	var foe := DarkCreature.new()
	foe.position = first.position + Vector2(-72, 0)
	f.room.add_child(foe)
	foe.set_physics_process(false)
	await _ticks(2)
	var g := driver.grid()
	var ground := g.reachable(p.global_position)
	first.catch_fire()
	assert_bool(foe.in_light()).is_true()
	assert_object(PlayDriver._dark_shot(p.global_position, [foe], first)).is_same(foe)
	first.step(first.burn - Brazier.LOW)
	assert_object(PlayDriver._fight_brazier(p.global_position, foe, g, ground)).is_same(next)
	assert_bool(foe.in_light()).is_true()
	assert_int(await driver._dark_turn(p, foe, [foe], g, ground)).is_equal(1)
	assert_int(driver.clicks.size()).is_equal(1)
	first.put_out()
	assert_object(PlayDriver._dark_shot(p.global_position, [foe], next)).is_null()
	driver.hold(Vector2.ZERO)

## A roll can leave the archer under the west lip of the chamber passage.
## Reaching the bowl to the north-west requires walking east into the opening first.
func test_dark_pilot_steps_round_the_passage_corner_after_a_roll() -> void:
	SaveGame.set_flag("camp_cleared:barrow_passage")
	var runner := scene_runner("res://zones/the_barrow/the_barrow.tscn")
	var room := runner.scene() as Zone
	Zones.current = room
	var p := load("res://actors/player.tscn").instantiate() as Player
	p.position = Vector2(448, 1069)
	room.actors.add_child(p)
	var driver: FightInput = auto_free(FightInput.new())
	driver.runner = runner
	add_child(driver)
	await _ticks(2)
	var g := driver.grid()
	var ground := g.reachable(p.global_position)
	var west := room.get_node("Actors/BarrowRoomsCamp/Rusher1") as DarkCreature
	var south := room.get_node("Actors/ChamberBrazierS") as Brazier
	assert_object(PlayDriver._fight_brazier(p.global_position, west, g, ground)).is_same(south)
	for i in 60:
		if p.focus == south:
			break
		await driver._dark_turn(p, west, [west], g, ground)
		await driver._sleep(0.05)
	driver.hold(Vector2.ZERO)
	assert_object(p.focus).is_same(south)
	var frame := Engine.get_physics_frames()
	assert_int(await driver._dark_turn(p, west, [west], g, ground)).is_zero()
	assert_int(Engine.get_physics_frames() - frame).is_greater_equal(ceili(0.08 * Engine.physics_ticks_per_second))
	assert_str(south.state).is_equal("kindling")

## Observe the first sidestep of the fight, with the attack present for one decision.
class SidestepInput extends DoorInput:
	var step := Vector2.ZERO

	func enemies() -> Array:
		if movement() != Vector2.ZERO:
			step = movement()
			return []
		return super.enemies()

func test_dark_pilot_dodges_away_from_a_bowl_even_when_the_endpoint_beyond_it_is_free() -> void:
	var f := _route_input_room()
	var driver: SidestepInput = auto_free(SidestepInput.new())
	add_child(driver)
	var p := f.player as Player
	var bowl := Brazier.new()
	bowl.position = p.position + Vector2(0, -13)
	f.room.add_child(bowl)
	var foe := DarkCreature.new()
	foe.position = p.position + Vector2(-60, 0)
	f.room.add_child(foe)
	foe.set_physics_process(false)
	await _ticks(2)
	foe.state = "windup"
	foe.facing = Vector2.RIGHT
	var beyond := p.global_position + Vector2.UP * 60.0
	assert_bool(driver.grid().is_free(WalkGrid.cell_of(beyond))).is_true()
	assert_bool(driver.grid().clear_line(p.global_position, beyond)).is_false()
	assert_str(await driver.fight(2.0)).is_empty()
	assert_vector(driver.step).is_equal(Vector2.DOWN)

## At the west flame both 60-texel endpoints are blocked. Down gives more
## room and reaches the prompt. Reversing into the wall repeated every tell.
func test_dark_pilot_prefers_the_longer_step_between_a_wall_and_a_bowl() -> void:
	SaveGame.set_flag("camp_cleared:barrow_passage")
	var runner := scene_runner("res://zones/the_barrow/the_barrow.tscn")
	var room := runner.scene() as Zone
	Zones.current = room
	var p := load("res://actors/player.tscn").instantiate() as Player
	p.position = Vector2(330, 687)
	room.actors.add_child(p)
	var driver: SidestepInput = auto_free(SidestepInput.new())
	add_child(driver)
	var foe := room.get_node("Actors/BarrowRoomsCamp/Rusher1") as DarkCreature
	foe.set_physics_process(false)
	foe.position = p.position + Vector2(60, 0)
	foe.facing = Vector2.LEFT
	foe.state = "windup"
	await _ticks(2)
	var g := driver.grid()
	for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
		assert_bool(g.is_free(WalkGrid.cell_of(p.global_position + side * 60.0))).is_false()
	assert_str(await driver.fight(2.0)).is_empty()
	assert_vector(driver.step).is_equal(Vector2.DOWN)

func test_chamber_pilot_lights_the_prompt_draws_into_light_and_changes_bowls() -> void:
	SaveGame.set_flag("camp_cleared:barrow_passage")
	var runner := scene_runner("res://zones/the_barrow/the_barrow.tscn")
	var room := runner.scene() as Zone
	var player := load("res://actors/player.tscn").instantiate() as Player
	player.position = Vector2(366, 1014)
	room.actors.add_child(player)
	var driver: FightInput = auto_free(FightInput.new())
	driver.runner = runner
	add_child(driver)
	await _ticks(3)
	var grid := WalkGrid.new(room.get_world_2d(), room.bounds)
	var at := player.global_position
	var ground := grid.reachable(at)
	var west := room.get_node("Actors/BarrowRoomsCamp/Rusher1") as DarkCreature
	var east := room.get_node("Actors/BarrowRoomsCamp/Rusher2") as DarkCreature
	var south := room.get_node("Actors/ChamberBrazierS") as Brazier
	var next := room.get_node("Actors/ChamberBrazierW") as Brazier
	assert_object(player.focus).is_same(south)
	assert_object(PlayDriver._fight_brazier(at, west, grid, ground)).is_same(south)
	var fired := await driver._dark_turn(player, west, [west, east], grid, ground)
	assert_int(fired).is_zero()
	assert_str(south.state).is_equal("kindling")
	assert_object(PlayDriver._dark_shot(at, [west, east], south)).is_null()
	south.step(Brazier.KINDLE)
	assert_object(PlayDriver._dark_shot(at, [west, east], south)).is_same(west)
	west.hear_alert(at)
	west.global_position = at + Vector2(-63, 0)   # closer, still dark
	assert_object(PlayDriver._dark_shot(at, [west, east], south)).is_null()
	east.global_position = south.global_position + Vector2(60, 0)
	assert_object(PlayDriver._dark_shot(at, [west, east], south)).is_same(east)
	south.step(south.burn - Brazier.LOW)
	assert_bool(south.low()).is_true()
	assert_object(PlayDriver._fight_brazier(at, west, grid, ground)).is_same(next)
	next.kindle()
	assert_object(PlayDriver._fight_brazier(at, west, grid, ground)).is_same(next)
	var bowl := next.global_position + Vector2(0, -9)
	var step := PlayDriver._around_bowls(bowl + Vector2(42, 0), bowl - Vector2(42, 0), get_tree())
	assert_float(absf(step.y)).is_greater(0.0)

func test_dark_circle_pilot_ignores_inactive_stones_and_waits_for_the_prelude() -> void:
	var room: Zone = auto_free(load("res://zones/circle_trial/circle_trial.tscn").instantiate())
	add_child(room)
	await _ticks(2)
	var trial := room.get_node("Trial") as CircleTrial
	var foes := trial.creatures(2)
	var rusher := room.get_node("Actors/CircleTrialCamp/Rusher7") as DarkCreature
	var stone := room.get_node("Actors/CupStoneNe") as CircleStone
	var at := Vector2(642, 294)
	var grid := WalkGrid.new(room.get_world_2d(), room.bounds)
	var ground := grid.reachable(at)
	assert_object(PlayDriver._fight_brazier(at, rusher, grid, ground)).is_null()
	SaveGame.data.quests[trial.quest] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:circle_round_woodland")
	SaveGame.set_flag("camp_cleared:circle_round_frostline")
	var player := load("res://actors/player.tscn").instantiate() as Player
	player.position = Vector2(690, 384)
	room.actors.add_child(player)
	trial.step(0.0)
	assert_str(trial.state).is_equal("prelude")
	assert_object(PlayDriver._fight_brazier(at, rusher, grid, ground)).is_same(stone)
	stone.catch_fire()
	assert_object(PlayDriver._dark_shot(at, foes, stone)).is_null()
	trial.step(trial.left)
	assert_str(trial.state).is_equal("fight")
	rusher.global_position = stone.global_position + Vector2(-48, 0)
	assert_object(PlayDriver._dark_shot(at, foes, stone)).is_same(rusher)
	stone.step(stone.burn)
	assert_bool(stone.can_light()).is_false()
	var next := PlayDriver._fight_brazier(at, rusher, grid, ground)
	assert_object(next).is_same(room.get_node("Actors/CupStoneSe"))

## The dark round at the end of the real loss/reload route. A dodge west from the recorded
## stall position must be able to cross the middle, but the east exit must always turn us back.
func test_dark_circle_pilot_can_cross_the_quiet_lane_but_not_a_live_gust_or_exit() -> void:
	var room: Zone = auto_free(load("res://zones/circle_trial/circle_trial.tscn").instantiate())
	add_child(room)
	Zones.current = room
	var trial := room.get_node("Trial") as CircleTrial
	var wind := room.get_node("Draughts/RingDraught") as Draught
	var player := load("res://actors/player.tscn").instantiate() as Player
	player.position = Vector2(641, 298)
	room.actors.add_child(player)
	var driver: FightInput = auto_free(FightInput.new())
	add_child(driver)
	driver._fighting = true
	SaveGame.data.quests[trial.quest] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:circle_round_woodland")
	SaveGame.set_flag("camp_cleared:circle_round_frostline")
	await _ticks(2)
	assert_str(trial.round_id(trial.index)).is_equal("circle_round_brackens")
	assert_bool(wind.can_process()).is_false()
	driver._set_fight_lanes(player.global_position, driver.enemies())
	var at := Vector2(627, 439)
	var reach := PlayDriver.DODGE_REACH
	assert_bool(driver.grid().clear_line(at, at + Vector2.LEFT * reach)).is_true()
	assert_vector(driver._door_safe(at, Vector2.LEFT, reach)).is_equal(Vector2.LEFT)
	assert_vector(driver._door_safe(room.spawn_position("start"), Vector2.RIGHT, reach)).is_not_equal(Vector2.RIGHT)
	# A previous round can leave the disabled draught's clock parked in a gust.
	wind.clock = wind.calm + wind.tell
	player.position = Vector2(510, 439)
	assert_vector(driver._out_of_draught(player, driver.grid(), true)).is_equal(Vector2.ZERO)
	# Control: with this same lane blowing as in the Frostline round, keep both protections.
	wind.process_mode = Node.PROCESS_MODE_INHERIT
	wind.visible = true
	driver._set_fight_lanes(at, driver.enemies())
	assert_vector(driver._door_safe(at, Vector2.LEFT, reach)).is_not_equal(Vector2.LEFT)
	assert_vector(driver._out_of_draught(player, driver.grid(), true)).is_not_equal(Vector2.ZERO)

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
