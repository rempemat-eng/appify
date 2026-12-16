extends GdUnitTestSuite
## The glare on its lab (docs/story/act3.md, "The two new mechanics", 1; world/glare.gd, world/shade_pool.gd): a
## bare floor with one Glare, a round ShadePool, a square one, a tall block and a low one, and the player. In the
## open the count runs to its limit and the roll's charges stop coming back; in shade the count empties in about a
## second and the charges return at the rate he owns; a charge he holds can be spent; the glare costs no heart and
## changes nothing of the roll itself (its length, its time, its invulnerability) nor of a hit taken; shade is the
## circle, the rectangle and the lee of a tall solid, never a low one; a talk holds the count, and so does being
## down; with the boots' tiers the three charges are held and come back at the boots' rate; leaving the tree hands
## the player back as he was; and with no Glare anywhere the charges come back inside the time windows
## test_player.gd measures (a regression check on two windows, not a frame-exact comparison).

const OPEN := Vector2(0, 0)
const POOL := Vector2(600, 0)
const POOL_R := 84.0
const SQUARE := Rect2(-600, -90, 180, 180)

var _lab: Node2D
var _glare: Glare
var _p: Player

func before_test() -> void:
	SaveGame.reset()
	Dialogue.busy = false
	_lab = auto_free(Node2D.new())
	add_child(_lab)
	_p = auto_free(load("res://actors/player.tscn").instantiate())
	_lab.add_child(_p)
	_p.input_enabled = false
	_p.use_mouse_aim = false
	_p.global_position = OPEN

func after_test() -> void:
	Dialogue.busy = false
	SaveGame.reset()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _sun_lab() -> void:
	_glare = Glare.new()
	_glare.name = "Glare"
	_lab.add_child(_glare)
	var pool := ShadePool.new()
	pool.name = "Round"
	pool.radius = POOL_R
	pool.position = POOL
	_lab.add_child(pool)
	var square := ShadePool.new()
	square.name = "Square"
	square.extent = SQUARE.size
	square.position = SQUARE.position
	_lab.add_child(square)

func _solid(at: Vector2, size: Vector2, low: bool) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 17 if low else 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	body.position = at
	_lab.add_child(body)
	return body

## Spends every charge with real rolls, one after the other, and returns where they left him.
func _spend_all() -> void:
	while _p.roll_charges > 0:
		assert_bool(_p.start_roll(Vector2.DOWN)).is_true()
		await _frames(int(Player.ROLL_TIME * 60.0) + 3)

# --- with no glare anywhere ------------------------------------------------------------------------
func test_with_no_glare_the_roll_comes_back_as_it_always_did() -> void:
	assert_bool(_p.roll_recharge_paused).is_false()
	var bare: Player = auto_free(Player.new())
	assert_bool(bare.roll_recharge_paused).is_false()
	assert_int(get_tree().get_nodes_in_group(Glare.GROUP).size()).is_equal(0)
	# test_player.gd's own measure: two rolls, and 1.2 s after the first a charge is back, 1.2 s later the next
	assert_bool(_p.start_roll(Vector2.LEFT)).is_true()
	await _frames(28)
	assert_bool(_p.start_roll(Vector2.LEFT)).is_true()
	assert_int(_p.roll_charges).is_equal(0)
	assert_bool(_p.start_roll(Vector2.LEFT)).is_false()
	await _frames(30)                                   # 0.97 s after the first roll: not yet
	assert_int(_p.roll_charges).is_equal(0)
	await _frames(18)                                   # 1.27 s
	assert_int(_p.roll_charges).is_equal(1)
	await _frames(74)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls)
	assert_bool(_p.roll_recharge_paused).is_false()

