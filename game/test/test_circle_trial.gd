extends GdUnitTestSuite
## The circle's trial (docs/vision/regions/circle-trial.md; game/data/plans/circle_trial.json,
## tools/gen_circle_trial.py, world/circle_trial.gd): in the test build only, under its tag; the scene is what
## its plan writes and its rounds are what data/camps.json lists; The circle wakes is offered at the lantern
## only with the three great shards home and the trial in the build; the woodland's door into the ring is shut
## until the quest has started; nothing wakes before the light is carried to the stones; each round begins
## when the player stands in the ring, after its prelude, and is cleared by its last creature; the Frostline's
## round has the draught and no other has; the Brackens' round is dark, its cup stones take a light then and
## only then, and its creatures are only hurt in that light; going down keeps the cleared rounds and is tried
## again from the circle's edge; the trial stood wakes Cairn, whose talk ends the quest with its rewards; the
## whole of it survives a save and a load in the middle; reduced motion.

const SAVE := "user://test_circle_trial_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const QUEST := "a1_the_circle_wakes"
const ROUNDS := ["circle_round_woodland", "circle_round_frostline", "circle_round_brackens"]
const STONES := ["CupStoneNe", "CupStoneSe", "CupStoneNw", "CupStoneSw"]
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
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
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

func _three_shards() -> void:
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)

## The quest at its step `step` (0 stones, 1 trial, 2 cairn), with the three shards home.
func _at_step(step: int) -> void:
	_finish(SLICE)
	_three_shards()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}

func _circle(spawn := "start") -> Zone:
	assert_bool(Zones.go_to("circle_trial", spawn)).is_true()
	return Zones.current

func _trial(zone: Zone) -> CircleTrial:
	return zone.get_node("Trial") as CircleTrial

func _camp(zone: Zone) -> Camp:
	return zone.get_node("Actors/CircleTrialCamp") as Camp

func _stone(zone: Zone, id: String) -> CircleStone:
	return zone.get_node("Actors/" + id) as CircleStone

## Runs the trial's own clock for `seconds` (its step, by hand, as the brazier's tests step a brazier).
func _run(trial: CircleTrial, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		trial.step(0.1)
		t += 0.1

## Stands the player in the ring and takes the trial through the round's prelude to its fight.
func _into_fight(zone: Zone, trial: CircleTrial) -> void:
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_str(trial.state).is_equal("prelude")
	_run(trial, float(trial.rounds[trial.index].get("prelude", CircleTrial.PRELUDE)) + 0.2)
	assert_str(trial.state).is_equal("fight")

## Frees the creatures of the round under way with hits that count (a dark round's in a cup stone's light).
func _free_round(zone: Zone, trial: CircleTrial) -> void:
	var light := _stone(zone, "CupStoneNe")
	for c in trial.creatures(trial.index):
		c.set_physics_process(false)
		c.set("target", _player)
		if c is DarkCreature:
			if not light.burning():
				light.catch_fire()
			_player.global_position = light.global_position + Vector2(48, 0)
			c.global_position = light.global_position + Vector2(-30, 0)
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()
	trial.step(0.0)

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

## The ground the player can walk to from `from` (a flood over a STEP grid), as {cell: true}.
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
func test_the_trial_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has("circle_trial")).is_false()
	assert_str(String(TestBuild.zones().get("circle_trial", ""))).is_equal("res://zones/circle_trial/circle_trial.tscn")
	assert_bool(Quests.has_flag("zone_built:circle_trial")).is_true()
	var zone := _circle()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	# outside the test build the zone is not there at all, exactly as the barrow is not
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:circle_trial")).is_false()
	assert_bool(Zones.has_zone("circle_trial")).is_false()
	assert_bool(Zones.has_zone("the_barrow")).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_circle_trial.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

func test_the_rounds_are_what_the_camp_table_and_the_plan_say() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/circle_trial.json"))
	var rooms := Camp.rooms_of("circle_trial")
	assert_int(rooms.size()).is_equal(3)
	var zone := _circle()
	var camp := _camp(zone)
	var in_scene: Array = camp.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy).map(func(c: Node) -> String: return String(c.name))
	var listed := {}
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var planned: Dictionary = plan.camp.rounds[i]
		assert_str(String(room.id)).is_equal(ROUNDS[i])
		assert_str(String(planned.id)).is_equal(ROUNDS[i])
		assert_int((room.creatures as Array).size()).is_equal((planned.enemies as Array).size())
		for j in (room.creatures as Array).size():
			var creature_name := String(room.creatures[j])
			assert_bool(listed.has(creature_name)).override_failure_message("%s is in two rounds" % creature_name).is_false()
			listed[creature_name] = true
			var c := camp.get_node_or_null(creature_name) as SliceEnemy
			assert_object(c).override_failure_message("no %s in the scene" % creature_name).is_not_null()
			assert_str(c.role).is_equal(String(planned.enemies[j][2]))
			assert_vector(c.position).is_equal(Vector2(planned.enemies[j][0], planned.enemies[j][1]) * 3.0)
			# a dark round's creatures are creatures of the dark, and only a dark round's
			assert_bool(c is DarkCreature).is_equal(bool(room.get("dark", false)))
		# a round's draught is a draught of the scene
		if room.has("draught"):
			assert_object(zone.get_node_or_null(String(room.draught)) as Draught).is_not_null()
	assert_int(listed.size()).is_equal(in_scene.size())
	# the three rounds are the three fights the regions already had: the shard crows, the draught hall's three and
	# the barrow chamber's three, role for role
	var crows: Node = (load("res://zones/woodland/col_crows_camp.tscn") as PackedScene).instantiate()
	var crow_roles: Array = crows.get_node("Camp").get_children().filter(func(c: Node) -> bool: return c is SliceEnemy).map(func(c: Node) -> String: return String(c.role))
	crows.free()
	var caves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/ice_caves.json"))
	var barrow: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/the_barrow.json"))
	var want := [crow_roles, _roles_of(caves, "ice_caves_rooms"), _roles_of(barrow, "barrow_rooms")]
	for i in 3:
		var got: Array = (plan.camp.rounds[i].enemies as Array).map(func(e: Array) -> String: return String(e[2]))
		got.sort()
		(want[i] as Array).sort()
		assert_array(got).override_failure_message("round %d is %s, its region's fight is %s" % [i + 1, got, want[i]]).is_equal(want[i])

