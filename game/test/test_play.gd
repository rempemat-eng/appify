extends GdUnitTestSuite
## Plays the main scene through its real input map: walk to the sign, read it with E through the
## dialogue box, and the quest starts. Uses GdUnit's scene runner (simulated keys, real frames).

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

## Pure threat selection: the fixture never enters the tree or runs the input driver.
class ThreatDriver extends "res://tools/play_driver.gd":
	var fixture_enemies: Array = []

	func enemies() -> Array:
		return fixture_enemies


func test_raid_blocker_windup_and_attack_are_not_player_threats() -> void:
	var driver := ThreatDriver.new()
	var player := Node2D.new()
	var raider := RaidCreature.new()
	var night := RaidNight.new()
	var blocker := Node2D.new()
	player.position = Vector2(80, 0)
	raider.facing = Vector2.RIGHT
	raider.night = night
	raider.blocker = blocker
	driver.fixture_enemies = [raider]
	for state: String in ["windup", "attack"]:
		raider.state = state
		assert_object(driver._threat(player)).is_null()
	driver.free()
	player.free()
	raider.free()
	night.free()
	blocker.free()


func test_player_directed_raider_remains_a_threat() -> void:
	var driver := ThreatDriver.new()
	var player := Node2D.new()
	var raider := RaidCreature.new()
	var night := RaidNight.new()
	var blocker := Node2D.new()
	player.position = Vector2(80, 0)
	raider.facing = Vector2.RIGHT
	driver.fixture_enemies = [raider]
	# During a night, no blocker means SliceEnemy attacks the player.
	raider.night = night
	for state: String in ["windup", "attack"]:
		raider.state = state
		assert_bool(driver._threat(player) == raider).is_true()
	# Outside a valid night RaidCreature delegates to SliceEnemy even with a blocker.
	raider.night = null
	raider.blocker = blocker
	for state: String in ["windup", "attack"]:
		raider.state = state
		assert_bool(driver._threat(player) == raider).is_true()
	driver.free()
	player.free()
	raider.free()
	night.free()
	blocker.free()


func test_blocker_raider_does_not_hide_an_ordinary_enemy_threat() -> void:
	var driver := ThreatDriver.new()
	var player := Node2D.new()
	var raider := RaidCreature.new()
	var enemy := SliceEnemy.new()
	var night := RaidNight.new()
	var blocker := Node2D.new()
	player.position = Vector2(80, 0)
	raider.position = Vector2(60, 0)  # closer than the ordinary enemy, but battering a defence
	raider.facing = Vector2.RIGHT
	raider.state = "windup"
	raider.night = night
	raider.blocker = blocker
	enemy.facing = Vector2.RIGHT
	driver.fixture_enemies = [raider, enemy]
	for state: String in ["windup", "attack"]:
		enemy.state = state
		assert_bool(driver._threat(player) == enemy).is_true()
	driver.free()
	player.free()
	raider.free()
	enemy.free()
	night.free()
	blocker.free()