# --- the count -------------------------------------------------------------------------------------
func test_in_the_open_the_count_runs_to_its_limit_and_in_shade_it_empties_in_a_second() -> void:
	_sun_lab()
	assert_float(_glare.limit).is_equal(8.0)
	assert_float(_glare.clear).is_equal(1.0)
	await _frames(60)
	assert_float(_glare.count).is_between(0.9, 1.1)
	assert_bool(_glare.hot()).is_false()
	assert_bool(_p.roll_recharge_paused).is_false()
	await _frames(60 * 6 + 30)                          # 7.5 s in the open: not yet
	assert_bool(_glare.hot()).is_false()
	assert_bool(_p.roll_recharge_paused).is_false()
	await _frames(45)                                   # past 8 s
	assert_bool(_glare.hot()).is_true()
	assert_float(_glare.count).is_equal(8.0)
	assert_float(_glare.fill()).is_equal(1.0)
	assert_bool(_p.roll_recharge_paused).is_true()
	await _frames(120)                                  # it does not run past its limit
	assert_float(_glare.count).is_equal(8.0)
	# into the round pool: the charges may come back from the first step in it, and the count is gone in a second
	_p.global_position = POOL
	await _frames(2)
	assert_bool(_glare.in_shade).is_true()
	assert_bool(_glare.hot()).is_false()
	assert_bool(_p.roll_recharge_paused).is_false()
	await _frames(30)
	assert_float(_glare.count).is_between(3.0, 5.0)
	await _frames(36)
	assert_float(_glare.count).is_equal(0.0)
	# half a second of shade buys half the count back, not all of it
	_p.global_position = OPEN
	_glare.count = 8.0
	await _frames(2)
	_p.global_position = POOL
	await _frames(30)
	_p.global_position = OPEN
	await _frames(2)
	assert_float(_glare.count).is_between(3.5, 4.6)
	assert_bool(_p.roll_recharge_paused).is_false()

# --- what it costs ---------------------------------------------------------------------------------
func test_under_the_glare_the_charges_stop_coming_back_until_shade() -> void:
	_sun_lab()
	_glare.count = 7.9
	await _frames(12)
	assert_bool(_glare.hot()).is_true()
	# a charge he holds can still be spent, each of them
	assert_int(_p.roll_charges).is_equal(_p.max_rolls)
	await _spend_all()
	assert_int(_p.roll_charges).is_equal(0)
	_p.global_position = OPEN
	await _frames(60 * 4)                               # 4 s in the sun, more than three recharges
	assert_int(_p.roll_charges).is_equal(0)
	assert_bool(_p.start_roll(Vector2.DOWN)).is_false()
	assert_bool(_p.is_rolling()).is_false()
	# in shade the first charge is back within the recharge he owns, and then the next
	_p.global_position = POOL
	await _frames(int(_p.roll_recharge * 60.0) + 4)
	assert_int(_p.roll_charges).is_greater_equal(1)
	await _frames(int(_p.roll_recharge * 60.0) + 4)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls)

## The recharge is held, not thrown away: a charge half way back when the glare came on is back after the other
## half in shade.
func test_a_recharge_under_way_is_held_and_goes_on_in_shade() -> void:
	_sun_lab()
	_glare.count = 8.0 - 0.6
	assert_bool(_p.start_roll(Vector2.DOWN)).is_true()   # 0.6 s of its 1.2 s recharge run before the glare is on
	await _frames(36 + 2)
	assert_bool(_glare.hot()).is_true()
	assert_int(_p.roll_charges).is_equal(_p.max_rolls - 1)
	await _frames(120)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls - 1)
	_p.global_position = POOL
	await _frames(20)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls - 1)   # 0.33 s of shade: not yet
	await _frames(22)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls)       # 0.7 s: the other half is done

## The roll itself is the player's own under the glare: as long, as far, as long invulnerable.
func test_the_glare_changes_nothing_of_the_roll_itself() -> void:
	var runs := []
	for with_glare: bool in [false, true]:
		_p.global_position = OPEN
		_p.reset_motion()
		_p.roll_charges = _p.max_rolls
		if with_glare:
			_sun_lab()
			_glare.count = 8.0
			await _frames(2)
			assert_bool(_p.roll_recharge_paused).is_true()
		else:
			await _frames(2)
		var from := _p.global_position
		assert_bool(_p.start_roll(Vector2.RIGHT)).is_true()
		var rolling := 0
		var safe := 0
		for i in 60:
			await get_tree().physics_frame
			rolling += 1 if _p.is_rolling() else 0
			safe += 1 if _p.is_invulnerable() else 0
		runs.append([rolling, safe, snappedf(_p.global_position.x - from.x, 0.01), snappedf(_p.global_position.y - from.y, 0.01)])
	assert_array(runs[1]).is_equal(runs[0])
	assert_int(int(runs[0][0])).is_between(24, 26)          # 0.42 s
	assert_int(int(runs[0][1])).is_between(15, 16)          # 0.26 s
	assert_float(float(runs[0][2])).is_greater(90.0)

