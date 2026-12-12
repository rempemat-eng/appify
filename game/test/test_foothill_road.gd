extends GdUnitTestSuite
## The Foothill Road, act 2's first strand (docs/vision/regions/foothill-road.md; game/data/plans/foothill_road.json,
## tools/gen_foothill_road.py): in the test build only, under its tag; the scene is what its plan writes; Moss
## waits on Valley Halt's platform after act 1 and offers The last stop only with the road built, while the stall's
## Moss in Crossroads offers nothing; the line east out of the cutting is shut until the quest has started, and
## the doors meet; the place is closed, every way in it leads somewhere, the pond is low and the forest a wall,
## and the shunter on the line cannot see the road; the camps are Codex's creatures and the runaway shunter a road
## runner, each at a home it can stand on; both quests play to the end with their own rewards and a beat for each
## camp; the leads hand on from act 1's end while retaining its absent-road fallback; switching the test build off leaves
## every shipped zone as it was; every word added has no dash.

const SAVE := "user://test_foothill_road_save.json"
const QUEST := "a2_the_last_stop"
const SIDE := "a2_the_eel_catchers_trap"
const ZONE := "foothill_road"
const HALT := "millrace_slip"
const MOSS := "Actors/If_moss_halt/MossHalt"
const CAMPS := {"coal_forest": "Actors/CoalForestCamp", "runaway_shunter": "Actors/RunawayShunterCamp",
	"eel_pond": "Actors/EelPondCamp"}
const ACT1_LEAD := "Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet"
const BUILT_LEAD := "Act 1 is done. Moss is waiting on Valley Halt's platform. Talk to her about the Foothill Road"
const BUILT_TOWN_LEAD := "The line is clear past Fernhollow. Go up the Foothill Road, past the fallen pine, to Cogsworth. Find the tinkerer on Workshop Street"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0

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

## Act 1 done, as Moss's last talk leaves it: every quest before act 2 done, the flags the end of act 1 sets
## (act1_done, its card seen), the halt's platform mended and the cutting cleared, its pay tin found.
func _after_act1() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not id.begins_with("a2_")))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"seen:opening", "seen:act1_end", "act1_done", "camp_cleared:millrace_slip_mouth", "camp_cleared:millrace_slip_cut",
			"camp_cleared:millrace_slip_head", "camp_cleared:millrace_slip", "way_open:W3", "found:millrace_pay_tin"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The quest at its step `step` (0 ride, 1 woodcutter, 2 clearing, 3 shunter, 4 burner), with the flags its
## steps leave.
func _at_step(step: int) -> void:
	_after_act1()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 1:
		SaveGame.set_flag("visited:" + ZONE)
	if step >= 3:
		SaveGame.set_flag("camp_cleared:coal_forest")
	if step >= 4:
		SaveGame.set_flag("camp_cleared:runaway_shunter")

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _creatures(zone: Zone, camp: String) -> Array:
	var node := zone.get_node(CAMPS[camp]) as Camp
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of a camp with hits that count.
func _free(zone: Zone, camp: String) -> void:
	for c in _creatures(zone, camp):
		c.set_physics_process(false)
		c.set("target", _player)
		_player.global_position = c.global_position + Vector2(-60, 0)     # in its reach: a shot from far off glances
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()

func _plan(id := ZONE) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/%s.json" % id))

func _rect(r: Array) -> Rect2:
	return Rect2(float(r[0]) * PX, float(r[1]) * PX, float(r[2]) * PX, float(r[3]) * PX)

func _room(plan: Dictionary, id: String) -> Rect2:
	for room: Dictionary in plan.rooms:
		if String(room.id) == id:
			return _rect(room.rect)
	return Rect2()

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

## The ground the player can walk to from `from` (a flood over a STEP grid), as {cell: true}. It may run one
## step past the zone's bounds, so a hole in an edge shows as a cell outside them.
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

func _own_radius(c: Node) -> float:
	for shape in c.get_children():
		if shape is CollisionShape2D and (shape as CollisionShape2D).shape is CircleShape2D:
			return ((shape as CollisionShape2D).shape as CircleShape2D).radius
	return 0.0

# --- in the test build only ------------------------------------------------------------------------
func test_the_road_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/foothill_road/foothill_road.tscn")
	assert_bool(Quests.has_flag("zone_built:foothill_road")).is_true()
	_at_step(1)
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:foothill_road")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_foothill_road.py", "res://tools/gen_millrace_slip.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing for this strand stands in a shipped zone: Moss's offer, the door and every person are in the halt (a
## zone of the test build) or in the road itself. So switching the test build off changes nothing a player can
## reach: no shipped zone's scene names the road or the halt's Moss, and with the test zones out of the table
## neither quest starts, whoever is talked to.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in [ZONE, "moss_halt", QUEST, SIDE, "line_open:cogsworth"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_act1()
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:moss", "talk:moss_halt", "talk:eel_catcher", "enter:foothill_road"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.state(SIDE)).is_equal("none")
	# and the tracker names nobody on the halt's platform
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Valley Halt's platform")
	assert_str(String(Quests.lead().get("title", ""))).is_not_equal("The last stop")