func _roles_of(plan: Dictionary, camp_id: String) -> Array:
	for camp: Dictionary in plan.camps:
		if String(camp.id) == camp_id:
			return (camp.enemies as Array).map(func(e: Array) -> String: return String(e[2]))
	return []

func test_the_numbers_are_the_regions_own() -> void:
	# the draught is the ice caves' hall draught, the cup stones the barrow chamber's braziers: no new numbers
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/circle_trial.json"))
	var caves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/ice_caves.json"))
	var barrow: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/the_barrow.json"))
	var hall: Dictionary = (caves.draughts as Array).filter(func(d: Dictionary) -> bool: return String(d.id) == "hall_draught")[0]
	var ours: Dictionary = plan.draughts[0]
	for key: String in ["calm", "tell", "gust", "push"]:
		assert_float(float(ours[key])).override_failure_message(key).is_equal(float(hall[key]))
	assert_float(float(ours.rect[2])).is_equal(float(hall.rect[3]))        # the lane's width, across the wind
	var chamber: Dictionary = (barrow.braziers as Array).filter(func(b: Dictionary) -> bool: return String(b.id) == "chamber_brazier_s")[0]
	for stone: Dictionary in plan.stones:
		assert_float(float(stone.burn)).is_equal(float(chamber.burn))
		assert_float(float(stone.radius)).is_equal(float(chamber.radius))

# --- the quest at the lantern ------------------------------------------------------------------------
func test_the_lantern_offers_the_quest_only_with_three_shards_home_and_the_trial_built() -> void:
	_finish(SLICE)
	SaveGame.set_flag("shard_home:woodland")
	SaveGame.set_flag("shard_home:brackens")
	# two shards: nothing, and no "!" over the lantern for it
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.lead().get("text", "")).not_contains("stone circle")
	# three, in a build without the trial: still nothing, and the lead says the circle is asleep
	SaveGame.set_flag("shard_home:frostline")
	_finish(["a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_training_yard", "a1_under_the_snout", "a1_a_cup_by_the_stove",
		"a1_the_choked_well", "a1_the_torn_roof", "a1_the_scattered_flock", "a1_the_cut_rope", "a1_the_road_west"])
	var path := String(Zones.table["circle_trial"])
	Zones.table.erase("circle_trial")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.lead().get("text", "")).contains("The stone circle is still asleep")
	# three, with the trial built (the test build): the lead sends the player to the lantern, and it starts there
	Zones.table["circle_trial"] = path
	assert_str(Quests.lead().get("title", "")).is_equal("The stone circle")
	assert_str(Quests.lead().get("text", "")).contains("Look at the lantern on the square")
	assert_str(" ".join(Dialogue.lines_for("shard_lantern"))).contains("Three great shards hum together")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.tracked_text()).is_equal("The circle wakes: Carry the lantern's light to the stone circle")
	# and with the circle awake the tracker is not blank: the story waits for the wolf moon
	_finish([QUEST])
	assert_str(Quests.lead().get("title", "")).is_equal("The stone circle")
	assert_str(Quests.lead().get("text", "")).contains("The circle is awake and Cairn has joined")