## It never costs a heart, at full hearts or at one, however long he stands in it; and a hit taken under it is the
## hit it always was.
func test_the_glare_costs_no_heart_and_changes_no_hit() -> void:
	_sun_lab()
	var hurts := [0]
	_p.hurt.connect(func(n: int) -> void: hurts[0] += n)
	for hearts: int in [_p.max_hp, 1]:
		_p.hp = hearts
		_glare.count = 0.0
		await _frames(60 * 10)
		assert_bool(_glare.hot()).is_true()
		assert_int(_p.hp).override_failure_message("the glare cost a heart").is_equal(hearts)
		assert_bool(_p.is_defeated()).is_false()
	assert_int(hurts[0]).is_equal(0)
	assert_vector(_p.global_position).is_equal(OPEN)        # and no ground
	_p.hp = _p.max_hp
	assert_bool(_p.take_damage(1)).is_true()
	assert_int(_p.hp).is_equal(_p.max_hp - 1)
	assert_int(hurts[0]).is_equal(1)
	assert_bool(_p.take_damage(1)).is_false()               # the mercy after a hit, as ever
	assert_int(_p.hp).is_equal(_p.max_hp - 1)

# --- shade -----------------------------------------------------------------------------------------
func test_shade_is_the_circle_the_rectangle_and_the_lee_of_a_tall_solid() -> void:
	_sun_lab()
	await _frames(1)
	var me: Array[RID] = [_p.get_rid()]
	# the circle: to its edge and no further (world/light_pool.gd's test)
	assert_bool(_glare.shaded(POOL, me)).is_true()
	assert_bool(_glare.shaded(POOL + Vector2(POOL_R, 0), me)).is_true()
	assert_bool(_glare.shaded(POOL + Vector2(POOL_R + 1.0, 0), me)).is_false()
	assert_bool(_glare.shaded(POOL + Vector2(60, 60), me)).is_false()       # the corner of its box is not in it
	# the rectangle
	assert_bool(_glare.shaded(SQUARE.position + Vector2(1, 1), me)).is_true()
	assert_bool(_glare.shaded(SQUARE.end - Vector2(1, 1), me)).is_true()
	assert_bool(_glare.shaded(SQUARE.position - Vector2(2, 0), me)).is_false()
	assert_bool(_glare.shaded(SQUARE.end + Vector2(2, 0), me)).is_false()
	assert_bool(_glare.shaded(OPEN, me)).is_false()
	# what is drawn is what counts: each pool's box is its shape's
	assert_bool((_lab.get_node("Round") as ShadePool).box().is_equal_approx(Rect2(POOL - Vector2(POOL_R, POOL_R), Vector2(POOL_R, POOL_R) * 2.0))).is_true()
	assert_bool((_lab.get_node("Square") as ShadePool).box().is_equal_approx(SQUARE)).is_true()
	assert_bool((_lab.get_node("Square") as ShadePool).is_rect()).is_true()
	assert_bool((_lab.get_node("Round") as ShadePool).is_rect()).is_false()
	# the lee: off until a zone sets a reach; then a tall solid on the sunward side (upper left) within the reach
	var feet := Vector2(0, 900)
	var tall := _solid(feet + Vector2(-60, -60), Vector2(48, 48), false)
	await _frames(2)
	assert_bool(_glare.shaded(feet, me)).is_false()
	_glare.lee = 120.0
	assert_bool(_glare.shaded(feet, me)).is_true()
	assert_bool(_glare.shaded(feet + Vector2(120, 120), me)).is_false()     # beyond the reach
	assert_bool(_glare.shaded(feet + Vector2(-120, -120), me)).is_false()   # on its sunward side
	# a low solid shades nobody, and the sun comes over it to a tall one behind
	tall.collision_layer = 17
	await _frames(2)
	assert_bool(_glare.shaded(feet, me)).is_false()
	_solid(feet + Vector2(-140, -140), Vector2(48, 48), false)
	_glare.lee = 240.0
	await _frames(2)
	assert_bool(_glare.shaded(feet, me)).is_true()
	# and the player standing in a lee is in shade as he is in a pool
	_p.global_position = feet
	_glare.count = 8.0
	await _frames(3)
	assert_bool(_glare.in_shade).is_true()
	assert_bool(_p.roll_recharge_paused).is_false()

# --- held, and handed back -------------------------------------------------------------------------
func test_a_talk_holds_the_count_and_leaving_the_tree_hands_the_player_back() -> void:
	_sun_lab()
	_glare.count = 3.0
	Dialogue.busy = true
	await _frames(90)
	assert_float(_glare.count).is_equal(3.0)
	Dialogue.busy = false
	await _frames(30)
	assert_float(_glare.count).is_between(3.4, 3.6)
	_glare.count = 8.0
	await _frames(2)
	assert_bool(_p.roll_recharge_paused).is_true()
	await _spend_all()
	_p.global_position = OPEN
	# the Glare leaves the tree, as it does with its zone: the flag is cleared with it and the charges come back in
	# the open. Only the removal is played here; test_drovers_road.gd plays the door and going down in the zone
	_lab.remove_child(_glare)
	assert_bool(_p.roll_recharge_paused).is_false()
	_glare.free()
	await _frames(int(_p.roll_recharge * 60.0) * _p.max_rolls + 8)
	assert_int(_p.roll_charges).is_equal(_p.max_rolls)
	assert_bool(_p.roll_recharge_paused).is_false()