# --- Moss and the quest's start ----------------------------------------------------------------------
func test_moss_waits_on_the_halts_platform_after_act_1_and_offers_the_quest_only_with_the_road_built() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not id.begins_with("a2_") and id != "a1_the_landslip"))
	SaveGame.data.quests["a1_the_landslip"] = {"state": "active", "step": 2}
	SaveGame.data.village.restored["halt"] = 1
	SaveGame.set_flag("camp_cleared:millrace_slip")
	SaveGame.set_flag("found:millrace_pay_tin")
	var halt := _go(HALT)
	await _ticks(2)
	var holder := halt.get_node("Actors/If_moss_halt") as Conditional
	var moss := halt.get_node(MOSS) as Interactable
	assert_str(moss.speaker_id).is_equal("moss_halt")
	assert_str(String(moss.get_node("Body").get("character"))).is_equal("moss")
	# from Cogsworth's freeing until act 2's card she stands on Cogsworth's platform instead (the second entry,
	# If_moss_halt_back, brings her back after the card): game/test/test_desert_line.gd holds the one Moss
	assert_dict(JSON.parse_string(holder.only_if)).is_equal({"flags": ["seen:act1_end", "zone_built:foothill_road"], "not_flags": ["region_free:cogsworth"]})
	# before act 1 is done she is at her stall, not here
	assert_bool(holder.visible).is_false()
	# act 1 ends at the stall's Moss in Crossroads: her talk there offers nothing, before or after, and says act
	# 1's last line (routes/millrace_slip.txt and game/test/test_millrace_slip.gd hold it)
	Quests.notify("talk:moss")
	assert_bool(SaveGame.has_flag("act1_done")).is_true()
	assert_bool(Quests.notify("talk:moss")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("A train to Cogsworth")
	# she comes to the platform once act 1's card has shown (Matt, 8 Dec: her stall is hidden after act 1)
	holder.refresh()
	assert_bool(holder.visible).is_false()
	SaveGame.set_flag("seen:act1_end")
	holder.refresh()
	assert_bool(holder.visible).is_true()
	assert_bool(moss.wants_talk()).is_true()
	# on the mended platform, walked to from where the player gets up, clear of the name board's prompt
	var plan := _plan(HALT)
	assert_bool(_rect(plan.platform.rect).has_point(moss.global_position)).is_true()
	var seen := _reach(halt, halt.spawn_position("start"))
	assert_bool(_reached(seen, moss.global_position, Interactable.REACH * 0.8)).is_true()
	var board := halt.get_node("Actors/HaltBoard") as Node2D
	assert_float(board.global_position.distance_to(moss.global_position)).is_greater(2.0 * Interactable.REACH)
	# in a build without the road she is not on the platform, and talking to her name starts nothing
	var path := String(Zones.table[ZONE])
	Zones.table.erase(ZONE)
	holder.refresh()
	assert_bool(holder.visible).is_false()
	assert_bool(Quests.notify("talk:moss_halt")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# with it: her offer, and the quest starts at her talk
	Zones.table[ZONE] = path
	holder.refresh()
	assert_str(" ".join(Dialogue.lines_for("moss_halt"))).contains("as far as Fernhollow's siding")
	assert_str(String(Dialogue.speakers.moss_halt.name)).is_equal("Moss")
	moss.interact()
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.tracked_text()).is_equal("The last stop: Take the train from the end of the Millrace cutting to Fernhollow")
	assert_str(" ".join(Dialogue.lines_for("moss_halt"))).contains("where the rails leave the cutting")
	assert_str(" ".join(Dialogue.lines_for("millrace_line"))).contains("A train stands where they leave it")
	assert_str(" ".join(Dialogue.lines_for("halt_board"))).contains("Fernhollow siding")
	assert_bool(holder.visible).is_true()
	assert_dict(Quests.defs[QUEST].start["if"]).is_equal({"done": ["a1_the_landslip"], "flags": ["zone_built:foothill_road"]})

## Matt, 8 Dec 2026: Moss's stall is hidden after act 1. Exactly one Moss stands anywhere in every state: at her
## stall in Crossroads until act 1's card has shown, on Valley Halt's platform from then on (the one flag,
## seen:act1_end, on both). In the visit that ends act 1 the stall's Moss stays for the talk after it (her
## Conditional is checked when the quest completes, before the card; routes/millrace_slip.txt talks to her then),
## and from the next load she is gone. In a build without the halt she is always at her stall.
func _mosses() -> Array:
	var seen := []
	for pair: Array in [["crossroads", "Actors/If_moss"], [HALT, "Actors/If_moss_halt"]]:
		if not Zones.has_zone(String(pair[0])):
			continue
		var zone := _go(String(pair[0]))
		await _ticks(1)
		if (zone.get_node(String(pair[1])) as Conditional).visible:
			seen.append(pair[0])
	return seen

func test_exactly_one_moss_stands_anywhere_before_and_after_act_1() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not id.begins_with("a2_") and id != "a1_the_landslip"))
	SaveGame.data.quests["a1_the_landslip"] = {"state": "active", "step": 2}
	SaveGame.data.village.restored["halt"] = 1
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens", "seen:opening",
			"camp_cleared:millrace_slip", "found:millrace_pay_tin"]:
		SaveGame.set_flag(f)
	var scene: Node = auto_free((load("res://zones/crossroads/crossroads.tscn") as PackedScene).instantiate())
	var stall_cond: Dictionary = JSON.parse_string((scene.get_node("Actors/If_moss") as Conditional).only_if)
	assert_dict(stall_cond).is_equal({"not_flags": ["seen:act1_end"]})
	# before act 1 ends: at her stall
	assert_array(await _mosses()).is_equal(["crossroads"])
	# act 1 ends at the stall: she stays there for the talk after it, in that visit
	var town := _go("crossroads")
	await _ticks(1)
	var stall := town.get_node("Actors/If_moss") as Conditional
	(town.get_node("Actors/If_moss/Moss") as Interactable).interact()
	assert_bool(SaveGame.has_flag("act1_done")).is_true()
	assert_bool(stall.visible).is_true()
	assert_array(await _mosses()).is_equal(["crossroads"])
	SaveGame.set_flag("seen:act1_end")                  # the card, as game.gd shows it
	town = _go("crossroads")
	await _ticks(1)
	assert_bool((town.get_node("Actors/If_moss") as Conditional).visible).is_false()
	# from then on: on the halt's platform only
	assert_array(await _mosses()).is_equal([HALT])
	# a build without the halt: always at her stall
	SaveGame.set_flag("seen:act1_end", false)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_array(await _mosses()).is_equal(["crossroads"])
	SaveGame.set_flag("act1_done", false)
	SaveGame.data.quests["a1_the_landslip"] = {"state": "active", "step": 0}
	assert_array(await _mosses()).is_equal(["crossroads"])

