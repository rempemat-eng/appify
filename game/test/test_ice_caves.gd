extends GdUnitTestSuite
## The ice caves (docs/vision/regions/ice-caves.md; game/data/plans/ice_caves.json, tools/gen_ice_caves.py):
## in the test build only; the door at the Frostline's north edge waits for them and for the ice-cutter;
## the scene is what its plan writes; every place in them can be walked to, and the seals shut what they
## shut until they open; the draught shoves an exposed player and not a sheltered one, and the gallery's
## gap past its rock is longer than one calm lets you walk, until the icicle is down; the Rime Wyrm's
## pattern as the page tells it; the quests play out on the scene; the bothy stove rests for nothing.

const SAVE := "user://test_ice_caves_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const SNOUT := "a1_under_the_snout"
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0

var _holder: Node2D
var _player: Player

func before_test() -> void:
	TestBuild.forced = true
	SaveGame.reset()
	SaveGame.path = SAVE
	_holder = auto_free(Node2D.new())
	add_child(_holder)
	_player = auto_free(load("res://actors/player.tscn").instantiate())
	_player.input_enabled = false
	Zones.current = null
	Zones.attach(_holder, _player)
	Zones.add_test_zones()

func after_test() -> void:
	TestBuild.forced = null
	Zones.table.erase("frostline")
	Zones.table.erase("ice_caves")
	SaveGame.path = SaveGame.DEFAULT_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Zones.current = null
	Zones.root = null
	SaveGame.reset()

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _finish(ids: Array) -> void:
	for q: String in ids:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}

func _caves(spawn := "start") -> Zone:
	assert_bool(Zones.go_to("ice_caves", spawn)).is_true()
	return Zones.current

func _fits(space: PhysicsDirectSpaceState2D, at: Vector2, r: float) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = r
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.transform = Transform2D(0.0, at)
	q.collision_mask = 1
	q.collide_with_areas = false
	return space.intersect_shape(q, 1).is_empty()

func _stands(space: PhysicsDirectSpaceState2D, feet: Vector2) -> bool:
	return _fits(space, feet + Vector2(0, -PLAYER_UP), PLAYER_R)

## The floor the player can walk to from `from` (a flood over a STEP grid), as {cell: true}.
func _reach(zone: Zone, from: Vector2) -> Dictionary:
	var space := zone.get_world_2d().direct_space_state
	var nx := int(zone.bounds.size.x / STEP)
	var ny := int(zone.bounds.size.y / STEP)
	var start := Vector2i((from / STEP).round())
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= ny or seen.has(n):
				continue
			if _stands(space, Vector2(n) * STEP):
				seen[n] = true
				todo.append(n)
	return seen

func _reached(seen: Dictionary, at: Vector2, within: float) -> bool:
	for k: Vector2i in seen:
		if (Vector2(k) * STEP).distance_to(at) <= within:
			return true
	return false

# --- in the test build only ------------------------------------------------------------------------
func test_the_caves_are_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has("ice_caves")).is_false()
	assert_str(String(TestBuild.zones().get("ice_caves", ""))).is_equal("res://zones/ice_caves/ice_caves.tscn")
	assert_bool(Quests.has_flag("zone_built:ice_caves")).is_true()
	var zone := _caves()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	Zones.table.erase("ice_caves")
	assert_bool(Quests.has_flag("zone_built:ice_caves")).is_false()

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_ice_caves.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