# --- what is seen ----------------------------------------------------------------------------------
## The sun beside his head: nothing while the count is nothing, the dial while it runs, the rays only while the glare
## is on, both gone again in shade. They show a count and nothing else moves: under reduced motion the dial fills
## in four steps, each shown once it is reached, so it is full only while the glare is on. `turned` is told once
## each way, heard from before the glare first comes on.
func test_the_tell_shows_the_count_and_is_steady() -> void:
	_sun_lab()
	var turns := []
	_glare.turned.connect(func(on: bool) -> void: turns.append(on))
	var dial := _glare.get_node("Dial") as Node2D
	var rays := _glare.get_node("Hot") as Node2D
	assert_bool(dial.visible).is_false()
	assert_bool(rays.visible).is_false()
	await _frames(30)
	assert_bool(dial.visible).is_true()
	assert_bool(rays.visible).is_false()
	assert_vector(dial.global_position).is_equal(_p.global_position + Vector2(72, -72))
	assert_vector(rays.global_position).is_equal(dial.global_position)
	# Even the outer edge of a ray (12 + 6 + 6, plus the stroke) clears the lane north of the player.
	assert_float(rays.global_position.x - 27.0 - _p.global_position.x).is_greater_equal(45.0)
	assert_float(_glare.shown_fill()).is_equal(_glare.fill())
	assert_array(turns).is_empty()
	SaveGame.data.settings["reduced_motion"] = true
	# four steps, each shown once the count has reached it: never "full" before the glare is on
	for pair: Array in [[0.1, 0.0], [1.9, 0.0], [2.0, 0.25], [3.0, 0.25], [4.0, 0.5], [5.9, 0.5], [6.0, 0.75], [7.9, 0.75]]:
		_glare.count = float(pair[0])
		assert_float(_glare.shown_fill()).override_failure_message(str(pair)).is_equal(float(pair[1]))
		assert_bool(_glare.hot()).is_false()
	await _frames(12)
	assert_bool(_glare.hot()).is_true()                    # the glare still turns on under reduced motion (its timing
	assert_float(_glare.shown_fill()).is_equal(1.0)        # from nothing is the next test's)
	assert_bool(rays.visible).is_true()
	assert_bool(_p.roll_recharge_paused).is_true()
	SaveGame.data.settings["reduced_motion"] = false
	# it is told once each way, not every frame: on once, as it came on, and nothing more while it stays on
	assert_array(turns).is_equal([true])
	await _frames(30)
	assert_array(turns).is_equal([true])
	_p.global_position = POOL
	await _frames(70)
	assert_array(turns).is_equal([true, false])
	assert_bool(rays.visible).is_false()
	assert_bool(dial.visible).is_false()
	# nothing of it is a body, an area or a timer: it cannot be walked into and leaves nothing running
	assert_array(_glare.find_children("*", "CollisionObject2D", true, false)).is_empty()
	assert_array(_glare.find_children("*", "Timer", true, false)).is_empty()
	assert_array(_glare.find_children("*", "AnimationPlayer", true, false)).is_empty()

## Under reduced motion the timing is the same, counted from nothing: not on at 7.5 s in the open, the dial at three
## quarters and not full; on just past 8 s, and only then full.
func test_under_reduced_motion_the_glare_comes_on_at_the_same_8_s() -> void:
	SaveGame.data.settings["reduced_motion"] = true
	_sun_lab()
	assert_float(_glare.count).is_equal(0.0)
	await _frames(60 * 7 + 30)
	assert_bool(_glare.hot()).is_false()
	assert_float(_glare.count).is_between(7.4, 7.6)
	assert_float(_glare.shown_fill()).is_equal(0.75)
	assert_bool(_p.roll_recharge_paused).is_false()
	await _frames(45)
	assert_bool(_glare.hot()).is_true()
	assert_float(_glare.shown_fill()).is_equal(1.0)
	assert_bool(_p.roll_recharge_paused).is_true()
	# and it empties in the same second of shade
	_p.global_position = POOL
	await _frames(66)
	assert_float(_glare.count).is_equal(0.0)
	assert_float(_glare.shown_fill()).is_equal(0.0)