func test_a_save_with_the_quests_active_is_shelved_in_a_build_without_the_road() -> void:
	_at_step(3)
	SaveGame.data.quests[SIDE] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:eel_pond")
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.state(SIDE)).is_equal("none")
	# what was freed stays so: offered again, the freed camps' steps are already done
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:moss_halt")
	Quests.notify("enter:foothill_road")
	Quests.notify("talk:woodcutter")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("shunter")
	Quests.notify("talk:eel_catcher")
	assert_str(Quests.current_step(SIDE).get("id", "")).is_equal("trap")

# --- the way there -----------------------------------------------------------------------------------
func test_the_line_east_is_shut_until_the_quest_starts_and_the_doors_meet() -> void:
	_after_act1()
	var halt := _go(HALT)
	await _ticks(2)
	var door := halt.get_node("Doors/ToFoothillRoad") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal("halt")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:foothill_road", "act1_done"], "started": [QUEST]})
	assert_bool(door.is_open()).is_false()
	Quests.notify("talk:moss_halt")
	assert_bool(door.is_open()).is_true()
	_finish([QUEST])
	assert_bool(door.is_open()).is_true()
	# at the line's east end, where the rails leave the zone past the slip, against the zone's east edge
	var plan := _plan(HALT)
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	assert_float(door.global_position.x + shape.size.x / 2.0).is_equal(float(plan.box[2]) * PX)
	var ys: Array = plan.rails.ys
	assert_bool(door.global_position.y - shape.size.y / 2.0 < float(ys.min()) * PX and door.global_position.y + shape.size.y / 2.0 > float(ys.max()) * PX).is_true()
	# the door can be walked to from where the player gets up, and so can where the road's door back puts him
	var seen := _reach(halt, halt.spawn_position("start"))
	assert_bool(_reached(seen, door.global_position, 30.0)).is_true()
	assert_bool(_reached(seen, halt.spawn_position(ZONE), 12.0)).is_true()
	# shut in a build without the road, whatever the save says
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var zone := _go(ZONE, "halt")
	await _ticks(2)
	var back := zone.get_node("Doors/ToValleyHalt") as Door
	assert_str(back.target_zone).is_equal(HALT)
	assert_str(back.target_spawn).is_equal(ZONE)
	assert_str(back.only_if).is_equal("")
	var halt_scene: Zone = auto_free((load(String(TestBuild.zones()[HALT])) as PackedScene).instantiate())
	for pair: Array in [[zone, "halt"], [zone, "start"], [halt_scene, ZONE], [halt_scene, "crossroads"], [halt_scene, "start"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var s := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var rect := Rect2((d as Node2D).position - s.size / 2.0, s.size).grow(20.0 * PX - 0.01)
			assert_bool(rect.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ZONE))
	var again := Zones.current.get_node("Doors/ToFoothillRoad") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("halt"))