func test_the_frostline_door_waits_for_the_caves_and_the_ice_cutter() -> void:
	_finish(SLICE + ["a1_bread_for_the_bothy", "a1_the_ring_is_shut"])
	assert_bool(Zones.go_to("frostline", "start")).is_true()
	var door := Zones.current.get_node("Doors/ToIceCaves") as Door
	assert_str(door.target_zone).is_equal("ice_caves")
	assert_bool(door.is_open()).is_false()
	Quests.notify("talk:hut_warden")
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("cutter")
	assert_bool(door.is_open()).is_false()
	# the mouth's picture waits with the door: nothing looks open before it is (N5)
	await _ticks(1)
	assert_bool(Zones.current.get_node("Actors/If_IceCavesMouth").visible).is_false()
	Quests.notify("talk:ice_cutter")
	assert_bool(door.is_open()).is_true()
	assert_bool(Zones.current.get_node("Actors/If_IceCavesMouth").visible).is_true()
	# the door's spawn on each side
	assert_bool(Zones.current.has_node("Spawns/ice_caves")).is_true()
	var caves: Zone = load(TestBuild.zones().ice_caves).instantiate()
	assert_bool(caves.has_node("Spawns/" + door.target_spawn)).is_true()
	var back := caves.get_node("Doors/ToFrostline") as Door
	assert_str(back.target_zone).is_equal("frostline")
	assert_str(back.target_spawn).is_equal("ice_caves")
	caves.free()
	# without the test build the caves are not built and the door stays shut, whatever the quest says
	TestBuild.forced = false
	Zones.table.erase("ice_caves")
	assert_bool(door.is_open()).is_false()

func test_the_cave_door_and_the_new_actors_on_the_frostline_can_be_walked_to() -> void:
	_finish(SLICE + ["a1_bread_for_the_bothy", "a1_the_ring_is_shut", SNOUT])
	assert_bool(Zones.go_to("frostline", "woodland")).is_true()
	var zone := Zones.current
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("woodland"))
	var door := zone.get_node("Doors/ToIceCaves") as Node2D
	assert_bool(_reached(seen, door.global_position, 30.0)).override_failure_message("the cave door cannot be walked to").is_true()
	assert_bool(_reached(seen, zone.spawn_position("ice_caves"), 12.0)).override_failure_message("the caves' arrival cannot be stood on").is_true()
	for path in ["Actors/BothyStove", "Actors/If_TamAtTheHut/TamAtTheHut"]:
		var it := zone.get_node(path) as Interactable
		assert_bool(it.is_visible_in_tree()).is_true()
		assert_bool(_reached(seen, it.global_position, it.reach())).override_failure_message("%s cannot be walked to" % path).is_true()

# --- the place --------------------------------------------------------------------------------------
func test_every_place_in_the_caves_can_be_walked_to_and_the_seals_hold_until_they_open() -> void:
	var zone := _caves()
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("start"))
	for sp in ["gallery", "hall", "den"]:
		assert_bool(_reached(seen, zone.spawn_position(sp), 12.0)).override_failure_message("spawn %s" % sp).is_true()
	# the chamber is behind the ice wall, and the shutter keeps the corridor from the mouth
	assert_bool(_reached(seen, zone.spawn_position("chamber"), 12.0)).override_failure_message("the ice wall is open").is_false()
	for path in ["Actors/TamBead", "Actors/CuttersRope", "Actors/ShutterLever"]:
		var it := zone.get_node(path) as Interactable
		assert_bool(_reached(seen, it.global_position, it.reach())).override_failure_message("%s cannot be walked to" % path).is_true()
	for e in zone.get_node("Actors/IceCavesRoomsCamp").get_children():
		if e is SliceEnemy:
			assert_bool(_reached(seen, (e as Node2D).global_position, 40.0)).is_true()
	# the den is sealed until the hall's three are freed (the audit of #555, N1): the hall cannot be run past
	var wyrm := zone.get_node("Actors/RimeWyrmCamp/Wyrm") as RimeWyrm
	assert_bool(_reached(seen, wyrm.global_position, 40.0)).override_failure_message("the den is open before the hall").is_false()
	SaveGame.set_flag("camp_cleared:ice_caves_rooms")
	Village.changed.emit("camp_cleared:ice_caves_rooms")
	await _ticks(2)
	seen = _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, wyrm.global_position, 40.0)).is_true()
	assert_bool(_reached(seen, zone.spawn_position("chamber"), 12.0)).override_failure_message("the ice wall is open").is_false()
	# the shutter: shut, the mouth does not reach the corridor's foot except round through the caves; open, it does
	var shutter := zone.get_node("Props/If_shutter_shut") as Conditional
	assert_bool(shutter.visible).is_true()
	(zone.get_node("Actors/ShutterLever") as SealLever).pull()
	await _ticks(2)
	assert_bool(shutter.visible).is_false()
	assert_bool(SaveGame.has_flag("ice_caves_shortcut_open")).is_true()
	# the ice wall melts once the Wyrm is freed
	SaveGame.set_flag("camp_cleared:rime_wyrm")
	Village.changed.emit("camp_cleared:rime_wyrm")
	await _ticks(2)
	seen = _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, zone.spawn_position("chamber"), 12.0)).is_true()
	assert_bool(_reached(seen, (zone.get_node("Actors/If_frost_shard/FrostShard") as Node2D).global_position, 60.0)).is_true()