## While he is down the count stands still, in the open and in shade, as it does while a talk is open.
func test_the_count_stands_still_while_he_is_down() -> void:
	_sun_lab()
	await _frames(60 * 5)
	_p.hp = 1
	assert_bool(_p.take_damage(1)).is_true()
	assert_bool(_p.is_defeated()).is_true()
	await _frames(1)
	var held := _glare.count
	assert_float(held).is_between(4.9, 5.2)
	await _frames(90)
	assert_bool(_p.is_defeated()).is_true()
	assert_float(_glare.count).is_equal(held)
	assert_bool(_glare.hot()).is_false()
	_p.global_position = POOL                              # nor does shade run it down while he lies there
	await _frames(30)
	assert_bool(_glare.in_shade).is_true()
	assert_float(_glare.count).is_equal(held)

## The boots' tiers under the glare (data/gear.json: a third charge, then 0.8 s and 0.6 s a charge): all three
## charges are held back in the sun, and in shade each comes back at the rate he owns.
func test_with_the_boots_three_charges_are_held_and_come_back_at_the_boots_rate() -> void:
	_sun_lab()
	for tier: int in [2, 3]:
		SaveGame.data.gear.tiers["boots"] = tier
		Gear.apply(_p)
		var rate := 0.8 if tier == 2 else 0.6
		assert_int(_p.max_rolls).is_equal(3)
		assert_float(_p.roll_recharge).is_equal(rate)
		_p.global_position = POOL
		await _frames(int(rate * 60.0) * 3 + 12)
		assert_int(_p.roll_charges).is_equal(3)
		_p.global_position = OPEN
		_glare.count = 8.0
		await _frames(2)
		assert_bool(_p.roll_recharge_paused).is_true()
		await _spend_all()
		assert_int(_p.roll_charges).is_equal(0)
		_p.global_position = OPEN
		await _frames(60 * 3)                               # 3 s in the sun: more than three recharges at either rate
		assert_int(_p.roll_charges).override_failure_message("tier %d" % tier).is_equal(0)
		assert_bool(_p.start_roll(Vector2.DOWN)).is_false()
		_p.global_position = POOL
		var back: Array = []
		var every := int(roundf(rate * 60.0))
		for frame: int in range(1, every * 3 + 13):
			await get_tree().physics_frame
			if _p.roll_charges > back.size():
				back.append(frame)
		assert_int(back.size()).override_failure_message("tier %d: %s" % [tier, back]).is_equal(3)
		for k: int in back.size():
			# each a recharge after the one before, from the first frame of shade (a frame or two for the step the
			# glare and the player each take)
			assert_int(int(back[k])).override_failure_message("tier %d: %s" % [tier, back]).is_between(every * (k + 1) - 1, every * (k + 1) + 4)

func test_held_rolls_keep_the_full_charge_and_spent_socket_distinct() -> void:
	_sun_lab()
	var hud: Control = auto_free(load("res://ui/hud.gd").new())
	hud.player = _p
	add_child(hud)
	_glare.count = _glare.limit
	await _frames(2)
	assert_bool(_p.start_roll(Vector2.DOWN)).is_true()
	await _frames(int(Player.ROLL_TIME * 60.0) + 3)
	for reduced: bool in [false, true]:
		SaveGame.data.settings.reduced_motion = reduced
		await get_tree().process_frame
		await get_tree().process_frame
		assert_bool(hud.rolls_held_shown()).is_true()
		var full := hud._rolls.get_child(0) as TextureRect
		var spent := hud._rolls.get_child(1) as TextureRect
		assert_str(full.texture.resource_path).is_equal("res://ui/art/roll_full.png")
		assert_str(spent.texture.resource_path).is_equal("res://ui/art/roll_empty.png")
		var blue := full.texture.get_image().get_pixel(4, 4).srgb_to_linear()
		var stone := spent.texture.get_image().get_pixel(4, 4).srgb_to_linear()
		var contrast := (blue.get_luminance() + 0.05) / (stone.get_luminance() + 0.05)
		assert_float(contrast).is_greater_equal(1.96)
		for icon: TextureRect in [full, spent]:
			assert_bool(icon.get_parent_control().modulate == Color.WHITE).is_true()
			assert_bool(icon.modulate == Color.WHITE and icon.self_modulate == Color.WHITE).is_true()
			assert_bool((icon.get_node("HeldRim") as Node2D).is_visible_in_tree()).is_true()
		var dial := _glare.get_node("Dial") as Node2D
		var rays := _glare.get_node("Hot") as Node2D
		assert_bool(dial.is_visible_in_tree() and rays.is_visible_in_tree()).is_true()
		assert_vector(dial.global_position).is_equal((_p.global_position + Vector2(72, -72)).round())
		assert_vector(rays.global_position).is_equal(dial.global_position)