# --- the place ---------------------------------------------------------------------------------------
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(1)
	SaveGame.data.quests[SIDE] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:eel_pond")
	var plan := _plan()
	var zone := _go(ZONE)
	for camp: String in CAMPS:
		for c in _creatures(zone, camp):
			(c as Node).queue_free()            # the place itself, not its creatures' bodies
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("start"))
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
		var walked := false
		for k: Vector2i in seen:
			if _rect(room.rect).has_point(Vector2(k) * STEP):
				walked = true
				break
		assert_bool(walked).override_failure_message("%s cannot be walked to" % room.id).is_true()
		for v: float in room.rect:
			assert_float(fmod(v, 8.0)).override_failure_message("%s is off the 8 px grid" % room.id).is_equal(0.0)
	# nothing walked lies outside the zone or off the floor
	for k: Vector2i in seen:
		var at := Vector2(k) * STEP
		assert_bool(zone.bounds.has_point(at)).override_failure_message("walked out of the zone at %s" % at).is_true()
		var on_floor := false
		for r in floors:
			if r.grow(0.5).has_point(at):
				on_floor = true
				break
		assert_bool(on_floor).override_failure_message("walked into the forest or the pond at %s" % at).is_true()
	# every person, every thing and the door can be had from ground the player walks
	for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
		assert_bool(_reached(seen, (node as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
	assert_bool(_reached(seen, (zone.get_node("Doors/ToValleyHalt") as Node2D).global_position, 12.0)).is_true()
	# each cottage's door opens onto a path to the green
	var green := _room(plan, "green")
	for b: Dictionary in plan.buildings:
		var at := Vector2(float(b.door[0]), float(b.door[1]) + 4.0) * PX
		var found := false
		for room: Dictionary in plan.rooms:
			var r := _rect(room.rect)
			if r.grow(1.0).has_point(at) and r.grow(1.0).intersects(green):
				found = true
		assert_bool(found).override_failure_message("%s has no path to the green" % b.id).is_true()
		assert_bool(_reached(seen, at, 9.0)).override_failure_message("%s's door cannot be walked to" % b.id).is_true()
	# the road runs from the green to the fallen pine at the zone's north edge, which says where it goes on
	var road := _room(plan, "road")
	assert_bool(road.intersects(green.grow(1.0))).is_true()
	var pine := zone.get_node("Actors/FallenPine") as Node2D
	assert_bool(road.has_point(pine.global_position)).is_true()
	assert_float(road.position.y).is_equal(16.0 * PX)
	assert_str(" ".join(Dialogue.lines_for("fallen_pine"))).contains("not built yet")
	# the train stands on the rails beside the platform, the door back in front of its carriage door
	var train := _rect(plan.train.rect)
	var platform := _room(plan, "platform")
	assert_float(train.position.x - platform.end.x).is_less(8.0 * PX)
	assert_bool(train.position.y >= platform.position.y and train.end.y <= platform.end.y).is_true()
	for x: float in plan.rails.xs:
		assert_bool(x * PX > train.position.x and x * PX < train.end.x).is_true()
	var door := zone.get_node("Doors/ToValleyHalt") as Node2D
	assert_bool(platform.has_point(door.global_position)).is_true()
	var cdoor := _rect(plan.train.door)
	assert_bool(door.global_position.y > cdoor.position.y and door.global_position.y < cdoor.end.y).is_true()

## The pond stops feet and lets shots over (tools/gen_physics.py: water is low terrain), so the bank's shooter and
## the player shoot across it; the coal forest is a full wall.
func test_the_pond_is_low_and_the_forest_is_a_wall() -> void:
	_at_step(1)
	var zone := _go(ZONE)
	var water := 0
	var forest := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Water"):
			water += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Forest"):
			forest += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(water).is_greater(0)
	assert_int(forest).is_greater(0)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 16
	for at: Vector2 in [Vector2(60, 400), Vector2(120, 396)]:
		q.position = at * PX
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no low water at %s" % at).is_false()
	for at: Vector2 in [Vector2(260, 120), Vector2(20, 200), Vector2(200, 150) + Vector2(-60, 0)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()

## The shunter on the line is met at the crossing, past the clearing: the forest stands between the line and the
## road the whole way down, so from no point of the road south of the crossing does it see the player (a road
## runner darts only with nothing solid between: enemies/road_runner.gd).
func test_the_shunter_on_the_line_cannot_see_the_road() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var road := _room(plan, "road")
	var crossing := _room(plan, "crossing")
	var run: Array = plan.camps[1].enemies[0].run
	var a := Vector2(run[0][0], run[0][1]) * PX
	var b := Vector2(run[1][0], run[1][1]) * PX
	var y := crossing.end.y + PLAYER_R * PX
	while y < road.end.y:
		var at := Vector2(road.get_center().x, y)
		for i in 9:
			var on_run := a.lerp(b, i / 8.0)
			var ray := PhysicsRayQueryParameters2D.create(on_run, at, 1)
			assert_bool(space.intersect_ray(ray).is_empty()).override_failure_message("the run at %s sees the road at %s" % [on_run / PX, at / PX]).is_false()
		y += 24.0
	# and the crossing is the only way onto the line: with it walled off the line is not reached from the road
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, a, 9.0)).is_true()

func test_the_camps_are_codexs_and_each_home_is_ground_it_can_stand_on() -> void:
	_at_step(2)
	SaveGame.data.quests[SIDE] = {"state": "active", "step": 0}
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	_reeds(zone).step(2.2)                                # the pond's two awake, their dug-in bodies gone
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var seen := _reach(zone, zone.spawn_position("start"))
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	var roles := {}
	var at := {}
	for camp: String in CAMPS:
		var node := zone.get_node(CAMPS[camp]) as Camp
		assert_str(node.camp_id).is_equal(camp)
		# each one camp; the pond's is one room, so the cutting's rule keeps it dug in until its waking
		assert_int(Camp.rooms_of(camp).size()).is_equal(1 if camp == "eel_pond" else 0)
		roles[camp] = []
		for c: SliceEnemy in _creatures(zone, camp):
			roles[camp].append(c.role)
			at[camp + "/" + String(c.name)] = c.global_position
			var own := _own_radius(c)
			assert_float(own).is_greater(0.0)
			var inside := false
			for r in floors:
				if r.grow(-own).has_point(c.global_position):
					inside = true
			assert_bool(inside).override_failure_message("%s stands off the floor" % c.name).is_true()
			assert_bool(_fits(space, c.global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
			assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
			# where a downed player gets up, and where he arrives, are out of every creature's notice
			for sp: String in ["start", "halt"]:
				assert_float(c.global_position.distance_to(zone.spawn_position(sp))).is_greater(SliceEnemy.NOTICE)
			if c is RoadRunner:
				# the shunter: the road runner's own rule and strength, the elite's role; every point of its run stands
				assert_str(camp).is_equal("runaway_shunter")
				assert_int(c.max_hp).is_equal(RoadRunner.STRENGTH)
				var runner := c as RoadRunner
				assert_int(runner.road.size()).is_equal(2)
				for p: Vector2 in runner.road:
					var g := node.to_global(p)
					assert_bool(_fits(space, g, own + 1.0)).override_failure_message("the run at %s" % (g / PX)).is_true()
					for sp: String in ["start", "halt"]:
						assert_float(g.distance_to(zone.spawn_position(sp))).is_greater(SliceEnemy.NOTICE)
			else:
				# no number is new: a plain SliceEnemy of its role, with that role's strength
				assert_object(c.get_script()).is_same(slice_script)
				if c.role == "rusher" or c.role == "shooter":
					assert_int(c.max_hp).is_equal(base_hp)
	assert_array(roles.coal_forest).is_equal(["shield", "rusher", "rusher"])
	assert_array(roles.runaway_shunter).is_equal(["elite"])
	assert_array(roles.eel_pond).is_equal(["shield", "shooter"])
	# the camps are out of each other's alert of a hit
	for one: String in at:
		for other: String in at:
			if one.get_slice("/", 0) != other.get_slice("/", 0):
				assert_float((at[one] as Vector2).distance_to(at[other])).override_failure_message("%s and %s" % [one, other]).is_greater(SliceEnemy.ALERT)

func _reeds(zone: Zone) -> MillraceSlip:
	return zone.get_node("Reeds") as MillraceSlip

## The pond's creatures are in the reeds from the first walk, dug in (seen, dim, still, switched off and solid, by
## the cutting's rule: world/millrace_slip.gd, data/camps.json eel_pond), and wake 2 s after the eel-catcher has
## asked, never before. Nothing appears out of nothing (the audit of 8 Dec, 1).
func test_the_eel_ponds_creatures_are_dug_in_until_the_eel_catcher_asks() -> void:
	_at_step(1)
	var zone := _go(ZONE)
	await _ticks(2)
	var reeds := _reeds(zone)
	assert_dict(Camp.rooms_of("eel_pond")[0].wake_if).is_equal({"started": [SIDE]})
	var pond := _creatures(zone, "eel_pond")
	assert_int(pond.size()).is_equal(2)
	for c: SliceEnemy in pond:
		assert_bool(c.is_visible_in_tree()).is_true()
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_object(reeds.body_of(c)).is_not_null()
	# however long the player stays, nothing wakes before she asks
	reeds.step(30.0)
	assert_bool(reeds.awake[0]).is_false()
	assert_bool((zone.get_node("Actors/EelCatcher") as Interactable).wants_talk()).is_true()
	(zone.get_node("Actors/EelCatcher") as Interactable).interact()
	assert_str(Quests.state(SIDE)).is_equal("active")
	reeds.step(1.0)
	assert_bool(reeds.awake[0]).is_false()
	reeds.step(1.2)
	assert_bool(reeds.awake[0]).is_true()
	for c: SliceEnemy in _creatures(zone, "eel_pond"):
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
		assert_object(reeds.body_of(c)).is_null()

## Nothing within talk reach of a quest's giver is in the notice of a creature that wakes or appears when that
## quest starts: no fight starts on the line that gives the quest (the audit of 8 Dec, 1). Every camp of rooms
## here whose room wakes on a quest's start, and every Conditional of creatures that waits for one, is held
## against every spot the player can stand on within reach of the speaker whose talk starts that quest.
func test_no_creature_wakes_with_the_giver_of_its_quest_in_its_notice() -> void:
	_at_step(1)
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var waking := {}            # quest id -> [creature positions]
	for node: Node in zone.get_node("Actors").find_children("*", "Camp", true, false):
		var camp := node as Camp
		for room: Dictionary in Camp.rooms_of(camp.camp_id):
			for q: String in (room.get("wake_if", {}) as Dictionary).get("started", []):
				for n: String in room.creatures:
					waking[q] = waking.get(q, []) + [(camp.get_node(n) as Node2D).global_position]
	for node: Node in zone.get_node("Actors").find_children("*", "Conditional", true, false):
		var cond: Variant = JSON.parse_string((node as Conditional).only_if)
		for c in (node as Node).find_children("*", "SliceEnemy", true, false):
			for q: String in (cond as Dictionary).get("started", []):
				waking[q] = waking.get(q, []) + [(c as Node2D).global_position]
	assert_bool(waking.has(SIDE)).is_true()
	var checked := 0
	for q: String in waking:
		var speaker := String(Quests.defs[q].start.on).trim_prefix("talk:")
		for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
			if (node as Interactable).speaker_id != speaker:
				continue
			var giver := (node as Node2D).global_position
			var r := Interactable.REACH
			var y := -r
			while y <= r:
				var x := -r
				while x <= r:
					var spot := giver + Vector2(x, y)
					if Vector2(x, y).length() <= r and _stands(space, spot):
						checked += 1
						for at: Vector2 in waking[q]:
							assert_float(spot.distance_to(at)).override_failure_message("%s's talk at %s is %.0f px from a creature at %s" % [speaker, spot / PX, spot.distance_to(at) / PX, at / PX]).is_greater(SliceEnemy.NOTICE)
					x += STEP
				y += STEP
	assert_int(checked).is_greater(0)

func _box(node: Node) -> Rect2:
	var polys: Array = node.find_children("*", "Polygon2D", true, false)
	if node is Polygon2D:
		polys.append(node)
	var box := Rect2()
	var first := true
	for poly: Polygon2D in polys:
		for p in poly.polygon:
			var g := poly.to_global(p)
			if first:
				box = Rect2(g, Vector2.ZERO)
				first = false
			else:
				box = box.expand(g)
	return box

## What is said is what is drawn (the audit of 8 Dec, 2, 3 and 5 and its notes): the siding's name board stands
## where its prompt is, on posts with a small solid at their foot; the burner keeps to the doorstep of a hut with a
## door; no conifer stands on the rails; the fallen pine lies across the road and the crossing, not the line; the
## carriage door is drawn on the carriage, after the engine, where the door back is.
func test_the_pictures_match_the_words() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var props := zone.get_node("Props")
	var actors := zone.get_node("Actors")
	var board := _box(actors.get_node("Pic_SidingBoard/SidingBoard"))
	var look := (zone.get_node("Actors/SidingBoard") as Node2D).global_position
	# the prompt just south of the board, below its posts, where the player stands to read it
	assert_float(look.y).is_greater(board.end.y)
	assert_float(look.y - board.end.y).is_less(20.0 * PX)
	assert_float(absf(look.x - board.get_center().x)).is_less(board.size.x / 2.0)
	assert_object(props.get_node_or_null("SidingBoardBody")).is_not_null()
	assert_str(" ".join(Dialogue.lines_for("siding_board"))).contains("says the board")
	# the burner at his hut's door
	var door := _box(actors.get_node("Pic_BurnersHut/BurnersHutDoor"))
	var burner := (zone.get_node("Actors/CharcoalBurner") as Node2D).global_position
	assert_float(burner.distance_to(Vector2(door.get_center().x, door.end.y))).is_less(20.0 * PX)
	assert_str(" ".join(Dialogue.lines_for("woodcutter"))).contains("won't stir from his doorstep")
	assert_str(String(Quests.beat("camp:coal_forest").subtitle)).contains("steps out from his door")
	# no tree on the rails, and the pine's crown west of the line
	var xs: Array = plan.rails.xs
	var strip := Rect2((float(xs.min()) - 3.0) * PX, 0.0, (float(xs.max()) - float(xs.min()) + 8.0) * PX, zone.bounds.size.y)
	for node: Node in zone.get_node("Ground").get_children():
		if String(node.name).begins_with("Tree"):
			assert_bool(_box(node as Polygon2D).intersects(strip)).override_failure_message(String(node.name)).is_false()
	assert_float(_box(props.get_node("FallenPineCrown")).end.x).is_less(_room(plan, "line").position.x)
	# the carriage door: on the carriage, drawn after the engine, beside the door back
	var cdoor := actors.get_node("Pic_Carriage/CarriageDoor") as Polygon2D
	assert_int(cdoor.get_index()).is_greater(actors.get_node("Pic_Carriage/Carriage").get_index())
	var back := zone.get_node("Doors/ToValleyHalt") as Node2D
	var cbox := _box(cdoor)
	assert_bool(_rect(plan.train.rect).encloses(cbox)).is_true()
	assert_bool(back.global_position.y > cbox.position.y and back.global_position.y < cbox.end.y).is_true()

## Everything that stands up out of the ground is drawn in Actors at its foot line, so it y-sorts with the people
## and a walker behind it is drawn behind it (the Cogsworth audit's depth fault, found here too: the siding board, the
## headframe, the cottages and the cover were in Props, under everyone). Only the solids, and the two pictures that
## lie flat on the forest's edge (the Deep Seam's door, the fallen pine), are in Props, and nothing there is drawn
## over ground the player walks.
func test_every_standing_picture_sorts_at_its_foot_and_nothing_in_props_covers_walked_ground() -> void:
	_at_step(1)
	SaveGame.data.quests[SIDE] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:eel_pond")
	var plan := _plan()
	var zone := _go(ZONE)
	for camp: String in CAMPS:
		for c in _creatures(zone, camp):
			(c as Node).queue_free()            # the place itself, not its creatures' bodies
	await _ticks(2)
	var actors := zone.get_node("Actors") as Node2D
	assert_bool(actors.y_sort_enabled).is_true()
	var names: Array = []
	for n: Node in actors.get_children():
		if String(n.name).begins_with("Pic_"):
			names.append(String(n.name))
			var box := _box(n)
			assert_float(box.size.y).override_failure_message(String(n.name)).is_greater(0.0)
			assert_float(absf(box.end.y - (n as Node2D).position.y)).override_failure_message("%s sorts at %s, its foot is %s" % [n.name, (n as Node2D).position.y, box.end.y]).is_less(0.01)
	names.sort()
	var expected: Array = ["Pic_Carriage", "Pic_Engine", "Pic_SidingBoard", "Pic_StopBoard"]
	for b: Dictionary in plan.buildings + plan.blocks:
		expected.append("Pic_" + String(b.id).to_pascal_case())
	expected.sort()
	assert_array(names).is_equal(expected)
	# only solids and the two flat pictures in Props, and none of them over walked ground
	var props := zone.get_node("Props")
	var flat: Array = []
	for poly: Node in props.find_children("*", "Polygon2D", true, false):
		flat.append(String(poly.name))
	flat.sort()
	assert_array(flat).is_equal(["FallenPine", "FallenPineCrown", "SeamChain", "SeamDoor", "SeamFace"])
	var seen := _reach(zone, zone.spawn_position("start"))
	for poly: Node in props.find_children("*", "Polygon2D", true, false):
		var b := _box(poly)
		for k: Vector2i in seen:
			var at := Vector2(k) * STEP
			assert_bool(b.has_point(at)).override_failure_message("%s is drawn over walked ground at %s" % [poly.name, at / PX]).is_false()

## The woodcutter's and the burner's words hold whichever camp is freed first (the audit of 8 Dec, notes), and
## the halt's line names the train once Moss does. (The halt's name board keeps "No train has come yet" until the
## quest starts: routes/millrace_slip.txt hears those words after act 1, with the road built.)
func test_the_words_hold_whatever_is_freed_first() -> void:
	_at_step(1)
	var told := func(who: String) -> String: return " ".join(Dialogue.lines_for(who))
	assert_str(told.call("woodcutter")).contains("Free the clearing and the line")
	SaveGame.set_flag("camp_cleared:runaway_shunter")
	assert_str(told.call("woodcutter")).not_contains("belongs to a shunter")
	assert_str(told.call("woodcutter")).contains("still full of hog")
	assert_str(told.call("charcoal_burner")).contains("while that hog's in my clearing")
	assert_str(told.call("charcoal_burner")).not_contains("hear it")
	SaveGame.set_flag("camp_cleared:coal_forest")
	assert_str(told.call("woodcutter")).contains("see the charcoal burner at his hut")
	assert_str(told.call("charcoal_burner")).contains("Have a word with the woodcutter")
	SaveGame.set_flag("camp_cleared:runaway_shunter", false)
	assert_str(told.call("woodcutter")).contains("while that shunter's loose")
	assert_str(told.call("charcoal_burner")).contains("Now that shunter on the line")
	Quests.notify("talk:woodcutter")
	assert_str(told.call("woodcutter")).contains("Mind the shunter")
	SaveGame.set_flag("camp_cleared:runaway_shunter")
	assert_str(told.call("woodcutter")).not_contains("Mind the shunter")
	# the halt's line, after act 1 and before the quest
	SaveGame.reset()
	_after_act1()
	assert_str(told.call("millrace_line")).contains("a train, by the look of it")
	assert_str(told.call("halt_board")).contains("No train has come yet")

# --- the quests --------------------------------------------------------------------------------------
func test_the_last_stop_from_moss_to_the_burner_with_its_own_rewards() -> void:
	_after_act1()
	SaveGame.data.glint = 0
	var halt := _go(HALT)
	await _ticks(2)
	(halt.get_node(MOSS) as Interactable).interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("ride")
	# the train: the step is done on arrival at the siding
	var zone := _go(ZONE, "halt")
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("woodcutter")
	assert_str(Quests.tracked_text()).is_equal("The last stop: Ask the woodcutter at Fernhollow why the train stops there")
	var woodcutter := zone.get_node("Actors/Woodcutter") as Interactable
	assert_bool(woodcutter.wants_talk()).is_true()
	assert_str(" ".join(Dialogue.lines_for("woodcutter"))).contains("the line belongs to a shunter")
	woodcutter.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("clearing")
	# the burner will not come out yet, and his talk moves nothing
	var burner := zone.get_node("Actors/CharcoalBurner") as Interactable
	assert_bool(burner.wants_talk()).is_false()
	assert_str(" ".join(Dialogue.lines_for("charcoal_burner"))).contains("while that hog's in my clearing")
	burner.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("clearing")
	# the clearing freed: its flag, the step, its beat, each creature's Glint once
	_free(zone, "coal_forest")
	assert_bool(SaveGame.has_flag("camp_cleared:coal_forest")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("shunter")
	assert_int(int(SaveGame.data.glint)).is_equal(3 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("coal_forest/Shield1", "creature")).is_equal(0)
	assert_str(String(Quests.beat("camp:coal_forest").get("title", ""))).is_equal("The clearing is quiet")
	assert_str(" ".join(Dialogue.lines_for("charcoal_burner"))).contains("Now that shunter on the line")
	assert_str(" ".join(Dialogue.lines_for("stop_board"))).contains("something is running up and down them")
	# the shunter freed
	_free(zone, "runaway_shunter")
	assert_bool(SaveGame.has_flag("camp_cleared:runaway_shunter")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("burner")
	assert_int(int(SaveGame.data.glint)).is_equal(4 * GlintCache.fight_glint("creature"))
	assert_str(String(Quests.beat("camp:runaway_shunter").get("title", ""))).is_equal("The shunter rolls to a stop")
	assert_str(" ".join(Dialogue.lines_for("stop_board"))).contains("The line north is clear now")
	# the burner: 30 Glint and the line open, the quest's own rewards
	assert_bool(burner.wants_talk()).is_true()
	var glint := int(SaveGame.data.glint)
	burner.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)
	assert_bool(SaveGame.has_flag("line_open:cogsworth")).is_true()
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(30)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["line_open:cogsworth"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	assert_str(" ".join(Dialogue.lines_for("charcoal_burner"))).contains("The clamp's drawing well again")
	# both camps stay empty from then on, and the train still runs both ways
	zone = _go(ZONE, "halt")
	await _ticks(2)
	assert_int(_creatures(zone, "coal_forest").size()).is_equal(0)
	assert_int(_creatures(zone, "runaway_shunter").size()).is_equal(0)
	halt = _go(HALT, ZONE)
	await _ticks(2)
	assert_bool((halt.get_node("Doors/ToFoothillRoad") as Door).is_open()).is_true()
	assert_str(" ".join(Dialogue.lines_for("moss_halt"))).contains("The line's clear past Fernhollow")

func test_the_eel_catchers_trap_from_her_to_her_with_its_own_rewards() -> void:
	_at_step(1)
	SaveGame.data.glint = 0
	var zone := _go(ZONE)
	await _ticks(2)
	var catcher := zone.get_node("Actors/EelCatcher") as Interactable
	assert_str(" ".join(Dialogue.lines_for("eel_catcher"))).contains("Free the reeds and fetch it")
	catcher.interact()
	assert_str(Quests.current_step(SIDE).get("id", "")).is_equal("reeds")
	var trap := zone.get_node("Actors/If_eel_trap") as Conditional
	assert_bool(trap.visible).is_false()
	_reeds(zone).step(2.2)
	_free(zone, "eel_pond")
	assert_bool(SaveGame.has_flag("camp_cleared:eel_pond")).is_true()
	assert_str(Quests.current_step(SIDE).get("id", "")).is_equal("trap")
	assert_int(int(SaveGame.data.glint)).is_equal(2 * GlintCache.fight_glint("creature"))
	assert_str(String(Quests.beat("camp:eel_pond").get("title", ""))).is_equal("The reeds are still")
	# the trap shows at the water's edge, with its "!", and is walked to
	await _ticks(1)
	assert_bool(trap.visible).is_true()
	var take := zone.get_node("Actors/If_eel_trap/EelTrap") as Interactable
	assert_str(take.verb).is_equal("Take")
	assert_bool(take.wants_talk()).is_true()
	take.interact()
	assert_str(Quests.current_step(SIDE).get("id", "")).is_equal("back")
	assert_bool(trap.visible).is_false()
	var glint := int(SaveGame.data.glint)
	assert_bool(catcher.wants_talk()).is_true()
	catcher.interact()
	assert_str(Quests.state(SIDE)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(20)
	assert_int(int(Quests.defs[SIDE].rewards.glint)).is_equal(20)
	assert_array((Quests.defs[SIDE].rewards as Dictionary).keys()).is_equal(["glint"])
	assert_str(" ".join(Dialogue.lines_for("eel_catcher"))).contains("Fernhollow's nearly itself again")
	# the pond stays quiet
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone, "eel_pond").size()).is_equal(0)

func test_camps_freed_before_their_steps_count() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:coal_forest")
	SaveGame.set_flag("camp_cleared:runaway_shunter")
	Quests.notify("talk:woodcutter")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("burner")

# --- the leads ---------------------------------------------------------------------------------------
## Act 1's absent-road fallback stays word for word. With the road built and the real act1_done reward, the
## lead points to Moss; after the same card has shown it names The last stop. Then the quest tracks itself,
## then the eel-catcher, then the road on. The flags the
## quests set (act1_done, line_open:cogsworth) gate the leads, so a fixture that marks every quest done and sets
## no flag still shows act 1's end.
func test_the_leads_hand_on_from_act_1s_end() -> void:
	Zones.table.erase(ZONE)        # preserve the original absent-road assertions
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not id.begins_with("a2_")))
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(Quests.tracked_text()).is_equal("The line is open: " + ACT1_LEAD)
	SaveGame.set_flag("act1_done")
	assert_str(Quests.tracked_text()).is_equal("The line is open: " + ACT1_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_str(Quests.tracked_text()).is_equal("The line is open: " + BUILT_LEAD)
	SaveGame.set_flag("seen:act1_end")
	assert_str(Quests.tracked_text()).is_equal("The last stop: " + BUILT_LEAD)
	# not in a build without the road
	Zones.table.erase(ZONE)
	assert_str(String(Quests.lead().text)).is_equal(ACT1_LEAD)
	assert_str(Quests.tracked_text().to_lower()).contains(ACT1_LEAD.to_lower())
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:moss_halt")
	assert_str(Quests.tracked_text()).starts_with("The last stop: Take the train")
	Quests.notify("enter:foothill_road")
	for e: String in ["talk:woodcutter", "camp:coal_forest", "camp:runaway_shunter"]:
		SaveGame.set_flag("camp_cleared:" + e.get_slice(":", 1))
		Quests.notify(e)
	Quests.notify("talk:charcoal_burner")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_str(Quests.tracked_text()).is_equal("Fernhollow: The line is clear past Fernhollow. The eel-catcher at the pond has lost her trap in the reeds")
	_finish([SIDE])
	# The absent-town fallback stays exact. With the town built, the tracker gives the available route to
	# the tinkerer on Workshop Street (game/test/test_cogsworth.gd).
	Zones.table.erase("cogsworth")
	assert_str(Quests.tracked_text()).is_equal("The Foothill Road: The line is clear past Fernhollow. Cogsworth is up the Foothill Road, and the town is not built yet")
	Zones.table["cogsworth"] = String(TestBuild.zones()["cogsworth"])
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + BUILT_TOWN_LEAD)
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_bool(Quests.has_flag("zone_built:foothill_road")).is_true()
	assert_str(String(Quests.lead().text)).is_equal(ACT1_LEAD)

# --- the words ---------------------------------------------------------------------------------------
func test_the_words_added_have_no_dash() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/cogsworth.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for key: String in ["camp:coal_forest", "camp:runaway_shunter", "camp:eel_pond"]:
		var beat := Quests.beat(key)
		texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains(QUEST) or cond.contains("line_open:cogsworth"):
			texts.append_array([String(lead.title), String(lead.text)])
	for q: String in [QUEST, SIDE]:
		texts.append_array([String(Quests.defs[q].title), String(Quests.defs[q].summary)])
		for step: Dictionary in Quests.defs[q].steps:
			texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	# the file's 18 names and 93 lines (11 and 55 of this strand's, the rest act 2's second strand's: its own suite,
	# game/test/test_cogsworth.gd, counts them), the 3 beats' 6, the 4 leads' 8 (the 3 of this strand and the
	# second strand's first, which asks for line_open:cogsworth), the 2 quests' titles and summaries (4) and 8
	# steps, the 3 stand-ins' names
	assert_int(texts.size()).is_equal(140)
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")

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
	_free(zone, "coal_forest")
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The clearing is quiet")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free the runaway shunter on the line")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:coal_forest")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(3)