# --- the draught and the icicle ---------------------------------------------------------------------
func test_the_draught_runs_calm_tell_gust_and_shelters_in_the_lee() -> void:
	var zone := _caves("gallery")
	await _ticks(2)
	var d := zone.get_node("Draughts/GalleryDraught") as Draught
	assert_vector(d.wind).is_equal(Vector2.DOWN)
	d.clock = 0.0
	assert_str(d.state()).is_equal("calm")
	assert_float(d.until_gust()).is_equal_approx(d.calm + d.tell, 0.001)
	d.clock = d.calm + 0.1
	assert_str(d.state()).is_equal("tell")
	d.clock = d.calm + d.tell + 0.1
	assert_str(d.state()).is_equal("gust")
	assert_float(d.until_gust()).is_equal(0.0)
	# in the open: exposed; right below the rock: in its lee
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/ice_caves.json"))
	var rock: Array = plan.rocks[0].rect
	var lee := Vector2(rock[0] + rock[2] * 0.5, rock[1] + rock[3] + 4) * 3.0
	assert_bool(d.exposed(lee, [_player.get_rid()])).is_false()
	var open := Vector2(208, 500) * 3.0
	assert_bool(d.exposed(open, [_player.get_rid()])).is_true()
	# a gust shoves an exposed player downwind and leaves a sheltered one where she stands
	_player.global_position = open
	d.clock = d.calm + d.tell + 0.05
	await _ticks(10)
	assert_float(_player.global_position.y).is_greater(open.y + 40.0)
	_player.global_position = lee
	d.clock = d.calm + d.tell + 0.05
	await _ticks(10)
	assert_float(_player.global_position.distance_to(lee)).is_less(3.0)

func test_the_gallery_asks_for_the_icicle() -> void:
	var zone := _caves("gallery")
	await _ticks(2)
	var d := zone.get_node("Draughts/GalleryDraught") as Draught
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/ice_caves.json"))
	var rock: Array = plan.rocks[0].rect
	var gallery: Array = plan.rooms.filter(func(r: Dictionary) -> bool: return r.id == "gallery")[0].rect
	# a calm and its tell, walking and rolling at every charge (two at once, then one back every ROLL_RECHARGE,
	# each roll counted whole and with the roll's own ease, actors/player.gd), do not carry the player from the
	# rock's lee out of the lane: the icicle is required. With it down, each hop (rock to the block's lee, the
	# block to the lane's end) fits in one window on foot
	var walk := _player.walk_speed
	var t := d.calm + d.tell
	var window := t * walk
	var roll := 0.0                              # texels one roll carries, the ease of player.gd integrated
	for k in 420:
		roll += Player.ROLL_SPEED * (0.55 + 0.45 * (1.0 - (k + 0.5) / 420.0)) * Player.ROLL_TIME / 420.0
	var charges := Player.ROLL_CHARGES + int(floor(t / Player.ROLL_RECHARGE))
	var rolls := charges * (roll - walk * Player.ROLL_TIME)
	assert_int(charges).is_equal(4)
	var rock_foot := float(rock[1] + rock[3]) * 3.0
	var lane_end := float(gallery[1]) * 3.0
	assert_float(rock_foot - lane_end).is_greater(window + rolls)
	var icicle := zone.get_node("Actors/GalleryIcicle") as Icicle
	var block_foot := icicle.global_position.y
	assert_float(rock_foot - (block_foot + d.lee)).is_less(window)
	assert_float(block_foot - lane_end).is_less(window)
	# the icicle is in bow range from right under the rock (a body's height below its foot)
	var reach := Arrow.SPEED * Arrow.LIFETIME
	assert_float(rock_foot + PLAYER_R + PLAYER_UP - (block_foot - icicle.block.y * 0.5) - Icicle.HIT_RADIUS).is_less(reach)

