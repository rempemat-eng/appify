extends GdUnitTestSuite
## The circle's dark round PLAYED (docs/vision/regions/circle-trial.md): a simulated player on the real scene
## with the engine's own physics step, as the barrow's chamber is played in test_the_barrow_played.gd, and by
## the same pilot (the independent auditor's ChamberPilot of #564, taken from that file as it stands: the real
## Player moved by pressed input actions, real arrows that can miss, the creatures' own _physics_process, the
## cup stones' own clocks, and a stone struck only when the game's own focus is on it, as E takes it). It runs
## faster than real time (time scale K, K * 60 physics ticks a second, so the physics step stays 1/60 s).
##
## This round is the one the play driver cannot play (its `fight` knows nothing of light: the-barrow.md), so
## routes/circle_trial.txt stops in it and routes/circle_trial_cairn.txt starts from a save with it written
## in. Here it is played from the path: the pilot walks into the ring, which begins the round (the dark falls,
## the three stand through their prelude), strikes the nearest cup stone, and frees the three in its light and
## the next one's.
##
## The table in the page comes from the batch at the foot, which only runs when CIRCLE_BATCH is set:
##   CIRCLE_BATCH=1 $GODOT --headless --path game -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://test/test_circle_trial_played.gd

const Barrow := preload("res://test/test_the_barrow_played.gd")
const SAVE := "user://test_circle_trial_played_save.json"
const QUEST := "a1_the_circle_wakes"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const K := 8
const BASE := {"max_hp": 5, "arrow_damage": 1, "draw_speed": 1.0, "rolls": 2, "recharge": 1.2}
const ALL_GEAR := {"max_hp": 7, "arrow_damage": 2, "draw_speed": 1.3, "rolls": 3, "recharge": 0.8}
const CLUMSY := {"react": 0.4, "miss_dodge": 0.3, "aim_err": 8.0, "shot_pause": 0.25}

var _holder: Node2D
var _player: Player
var _steps_before := Engine.max_physics_steps_per_frame

func before_test() -> void:
	TestBuild.forced = true
	SaveGame.reset()
	SaveGame.path = SAVE
	_holder = auto_free(Node2D.new())
	add_child(_holder)
	_player = auto_free(load("res://actors/player.tscn").instantiate())
	Zones.current = null
	Zones.attach(_holder, _player)
	Zones.add_test_zones()

func after_test() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = _steps_before
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	TestBuild.forced = null
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	SaveGame.path = SaveGame.DEFAULT_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Zones.current = null
	Zones.root = null
	SaveGame.reset()

func _gear_up(gear: Dictionary) -> void:
	_player.max_hp = int(gear.max_hp)
	_player.hp = int(gear.max_hp)
	_player.arrow_damage = int(gear.arrow_damage)
	_player.draw_speed = float(gear.draw_speed)
	_player.max_rolls = int(gear.rolls)
	_player.roll_charges = int(gear.rolls)
	_player.roll_recharge = float(gear.recharge)
	_player.input_enabled = true
	_player.use_mouse_aim = false
	_player._iframe_t = 0.0

func _fast(pilot: Node) -> void:
	add_child(pilot)
	Engine.max_physics_steps_per_frame = 64
	Engine.physics_ticks_per_second = 60 * K
	Engine.time_scale = float(K)
	await pilot.over
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = _steps_before

## The dark round played from the path, the first two rounds cleared. `first`: the cup stone the pilot makes for.
func _dark_round(gear: Dictionary, opts: Dictionary, first := "CupStoneNe") -> Dictionary:
	SaveGame.reset()
	SaveGame.data.settings["reduced_motion"] = true      # no hit-stop (it sets the time scale)
	for q: String in SLICE:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:circle_round_woodland")
	SaveGame.set_flag("camp_cleared:circle_round_frostline")
	assert_bool(Zones.go_to("circle_trial", "start")).is_true()
	var zone: Zone = Zones.current
	var trial := zone.get_node("Trial") as CircleTrial
	_gear_up(gear)
	var pilot: Node = Barrow.ChamberPilot.new()
	pilot.player = _player
	var order: Array = ["CupStoneNe", "CupStoneSe", "CupStoneNw", "CupStoneSw"]
	order.erase(first)
	order.push_front(first)
	var stones: Array[Brazier] = []
	for id: String in order:
		stones.append(zone.get_node("Actors/" + id) as Brazier)
	pilot.braziers = stones
	pilot.cur = stones[0]
	pilot.creatures = trial.creatures(2)
	pilot.creatures.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	pilot.room = Rect2(48 * 3, 32 * 3, 224 * 3, 192 * 3)
	var seen := {"began": -1.0, "woke": -1.0, "dark_at_first_light": false}
	trial.round_began.connect(func(_id: String) -> void: seen.began = pilot.t)
	trial.round_woke.connect(func(_id: String) -> void: seen.woke = pilot.t)
	stones[0].caught.connect(func() -> void:
		if not seen.has("first_light"):
			seen["first_light"] = pilot.t
			seen.dark_at_first_light = (zone.get_node("Dark") as Dark).on)
	for k: String in opts:
		if k == "seed_":
			pilot.rng.seed = int(opts[k])
		else:
			pilot.set(k, opts[k])
	await _fast(pilot)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r: Dictionary = pilot.out
	r.merge(seen)
	r.round_flag = SaveGame.has_flag("camp_cleared:circle_round_brackens")
	r.camp_flag = SaveGame.has_flag("camp_cleared:circle_trial")
	r.step = String(Quests.current_step(QUEST).get("id", ""))
	r.trial = trial.state
	r.dark_after = (zone.get_node("Dark") as Dark).on
	r.events = pilot.events
	pilot.queue_free()
	await get_tree().physics_frame
	return r

