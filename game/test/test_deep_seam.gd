extends GdUnitTestSuite
## The Deep Seam, act 2's dungeon, and The fenced seam (docs/vision/regions/deep-seam.md; docs/story/act2.md, build
## orders 4 and 5; game/data/plans/deep_seam.json, tools/gen_deep_seam.py): in the test build only, under its tag;
## the scenes are what their plans write; the seam's door at the Foothill Road's pit head opens only with the
## quest's gate in a build with the seam, the cage only once its lever is pulled, and the doors meet; the place is
## closed, every way in it leads somewhere, and the sump and the Company's gate shut what they shut until they open;
## Props holds only solids and every standing picture sorts at its foot; the tubs run their rails on the floor, the
## cross tubs stand at the arena's north edge; the pump chamber is Codex's creatures, each at a home it can stand on and out
## of notice of the arrivals and the gallery, and the engine sleeps until the player is in its arena; the arena's
## lanes reach every place a player can stand on its floor. The quest plays to the end with its own rewards, and
## the freed engine stands cold at home on later visits only; the leads hand on; every word added has no dash and
## claims no sound.

const SAVE := "user://test_deep_seam_save.json"
const QUEST := "a2_the_fenced_seam"
const FOUNDRY := "a2_the_cold_foundry"
const ZONE := "deep_seam"
const ROAD := "foothill_road"
const ROOMS := "Actors/DeepSeamRoomsCamp"
const ENGINE := "Actors/ForemanEngineCamp/Engine"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const DT := 0.05

var _holder: Node2D
var _player: Player
var _restores := PackedStringArray()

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
	_restores = Village.add_test_restores()

func after_test() -> void:
	TestBuild.forced = null
	for id: String in _restores:
		Village.sites.erase(id)
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	Dialogue.busy = false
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

## Act 2's first three strands done: every quest before this one done, with the flags they set.
func _after_foundry() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST))
	SaveGame.data.quests[FOUNDRY] = {"state": "done", "step": 3}
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"seen:opening", "seen:act1_end", "act1_done", "line_open:cogsworth", "met_company_buyer", "foundry_free",
			"visited:foothill_road", "visited:cogsworth", "camp_cleared:coal_forest", "camp_cleared:runaway_shunter",
			"camp_cleared:eel_pond", "camp_cleared:spoil_loop"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The fenced seam at its step `step` (0 pit_gate, 1 seam, 2 rooms, 3 engine, 4 shard, 5 crates, 6 lantern),
## with the flags its steps leave.
func _at_step(step: int) -> void:
	_after_foundry()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 1:
		SaveGame.set_flag("deep_seam_gate_open")
	if step >= 2:
		SaveGame.set_flag("visited:" + ZONE)
	if step >= 3:
		SaveGame.set_flag("camp_cleared:deep_seam_rooms")
	if step >= 4:
		SaveGame.set_flag("camp_cleared:foreman_engine")
	if step >= 5:
		SaveGame.set_flag("shard_taken:cogsworth")
	if step >= 6:
		SaveGame.set_flag("company_cut_shard")

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _plan(id := ZONE) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/%s.json" % id))

func _rect(r: Array) -> Rect2:
	return Rect2(float(r[0]) * PX, float(r[1]) * PX, float(r[2]) * PX, float(r[3]) * PX)

func _room(plan: Dictionary, id: String) -> Rect2:
	for room: Dictionary in plan.rooms:
		if String(room.id) == id:
			return _rect(room.rect)
	return Rect2()