func test_an_arrow_brings_the_icicle_down_for_good() -> void:
	var zone := _caves("gallery")
	await _ticks(2)
	var icicle := zone.get_node("Actors/GalleryIcicle") as Icicle
	var spot := icicle.global_position + Vector2(0, -icicle.block.y * 0.5)
	var d := zone.get_node("Draughts/GalleryDraught") as Draught
	var below := spot + Vector2(0, icicle.block.y * 0.5 + 15.0)
	assert_bool(d.sheltered(below, [_player.get_rid()])).is_false()
	var arrow: Arrow = load("res://actors/arrow.gd").new()
	zone.actors.add_child(arrow)
	arrow.setup(spot + Vector2(0, 150), 20.0, Vector2.UP, _player)
	await _ticks(30)
	assert_bool(icicle.down).is_true()
	assert_bool(SaveGame.has_flag("ice_caves_icicle_gallery")).is_true()
	await _ticks(2)
	assert_bool(d.sheltered(below, [_player.get_rid()])).is_true()
	assert_bool(_stands(zone.get_world_2d().direct_space_state, spot)).is_false()
	# the next visit finds it down
	_caves("start")
	await _ticks(2)
	assert_bool((Zones.current.get_node("Actors/GalleryIcicle") as Icicle).down).is_true()

# --- the Rime Wyrm ----------------------------------------------------------------------------------
const DT := 0.05

func _wyrm() -> RimeWyrm:
	var zone := _caves("den")
	var w := zone.get_node("Actors/RimeWyrmCamp/Wyrm") as RimeWyrm
	w.set_physics_process(false)          # stepped by hand below
	w.target = _player
	return w

func _run(w: RimeWyrm, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		w.step(DT)

## Steps until the Wyrm is in `state`; returns the seconds it took (-1 after `limit`).
func _until(w: RimeWyrm, state: String, limit := 12.0) -> float:
	var t := 0.0
	while w.state != state:
		if t > limit:
			return -1.0
		w.step(DT)
		t += DT
	return t

func _wake(w: RimeWyrm, at: Vector2) -> void:
	_player.global_position = at
	assert_float(_until(w, "waking", 0.2)).is_greater_equal(0.0)
	assert_float(_until(w, "surfaced")).is_equal_approx(RimeWyrm.WAKE_TIME, DT * 1.5)

func test_the_wyrm_sleeps_until_the_player_steps_into_the_den_then_surfaces() -> void:
	var w := _wyrm()
	_run(w, 2.0)
	assert_str(w.state).is_equal("asleep")
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()           # asleep: it glances
	_wake(w, w.home + Vector2(0, 150))
	assert_int(w.collision_layer).is_equal(4)
	assert_bool(w.take_hit(1, Vector2.UP)).is_true()
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP - 1)

func test_the_wyrm_breathes_frost_that_hurts_as_it_sets_then_shelters() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	_run(w, RimeWyrm.BREATH_AT + DT)
	assert_int(w.creeping().size()).is_equal(1)
	var patch: Vector2 = w.creeping()[0].at
	assert_vector(patch).is_equal(_player.global_position)
	var hp := _player.hp
	_run(w, RimeWyrm.PATCH_TELL[0] + DT)
	assert_int(w.creeping().size()).is_equal(0)
	assert_int(_player.hp).is_equal(hp - 1)                     # it set under her feet
	assert_bool(w.on_rime(patch)).is_true()
	# set rime is the one floor it cannot break through: a burst aimed there comes out past its edge
	assert_float(w.burst_spot(patch).distance_to(patch)).is_greater(RimeWyrm.BURST_RADIUS)
	# it thaws (the player out of the den, so no new breath lands on the same spot)
	_player.global_position = w.home + Vector2(0, 900)
	_run(w, RimeWyrm.RIME_TIME + RimeWyrm.THAW + 0.2)
	assert_bool(w.on_rime(patch)).is_false()