# --- what must always hold ---------------------------------------------------------------------------
func test_a_careful_player_stands_the_dark_round_with_no_gear_by_light_that_does_not_last(timeout := 300000) -> void:
	# twice: making first for the cup stone north of the path, then for the one south of it
	for pair: Array in [[11, "CupStoneNe"], [23, "CupStoneSe"]]:
		var seed_ := int(pair[0])
		var r: Dictionary = await _dark_round(BASE, {"seed_": seed_}, String(pair[1]))
		var events: Array = r.events
		r.erase("events")
		print("circle_trial played, dark round, no gear, careful #%d: %s" % [seed_, r])
		assert_bool(r.won).override_failure_message("the dark round was not stood: %s\n%s" % [r, events]).is_true()
		# walking into the ring began the round, and the light was struck before the three woke
		assert_float(r.began).is_greater_equal(0.0)
		assert_bool(r.dark_at_first_light).is_true()
		assert_float(r.first_light).is_less(r.woke)
		# freed in the light with real arrows: 16 strength between the three (two that land in one step count once)
		assert_int(r.hits).is_between(10, 16)
		assert_int(r.arrows).is_greater_equal(r.hits)
		# one burn (12 s) does not carry the round without gear: a second stone is struck
		assert_int(r.lit).override_failure_message("one stone carried the round: %s" % r).is_greater_equal(2)
		assert_int(r.hearts_lost).is_less_equal(2)
		# and that is the trial stood: the round, the camp, the quest's step, the dark gone
		assert_bool(r.round_flag).is_true()
		assert_bool(r.camp_flag).is_true()
		assert_str(r.step).is_equal("cairn")
		assert_str(r.trial).is_equal("done")
		assert_bool(r.dark_after).is_false()

func test_a_careful_player_stands_the_dark_round_with_all_gear(timeout := 300000) -> void:
	var r: Dictionary = await _dark_round(ALL_GEAR, {"seed_": 5})
	r.erase("events")
	print("circle_trial played, dark round, all gear, careful: %s" % r)
	assert_bool(r.won).is_true()
	assert_int(r.hearts_lost).is_less_equal(2)
	assert_bool(r.camp_flag).is_true()

# --- the table (only with CIRCLE_BATCH set) ----------------------------------------------------------
func test_zz_batch(timeout := 3600000) -> void:
	if OS.get_environment("CIRCLE_BATCH") == "":
		return
	var rows := [["careful", "none", BASE, {}], ["clumsy", "none", BASE, CLUMSY], ["careful", "all", ALL_GEAR, {}], ["clumsy", "all", ALL_GEAR, CLUMSY]]
	for row: Array in rows:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("circle" + String(row[0]) + String(row[1]))
		var wins := 0
		var times: Array = []
		var lost: Array = []
		var lit: Array = []
		for i in 8:
			var opts: Dictionary = (row[3] as Dictionary).duplicate()
			opts["seed_"] = rng.randi()
			var r: Dictionary = await _dark_round(row[2], opts, ["CupStoneNe", "CupStoneSe"][i % 2])
			if r.won:
				wins += 1
				times.append(r.time)
			lost.append(r.hearts_lost)
			lit.append(r.lit)
		times.sort()
		print("CIRCLE_BATCH dark round, %s, gear %s: freed %d of 8, time %s, hearts lost %s, stones lit %s" % [row[0], row[1], wins, times, lost, lit])