func _floors(plan: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Dictionary in plan.rooms + plan.floor_extra:
		out.append(_rect(r.rect))
	return out

func _on_floor(floors: Array[Rect2], at: Vector2) -> bool:
	for r in floors:
		if r.grow(0.5).has_point(at):
			return true
	return false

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

## The ground the player can walk to from `from` (a flood over a STEP grid), as {cell: true}. It may run one step
## past the zone's bounds, so a hole in an edge shows as a cell outside them.
func _reach(zone: Zone, from: Vector2) -> Dictionary:
	var space := zone.get_world_2d().direct_space_state
	var nx := int(zone.bounds.size.x / STEP) + 2
	var ny := int(zone.bounds.size.y / STEP) + 2
	var start := Vector2i((from / STEP).round())
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < -2 or n.y < -2 or n.x >= nx or n.y >= ny or seen.has(n):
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

func _creatures(zone: Zone) -> Array:
	var node := zone.get_node(ROOMS) as Camp
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of the pump chamber with hits that count.
func _free_rooms(zone: Zone) -> void:
	for c in _creatures(zone):
		c.set_physics_process(false)
		c.set("target", _player)
		_player.global_position = c.global_position + Vector2(-60, 0)     # in its reach: a shot from far off glances
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()

func _engine(zone: Zone) -> ForemanEngine:
	var e := zone.get_node(ENGINE) as ForemanEngine
	e.set_physics_process(false)          # stepped by hand below
	e.target = _player
	return e

## Frees the engine with hits that count: stuck in the face with the player in its arena, hit to none.
func _free_engine(zone: Zone) -> ForemanEngine:
	var e := _engine(zone)
	_player.global_position = e.arena_global().get_center()
	e.step(DT)
	assert_str(e.state).is_equal("waking")
	for i in ForemanEngine.MAX_HP:
		e.state = "stuck"
		e.elapsed = 0.0
		assert_bool(e.take_hit(1, Vector2.LEFT)).is_true()
	assert_bool(e.freed).is_true()
	return e

func _said(speaker: String) -> String:
	return " ".join(Dialogue.lines_for(speaker))

## The box (global texels) of every Polygon2D at or under `node`, as drawn.
func _box(node: Node) -> Rect2:
	var out := Rect2()
	var first := true
	var polys: Array = node.find_children("*", "Polygon2D", true, false)
	if node is Polygon2D:
		polys.append(node)
	for p: Polygon2D in polys:
		for v: Vector2 in p.polygon:
			var g: Vector2 = p.global_transform * v
			if first:
				out = Rect2(g, Vector2.ZERO)
				first = false
			else:
				out = out.expand(g)
	return out

# --- in the test build only ------------------------------------------------------------------------
func test_the_seam_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/deep_seam/deep_seam.tscn")
	assert_bool(Quests.has_flag("zone_built:deep_seam")).is_true()
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:deep_seam")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_deep_seam.py", "res://tools/gen_foothill_road.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing for this strand stands in a shipped zone, so no shipped scene names it; with the test zones out of the
## table the quest does not start, whoever is talked to, and the tracker does not send the player to it.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["deep_seam", QUEST, "pit_gate", "foreman_engine", "seam_shard", "company_crate",
				"company_cut_shard", "tub_tally", "company_notice"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_foundry()
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:tinkerer", "talk:pit_gate", "enter:deep_seam", "camp:deep_seam_rooms", "camp:foreman_engine"]:
		Quests.notify(event)
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Deep Seam")

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_seam() -> void:
	_at_step(3)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was opened and freed stays so: offered again, the chain is off already (the step's done_if, the audit of
	# #585, 9) and the freed rooms' step is done as soon as the player is in
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("seam")
	Quests.notify("enter:deep_seam")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("engine")

## A shard already carried no longer has a Take prompt. On return, only work still to do should be asked for.
func _resume_seam(step: String) -> void:
	_at_step(4)
	if step != "shard":
		Quests.notify("talk:seam_shard")
	if step == "lantern":
		Quests.notify("talk:company_crate")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(step)
	var before := int(SaveGame.data.glint)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_str(_said("tinkerer")).contains("Here's the key")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("seam")
	var zone := _go(ZONE, ROAD)
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_seam_shard") as Conditional).visible).is_equal(step == "shard")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(step)
	if step == "shard":
		Quests.notify("talk:seam_shard")
	if step != "lantern":
		Quests.notify("talk:shard_lantern")
		assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("crates")
		assert_str(_said("company_crate")).contains("WEST, BY THE DESERT LINE")
		Quests.notify("talk:company_crate")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("lantern")
	assert_int(int(SaveGame.data.glint)).is_equal(before)
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_bool(SaveGame.has_flag("shard_home:cogsworth")).is_true()
	assert_bool(SaveGame.has_flag("foreman_engine_freed")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(before + 60)
	Quests.notify("talk:tinkerer")
	Quests.notify("talk:shard_lantern")
	assert_int(int(SaveGame.data.glint)).is_equal(before + 60)

func test_return_before_taking_the_shard() -> void:
	await _resume_seam("shard")

func test_return_after_taking_the_shard_before_reading_the_crates() -> void:
	await _resume_seam("crates")

func test_return_after_reading_the_crates_before_the_lantern() -> void:
	await _resume_seam("lantern")

## The tinkerer offers the quest only once The cold foundry is done (by its reward's flag, foundry_free), in a build
## with the seam.
func test_the_tinkerer_offers_it_only_after_the_foundry_in_a_build_with_the_seam() -> void:
	_after_foundry()
	SaveGame.set_flag("foundry_free", false)
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("none")
	SaveGame.set_flag("foundry_free")
	Zones.table.erase(ZONE)
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("none")
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_str(_said("tinkerer")).contains("Here's the key")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("pit_gate")
	assert_str(_said("tinkerer")).contains("My key fits the Company's lock")

## The buried bell's hand-in is said even when this quest's tinkerer lines would outrank it (the audit of #585, 3):
## with the foundry done and the bell at its last step, his talk hands the bell in in its own words and offers the
## seam in the same breath; with the seam already under way, it hands the bell in.
func test_the_buried_bells_hand_in_is_said_over_the_seams_lines() -> void:
	_after_foundry()
	SaveGame.data.quests["a2_the_buried_bell"] = {"state": "active", "step": 1}
	assert_str(String(Quests.current_step("a2_the_buried_bell").get("id", ""))).is_equal("back")
	var said := _said("tinkerer")
	assert_str(said).contains("My lads will have it hung")
	assert_str(said).contains("Here's the key")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state("a2_the_buried_bell")).is_equal("done")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("pit_gate")
	# the seam under way and the bell still to hand in: the bell's words, not the seam's
	SaveGame.data.quests["a2_the_buried_bell"] = {"state": "active", "step": 1}
	said = _said("tinkerer")
	assert_str(said).contains("My lads will have it hung")
	assert_str(said).not_contains("Here's the key")
	assert_str(said).not_contains("coal tubs")
	# and before the foundry, the bell's own entry in cogsworth.json speaks, as before
	SaveGame.data.quests.erase(QUEST)
	SaveGame.set_flag("foundry_free", false)
	assert_str(_said("tinkerer")).contains("My lads will have it hung")

# --- the way there -----------------------------------------------------------------------------------
## The seam's door at the pit head opens only in a build with the seam, once the quest's gate is opened; the
## Company's chain is there to unlock only at that step and takes the prompt there; the planks give way to a dark
## mouth. The cage at the headframe opens once the lever at the pit bottom is pulled. The doors meet, every
## arrival 20 px clear of every door of its zone.
func test_the_seams_door_and_the_cage_open_with_the_gate_and_the_lever_and_the_doors_meet() -> void:
	_after_foundry()
	var road := _go(ROAD, "clearing")
	await _ticks(2)
	var door := road.get_node("Doors/ToDeepSeam") as Door
	var cage := road.get_node("Doors/ToDeepSeamCage") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(ROAD)
	assert_str(cage.target_zone).is_equal(ZONE)
	assert_str(cage.target_spawn).is_equal("cage")
	assert_bool(door.is_open()).is_false()
	assert_bool(cage.is_open()).is_false()
	var gate := road.get_node("Actors/If_pit_gate") as Conditional
	var shut := road.get_node("Props/If_seam_shut") as Conditional
	var mouth := road.get_node("Actors/If_seam_open") as Conditional
	assert_bool(gate.visible).is_false()
	assert_bool(shut.visible).is_true()
	assert_bool(mouth.visible).is_false()
	assert_str(_said("deep_seam_door")).contains("a Company chain runs through the planks")
	Quests.notify("talk:tinkerer")
	assert_bool(gate.visible).is_true()
	assert_bool(door.is_open()).is_false()
	# the gate and the door's Look stand together; the prompt goes to the one the quest waits on
	var pit := road.get_node("Actors/If_pit_gate/PitGate") as Interactable
	var look := road.get_node("Actors/DeepSeamDoor") as Interactable
	assert_float(pit.global_position.distance_to(look.global_position)).is_less(Interactable.REACH)
	assert_str(pit.verb).is_equal("Unlock")
	assert_str(_said("pit_gate")).contains("The tinkerer's key turns in the Company's lock")
	Quests.notify("talk:pit_gate")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("seam")
	assert_bool(door.is_open()).is_true()
	assert_bool(gate.visible).is_false()
	assert_bool(shut.visible).is_false()
	assert_bool(mouth.visible).is_true()
	assert_str(_said("deep_seam_door")).contains("stands open")
	# the mouth is drawn over the planks' place
	var plan := _plan(ROAD)
	assert_bool(_rect(plan.seam_door.rect).encloses(_box(mouth))).is_true()
	# shut in a build without the seam, whatever the save says
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the door at the yard's north edge under the seam's door, the cage's at the headframe's foot; both walked to
	var yard := _rect((plan.rooms as Array).filter(func(r: Dictionary) -> bool: return r.id == "pit_yard")[0].rect)
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	assert_float(door.global_position.y - shape.size.y / 2.0).is_equal(yard.position.y)
	assert_bool(yard.has_point(cage.global_position)).is_true()
	var seen := _reach(road, road.spawn_position("start"))
	for d: Door in [door, cage]:
		assert_bool(_reached(seen, d.global_position, 30.0)).override_failure_message(String(d.name)).is_true()
	for sp: String in ["deep_seam", "deep_seam_cage"]:
		assert_bool(_reached(seen, road.spawn_position(sp), 12.0)).override_failure_message(sp).is_true()
	# the lever sends the cage up: its door at the pit head opens, and the cage's own below
	var cage_if: Variant = JSON.parse_string(cage.only_if)
	var seam := _go(ZONE, ROAD)
	await _ticks(2)
	var up := seam.get_node("Doors/ToPitHead") as Door
	assert_bool(up.is_open()).is_false()
	assert_bool((seam.get_node("Actors/If_cage_down") as Conditional).visible).is_true()
	var lever := seam.get_node("Actors/CageLever") as SealLever
	assert_str(lever.verb).is_equal("Pull")
	assert_str(_said("deep_seam_cage")).contains("The cage goes up to the pit head")
	lever.interact()
	await _ticks(2)
	assert_bool(SaveGame.has_flag("deep_seam_cage_up")).is_true()
	assert_bool(up.is_open()).is_true()
	assert_bool((seam.get_node("Actors/If_cage_down") as Conditional).visible).is_false()
	assert_str(_said("deep_seam_cage")).contains("the cage comes down for you")
	assert_str(up.target_zone).is_equal(ROAD)
	assert_str(up.target_spawn).is_equal("deep_seam_cage")
	var back := seam.get_node("Doors/ToFoothillRoad") as Door
	assert_str(back.target_zone).is_equal(ROAD)
	assert_str(back.target_spawn).is_equal(ZONE)
	assert_str(back.only_if).is_equal("")
	assert_bool(Quests.check(cage_if)).is_true()
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var road_scene: Zone = auto_free((load(String(TestBuild.zones()[ROAD])) as PackedScene).instantiate())
	for pair: Array in [[seam, ROAD], [seam, "start"], [seam, "cage"], [road_scene, ZONE], [road_scene, "deep_seam_cage"],
			[road_scene, "start"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var s := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var rect := Rect2((d as Node2D).position - s.size / 2.0, s.size).grow(20.0 * PX - 0.01)
			assert_bool(rect.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	var up_to := [up.target_zone, up.target_spawn]
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ZONE))
	_go(ZONE, ROAD)
	assert_bool(Zones.go_to(String(up_to[0]), String(up_to[1]))).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("deep_seam_cage"))
	var down := Zones.current.get_node("Doors/ToDeepSeamCage") as Door
	assert_bool(Zones.go_to(down.target_zone, down.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("cage"))

## One cage, drawn at the end where it rests (the audit of #585, 8): at the pit bottom until the lever, at the pit
## head after. There, two solid posts flank its door, so a walker going round the headframe never steps in unasked:
## every spot the player can stand on whose body touches the door lies between the posts.
func test_one_cage_is_drawn_and_the_pit_heads_cage_is_entered_only_between_its_posts() -> void:
	_at_step(2)
	var seam := _go(ZONE)
	await _ticks(2)
	assert_bool((seam.get_node("Actors/If_cage_down") as Conditional).visible).is_true()
	SaveGame.set_flag("deep_seam_cage_up")
	var road := _go(ROAD, "deep_seam_cage")
	await _ticks(2)
	assert_bool((road.get_node("Actors/If_cage_up") as Conditional).visible).is_true()
	assert_bool((road.get_node("Props/If_cage_up") as Conditional).visible).is_true()
	var door := road.get_node("Doors/ToDeepSeamCage") as Door
	assert_bool(door.is_open()).is_true()
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	var rect := Rect2(door.global_position - shape.size / 2.0, shape.size)
	var posts: Array = _plan(ROAD).cage_up.posts
	var inner_west := (float(posts[0][0]) + float(posts[0][2])) * PX
	var inner_east := float(posts[1][0]) * PX
	var seen := _reach(road, road.spawn_position("start"))
	var touching := 0
	for k: Vector2i in seen:
		var body := Vector2(k) * STEP + Vector2(0, -PLAYER_UP)
		var nearest := Vector2(clampf(body.x, rect.position.x, rect.end.x), clampf(body.y, rect.position.y, rect.end.y))
		if body.distance_to(nearest) <= PLAYER_R:
			touching += 1
			assert_bool(body.x > inner_west and body.x < inner_east).override_failure_message("the cage's door is touched from %s, outside its posts" % (body / PX)).is_true()
	assert_int(touching).is_greater(0)
	seam = _go(ZONE, "cage")
	await _ticks(2)
	assert_bool((seam.get_node("Actors/If_cage_down") as Conditional).visible).is_false()

# --- the place ---------------------------------------------------------------------------------------
## Every room can be walked to once its seal is open, and not before: the sump keeps the engine's gallery from the
## pump chamber until its machines are freed, the Company's gate the shard chamber until the engine is. Nothing
## walked lies outside the zone or off the floor, and every room is on the 8 px grid.
func test_the_place_is_closed_and_the_seals_hold_until_they_open() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var floors := _floors(plan)
	for r: Dictionary in plan.rooms + plan.floor_extra:
		for v: float in r.rect:
			assert_float(fmod(v, 8.0)).override_failure_message("%s is off the 8 px grid" % r.id).is_equal(0.0)
	var seen := _reach(zone, zone.spawn_position("start"))
	var walked := func(id: String, ground: Dictionary) -> bool:
		for k: Vector2i in ground:
			if _room(plan, id).has_point(Vector2(k) * STEP):
				return true
		return false
	for id: String in ["mouth", "gallery", "pump", "cage"]:
		assert_bool(walked.call(id, seen)).override_failure_message("%s cannot be walked to" % id).is_true()
	for id: String in ["arena", "chamber"]:
		assert_bool(walked.call(id, seen)).override_failure_message("%s is open before its seal" % id).is_false()
	SaveGame.set_flag("camp_cleared:deep_seam_rooms")
	Village.changed.emit("camp_cleared:deep_seam_rooms")
	await _ticks(2)
	seen = _reach(zone, zone.spawn_position("start"))
	assert_bool(walked.call("arena", seen)).is_true()
	assert_bool(walked.call("chamber", seen)).override_failure_message("the Company's gate is open").is_false()
	SaveGame.set_flag("camp_cleared:foreman_engine")
	Village.changed.emit("camp_cleared:foreman_engine")
	await _ticks(2)
	seen = _reach(zone, zone.spawn_position("start"))
	for room: Dictionary in plan.rooms:
		assert_bool(walked.call(String(room.id), seen)).override_failure_message("%s cannot be walked to" % room.id).is_true()
	for k: Vector2i in seen:
		var at := Vector2(k) * STEP
		assert_bool(zone.bounds.has_point(at)).override_failure_message("walked out of the zone at %s" % at).is_true()
		assert_bool(_on_floor(floors, at)).override_failure_message("walked into the coal at %s" % (at / PX)).is_true()
	# every spawn, every thing, the lever and both doors can be had from ground the player walks
	for sp: Dictionary in plan.spawns:
		assert_bool(_reached(seen, zone.spawn_position(String(sp.id)), 12.0)).override_failure_message("spawn %s" % sp.id).is_true()
	for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
		assert_bool(_reached(seen, (node as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
	for d in zone.get_node("Doors").get_children():
		assert_bool(_reached(seen, (d as Node2D).global_position, 30.0)).override_failure_message(String(d.name)).is_true()

## The sump is low, as water is (tools/gen_physics.py): feet stop, shots fly over; the Company's gate is a full
## solid; the coal is a full wall.
func test_the_sump_is_low_and_the_gate_and_the_coal_are_full() -> void:
	_at_step(2)
	var zone := _go(ZONE)
	await _ticks(2)
	assert_int((zone.get_node("Props/If_sump/SumpBody") as StaticBody2D).collision_layer).is_equal(1 | 16)
	assert_int((zone.get_node("Props/If_shard_gate/ShardGateBody") as StaticBody2D).collision_layer).is_equal(1)
	var coal := 0
	for body in zone.get_node("Walls").get_children():
		if String(body.name).begins_with("Coal"):
			coal += 1
			assert_int((body as StaticBody2D).collision_layer).is_equal(1)
	assert_int(coal).is_greater(0)

## Props holds only solids, so no picture of it covers walked ground; every standing picture is a Pic_ in Actors
## (in a Conditional or not) at its foot line, so it y-sorts with the people.
func test_props_holds_only_solids_and_every_picture_sorts_at_its_foot() -> void:
	_at_step(2)
	var zone := _go(ZONE)
	await _ticks(2)
	assert_array(zone.get_node("Props").find_children("*", "Polygon2D", true, false)).is_empty()
	var pics := 0
	for n: Node in zone.get_node("Actors").find_children("Pic_*", "Node2D", true, false):
		pics += 1
		var box := _box(n)
		assert_float(box.size.y).override_failure_message(String(n.name)).is_greater(0.0)
		assert_float(absf(box.end.y - (n as Node2D).global_position.y)).override_failure_message("%s sorts at %s, its foot is %s" % [n.name, (n as Node2D).global_position.y, box.end.y]).is_less(0.01)
	assert_int(pics).is_equal(6)
	assert_bool((zone.get_node("Actors") as Node2D).y_sort_enabled).is_true()

# --- the tubs ----------------------------------------------------------------------------------------
## Every tub runs its rail on the floor: at each point of its rail its box lies on floor cells. The gallery's two
## and the pump chamber's run from the first load; the cross tubs stand at the arena's north edge until the engine
## starts them.
func test_the_tubs_run_their_rails_on_the_floor() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var floors := _floors(plan)
	var arena := _room(plan, "arena")
	for t: Dictionary in plan.tubs:
		var tub := zone.get_node("Actors/" + String(t.id).to_pascal_case()) as CoalTub
		assert_object(tub).override_failure_message(String(t.id)).is_not_null()
		assert_float(tub.speed).is_equal(CoalTub.RUN)
		var s := 0.0
		while s <= tub.rail_length():
			var b := Rect2(tub.point_at(s) + Vector2(-tub.box_size().x * 0.5, -tub.box_size().y), tub.box_size())
			for corner: Vector2 in [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]:
				assert_bool(_on_floor(floors, corner)).override_failure_message("%s's box leaves the floor at %s" % [t.id, corner / PX]).is_true()
			s += 6.0
		# at each end of a running tub's rail its box stops more than a body short of the wall, or meets it: nothing is
		# ever squeezed between a tub and a wall out of reach (the pump chamber's last creature was, twice in five runs)
		if t.get("running", true):
			for s_end: float in [0.0, tub.rail_length()]:
				var b := Rect2(tub.point_at(s_end) + Vector2(-tub.box_size().x * 0.5, -tub.box_size().y), tub.box_size())
				var ahead := (tub.point_at(s_end) - tub.point_at(tub.rail_length() * 0.5)).normalized()
				var gap := 0.0
				while gap < 60.0 and _on_floor(floors, b.get_center() + ahead * (b.size.x * 0.5 + gap + 1.0)):
					gap += 1.0
				assert_bool(gap < 1.0 or gap > 2.0 * (PLAYER_R + 1.0)).override_failure_message("%s leaves a gap of %.0f texels at its rail's end" % [t.id, gap]).is_true()
		var cross: bool = (t.id as String).begins_with("cross_")
		assert_bool(tub.running).is_equal(not cross)
		if cross:
			assert_bool(arena.grow(0.5).encloses(tub.box())).override_failure_message("%s stands off the arena" % t.id).is_true()
	# the gallery's two are out of step, so the way north is a matter of timing
	var far := zone.get_node("Actors/GalleryFar") as CoalTub
	var near := zone.get_node("Actors/GalleryNear") as CoalTub
	assert_float(absf(far.along - near.along)).is_greater(CoalTub.LONG)
	# the tally board at the gallery's foot, south of both rails
	var tally := zone.get_node("Actors/TubTally") as Node2D
	assert_float(tally.global_position.y).is_greater(near.global_position.y + 24.0)

# --- the camps ---------------------------------------------------------------------------------------
## The pump chamber is Codex's creatures in their roles, each at a home it can stand on, walked to, and out of
## notice of the arrivals and of the gallery up to its north rail, so the tubs are learnt with nothing to fight.
## The engine sleeps wherever the player stands outside its arena (the pump chamber, the way up) and wakes in it.
func test_the_camps_wake_only_where_they_should() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var seen := _reach(zone, zone.spawn_position("start"))
	var floors := _floors(plan)
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	var roles: Array = []
	var gallery := _room(plan, "gallery")
	var rail_y := float(plan.tubs[0].rail[0][1]) * PX
	assert_int(Camp.rooms_of("deep_seam_rooms").size()).is_equal(0)
	for c: SliceEnemy in _creatures(zone):
		roles.append(c.role)
		assert_object(c.get_script()).is_same(slice_script)
		if c.role == "rusher" or c.role == "shooter":
			assert_int(c.max_hp).is_equal(base_hp)
		assert_bool(_room(plan, "pump").has_point(c.global_position)).override_failure_message("%s stands outside the pump chamber" % c.name).is_true()
		assert_bool(_on_floor(floors, c.global_position)).is_true()
		assert_bool(_fits(space, c.global_position, 9.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		for sp: String in ["start", ROAD, "cage", "gallery"]:
			assert_float(c.global_position.distance_to(zone.spawn_position(sp))).override_failure_message("%s notices %s" % [c.name, sp]).is_greater(SliceEnemy.NOTICE)
		# every point of the gallery south of its north rail
		var nearest := Vector2(clampf(c.global_position.x, gallery.position.x, gallery.end.x), maxf(rail_y, gallery.position.y))
		assert_float(c.global_position.distance_to(nearest)).override_failure_message("%s notices the gallery" % c.name).is_greater(SliceEnemy.NOTICE)
		# north of the pump chamber's tub, which crosses between the way in and them
		assert_float(c.global_position.y).is_less(float(plan.tubs[2].rail[0][1]) * PX - CoalTub.SHORT)
	assert_array(roles).is_equal(["rusher", "shooter", "shield"])
	# the engine: asleep wherever the player stands outside its arena, awake in it
	SaveGame.set_flag("camp_cleared:deep_seam_rooms")
	Village.changed.emit("camp_cleared:deep_seam_rooms")
	var e := _engine(zone)
	var pump := _room(plan, "pump")
	for at: Vector2 in [zone.spawn_position("arena_door"), pump.get_center(), pump.position + Vector2(12, 12),
			Vector2(pump.end.x - 12, pump.position.y + 12), zone.spawn_position("cage")]:
		_player.global_position = at
		assert_bool(e.player_in_arena()).override_failure_message("the arena reaches %s" % (at / PX)).is_false()
		e.step(DT)
		assert_str(e.state).is_equal("asleep")
	assert_bool(e.is_in_group("enemy")).is_false()
	_player.global_position = _room(plan, "arena").get_center()
	e.step(DT)
	assert_str(e.state).is_equal("waking")
	assert_bool(e.is_in_group("enemy")).is_true()

## The arena as the lab proved it (game/test/test_deep_seam_parts.gd): three lanes between the coal faces, each end
## a body off its face; the engine's home at a lane's end; the cross tubs are the engine's, standing at the arena's
## north edge with no room behind them. And no band is safe (the audit of #585, 2): for every spot of the arena a
## player can stand on, the lane the engine picks for them (`nearest_lane`) meets them as it rolls past (`meets`),
## and from every spot of the arena's slack outside the floor (the way up from the pump chamber) that the lane it
## picks misses, neither end of that lane, where the engine sticks, can be shot.
func test_the_arena_has_three_lanes_and_no_band_a_roll_misses() -> void:
	_at_step(3)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var e := _engine(zone)
	var arena := _room(plan, "arena")
	assert_bool(e.arena_global() == arena).is_true()
	assert_int(e.lane_count()).is_equal(3)
	var homes := 0
	for i in e.lane_count():
		for s in 2:
			var end := e.lane_end(i, s)
			assert_bool(arena.has_point(end)).is_true()
			var face := arena.position.x if s == 0 else arena.end.x
			assert_float(absf(end.x - face)).is_equal_approx(ForemanEngine.BODY_RADIUS, 0.01)
			if end == e.home:
				homes += 1
	assert_int(homes).is_equal(1)
	var tubs := e.tubs()
	assert_int(tubs.size()).is_equal(2)
	for t in tubs:
		assert_bool(t.running).is_false()
		assert_bool(arena.grow(0.5).encloses(t.box())).is_true()
		assert_float(t.box().position.y - arena.position.y).is_less(PLAYER_R * 2.0)     # nobody fits behind it
	var space := zone.get_world_2d().direct_space_state
	var cells := 0
	var y := arena.position.y
	while y <= arena.end.y + ForemanEngine.ARENA_SLACK:
		var x := arena.position.x
		while x <= arena.end.x:
			var at := Vector2(x, y)
			if _stands(space, at) and e.arena_global().grow(ForemanEngine.ARENA_SLACK).has_point(at):
				var i := e.nearest_lane(at)
				e.global_position = Vector2(at.x, e.lane_end(i, 0).y)
				e.facing = Vector2.LEFT
				var met := e.meets(at)
				e.facing = Vector2.RIGHT
				met = met and e.meets(at)
				if arena.has_point(at):
					cells += 1
					assert_bool(met).override_failure_message("a roll down lane %d misses a player at %s" % [i, at / PX]).is_true()
				elif not met:
					# the slack outside the floor (the way up): the lane it picks for this spot misses, so neither of
					# that lane's ends, where it sticks, can be shot from here
					for s in 2:
						var stuck := e.lane_end(i, s) + Vector2(0, -18)
						var q := PhysicsRayQueryParameters2D.create(at, stuck, 1)
						assert_bool(space.intersect_ray(q).is_empty()).override_failure_message("from %s the engine stuck at %s can be shot" % [at / PX, stuck / PX]).is_false()
			x += STEP
		y += STEP
	assert_int(cells).is_greater(1000)
	e.global_position = e.home

# --- the quest ---------------------------------------------------------------------------------------
func test_the_fenced_seam_from_the_tinkerer_to_the_lantern_with_its_own_rewards() -> void:
	_after_foundry()
	SaveGame.data.glint = 100
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("pit_gate")
	assert_str(Quests.tracked_text()).is_equal("The fenced seam: Unlock the Company's chain on the Deep Seam's door, at the pit head on the Foothill Road")
	Quests.notify("talk:pit_gate")
	var zone := _go(ZONE, ROAD)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("rooms")
	assert_bool((zone.get_node("Props/If_sump") as Conditional).visible).is_true()
	_free_rooms(zone)
	await get_tree().create_timer(0.3).timeout
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("engine")
	assert_bool((zone.get_node("Props/If_sump") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Ground/If_sump") as Conditional).visible).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(100 + 3 * GlintCache.fight_glint("creature"))
	assert_bool((zone.get_node("Actors/If_seam_shard") as Conditional).visible).is_false()
	var e := _free_engine(zone)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("shard")
	assert_int(int(SaveGame.data.glint)).is_equal(100 + 3 * GlintCache.fight_glint("creature") + GlintCache.fight_glint("boss"))
	await _ticks(2)
	assert_bool((zone.get_node("Props/If_shard_gate") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_shard_gate") as Conditional).visible).is_false()
	# the freed engine winds home on this visit; its picture there waits for the next
	assert_bool((zone.get_node("Actors/If_freed_engine") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_seam_shard") as Conditional).visible).is_true()
	assert_str(_said("seam_shard")).contains("sheared off flat")
	Quests.notify("talk:seam_shard")
	assert_bool(SaveGame.has_flag("shard_taken:cogsworth")).is_true()
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_shard") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_seam_shard") as Conditional).visible).is_false()
	assert_str(_said("company_crate")).contains("WEST, BY THE DESERT LINE")
	Quests.notify("talk:company_crate")
	assert_bool(SaveGame.has_flag("company_cut_shard")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("lantern")
	assert_str(_said("tinkerer")).contains("crated west")
	assert_str(_said("shard_lantern")).contains("You lift Cogsworth's shard into a cradle")
	# a lantern left dark by a lost night claims no light (the audit of #585, 10)
	SaveGame.set_flag("shard_lantern_dark")
	assert_str(_said("shard_lantern")).contains("the glass stays dark until a night is held")
	assert_str(_said("shard_lantern")).not_contains("light reaches")
	SaveGame.set_flag("shard_lantern_dark", false)
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_bool(SaveGame.has_flag("shard_home:cogsworth")).is_true()
	assert_bool(SaveGame.has_flag("foreman_engine_freed")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(100 + 3 * GlintCache.fight_glint("creature") + GlintCache.fight_glint("boss") + 60)
	assert_str(_said("tinkerer")).contains("Half that shard is somewhere west")
	assert_str(_said("company_crate")).contains("Every lid says west")
	# a later visit: the engine stands cold at home, the pump chamber and the gallery to the engine empty
	zone = _go(ZONE, "chamber")
	await _ticks(3)
	assert_object(zone.get_node_or_null(ENGINE)).is_null()
	var remains := zone.get_node("Actors/If_freed_engine") as Conditional
	assert_bool(remains.visible).is_true()
	var home := Vector2(float(_plan().freed_engine.at[0]), float(_plan().freed_engine.at[1])) * PX
	assert_float((remains.get_node("Pic_FreedEngine") as Node2D).global_position.y).is_equal(home.y)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Props/If_shard_gate") as Conditional).visible).is_false()
	# it stands as it slept, facing from its home along its lane, its cutter drum ahead and clear of the coal face
	# (the audit of #585, 4)
	var drum := _box(remains.get_node("Pic_FreedEngine/FreedEngineDrum"))
	var arena := _room(_plan(), "arena")
	assert_float(drum.get_center().x).is_less(home.x)
	assert_bool(arena.grow(0.5).encloses(drum)).is_true()

func test_camps_freed_before_their_steps_count() -> void:
	_after_foundry()
	SaveGame.set_flag("camp_cleared:deep_seam_rooms")
	SaveGame.set_flag("camp_cleared:foreman_engine")
	Quests.notify("talk:tinkerer")
	Quests.notify("talk:pit_gate")
	Quests.notify("enter:deep_seam")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("shard")

## Going down in the seam costs a little Glint, never progress: what was freed stays freed and the cage stays up.
func test_going_down_in_the_seam_costs_a_little_glint_never_progress() -> void:
	_at_step(3)
	SaveGame.set_flag("deep_seam_cage_up")
	SaveGame.data.glint = 100
	_go(ZONE, "arena_door")
	var left := GlintCache.drop(ZONE, Vector2(480, 600))
	assert_int(left).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(100 - left)
	var zone := _go(ZONE, "start")
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("engine")
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Doors/ToPitHead") as Door).is_open()).is_true()
	assert_bool((zone.get_node("Props/If_sump") as Conditional).visible).is_false()

# --- the leads ---------------------------------------------------------------------------------------
func test_the_leads_hand_on_from_the_foundry() -> void:
	_after_foundry()
	assert_str(Quests.tracked_text()).is_equal("The Deep Seam: The foundry is warm again and Clack is back at his patterns. The tinkerer on Workshop Street has a key to the Company's chain on the Deep Seam")
	# without the seam the foundry's own last lead speaks, and promises nothing (game/test/test_foundry.gd)
	Zones.table.erase(ZONE)
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: The foundry is warm again and Clack is back at his patterns. The Company's fence at the Deep Seam is next, and it is not built yet")
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.tracked_text()).starts_with("The fenced seam: ")
	for e: String in ["talk:pit_gate", "enter:deep_seam", "camp:deep_seam_rooms", "camp:foreman_engine", "talk:seam_shard",
			"talk:company_crate", "talk:shard_lantern"]:
		Quests.notify(e)
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: Cogsworth's great shard is home in the lantern, half of it cut away by the Company and sent west. The Narrows and the diggers are next, and they are not built yet")
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

# --- the words ---------------------------------------------------------------------------------------
const SOUNDS := ["hear", "hears", "heard", "ring", "rings", "rang", "clank", "clanks", "clang", "rattle", "rattles",
	"hiss", "hisses", "roar", "roars", "thud", "boom", "rumble", "rumbles", "creak", "creaks", "tick", "ticking",
	"strikes", "whistle", "bang", "sound", "sounds", "noise", "loud", "echo", "echoes", "groan", "groans", "squeal",
	"screech", "chime", "chimes", "knock", "knocks", "clatter", "clatters", "whine", "whines"]

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/deep_seam.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for key: String in ["camp:deep_seam_rooms", "camp:foreman_engine"]:
		var beat := Quests.beat(key)
		texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains("zone_built:deep_seam") or cond.contains("foreman_engine_freed"):
			texts.append_array([String(lead.title), String(lead.text)])
	texts.append_array([String(Quests.defs[QUEST].title), String(Quests.defs[QUEST].summary)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	# the file's 9 names and 32 lines, the 2 beats' 4, the 2 leads' 4, the quest's title, summary and 7 steps
	assert_int(texts.size()).is_equal(58)
	var words := RegEx.create_from_string("[a-z]+")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")
		# nothing claims a sound the game does not play (the region page: the seam has no sound of its own)
		for m: RegExMatch in words.search_all(text.to_lower()):
			assert_bool(SOUNDS.has(m.get_string())).override_failure_message("\"%s\" claims a sound" % text).is_false()

# --- in the game itself ------------------------------------------------------------------------------
func test_in_the_game_itself_the_tag_the_beat_and_the_file() -> void:
	_at_step(2)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	_free_rooms(zone)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The pump chamber is quiet")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free the Foreman Engine")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:deep_seam_rooms")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(3)
	assert_bool((zone.get_node("Props/If_sump") as Conditional).visible).is_false()