func test_the_wyrm_dives_hunts_tells_and_bursts_and_only_counts_hits_surfaced() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	assert_float(_until(w, "dive")).is_equal_approx(RimeWyrm.SURFACED[0], DT * 1.5)
	assert_int(w.collision_layer).is_equal(0)
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_float(_until(w, "under")).is_equal_approx(RimeWyrm.DIVE, DT * 1.5)
	# off the rime it breathed, so the burst is aimed at her
	var stand := w.home + Vector2(-240, 90)
	_player.global_position = stand
	var before := w.global_position.distance_to(stand)
	_run(w, 0.5)
	assert_float(w.global_position.distance_to(stand)).is_less(before)
	assert_float(_until(w, "tell") + 0.5).is_equal_approx(RimeWyrm.UNDER[0], DT * 1.5)
	assert_vector(w.spot).is_equal(stand)
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	# out of the ring before it breaks: no harm
	_player.global_position = w.spot + Vector2(RimeWyrm.BURST_RADIUS + 30.0, 0)
	_player._iframe_t = 0.0
	var hp := _player.hp
	assert_float(_until(w, "burst")).is_equal_approx(RimeWyrm.TELL[0], DT * 1.5)
	assert_int(_player.hp).is_equal(hp)
	assert_float(_until(w, "surfaced")).is_equal_approx(RimeWyrm.BURST, DT * 1.5)

func test_a_burst_under_the_player_costs_two_hearts() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	assert_float(_until(w, "under")).is_greater(0.0)
	_player.global_position = w.home + Vector2(240, -60)
	assert_float(_until(w, "tell")).is_greater(0.0)
	_player._iframe_t = 0.0
	var hp := _player.hp
	assert_float(_until(w, "burst")).is_greater(0.0)
	assert_int(_player.hp).is_equal(hp - 2)

func test_the_wyrm_turns_at_half_strength_is_freed_at_none_and_heals_when_left() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	for i in RimeWyrm.MAX_HP - RimeWyrm.PHASE2_AT:
		w.take_hit(1, Vector2.UP)
	assert_int(w.phase).is_equal(2)
	# phase 2: shorter windows, two patches
	assert_float(_until(w, "dive")).is_less(RimeWyrm.SURFACED[0])
	# left: whole and asleep at home 3 s after the player is out of the den
	_player.global_position = w.home + Vector2(0, 900)
	_run(w, RimeWyrm.HOME_HEAL_TIME + 0.1)
	assert_str(w.state).is_equal("asleep")
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP)
	assert_int(w.phase).is_equal(1)
	assert_vector(w.global_position).is_equal(w.home)
	# freed, and paid for as a boss, once
	_wake(w, w.home + Vector2(0, 150))
	var freed := [false]
	w.died.connect(func() -> void: freed[0] = true)
	var glint := int(SaveGame.data.glint)
	for i in RimeWyrm.MAX_HP:
		w.take_hit(1, Vector2.UP)
	assert_bool(freed[0]).is_true()
	assert_str(w.state).is_equal("freed")
	assert_bool(w.is_in_group("enemy")).is_false()
	assert_bool(SaveGame.has_flag("camp_cleared:rime_wyrm")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint + GlintCache.fight_glint("boss"))

# --- the Wyrm's fairness (the audit of #555: S1, S2, N2, N3, N6) ----------------------------------------
func _set_patch(w: RimeWyrm, at: Vector2) -> void:
	w.patches.append({"at": at, "t": 0.0, "set": true})