func test_the_frostline_shard_starts_the_circle_and_the_stove_returns_to_it() -> void:
	_finish(SLICE)
	_finish(["a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_training_yard",
		"a1_the_scattered_flock", "a1_the_cut_rope", "a1_the_road_west"])
	SaveGame.set_flag("shard_home:woodland")
	SaveGame.set_flag("shard_home:brackens")
	# The two strands meet after the ram and the ice caves, before any gear purchases.
	SaveGame.data.glint = 318
	for event: String in ["talk:hut_warden", "talk:ice_cutter", "enter:ice_caves", "camp:ice_caves_rooms",
			"camp:rime_wyrm", "talk:tam", "talk:frost_shard"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_true()
	assert_str(Quests.current_step("a1_under_the_snout").get("id", "")).is_equal("lantern")
	assert_bool(SaveGame.has_flag("shard_home:frostline")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_int(int(SaveGame.data.glint)).is_equal(318)

	# One visit sets the last shard and starts the circle in the same event.
	assert_bool(Quests.notify("talk:shard_lantern")).is_true()
	assert_str(Quests.state("a1_under_the_snout")).is_equal("done")
	assert_bool(SaveGame.has_flag("shard_home:frostline")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("stones")
	assert_str(Quests.tracked_id()).is_equal(QUEST)
	assert_int(int(SaveGame.data.glint)).is_equal(378)
	assert_bool(Quests.notify("talk:shard_lantern")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(378)

	assert_bool(Quests.notify("talk:hut_warden")).is_true()
	assert_str(Quests.tracked_id()).is_equal("a1_a_cup_by_the_stove")
	assert_str(Quests.current_step("a1_a_cup_by_the_stove").get("id", "")).is_equal("tam")
	assert_int(int(SaveGame.data.glint)).is_equal(378)
	assert_bool(Quests.notify("talk:tam")).is_true()
	assert_str(Quests.state("a1_a_cup_by_the_stove")).is_equal("done")
	assert_bool(SaveGame.has_flag("folk:tam")).is_true()
	assert_bool(SaveGame.has_flag("region_free:frostline")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(398)
	assert_str(Quests.tracked_id()).is_equal(QUEST)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("stones")
	assert_bool(Quests.notify("talk:hut_warden")).is_false()
	assert_bool(Quests.notify("talk:tam")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(398)

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_trial() -> void:
	_at_step(1)
	Zones.table.erase("circle_trial")
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")

# --- the way in --------------------------------------------------------------------------------------
func test_the_woodlands_ring_is_the_door_and_it_is_shut_until_the_quest_starts() -> void:
	_finish(SLICE)
	_three_shards()
	assert_bool(Zones.go_to("woodland", "stones")).is_true()
	var woodland: Zone = Zones.current
	await _ticks(2)
	var door := woodland.get_node("Doors/ToCircleTrial") as Door
	assert_str(door.target_zone).is_equal("circle_trial")
	assert_str(door.target_spawn).is_equal("woodland")
	# it stands in the middle of the woodland's own ring of stones
	var stones: Array = []
	for i in range(1, 8):
		stones.append((woodland.get_node("Base/Objects/stone-%d" % i) as Node2D).global_position)
	var middle := Vector2.ZERO
	for at: Vector2 in stones:
		middle += at / float(stones.size())
	assert_float(door.global_position.distance_to(middle)).is_less(36.0)
	# shut with the three shards home and the quest not yet taken at the lantern
	assert_bool(door.is_open()).is_false()
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_bool(door.is_open()).is_true()
	# and it stays open afterwards: Cairn stands in the ring
	_finish([QUEST])
	assert_bool(door.is_open()).is_true()
	# shut in a build without the trial, whatever the save says
	Zones.table.erase("circle_trial")
	assert_bool(door.is_open()).is_false()
	Zones.table["circle_trial"] = String(TestBuild.zones().circle_trial)
	# the door can be walked to from where the trial's door back puts the player, and that spot is outside it
	var back := woodland.spawn_position("circle_trial")
	assert_float(back.distance_to(door.global_position)).is_greater(72.0)
	var seen := _reach(woodland, back)
	assert_bool(_reached(seen, door.global_position, 12.0)).is_true()
	assert_bool(_reached(seen, woodland.spawn_position("crossroads"), 18.0)).is_true()

func test_the_two_doors_meet() -> void:
	_at_step(0)
	var zone := _circle("woodland")
	await _ticks(2)
	assert_str(String(SaveGame.data.zone)).is_equal("circle_trial")
	# the woodland's door brings the player onto the path, outside the ring, and nothing has begun
	var trial := _trial(zone)
	assert_bool(trial.in_ring(_player.global_position)).is_false()
	assert_vector(zone.spawn_position("woodland")).is_equal(zone.spawn_position("start"))
	var out := zone.get_node("Doors/ToWoodland") as Door
	assert_str(out.target_zone).is_equal("woodland")
	assert_bool(out.is_open()).is_true()
	assert_float(out.global_position.distance_to(_player.global_position)).is_greater(30.0)
	var woodland: Zone = (load("res://zones/woodland/woodland.tscn") as PackedScene).instantiate()
	assert_object(woodland.get_node_or_null("Spawns/" + out.target_spawn)).is_not_null()
	woodland.free()

func test_every_place_can_be_walked_to() -> void:
	_at_step(0)
	var zone := _circle()
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("start"))
	for spawn: String in ["edge", "ring"]:
		assert_bool(_reached(seen, zone.spawn_position(spawn), 9.0)).override_failure_message(spawn).is_true()
	# the stone at the edge, every cup stone and the stone in the middle are within a prompt's reach of walked ground
	var edge := zone.get_node("Actors/CircleStones") as Interactable
	assert_bool(_reached(seen, edge.global_position, Interactable.REACH)).is_true()
	for id: String in STONES:
		assert_bool(_reached(seen, _stone(zone, id).global_position, Interactable.REACH * 0.6)).override_failure_message(id).is_true()
	assert_bool(_reached(seen, _trial(zone).global_position, Interactable.REACH * 0.6)).is_true()
	# and every creature's home is on walked ground, with room for its own body (a circle of its own radius round
	# its feet, enemies/slice_enemy.gd) and a texel to spare: none stands against a stone
	var space := zone.get_world_2d().direct_space_state
	for c in _camp(zone).get_children():
		if c is SliceEnemy:
			assert_bool(_reached(seen, (c as Node2D).global_position, 9.0)).override_failure_message(String(c.name)).is_true()
			var own := 0.0
			for shape in c.get_children():
				if shape is CollisionShape2D and (shape as CollisionShape2D).shape is CircleShape2D:
					own = ((shape as CollisionShape2D).shape as CircleShape2D).radius
			assert_float(own).override_failure_message("%s has no body" % c.name).is_greater(0.0)
			assert_bool(_fits(space, (c as Node2D).global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()

func test_the_ring_takes_in_every_cup_stones_prompt_and_stops_short_of_the_stone_at_the_edge() -> void:
	_at_step(0)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	# The prompt is had where the player's body touches the prompt's area, and the ring asks where his feet are.
	# His body is a circle of PLAYER_R whose middle is PLAYER_UP above his feet (actors/player.tscn), so the feet
	# of whoever has a thing's prompt are within its reach + PLAYER_R of the point PLAYER_UP below it.
	var body: CollisionShape2D = _player.get_node("Shape")
	assert_float((body.shape as CircleShape2D).radius).is_equal(PLAYER_R)
	assert_vector(body.position).is_equal(Vector2(0, -PLAYER_UP))
	var margin := 3.0                   # a world px to spare, either way
	# whoever has a cup stone's prompt stands in the ring: nobody waits at one in daylight with no prompt (the
	# played pilot did, at the south-east stone, with a ring of 72 px)
	for id: String in STONES:
		var stone := _stone(zone, id)
		var furthest := (stone.global_position + Vector2(0, PLAYER_UP)).distance_to(trial.global_position) + stone.reach() + PLAYER_R
		assert_float(furthest).override_failure_message("%s: its prompt reaches %.1f texels from the middle, the ring %.1f" % [id, furthest, trial.ring]).is_less_equal(trial.ring - margin)
	# whoever has the prompt of the stone at the edge stands outside it: the talk begins no round by itself
	var edge := zone.get_node("Actors/CircleStones") as Interactable
	var nearest := (edge.global_position + Vector2(0, PLAYER_UP)).distance_to(trial.global_position) - edge.reach() - PLAYER_R
	assert_float(nearest).override_failure_message("the edge stone's prompt comes within %.1f texels of the middle, the ring is %.1f" % [nearest, trial.ring]).is_greater_equal(trial.ring + margin)
	# and so do the path's spawns
	for spawn: String in ["start", "woodland", "edge"]:
		assert_bool(trial.in_ring(zone.spawn_position(spawn))).override_failure_message(spawn).is_false()
	assert_bool(trial.in_ring(zone.spawn_position("ring"))).is_true()

# --- asleep until the light is carried ---------------------------------------------------------------
func test_nothing_wakes_before_the_light_is_carried_to_the_stones() -> void:
	_at_step(0)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	assert_str(trial.state).is_equal("asleep")
	assert_bool(trial.armed()).is_false()
	# every creature of every round is hidden and switched off, and no camp is cleared
	for i in 3:
		assert_int(trial.creatures(i).size()).is_equal(3)
		for c in trial.creatures(i):
			assert_bool(c.visible).is_false()
			assert_bool(c.can_process()).is_false()
	# standing in the ring begins nothing
	_player.global_position = zone.spawn_position("ring")
	_run(trial, 6.0)
	assert_str(trial.state).is_equal("asleep")
	assert_int(trial.index).is_equal(-1)
	# it is daylight, no draught blows and no cup stone takes a light
	assert_bool((zone.get_node("Dark") as Dark).on).is_false()
	assert_bool((zone.get_node("Dark") as Dark).visible).is_false()
	assert_bool((zone.get_node("Dark/Glow") as PointLight2D).visible).is_false()
	assert_bool((zone.get_node("Draughts/RingDraught") as Draught).visible).is_false()
	assert_bool((zone.get_node("Draughts/RingDraught") as Draught).can_process()).is_false()
	for id: String in STONES:
		assert_bool(_stone(zone, id).can_light()).is_false()
		assert_bool(_stone(zone, id).kindle()).is_false()
	# the stone in the middle is a stone, and Cairn is not there
	assert_bool(zone.get_node("Props/If_centre_stone").visible).is_true()
	assert_bool(zone.get_node("Actors/If_Cairn").visible).is_false()

func test_the_stone_at_the_edge_takes_the_light_and_wakes_the_ring() -> void:
	_at_step(0)
	var zone := _circle("edge")
	await _ticks(2)
	var edge := zone.get_node("Actors/CircleStones") as Interactable
	assert_str(edge.speaker_id).is_equal("circle_stones")
	assert_str(edge.verb).is_equal("Touch")
	assert_bool(edge.wants_talk()).is_true()
	# the prompt is the game's own: the player's focus, in reach from the path into the ring
	_player.global_position = edge.global_position + Vector2(0, 54)
	await _ticks(4)
	assert_object(_player.focus).is_same(edge)
	# the talk is outside the ring, so it starts no round by itself
	var trial := _trial(zone)
	assert_bool(trial.in_ring(_player.global_position)).is_false()
	assert_str(" ".join(Dialogue.lines_for("circle_stones"))).contains("The light comes up the stair behind you")
	Quests.notify("talk:circle_stones")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("trial")
	assert_str(Quests.tracked_text()).is_equal("The circle wakes: Stand the circle's trial")
	assert_bool(trial.armed()).is_true()
	trial.step(0.1)
	assert_str(trial.state).is_equal("waiting")
	# from now on the stone says where the trial is
	assert_str(" ".join(Dialogue.lines_for("circle_stones"))).contains("Step in among them")

# --- the rounds --------------------------------------------------------------------------------------
func test_a_round_begins_in_the_ring_stands_for_its_prelude_then_wakes() -> void:
	_at_step(1)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	var began: Array = []
	var woke: Array = []
	trial.round_began.connect(func(id: String) -> void: began.append(id))
	trial.round_woke.connect(func(id: String) -> void: woke.append(id))
	# on the path nothing begins, however long the player waits there
	_run(trial, 5.0)
	assert_str(trial.state).is_equal("waiting")
	# in the ring the first round begins: its three stand where they will wake, seen and switched off
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_array(began).is_equal([ROUNDS[0]])
	assert_str(trial.state).is_equal("prelude")
	assert_float(trial.left).is_equal(3.0)
	for c in trial.creatures(0):
		assert_bool(c.visible).is_true()
		assert_bool(c.can_process()).is_false()
		assert_float(c.modulate.a).is_equal_approx(CircleTrial.DIM, 0.01)
	for i in [1, 2]:
		for c in trial.creatures(i):
			assert_bool(c.visible).is_false()
	# they brighten as it runs, and wake at its end: whole, coming for the player
	_run(trial, 1.5)
	assert_float(trial.creatures(0)[0].modulate.a).is_between(0.6, 0.75)
	assert_array(woke).is_empty()
	_run(trial, 1.7)
	assert_array(woke).is_equal([ROUNDS[0]])
	assert_str(trial.state).is_equal("fight")
	for c in trial.creatures(0):
		assert_bool(c.can_process()).is_true()
		assert_float(c.modulate.a).is_equal(1.0)
		assert_str(String(c.get("state"))).is_equal("approach")
		assert_object(c.get("target")).is_same(_player)
	# the other rounds sleep on
	for i in [1, 2]:
		for c in trial.creatures(i):
			assert_bool(c.visible).is_false()
			assert_bool(c.can_process()).is_false()

func test_the_three_rounds_one_after_another_each_in_its_own_condition() -> void:
	_at_step(1)
	SaveGame.data.glint = 0
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	var dark := zone.get_node("Dark") as Dark
	var draught := zone.get_node("Draughts/RingDraught") as Draught
	var cleared: Array = []
	trial.round_cleared.connect(func(id: String) -> void: cleared.append(id))
	var told: Array = []
	var on_changed := func(id: String) -> void: told.append(id)
	Village.changed.connect(on_changed)

	# round 1, the woodland: daylight, no draught, no light to strike
	_into_fight(zone, trial)
	assert_int(trial.index).is_equal(0)
	assert_bool(dark.on).is_false()
	assert_bool(draught.visible).is_false()
	assert_bool(_stone(zone, "CupStoneNe").can_light()).is_false()
	assert_bool(zone.get_node("Props/If_stone_woodland_lit").visible).is_false()
	_free_round(zone, trial)
	assert_bool(SaveGame.has_flag("camp_cleared:" + ROUNDS[0])).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:circle_trial")).is_false()
	assert_array(cleared).is_equal([ROUNDS[0]])
	assert_array(told).contains(["camp_cleared:" + ROUNDS[0]])       # the game saves on it (game.gd)
	assert_str(trial.state).is_equal("rest")
	# its beat: the woodland's stone lights (a Conditional on the round's flag), and the card has its line
	assert_bool(zone.get_node("Props/If_stone_woodland_lit").visible).is_true()
	assert_bool(zone.get_node("Props/If_stone_frostline_lit").visible).is_false()
	assert_str(String(Quests.beat("camp:" + ROUNDS[0]).get("title", ""))).is_equal("The south stone lights")
	# the quest is still at the trial
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("trial")

	# round 2, the Frostline: after the rest, the draught blows down the ring from the start of its rhythm
	trial.step(0.1)
	assert_str(trial.state).is_equal("rest")
	_run(trial, 4.0)
	assert_str(trial.state).is_equal("prelude")
	assert_int(trial.index).is_equal(1)
	assert_bool(draught.visible).is_true()
	assert_bool(draught.can_process()).is_true()
	assert_float(draught.clock).is_equal(draught.phase)
	assert_bool(dark.on).is_false()
	_run(trial, 3.2)
	assert_str(trial.state).is_equal("fight")
	_free_round(zone, trial)
	assert_bool(SaveGame.has_flag("camp_cleared:" + ROUNDS[1])).is_true()
	assert_bool(draught.visible).is_false()
	assert_bool(draught.can_process()).is_false()
	assert_bool(zone.get_node("Props/If_stone_frostline_lit").visible).is_true()
	assert_str(String(Quests.beat("camp:" + ROUNDS[1]).get("subtitle", ""))).contains("the low stones will hold a flame")

	# round 3, the Brackens: the ring goes dark for its prelude already, and the cup stones take a light
	_run(trial, 4.2)
	assert_str(trial.state).is_equal("prelude")
	assert_int(trial.index).is_equal(2)
	assert_float(trial.left).is_between(4.5, 5.0)
	assert_bool(dark.on).is_true()
	assert_bool(dark.visible).is_true()
	assert_bool(draught.visible).is_false()
	for id: String in STONES:
		assert_bool(_stone(zone, id).can_light()).is_true()
	for c in trial.creatures(2):
		assert_bool(c is DarkCreature).is_true()
		assert_bool(c.visible).is_true()
	_run(trial, 5.2)
	assert_str(trial.state).is_equal("fight")
	_free_round(zone, trial)
	Village.changed.disconnect(on_changed)

	# the trial is stood: the camp is cleared, which is the quest's step, the dark lifts and the stones burn steady
	assert_bool(SaveGame.has_flag("camp_cleared:" + ROUNDS[2])).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:circle_trial")).is_true()
	assert_str(trial.state).is_equal("done")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("cairn")
	assert_bool(dark.on).is_false()
	for id: String in STONES:
		var stone := _stone(zone, id)
		assert_bool(stone.steady).is_true()
		assert_bool(stone.burning()).is_true()
		assert_bool(stone.can_light()).is_false()
		assert_bool((stone.get_node("Light") as PointLight2D).visible).is_false()      # a flame in daylight, no lit circle
		assert_bool((stone.get_node("Flame") as Node2D).visible).is_true()
	assert_bool(zone.get_node("Props/If_stone_brackens_lit").visible).is_true()
	assert_str(String(Quests.beat("camp:circle_trial").get("title", ""))).is_equal("The circle is awake")
	# every creature paid once, as any camp's does: nine creatures
	assert_int(int(SaveGame.data.glint)).is_equal(9 * GlintCache.fight_glint("creature"))
	# and nothing more happens in the ring
	_run(trial, 6.0)
	assert_str(trial.state).is_equal("done")

func test_the_draught_shoves_in_the_frostlines_round_only() -> void:
	_at_step(1)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	var draught := zone.get_node("Draughts/RingDraught") as Draught
	# its lane runs down the middle of the ring from the Frostline's stone, which is its first lee
	var north := (zone.get_node("Props/StoneFrostlineBody/Shape") as Node2D).global_position
	assert_bool(draught.in_lane(north + Vector2(0, 30))).is_true()
	assert_vector(draught.wind).is_equal(Vector2.DOWN)
	# round 1: a player standing in the lane for a whole rhythm is not moved
	_into_fight(zone, trial)
	for c in trial.creatures(0):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var spot := trial.global_position + Vector2(-54, 60)
	assert_bool(draught.in_lane(spot)).is_true()
	_player.global_position = spot
	await get_tree().create_timer(draught.period() + 0.3).timeout
	assert_vector(_player.global_position).is_equal(spot)
	# round 2: the same spot is shoved down the lane by the first gust, and never hurt
	_free_round(zone, trial)
	_player.global_position = spot
	_run(trial, 4.2)
	assert_int(trial.index).is_equal(1)
	for c in trial.creatures(1):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var hp := _player.hp
	await get_tree().create_timer(draught.period() + 0.3).timeout
	assert_float(_player.global_position.y).is_greater(spot.y + 60.0)
	assert_float(_player.global_position.x).is_equal(spot.x)
	assert_int(_player.hp).is_equal(hp)
	# behind the stone in the middle there is a lee
	assert_bool(draught.sheltered(trial.global_position + Vector2(0, 30))).is_true()
	assert_bool(draught.sheltered(spot)).is_false()

# --- the dark round ----------------------------------------------------------------------------------
func _dark_round(zone: Zone, trial: CircleTrial) -> void:
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_int(trial.index).is_equal(2)
	_run(trial, 5.2)
	assert_str(trial.state).is_equal("fight")

func test_in_the_dark_round_a_creature_is_only_hurt_in_a_cup_stones_light() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:" + ROUNDS[0])
	SaveGame.set_flag("camp_cleared:" + ROUNDS[1])
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_dark_round(zone, trial)
	var stone := _stone(zone, "CupStoneNe")
	var c := trial.creatures(2)[0] as DarkCreature
	c.set_physics_process(false)
	c.target = _player
	# in the dark an arrow glances off it, whoever stands wherever
	_player.global_position = stone.global_position + Vector2(48, 0)
	c.global_position = stone.global_position + Vector2(-30, 0)
	assert_bool(Dark.lit(get_tree(), c.global_position + DarkCreature.BODY)).is_false()
	assert_bool(c.in_light()).is_false()
	var glances := [0]
	c.glanced.connect(func() -> void: glances[0] += 1)
	assert_bool(c.take_hit(1, Vector2.RIGHT)).is_false()
	assert_int(c.hp).is_equal(c.max_hp)
	assert_int(glances[0]).is_equal(1)
	# the stone's light is the barrow's brazier's: struck at its prompt, it catches, and then the same arrow counts
	assert_bool(stone.kindle()).is_true()
	assert_bool(c.take_hit(1, Vector2.RIGHT)).is_false()          # still catching: no light yet
	stone.step(Brazier.KINDLE + 0.01)
	assert_bool(stone.burning()).is_true()
	assert_bool((stone.get_node("Light") as PointLight2D).visible).is_true()
	assert_bool(c.in_light()).is_true()
	assert_bool(c.take_hit(1, Vector2.RIGHT)).is_true()
	assert_int(c.hp).is_equal(c.max_hp - 1)
	# a step outside the circle that is drawn and it glances again
	c.global_position = stone.global_position + Vector2(-(stone.radius + 24.0), 0)
	assert_bool(c.take_hit(1, Vector2.RIGHT)).is_false()
	# the light does not last: it burns 12 s, low for its last 6, and is cold after
	stone.step(stone.burn - Brazier.LOW + 0.1)
	assert_bool(stone.low()).is_true()
	stone.step(Brazier.LOW)
	assert_bool(stone.burning()).is_false()
	assert_bool(stone.can_light()).is_false()
	stone.step(Brazier.COLD + 0.1)
	assert_bool(stone.can_light()).is_true()

func test_the_cup_stones_are_struck_at_the_prompt_in_the_dark_round_and_have_none_outside_it() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:" + ROUNDS[0])
	SaveGame.set_flag("camp_cleared:" + ROUNDS[1])
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	var stone := _stone(zone, "CupStoneSe")
	# every cup stone stands in the ring: whoever walks to one has begun the round, so the dark is on, the three
	# are still standing through their prelude, and the prompt is there
	_player.global_position = stone.global_position + Vector2(42, 0)
	await _ticks(4)
	assert_bool(trial.in_ring(_player.global_position)).is_true()
	assert_str(trial.state).is_equal("prelude")
	assert_bool((zone.get_node("Dark") as Dark).on).is_true()
	await _ticks(4)
	assert_object(_player.focus).is_same(stone)
	assert_str(stone.verb).is_equal("Light")
	_player.focus.interact()
	assert_str(stone.state).is_equal("kindling")
	# the lights are spread like the barrow chamber's: no two circles touch, and every one is inside every
	# creature's leash with room
	var stones: Array = STONES.map(func(id: String) -> CircleStone: return _stone(zone, id))
	for i in stones.size():
		for j in range(i + 1, stones.size()):
			assert_float(stones[i].global_position.distance_to(stones[j].global_position)).is_greater(stones[i].radius + stones[j].radius)
		for c in trial.creatures(2):
			assert_float((c as DarkCreature).home.distance_to(stones[i].global_position)).override_failure_message("%s cannot come to %s" % [c.name, stones[i].name]).is_less(SliceEnemy.LEASH - 30.0)
	# one light does not carry the round: 16 strength at an arrow every 0.65 s is over 10 s of the 12
	var hp := 0
	for c in trial.creatures(2):
		hp += int(c.get("max_hp"))
	assert_float(float(hp) * 0.65).is_greater(stone.burn * 0.8)

func test_outside_the_dark_round_a_cup_stone_gives_the_player_no_prompt() -> void:
	_at_step(1)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	var stone := _stone(zone, "CupStoneSe")
	_player.global_position = stone.global_position + Vector2(42, 0)
	await _ticks(6)
	assert_int(trial.index).is_equal(0)                 # the first round's prelude: daylight
	assert_object(_player.focus).is_null()
	assert_bool(stone.usable()).is_false()
	# a light left burning when the dark round ends goes out with it
	stone.set_active(true)
	stone.catch_fire()
	assert_bool(stone.burning()).is_true()
	stone.set_active(false)
	assert_bool(stone.burning()).is_false()
	assert_bool(stone.can_light()).is_false()

# --- going down --------------------------------------------------------------------------------------
func test_going_down_keeps_the_cleared_rounds_and_is_tried_again_from_the_edge() -> void:
	_at_step(1)
	SaveGame.data.glint = 100
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_into_fight(zone, trial)
	_free_round(zone, trial)
	_run(trial, 4.2)
	_run(trial, 3.2)
	assert_int(trial.index).is_equal(1)
	assert_str(trial.state).is_equal("fight")
	# hurt one of the second round's, then go down: what the game does (game.gd _on_downed) is a cache of Glint
	# where the player fell and the zone's start again, whole
	var hurt := trial.creatures(1)[0]
	hurt.set("target", _player)
	hurt.take_hit(1, Vector2.RIGHT, 0.0)
	var glint := int(SaveGame.data.glint)
	var left := GlintCache.drop("circle_trial", _player.global_position)
	assert_int(left).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(glint - left)
	zone = _circle("start")
	await _ticks(2)
	trial = _trial(zone)
	# no chore: the quest is where it was, the first round stays cleared and its stone stays lit
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("trial")
	assert_int(trial.creatures(0).size()).is_equal(0)
	assert_bool(zone.get_node("Props/If_stone_woodland_lit").visible).is_true()
	# the second round is whole and asleep again, and nothing begins on the path
	assert_int(trial.creatures(1).size()).is_equal(3)
	for c in trial.creatures(1):
		assert_int(int(c.get("hp"))).is_equal(int(c.get("max_hp")))
		assert_bool(c.visible).is_false()
	assert_bool(trial.in_ring(_player.global_position)).is_false()
	_run(trial, 4.0)
	assert_str(trial.state).is_equal("waiting")
	assert_bool((zone.get_node("Draughts/RingDraught") as Draught).visible).is_false()
	# the walk back is a few steps: from where the player gets up to the ring
	assert_float(zone.spawn_position("start").distance_to(trial.global_position) - trial.ring).is_less(72.0 * 3.0)
	# stepping in begins the second round again, not the first
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_str(trial.state).is_equal("prelude")
	assert_int(trial.index).is_equal(1)
	# the creatures freed before pay nothing a second time
	assert_int(GlintCache.pay_once("circle_trial/Rusher1", "creature")).is_equal(0)

func test_going_down_in_the_dark_round_brings_back_the_daylight_at_the_edge() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:" + ROUNDS[0])
	SaveGame.set_flag("camp_cleared:" + ROUNDS[1])
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_dark_round(zone, trial)
	assert_bool((zone.get_node("Dark") as Dark).on).is_true()
	_stone(zone, "CupStoneNe").catch_fire()
	zone = _circle("start")
	await _ticks(2)
	trial = _trial(zone)
	assert_str(trial.state).is_equal("waiting")
	assert_bool((zone.get_node("Dark") as Dark).on).is_false()
	assert_bool((zone.get_node("Dark/Glow") as PointLight2D).visible).is_false()
	for id: String in STONES:
		assert_bool(_stone(zone, id).burning()).is_false()
	assert_int(trial.creatures(2).size()).is_equal(3)

# --- Cairn -------------------------------------------------------------------------------------------
func test_the_trial_stood_wakes_cairn_and_his_talk_ends_the_quest() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:" + ROUNDS[0])
	SaveGame.set_flag("camp_cleared:" + ROUNDS[1])
	SaveGame.data.glint = 10
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	assert_bool(zone.get_node("Actors/If_Cairn").visible).is_false()
	_dark_round(zone, trial)
	_free_round(zone, trial)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("cairn")
	assert_str(Quests.tracked_text()).is_equal("The circle wakes: Speak to the stone that woke")
	# the stone in the middle is gone and Cairn stands there, with the cast's own drawing and the quest's "!"
	assert_bool(zone.get_node("Props/If_centre_stone").visible).is_false()
	assert_bool((zone.get_node("Props/If_centre_stone/CentreStoneBody") as Node).can_process()).is_false()
	var cairn := zone.get_node("Actors/If_Cairn/Cairn") as Interactable
	assert_bool(cairn.is_visible_in_tree()).is_true()
	assert_str(cairn.speaker_id).is_equal("cairn")
	assert_str(cairn.verb).is_equal("Talk")
	assert_bool(cairn.wants_talk()).is_true()
	assert_float(cairn.global_position.distance_to(trial.global_position)).is_less(12.0)
	var body := cairn.get_node("Body") as Villager
	assert_str(body.character).is_equal("cairn")
	assert_bool(body.manifest.is_empty()).is_false()
	assert_str(" ".join(Dialogue.lines_for("cairn"))).contains("You stood well. The circle had to know.")
	assert_str(" ".join(Dialogue.lines_for("circle_stones"))).contains("it is turning its head")
	# the prompt, as the player has it
	_player.global_position = cairn.global_position + Vector2(48, 6)
	await _ticks(4)
	assert_object(_player.focus).is_same(cairn)
	# his talk: the quest is done, with its 50 Glint, and he has joined
	var glint := int(SaveGame.data.glint)
	Quests.notify("talk:cairn")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(glint + 50)
	assert_bool(SaveGame.has_flag("folk:cairn")).is_true()
	assert_bool(SaveGame.has_flag("circle_awake")).is_true()
	await _ticks(2)
	# afterwards he stands in the ring still, with his later line, and the stones are warm
	assert_bool(cairn.is_visible_in_tree()).is_true()
	assert_bool(cairn.wants_talk()).is_false()
	assert_str(" ".join(Dialogue.lines_for("cairn"))).contains("Fourteen stones")
	assert_str(" ".join(Dialogue.lines_for("circle_stones"))).contains("warm to the touch")
	assert_str(" ".join(Dialogue.lines_for("shard_lantern"))).contains("gone up to the circle")
	# on a later visit: no creature, no dark, the stones burning, the marks lit, Cairn in the ring
	zone = _circle("woodland")
	await _ticks(2)
	trial = _trial(zone)
	assert_str(trial.state).is_equal("done")
	assert_int(_camp(zone).get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion()).size()).is_equal(0)
	assert_bool((zone.get_node("Dark") as Dark).on).is_false()
	for id: String in STONES:
		assert_bool(_stone(zone, id).steady).is_true()
		assert_bool((_stone(zone, id).get_node("Light") as PointLight2D).visible).is_false()
	for mark: String in ["If_stone_woodland_lit", "If_stone_frostline_lit", "If_stone_brackens_lit"]:
		assert_bool(zone.get_node("Props/" + mark).visible).is_true()
	assert_bool(zone.get_node("Actors/If_Cairn/Cairn").is_visible_in_tree()).is_true()
	_player.global_position = zone.spawn_position("ring")
	_run(trial, 6.0)
	assert_str(trial.state).is_equal("done")

func test_the_whole_quest_on_the_scene_from_the_lantern_to_cairn() -> void:
	_finish(SLICE)
	_three_shards()
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("stones")
	var zone := _circle("woodland")
	await _ticks(2)
	var trial := _trial(zone)
	Quests.notify("talk:circle_stones")
	for i in 3:
		_player.global_position = zone.spawn_position("ring")
		_run(trial, 10.0)
		assert_str(trial.state).is_equal("fight")
		assert_int(trial.index).is_equal(i)
		_free_round(zone, trial)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("cairn")
	Quests.notify("talk:cairn")
	assert_str(Quests.state(QUEST)).is_equal("done")

func test_in_the_game_itself_the_cards_show_the_file_is_saved_and_sleepers_are_out_of_the_physics() -> void:
	# the whole game scene (game.gd, the HUD), not only the zone: what the player has on screen and on disk
	_at_step(1)
	SaveGame.set_flag("seen:opening")
	SaveGame.set_flag("camp_cleared:" + ROUNDS[0])
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to("circle_trial", "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var trial := _trial(zone)
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	# asleep means out of the physics too, as a Conditional leaves what it hides: nothing to hit or to walk into
	for i in [1, 2]:
		for c in trial.creatures(i):
			assert_bool(PhysicsServer2D.body_get_space((c as CollisionObject2D).get_rid()).is_valid()).override_failure_message(String(c.name)).is_false()
	# the second round, begun by standing in the ring, on the game's own clock
	_player.global_position = zone.spawn_position("ring")
	await _ticks(3)
	assert_str(trial.state).is_equal("prelude")
	assert_int(trial.index).is_equal(1)
	_run(trial, 3.2)
	await _ticks(2)
	for c in trial.creatures(1):
		assert_bool(PhysicsServer2D.body_get_space((c as CollisionObject2D).get_rid()).is_valid()).is_true()
	_free_round(zone, trial)
	# the round's card, and the round is in the file
	assert_str(String(game.hud.shown_text().banner)).is_equal("The north stone lights")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:" + ROUNDS[1])).is_true()
	assert_bool(on_disk.flags.has("camp_cleared:circle_trial")).is_false()
	# the dark round, and the trial stood: the game's own card for a camp cleared, and the file again
	_run(trial, 4.2)
	_player.global_position = zone.spawn_position("ring")
	_run(trial, 5.4)
	assert_int(trial.index).is_equal(2)
	assert_str(trial.state).is_equal("fight")
	_free_round(zone, trial)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The circle is awake")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Speak to the stone that woke")
	on_disk = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:circle_trial")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(2)

# --- a save and a load in the middle -----------------------------------------------------------------
func test_a_save_and_a_load_in_the_middle_keeps_the_trial_where_it_was() -> void:
	_at_step(1)
	SaveGame.data.glint = 40
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_into_fight(zone, trial)
	_free_round(zone, trial)
	assert_int(SaveGame.save()).is_equal(OK)
	var glint := int(SaveGame.data.glint)
	# everything is forgotten, and read back from the file
	SaveGame.data = SaveGame.fresh()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("trial")
	assert_str(String(SaveGame.data.zone)).is_equal("circle_trial")
	assert_bool(SaveGame.has_flag("camp_cleared:" + ROUNDS[0])).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:" + ROUNDS[1])).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	# the game starts where the save says: the zone's spawn, outside the ring, the first round gone, the second next
	zone = _circle(String(SaveGame.data.spawn))
	await _ticks(2)
	trial = _trial(zone)
	assert_bool(trial.in_ring(_player.global_position)).is_false()
	assert_int(trial.creatures(0).size()).is_equal(0)
	assert_int(trial.next_round()).is_equal(1)
	assert_bool(zone.get_node("Props/If_stone_woodland_lit").visible).is_true()
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_int(trial.index).is_equal(1)
	# a save made with Cairn awake and not yet spoken to loads with him there
	SaveGame.set_flag("camp_cleared:" + ROUNDS[1])
	SaveGame.set_flag("camp_cleared:" + ROUNDS[2])
	SaveGame.set_flag("camp_cleared:circle_trial")
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 2}
	assert_int(SaveGame.save()).is_equal(OK)
	SaveGame.data = SaveGame.fresh()
	assert_int(SaveGame.load_save()).is_equal(OK)
	zone = _circle("start")
	await _ticks(2)
	assert_str(_trial(zone).state).is_equal("done")
	assert_bool(zone.get_node("Actors/If_Cairn/Cairn").is_visible_in_tree()).is_true()
	assert_bool((zone.get_node("Actors/If_Cairn/Cairn") as Interactable).wants_talk()).is_true()

# --- reduced motion and stopping -------------------------------------------------------------------
func test_reduced_motion_holds_the_prelude_at_one_brightness() -> void:
	_at_step(1)
	SaveGame.data.settings["reduced_motion"] = true
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_player.global_position = zone.spawn_position("ring")
	trial.step(0.0)
	assert_float(trial.creatures(0)[0].modulate.a).is_equal_approx(CircleTrial.DIM_STILL, 0.001)
	_run(trial, 2.0)
	assert_float(trial.creatures(0)[0].modulate.a).is_equal_approx(CircleTrial.DIM_STILL, 0.001)
	_run(trial, 1.2)
	assert_str(trial.state).is_equal("fight")
	assert_float(trial.creatures(0)[0].modulate.a).is_equal(1.0)

func test_the_trial_does_not_run_while_a_talk_is_open_or_out_of_the_tree() -> void:
	_at_step(1)
	var zone := _circle()
	await _ticks(2)
	var trial := _trial(zone)
	_player.global_position = zone.spawn_position("ring")
	Dialogue.busy = true
	trial.step(0.1)
	assert_str(trial.state).is_equal("waiting")
	Dialogue.busy = false
	trial.step(0.1)
	assert_str(trial.state).is_equal("prelude")
	# a talk opened during a prelude holds its clock: the round does not wake on a player who has no input
	_run(trial, 1.0)
	var held := trial.left
	assert_float(held).is_between(1.5, 2.5)
	Dialogue.busy = true
	_run(trial, 6.0)
	assert_float(trial.left).is_equal(held)
	assert_str(trial.state).is_equal("prelude")
	for c in trial.creatures(0):
		assert_bool(c.can_process()).is_false()
	Dialogue.busy = false
	_run(trial, held + 0.2)
	assert_str(trial.state).is_equal("fight")
	# and so does a talk opened during the rest between rounds
	_free_round(zone, trial)
	assert_str(trial.state).is_equal("rest")
	_run(trial, 1.0)
	held = trial.left
	assert_float(held).is_between(2.5, 3.5)
	Dialogue.busy = true
	_run(trial, 6.0)
	assert_float(trial.left).is_equal(held)
	assert_str(trial.state).is_equal("rest")
	Dialogue.busy = false
	_player.global_position = zone.spawn_position("ring")
	_run(trial, held + 0.2)
	assert_str(trial.state).is_equal("prelude")
	assert_int(trial.index).is_equal(1)
	# its clock is the physics step's: out of the tree (another zone on screen) nothing advances
	var left := trial.left
	_holder.remove_child(zone)
	await _ticks(6)
	assert_float(trial.left).is_equal(left)
	_holder.add_child(zone)