## A burst aimed at a player who stands on set rime: the spot is off every patch, and she takes nothing.
func _burst_at_player_on_rime(w: RimeWyrm) -> void:
	_player._iframe_t = 0.0
	var hp := _player.hp
	w.spot = w.burst_spot(_player.global_position)
	assert_bool(w.on_rime(w.spot)).override_failure_message("the burst comes up through rime at %s" % w.spot).is_false()
	w._burst()
	assert_int(_player.hp).override_failure_message("hit on rime at %s" % _player.global_position).is_equal(hp)

func test_set_rime_shelters_from_the_burst_anywhere_on_it() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	var c := w.home + Vector2(-150, 60)
	_set_patch(w, c)
	for off: float in [0.0, 20.0, 40.0, 60.0, 80.0]:
		for dir: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2(-0.6, 0.8)]:
			_player.global_position = c + dir * off
			assert_bool(w.on_rime(_player.global_position)).is_true()
			_burst_at_player_on_rime(w)
	# off the rime a burst still hits
	_player.global_position = c + Vector2(RimeWyrm.PATCH_RADIUS + 40.0, 0)
	_player._iframe_t = 0.0
	var hp := _player.hp
	w.spot = w.burst_spot(_player.global_position)
	w._burst()
	assert_int(_player.hp).is_equal(hp - 2)

func test_two_patches_never_let_it_up_through_rime() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	# phase 2 lays them PATCH_BESIDE apart, never overlapping; and even two that overlap leave no burst on rime
	assert_float(RimeWyrm.PATCH_BESIDE).is_greater_equal(2.0 * RimeWyrm.PATCH_RADIUS)
	var a := w.home + Vector2(-120, 40)
	var b := a + Vector2(RimeWyrm.PATCH_RADIUS * 1.5, 0)
	_set_patch(w, a)
	_set_patch(w, b)
	for p: Vector2 in [a, b, (a + b) * 0.5, a + Vector2(0, 60), b + Vector2(40, -40), a + Vector2(-70, 0)]:
		_player.global_position = p
		_burst_at_player_on_rime(w)

func test_phase_two_breath_lays_two_separate_patches_inside_the_den() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	for i in RimeWyrm.MAX_HP - RimeWyrm.PHASE2_AT:
		w.take_hit(1, Vector2.UP)
	assert_float(_until(w, "surfaced")).is_greater_equal(0.0)
	# at the den's south-west corner, in its slack: the patches still lie inside it
	var r := w.arena_global()
	_player.global_position = Vector2(r.position.x - 12.0, r.end.y + 12.0)
	_run(w, RimeWyrm.BREATH_AT + DT)
	var laid := w.creeping()
	assert_int(laid.size()).is_equal(2)
	for patch: Dictionary in laid:
		assert_bool(r.grow(0.5).has_point(patch.at)).override_failure_message("a patch at %s outside %s" % [patch.at, r]).is_true()
	assert_float((laid[0].at as Vector2).distance_to(laid[1].at)).is_greater_equal(2.0 * RimeWyrm.PATCH_RADIUS)

func test_phase_one_rings_and_patches_can_be_walked_out_of() -> void:
	# from the middle, at Bramble's own walk, with a quarter of a second to see it start
	var react := 0.25
	var walk := _player.walk_speed
	assert_float(walk).is_greater(70.0)
	assert_float(walk * (RimeWyrm.PATCH_TELL[0] - react)).is_greater(RimeWyrm.PATCH_RADIUS)
	assert_float(walk * (RimeWyrm.TELL[0] - react)).is_greater(RimeWyrm.BURST_RADIUS)
	# and on the real floor: a patch laid at her feet, she walks straight out and is not touched
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	_player.global_position = w.home + Vector2(-90, 120)
	var start := _player.global_position
	_run(w, RimeWyrm.BREATH_AT + DT)
	assert_int(w.creeping().size()).is_equal(1)
	var hp := _player.hp
	var t := 0.0
	while w.creeping().size() > 0:
		if t >= react:
			_player.global_position = start + Vector2(walk * (t - react), 0)
		w.step(DT)
		t += DT
	assert_int(_player.hp).is_equal(hp)

func test_from_the_doorway_every_arrow_glances_and_a_step_in_does_not_stop_the_heal() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	var door := (Zones.current.get_node("Spawns/den") as Marker2D).global_position
	_player.global_position = door
	assert_bool(w.player_in_arena()).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	w.take_hit(1, Vector2.UP)
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP)
	# in and out of the doorway, a frame in for every 2 s out: it still goes home whole
	_player.global_position = w.home + Vector2(0, 150)
	w.take_hit(3, Vector2.UP)
	var t := 0.0
	while t < RimeWyrm.HOME_HEAL_TIME * 3.0 and w.state != "asleep":
		_player.global_position = door if fmod(t, 2.0) > DT else w.home + Vector2(0, 150)
		w.step(DT)
		t += DT
	assert_str(w.state).is_equal("asleep")
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP)

func test_a_long_wait_outside_the_den_does_not_send_the_woken_wyrm_home_on_the_first_frame_out() -> void:
	# its away-clock ran while it slept (the audit of #564): after a minute in the caves, one frame outside the
	# den in the first minute of the fight sent it home whole at once, not after HOME_HEAL_TIME
	var w := _wyrm()
	var door := (Zones.current.get_node("Spawns/den") as Marker2D).global_position
	_player.global_position = door
	_run(w, 60.0)
	assert_str(w.state).is_equal("asleep")
	assert_float(w._away_t).is_equal(0.0)
	_wake(w, w.home + Vector2(0, 150))
	assert_bool(w.take_hit(3, Vector2.UP)).is_true()
	_player.global_position = door
	w.step(DT)
	assert_str(w.state).is_not_equal("asleep")
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP - 3)
	# and the rule itself stands: HOME_HEAL_TIME outside, and it is home and whole
	_run(w, RimeWyrm.HOME_HEAL_TIME)
	assert_str(w.state).is_equal("asleep")
	assert_int(w.hp).is_equal(RimeWyrm.MAX_HP)

func test_the_freed_wyrm_lies_calm_at_home_now_and_on_every_later_visit() -> void:
	var w := _wyrm()
	_wake(w, w.home + Vector2(0, 150))
	assert_float(_until(w, "under")).is_greater(0.0)
	_run(w, 0.5)
	assert_vector(w.global_position).is_not_equal(w.home)
	assert_float(_until(w, "surfaced")).is_greater(0.0)
	for i in RimeWyrm.MAX_HP:
		w.take_hit(1, Vector2.UP)
	assert_str(w.state).is_equal("freed")
	assert_vector(w.global_position).is_equal(w.home)
	var zone := _caves("den")
	await _ticks(2)
	var picture := zone.get_node("Props/If_freed_wyrm") as Conditional
	assert_bool(picture.visible).is_true()
	assert_object(zone.get_node_or_null("Actors/RimeWyrmCamp/Wyrm")).is_null()

func test_after_the_cup_the_lead_sends_the_player_back_to_the_warden() -> void:
	_finish(SLICE + ["a1_the_torn_roof", "a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_choked_well", SNOUT,
		"a1_a_cup_by_the_stove"])
	SaveGame.set_flag("first_night_won")
	# A ring of our own starts at the ring's report since #554; a save without it still gets a lead to the warden
	assert_str(Quests.lead().get("text", "")).contains("a ring of its own")
	Quests.notify("talk:hut_warden")
	assert_str(Quests.state("a1_the_training_yard")).is_equal("active")
	assert_str(Quests.lead().get("text", "")).not_contains("a ring of its own")

# --- the quests -------------------------------------------------------------------------------------
func test_under_the_snout_and_the_cup_play_out_on_the_scenes() -> void:
	_finish(SLICE + ["a1_the_torn_roof", "a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_choked_well"])
	SaveGame.set_flag("shard_home:woodland")
	Quests.notify("talk:hut_warden")
	Quests.notify("talk:ice_cutter")
	var zone := _caves()
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("rooms")
	var camp := zone.get_node("Actors/IceCavesRoomsCamp") as Camp
	for e in camp.get_children():
		if e is SliceEnemy:
			_player.global_position = (e as Node2D).global_position + Vector2(48, 0)
			e.take_hit(int(e.hp) * 2, Vector2.RIGHT, 0.0)
	await get_tree().create_timer(0.3).timeout
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("wyrm")
	var tam := zone.get_node("Actors/If_Tam/Tam") as Interactable
	assert_bool(tam.is_visible_in_tree()).is_true()
	assert_bool(zone.get_node("Actors/If_frost_shard").visible).is_false()
	var w := zone.get_node("Actors/RimeWyrmCamp/Wyrm") as RimeWyrm
	w.set_physics_process(false)
	w.target = _player
	_wake(w, w.home + Vector2(0, 150))
	for i in RimeWyrm.MAX_HP:
		w.take_hit(1, Vector2.UP)
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("tam")
	await _ticks(2)
	assert_bool(zone.get_node("Props/If_ice_wall").visible).is_false()
	Quests.notify("talk:tam")
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("shard")
	await _ticks(2)
	assert_bool(zone.get_node("Actors/If_frost_shard").visible).is_true()
	Quests.notify("talk:frost_shard")
	assert_bool(SaveGame.has_flag("shard_taken:frostline")).is_true()
	await _ticks(2)
	assert_bool(tam.is_visible_in_tree()).is_false()           # she follows the light out
	assert_bool(zone.get_node("Props/If_shard").visible).is_false()
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(SNOUT)).is_equal("done")
	assert_str(Quests.lead().get("text", "")).contains("Tam is warming up")
	# Tam at the Col hut; the warden starts the cup, Tam finishes it
	assert_bool(Zones.go_to("frostline", "start")).is_true()
	assert_bool(Zones.current.get_node("Actors/If_TamAtTheHut/TamAtTheHut").is_visible_in_tree()).is_true()
	Quests.notify("talk:hut_warden")
	assert_str(Quests.current_step("a1_a_cup_by_the_stove").get("id", "")).is_equal("tam")
	Quests.notify("talk:tam")
	assert_str(Quests.state("a1_a_cup_by_the_stove")).is_equal("done")
	assert_bool(SaveGame.has_flag("folk:tam")).is_true()

func test_going_down_in_the_caves_costs_a_little_glint_never_progress() -> void:
	_finish(SLICE + ["a1_bread_for_the_bothy", "a1_the_ring_is_shut"])
	SaveGame.data.quests[SNOUT] = {"state": "active", "step": 3}
	SaveGame.set_flag("camp_cleared:ice_caves_rooms")
	SaveGame.set_flag("ice_caves_icicle_gallery")
	SaveGame.set_flag("ice_caves_shortcut_open")
	SaveGame.data.glint = 100
	var zone := _caves("den")
	var left := GlintCache.drop("ice_caves", Vector2(600, 400))
	assert_int(left).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(100 - left)
	zone = _caves("start")
	await _ticks(2)
	assert_str(Quests.current_step(SNOUT).get("id", "")).is_equal("wyrm")
	assert_int(zone.get_node("Actors/IceCavesRoomsCamp").get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion()).size()).is_equal(0)
	assert_bool((zone.get_node("Actors/GalleryIcicle") as Icicle).down).is_true()
	assert_bool(zone.get_node("Props/If_shutter_shut").visible).is_false()

# --- the bothy stove --------------------------------------------------------------------------------
func test_the_bothy_stove_rests_for_nothing() -> void:
	_finish(SLICE + ["a1_bread_for_the_bothy"])
	assert_bool(Zones.go_to("frostline", "start")).is_true()
	var stove := Zones.current.get_node("Actors/BothyStove") as RestSpot
	assert_str(stove.verb).is_equal("Rest")
	_player.global_position = stove.global_position + Vector2(0, 20)
	_player.hp = 2
	SaveGame.data.glint = 40
	var quests: Dictionary = SaveGame.data.quests.duplicate(true)
	await _ticks(2)
	assert_bool(stove.usable()).is_true()
	stove.interact()
	await _ticks(2)
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	assert_dict(SaveGame.data.quests).is_equal(quests)
	assert_bool(FileAccess.file_exists(SAVE)).is_true()
