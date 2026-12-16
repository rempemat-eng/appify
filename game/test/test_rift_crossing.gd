extends GdUnitTestSuite
## The Rift crossing, act 3's first strand (docs/vision/regions/rift-crossing.md; docs/story/act3.md, build order 1;
## game/data/plans/rift_crossing.json, tools/gen_rift_crossing.py): in the test build only, under its tag; the scenes
## are what their plans write; the desert line's train on Cogsworth's platform is a door once the stationmaster has
## started The broken span, in a build with the zone, and the same train is the way back; the place is closed, every
## way in it leads somewhere, the gorge is low and runs off both edges, every rim walked beside is railed and every
## span stands on a pier; the Look at the gap has both stumps and the fallen span in the picture; the bridge is
## Codex's creatures in the outline's roles, out of notice of every arrival and of the whole way up to the bridge's
## mouth; the gorge's wind costs ground and never a heart; The broken span plays from the stationmaster to the
## water-seller in its order with its own rewards, cannot be skipped or stuck, and is shelved without the zone;
## there is one water-seller; nothing of the stationmaster's, Moss's or the tinkerer's earlier lines is hidden; the
## leads hand on from act 2's end; every word added has no dash and claims no sound.

const SAVE := "user://test_rift_crossing_save.json"
const QUEST := "a3_the_broken_span"
const DESERT := "a2_the_desert_line"
const ZONE := "rift_crossing"
const TOWN := "cogsworth"
const CAMP := "Actors/DroversBridgeCamp"
const SELLER := "Actors/WaterSeller"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const PLAYER_TALL := 74.0           ## texels, feet to crown (docs/vision/size-guide.md: an adult is 74 art px at density 3)
const CREATURE_R := 12.0
const STEP := 6.0
const VIEW := Vector2(960, 540)
const LOOK_MAX := 144.0             ## game.gd LOOK_MAX: the aim's look-ahead, 48 world px
const ACT2_LEAD := "Act 2 is done. The desert line west is the way on, and the journey there is not built yet"
const MY_LEAD := "Act 2 is done. The stationmaster at Cogsworth can run the desert line's train as far as the Rift"
const AFTER_LEAD := "Drover's bridge is clear and the Rift is crossed. The dry road west to Palm Spring is next, and it is not built yet"
const STEPS := ["enter", "broken_span", "water_seller", "camp", "tell"]
const EVENTS := ["enter:rift_crossing", "talk:broken_span", "talk:water_seller", "camp:drovers_bridge", "talk:water_seller"]
const TRACKER := [
	"The broken span: Step up into the carriage at Cogsworth's platform and ride to the rail's end",
	"The broken span: Look at the gap in the viaduct, where the rails run out over the Rift",
	"The broken span: Follow the rim path north to Drover's bridge and ask the water-seller what holds her up",
	"The broken span: Free Drover's bridge",
	"The broken span: Tell the water-seller the bridge is clear"]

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
	# This suite holds the Rift crossing as it stands in a build without the next zone, the Drover's Road (build
	# order 2): the gate shut, its road not built, the water-seller staying. With that zone, test_drovers_road.gd.
	Zones.table.erase("dust_gulch")
	Zones.table.erase("drovers_road")
	_restores = Village.add_test_restores()

func after_test() -> void:
	TestBuild.forced = null
	Raids.reload()                          # the build's own raids again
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

## Act 2 done and its card seen, as routes/desert_line.txt leaves it: every quest before this strand done, with the
## flags of acts 1 and 2 set and the camps they freed. The broken span is not started.
func _after_act2() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"shard_home:cogsworth", "seen:opening", "seen:act1_end", "act1_done", "line_open:cogsworth",
			"met_company_buyer", "foundry_free", "foreman_engine_freed", "visited:foothill_road", "visited:cogsworth",
			"camp_cleared:coal_forest", "camp_cleared:runaway_shunter", "camp_cleared:eel_pond", "camp_cleared:spoil_loop",
			"camp_cleared:gorge_head", "folk:clack", "mover:journeyman", "region_free:cogsworth", "diggers_held",
			"workshop_open", "act2_done", "seen:act2_end"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1
	SaveGame.data.village.restored["workshop"] = 1

## The broken span at its step `step` (0 enter, 1 broken_span, 2 water_seller, 3 camp, 4 tell).
func _at_step(step: int) -> void:
	_after_act2()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 4:
		SaveGame.set_flag("camp_cleared:drovers_bridge")

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _creatures(zone: Zone) -> Array:
	var node := zone.get_node_or_null(CAMP) as Camp
	if node == null:
		return []
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of the bridge with hits that count.
func _free(zone: Zone) -> void:
	for c in _creatures(zone):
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

func _block(plan: Dictionary, id: String) -> Rect2:
	for b: Dictionary in plan.blocks:
		if String(b.id) == id:
			return _rect(b.rect)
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

## The ground a body of radius `r`, its circle `up` above its feet, can walk to from `from` (a flood over a STEP
## grid), as {cell: true}. It may run one step past the zone's bounds, so a hole in an edge shows as a cell
## outside them. The player's body when `r` is left out.
func _reach(zone: Zone, from: Vector2, r := PLAYER_R, up := PLAYER_UP) -> Dictionary:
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
			if _fits(space, Vector2(n) * STEP + Vector2(0, -up), r):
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
		if not p.is_visible_in_tree():
			continue
		for v: Vector2 in p.polygon:
			var g: Vector2 = p.global_transform * v
			if first:
				out = Rect2(g, Vector2.ZERO)
				first = false
			else:
				out = out.expand(g)
	return out

## Every point of a rect (global texels) nearest to `at`.
func _nearest(r: Rect2, at: Vector2) -> Vector2:
	return Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))

## What the camera shows with the feet at `feet`: it follows 8 world px above them, moved by `look`, the aim's
## look-ahead (game.gd: up to LOOK_MAX, 48 world px, any way), and stays inside the zone's bounds.
func _view(zone: Zone, feet: Vector2, look := Vector2.ZERO) -> Rect2:
	var centre := feet + Vector2(0, -8.0 * PX) + look
	centre.x = clampf(centre.x, zone.bounds.position.x + VIEW.x / 2.0, zone.bounds.end.x - VIEW.x / 2.0)
	centre.y = clampf(centre.y, zone.bounds.position.y + VIEW.y / 2.0, zone.bounds.end.y - VIEW.y / 2.0)
	return Rect2(centre - VIEW / 2.0, VIEW)

## Asserts that the carriage's drawn door covers nothing else drawn on the carriage: its WEST board and each of its
## windows lie on the carriage, clear of the door. Returns how many of them there are.
func _uncovered_by(zone: Zone, door: Rect2, carriage: Rect2) -> int:
	var n := 0
	for part: Node in zone.get_node("Ground").get_children():
		if String(part.name).begins_with("TrainBoard") or String(part.name).begins_with("TrainWindow"):
			n += 1
			var drawn := _box(part)
			assert_bool(carriage.encloses(drawn)).override_failure_message("%s is drawn off the carriage" % part.name).is_true()
			assert_bool(door.intersects(drawn)).override_failure_message("the carriage door covers %s" % part.name).is_false()
	return n

func _door_rect(door: Node) -> Rect2:
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	return Rect2((door as Node2D).position - shape.size / 2.0, shape.size)

# --- in the test build only ------------------------------------------------------------------------
func test_the_rift_crossing_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/rift_crossing/rift_crossing.tscn")
	assert_bool(Quests.has_flag("zone_built:rift_crossing")).is_true()
	_at_step(0)
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:rift_crossing")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_rift_crossing.py", "res://tools/gen_cogsworth.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing of this strand stands in a shipped zone: the Rift crossing and the train's door are in zones of the test
## build. So no shipped scene names them, and with the test zones out of the table the quest never starts, whoever
## is talked to, and the tracker keeps act 2's own last lead.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["zone_built:rift_crossing", "zones/rift_crossing", QUEST, "drovers_bridge", "water_seller", "ToRiftCrossing", "rift_crossed"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_act2()
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:stationmaster", "talk:water_seller", "talk:broken_span", "camp:drovers_bridge", "enter:rift_crossing"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("stationmaster")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Rift")
	# and his words are the ones he had: nothing of the train's run is said in a build without the zone
	assert_str(_said("stationmaster")).is_equal("Pendle went west with the last train. If the viaduct's down, he's somewhere on the far side of it.")
	assert_str(_said("desert_train")).is_equal("A train stands cold at the platform, as it has since the storm. WEST, says the board on its carriage.")

## A save that holds the quest active is put back to not started in a build without the zone, at every step; what
## was freed stays freed, and offered again in a build with it the quest runs on from the bridge already clear.
func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_zone() -> void:
	for step: int in STEPS.size():
		_at_step(step)
		Zones.table.erase(ZONE)
		Quests.shelve_unbuilt()
		assert_str(Quests.state(QUEST)).override_failure_message(str(step)).is_equal("none")
		assert_str(String(SaveGame.data.get("tracked", ""))).is_equal("")
		assert_str(String(Quests.lead().get("text", ""))).is_equal(ACT2_LEAD)
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		SaveGame.reset()
	_at_step(4)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_bool(Quests.notify("talk:stationmaster")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_bool(SaveGame.has_flag("camp_cleared:drovers_bridge")).is_true()
	# the bridge already clear: its step is passed over as soon as it is reached, and her second talk ends the quest
	for event: String in ["enter:rift_crossing", "talk:broken_span", "talk:water_seller"]:
		assert_bool(Quests.notify(event)).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("tell")
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")

# --- the way there -----------------------------------------------------------------------------------
## The desert line's train on Cogsworth's platform is a door once the stationmaster has started The broken span, and
## only in a build with the zone: the carriage's door and its step board are drawn on the door's own condition, the
## door is on the platform's north edge under the carriage, walked to, clear of every talk there, and before the
## quest nothing is open. The doors meet, every arrival 20 px clear of every door, and the same train is the way
## back at every step and after the quest.
func test_the_train_is_a_door_once_the_stationmaster_has_been_asked_and_the_doors_meet() -> void:
	_after_act2()
	SaveGame.data.quests[DESERT] = {"state": "active", "step": 2}
	var town := _go(TOWN, "platform")
	await _ticks(2)
	var plan := _plan(TOWN)
	var door := town.get_node("Doors/ToRiftCrossing") as Door
	var boarding := town.get_node("Ground/If_train_boarding") as Conditional
	var want := {"started": [QUEST], "flags": ["zone_built:rift_crossing"]}
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(TOWN)
	assert_dict(JSON.parse_string(door.only_if)).is_equal(want)
	assert_dict(JSON.parse_string(boarding.only_if)).is_equal(want)
	# act 2 still running: the stationmaster's talk moves nothing of act 3, and the door is shut
	assert_bool(Quests.notify("talk:stationmaster")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_bool(door.is_open()).is_false()
	assert_bool(boarding.visible).is_false()
	# act 2 done: shut until he has been asked
	_finish([DESERT])
	assert_bool(door.is_open()).is_false()
	var master := town.get_node("Actors/If_stationmaster/Stationmaster") as Interactable
	assert_bool(master.is_visible_in_tree()).is_true()
	assert_bool(master.wants_talk()).is_true()
	master.interact()
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_bool(door.is_open()).is_true()
	assert_bool(boarding.visible).is_true()
	assert_bool(master.wants_talk()).is_false()
	# shut in a build without the zone
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the door: on the platform's north edge, under the carriage and the door drawn on it; the step board joins them
	var platform := _room(plan, "platform")
	var rect := _door_rect(door)
	assert_bool(platform.encloses(rect)).is_true()
	assert_float(rect.position.y).is_equal(platform.position.y)
	var carriage := _box(town.get_node("Ground/TrainCarriage0"))
	var drawn_door := _box(town.get_node("Ground/If_train_boarding/CarriageDoorOpen"))
	var board := _box(town.get_node("Ground/If_train_boarding/BoardingStep"))
	assert_bool(carriage.encloses(drawn_door)).is_true()
	assert_float(drawn_door.position.x).is_greater_equal(rect.position.x)
	assert_float(drawn_door.end.x).is_less_equal(rect.end.x)
	# no door is shorter than who steps through it (world-rules 12.2; the audit of #601, 2): the player, and the
	# stand-in figure of the man who sends him to it; and it covers neither the WEST board nor a window
	assert_float(drawn_door.size.y).is_greater_equal(PLAYER_TALL)
	assert_float(drawn_door.size.y).is_greater_equal(_box(master.get_node("Body")).merge(_box(master.get_node("Head"))).size.y)
	assert_int(_uncovered_by(town, drawn_door, carriage)).is_greater(2)
	assert_float(board.position.y).is_less_equal(carriage.end.y)
	assert_float(board.end.y).is_greater_equal(platform.position.y)
	# no talk on the platform or the square is within reach of the door, so none is walked into it: a prompt shows
	# while the player's body touches its circle and the door takes him when his body touches its rect, so the two
	# are a body's width apart and more (the audit of #601, 4: at 16 px wide the door met the buyer's prompt)
	for it: Node in town.get_node("Actors").find_children("*", "Interactable", true, false):
		if (it as Node2D).is_visible_in_tree():
			var at := (it as Node2D).global_position
			assert_float(at.distance_to(_nearest(rect, at))).override_failure_message(String(it.name)).is_greater((it as Interactable).reach() + 2.0 * PLAYER_R)
	var seen := _reach(town, town.spawn_position("start"))
	assert_bool(_reached(seen, door.global_position, 12.0)).is_true()
	assert_bool(_reached(seen, town.spawn_position(ZONE), 6.0)).is_true()
	# the arrival back stands clear of everyone on the platform and in the square
	for it: Node in town.get_node("Actors").find_children("*", "Interactable", true, false):
		if (it as Node2D).is_visible_in_tree():
			assert_float((it as Node2D).global_position.distance_to(town.spawn_position(ZONE))).override_failure_message(String(it.name)).is_greater(20.0 * PX)
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var here := _go(ZONE, TOWN)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("broken_span")
	var back := here.get_node("Doors/ToCogsworth") as Door
	assert_str(back.target_zone).is_equal(TOWN)
	assert_str(back.target_spawn).is_equal(ZONE)
	assert_str(back.only_if).is_equal("")
	assert_int(here.get_node("Doors").get_child_count()).is_equal(2)      # the train, and the gate's door, shut here
	var town_scene: Zone = auto_free((load(String(TestBuild.zones()[TOWN])) as PackedScene).instantiate())
	for pair: Array in [[here, TOWN], [here, "start"], [town_scene, ZONE], [town_scene, "foothill_road"], [town_scene, "towpath"], [town_scene, "foundry"], [town_scene, "start"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var r := _door_rect(d).grow(20.0 * PX - 0.01)
			assert_bool(r.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	# the door back is under the carriage's drawn door, on the trackside's north edge, and is walked to
	var rift := _plan()
	var back_rect := _door_rect(back)
	assert_bool(_room(rift, "trackside").encloses(back_rect)).is_true()
	assert_float(back_rect.position.y).is_equal(_room(rift, "trackside").position.y)
	var open_door := _box(here.get_node("Ground/TrainDoor"))
	assert_bool(_box(here.get_node("Ground/TrainCarriage0")).encloses(open_door)).is_true()
	assert_float(open_door.position.x).is_greater_equal(back_rect.position.x)
	assert_float(open_door.end.x).is_less_equal(back_rect.end.x)
	# as tall as the player and as the water-seller's stand-in figure, the same door as at the platform, and over
	# neither the WEST board nor a window
	assert_float(open_door.size.y).is_greater_equal(PLAYER_TALL)
	assert_float(open_door.size.y).is_greater_equal(_box(here.get_node(SELLER + "/Body")).merge(_box(here.get_node(SELLER + "/Head"))).size.y)
	assert_vector(open_door.size).is_equal(drawn_door.size)
	assert_int(_uncovered_by(here, open_door, _box(here.get_node("Ground/TrainCarriage0")))).is_greater(2)
	assert_bool(_reached(_reach(here, here.spawn_position("start")), back.global_position, 12.0)).is_true()
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ZONE))
	var again := Zones.current.get_node("Doors/ToRiftCrossing") as Door
	assert_bool(again.is_open()).is_true()
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(TOWN))
	# open at every step and once the quest is done: nobody is left on the wrong side of the line
	for step: int in STEPS.size() + 1:
		if step == STEPS.size():
			_finish([QUEST])
		else:
			SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
		assert_bool(again.is_open()).override_failure_message(str(step)).is_true()

# --- the place ---------------------------------------------------------------------------------------
## Closed and on the grid: every room, every thing, the water-seller and the door are walked to from where the
## player gets up, in every state of the quest; nothing walked is off the floor; the rooms join as the page says.
## One water-seller stands in the zone in every state, and every talk spot is seen: none lies inside a picture that
## sorts in front of it, and no two meet.
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	for c in _creatures(zone):
		(c as Node).queue_free()                # the place itself, not its creatures' bodies
	await _ticks(2)
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
		for v: float in room.rect:
			assert_float(fmod(v, 8.0)).override_failure_message("%s is off the 8 px grid" % room.id).is_equal(0.0)
	var pictures: Array = zone.get_node("Actors").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pic_"))
	for state: int in STEPS.size() + 2:
		# not started, each step, done
		if state == 0:
			SaveGame.data.quests.erase(QUEST)
		elif state <= STEPS.size():
			SaveGame.data.quests[QUEST] = {"state": "active", "step": state - 1}
		else:
			_finish([QUEST])
			SaveGame.set_flag("rift_crossed")
		for cond: Node in zone.find_children("*", "Conditional", true, false):
			(cond as Conditional).refresh()
		await _ticks(2)
		var seen := _reach(zone, zone.spawn_position("start"))
		for room: Dictionary in plan.rooms:
			var walked := false
			for k: Vector2i in seen:
				if _rect(room.rect).has_point(Vector2(k) * STEP):
					walked = true
					break
			assert_bool(walked).override_failure_message("%s cannot be walked to" % room.id).is_true()
		for k: Vector2i in seen:
			var at := Vector2(k) * STEP
			assert_bool(zone.bounds.has_point(at)).override_failure_message("walked out of the zone at %s" % at).is_true()
			var on_floor := false
			for r in floors:
				if r.grow(0.5).has_point(at):
					on_floor = true
					break
			assert_bool(on_floor).override_failure_message("walked into a wall or the gorge at %s" % (at / PX)).is_true()
		var talks: Array[Interactable] = []
		var sellers := 0
		for node: Node in zone.find_children("*", "Interactable", true, false):
			var it := node as Interactable
			if it.speaker_id == "water_seller":
				sellers += 1 if it.is_visible_in_tree() else 0
			if not it.is_visible_in_tree():
				continue
			talks.append(it)
			assert_bool(_reached(seen, it.global_position, Interactable.REACH * 0.6)).override_failure_message(String(it.name)).is_true()
			# seen: no picture that sorts in front of it (its foot further south) is drawn over the spot
			for pic: Node2D in pictures:
				if pic.position.y > it.global_position.y:
					assert_bool(_box(pic).has_point(it.global_position)).override_failure_message("%s stands behind %s" % [it.name, pic.name]).is_false()
			# and it stands on the floor, inside the zone, with a line to say
			assert_bool(floors.any(func(r: Rect2) -> bool: return r.has_point(it.global_position))).override_failure_message(String(it.name)).is_true()
			assert_str(_said(it.speaker_id)).override_failure_message(String(it.name)).is_not_empty()
		# the gap, the train, the gate, the waymark and one water-seller
		assert_int(talks.size()).override_failure_message(str(state)).is_equal(5)
		assert_int(sellers).override_failure_message(str(state)).is_equal(1)
		for i in talks.size():
			for j in range(i + 1, talks.size()):
				var d := talks[i].global_position.distance_to(talks[j].global_position)
				assert_float(d).override_failure_message("%s and %s meet" % [talks[i].name, talks[j].name]).is_greater_equal(2.0 * Interactable.REACH)
		assert_bool(_reached(seen, (zone.get_node("Doors/ToCogsworth") as Node2D).global_position, 12.0)).is_true()
		for sp: Node in zone.get_node("Spawns").get_children():
			assert_bool(_reached(seen, (sp as Node2D).position, 6.0)).override_failure_message(String(sp.name)).is_true()
	# one water-seller in the whole game: no other zone of the build has one
	for zone_id: String in Zones.table:
		var path := String(Zones.table[zone_id])
		if zone_id != ZONE and path.ends_with(".tscn"):
			assert_bool(FileAccess.get_file_as_string(path).contains("\"water_seller")).override_failure_message(zone_id).is_false()
	# the rooms join: the trackside to the crossing, the crossing to the rim path, the path round its bend up to the
	# bridge's east end, the deck between the two bridgeheads, the road east; the far pier only over the deck
	for pair: Array in [["trackside", "crossing"], ["crossing", "rim_path"], ["rim_path", "path_east"], ["path_east", "path_north"],
			["path_north", "bridgehead_east"], ["bridgehead_east", "deck"], ["deck", "pier_west"], ["bridgehead_east", "road_east"]]:
		assert_bool(_room(plan, pair[0]).grow(1.0).intersects(_room(plan, pair[1]))).override_failure_message(str(pair)).is_true()
	for other: Dictionary in plan.rooms:
		if not ["deck", "pier_west"].has(String(other.id)):
			assert_bool(_room(plan, "pier_west").grow(1.0).intersects(_rect(other.rect))).override_failure_message(String(other.id)).is_false()
	# the water-seller on the east bridgehead beside her handcart, the gate's Look on the far pier, the gap's on the
	# crossing, the train's on the trackside, the waymark's on the road east
	for pair: Array in [[SELLER, "bridgehead_east"], ["Actors/DroversGate", "pier_west"], ["Actors/BrokenSpan", "crossing"],
			["Actors/RailsEndTrain", "trackside"], ["Actors/RiftWaymark", "road_east"]]:
		assert_bool(_room(plan, pair[1]).has_point((zone.get_node(String(pair[0])) as Node2D).global_position)).override_failure_message(str(pair)).is_true()
	assert_float((zone.get_node(SELLER) as Node2D).global_position.distance_to(_nearest(_rect(plan.cart.foot), (zone.get_node(SELLER) as Node2D).global_position))).is_less(24.0 * PX)

## The gorge stops feet and lets shots over (tools/gen_physics.py: low, as water); the banks and the line's bed are
## full walls; the blocks are low and the handcart, taller than a person, is not. The gorge, its stream and the line
## run off the zone's edges and the roads reach them (world-rules 9.1).
func test_the_gorge_is_low_the_banks_a_wall_and_everything_carries_on_past_the_edges() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	var low := 0
	var walls := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Gorge"):
			low += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Bank") or n.begins_with("Edge"):
			walls += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(low).is_greater(1)
	assert_int(walls).is_greater(4)
	for body: Node in zone.get_node("Props").get_children():
		if body is StaticBody2D:
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(String(body.name)).is_equal(1 if body.name == "CartBody" else 1 | 16)
	for b: Dictionary in plan.blocks:
		# low by the rule too: under a person's shoulder (docs/physics.md, 64 texels)
		assert_float(float(b.height) * PX).override_failure_message(String(b.id)).is_less(64.0)
	assert_float(float(plan.cart.parasol) * PX).is_greater_equal(64.0)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	for at: Vector2 in [Vector2(232, 20), Vector2(200, 200), Vector2(264, 300), Vector2(232, 440)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no low gorge at %s" % at).is_false()
	for at: Vector2 in [Vector2(40, 200), Vector2(480, 250), Vector2(440, 350), Vector2(40, 96), Vector2(100, 372), Vector2(340, 150)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()
	# the gorge is one band down the whole zone, the same width at both edges, and it is drawn past them with its
	# stream; the deck spans exactly the gorge (world-rules 7.5)
	var box := _rect(plan.box)
	var gorge := _rect(plan.low.rects[0])
	assert_int((plan.low.rects as Array).size()).is_equal(1)
	assert_float(gorge.position.y).is_equal(box.position.y)
	assert_float(gorge.end.y).is_equal(box.end.y)
	for name: String in ["Gorge", "Stream", "GorgeGreen", "GorgeBandEast0", "GorgeBandWest0"]:
		var drawn := _box(zone.get_node("Ground/" + name))
		assert_float(drawn.position.y).override_failure_message(name).is_less(box.position.y)
		assert_float(drawn.end.y).override_failure_message(name).is_greater(box.end.y)
		assert_bool(drawn.position.x >= gorge.position.x and drawn.end.x <= gorge.end.x).override_failure_message(name).is_true()
	var deck := _room(plan, "deck")
	assert_float(deck.position.x).is_equal(gorge.position.x)
	assert_float(deck.end.x).is_equal(gorge.end.x)
	# the line runs off both edges, on the same two rails either side of the gap; the Drover's Road reaches the east
	# edge as floor and the west edge as drawn road, on the bridge's line
	for i: int in 2:
		var west := _box(zone.get_node("Ground/Rail0_%d" % i))
		var east := _box(zone.get_node("Ground/Rail1_%d" % i))
		assert_float(west.position.x).is_less(box.position.x)
		assert_float(east.end.x).is_greater(box.end.x)
		assert_float(west.position.y).is_equal(east.position.y)
	assert_float(_room(plan, "road_east").end.x).is_equal(box.end.x)
	var road_west := _box(zone.get_node("Ground/RoadWest"))
	assert_float(road_west.position.x).is_less(box.position.x)
	assert_float(road_west.end.x).is_equal(_room(plan, "pier_west").position.x)
	assert_float(road_west.position.y).is_equal(_room(plan, "road_east").position.y)
	assert_float(road_west.size.y).is_equal(_room(plan, "road_east").size.y)
	# the ground is drawn past every edge, so nothing shows the canvas (world-rules 9.10)
	assert_bool(_box(zone.get_node("Ground/Scrub")).encloses(box.grow(32.0 * PX))).is_true()

## Everything that stands up out of the ground is drawn in Actors at its foot line, so it y-sorts with the people;
## Props holds only solids, and nothing in it is drawn. Every rim a walker comes to is railed (world-rules 3.7): the
## deck by its two parapets with 40 px open between them, the bridgeheads by the parapets' wings, the rim path and
## the crossing by their rail and the red board across the track. Every span stands on a pier: the bridge's in the
## stream under its middle with an abutment on each wall, a pier under each of the viaduct's stumps. The train and
## the handcart are the size guide's, nobody can walk behind the train, and the gate shuts the far pier's west edge.
func test_every_rim_is_railed_every_span_has_its_pier_and_the_train_is_to_size() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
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
	var want: Array = ["Pic_Cart"]
	for b: Dictionary in plan.blocks:
		want.append("Pic_" + "".join(Array(String(b.id).split("_")).map(func(w: String) -> String: return w.capitalize())))
	want.sort()
	assert_array(names).is_equal(want)
	assert_array(zone.get_node("Props").find_children("*", "Polygon2D", true, false)).is_empty()
	# every floor cell that touches the gorge has a rail on that edge: walked along each rim, no body reaches within
	# 4 px of the gorge but through a rail (the deck's ends are its mouths, floor on both sides)
	var gorge := _rect(plan.low.rects[0])
	var rails: Array[Rect2] = []
	for b: Dictionary in plan.blocks:
		rails.append(_rect(b.rect))
		if not ["drovers_gate", "waymark"].has(String(b.id)):
			assert_int(int(b.height)).override_failure_message(String(b.id)).is_equal(9)
	for room: Dictionary in plan.rooms:
		var r := _rect(room.rect)
		var edges: Array = []
		if String(room.id) == "deck":
			edges = [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)]]
		elif is_equal_approx(r.position.x, gorge.end.x):
			edges = [[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)]]
		elif is_equal_approx(r.end.x, gorge.position.x):
			edges = [[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)]]
		for e: Array in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var n := int(a.distance_to(b) / 3.0)
			for i in range(1, n):
				var at := a.lerp(b, float(i) / float(n))
				var deck := _room(plan, "deck")
				if String(room.id) != "deck" and at.y > deck.position.y and at.y < deck.end.y:
					continue                # the bridge's mouth: the deck goes on
				assert_bool(rails.any(func(k: Rect2) -> bool: return k.grow(0.5).has_point(at))).override_failure_message("no rail on %s's rim at %s" % [room.id, at / PX]).is_true()
	# the deck: 40 px open between its parapets, which run its whole length
	var deck := _room(plan, "deck")
	var north := _block(plan, "parapet_north")
	var south := _block(plan, "parapet_south")
	assert_float(north.position.y).is_equal(deck.position.y)
	assert_float(south.end.y).is_equal(deck.end.y)
	assert_float(north.size.x).is_equal(deck.size.x)
	assert_float(south.size.x).is_equal(deck.size.x)
	assert_float(south.position.y - north.end.y).is_equal(40.0 * PX)
	# piers: the bridge's under the middle of its span, in the stream, from the deck's south edge down; an abutment
	# on each wall; no stretch of deck longer than 96 px without one (size guide)
	var pier := _rect(plan.bridge.pier)
	var stream := Rect2(float(plan.gorge.stream[0]) * PX, gorge.position.y, float(plan.gorge.stream[1]) * PX, gorge.size.y)
	assert_float(pier.position.y).is_equal(deck.end.y)
	assert_bool(stream.intersects(pier)).is_true()
	assert_float(absf(pier.get_center().x - deck.get_center().x)).is_less(8.0 * PX)
	assert_float(pier.position.x - deck.position.x).is_less_equal(96.0 * PX)
	assert_float(deck.end.x - pier.end.x).is_less_equal(96.0 * PX)
	assert_float(_rect(plan.bridge.abutments[0]).position.x).is_equal(gorge.position.x)
	assert_float(_rect(plan.bridge.abutments[1]).end.x).is_equal(gorge.end.x)
	for name: String in ["BridgePier", "BridgeAbutment0", "BridgeAbutment1"]:
		assert_bool(gorge.encloses(_box(zone.get_node("Ground/" + name)))).override_failure_message(name).is_true()
	# the viaduct: each stump out from its rim on the line, a pier under each, the gap between them open
	var east := _box(zone.get_node("Ground/ViaductEastStump"))
	var west := _box(zone.get_node("Ground/ViaductWestStump"))
	assert_float(east.end.x).is_equal(gorge.end.x)
	assert_float(west.position.x).is_equal(gorge.position.x)
	assert_float(east.position.x - west.end.x).is_greater_equal(40.0 * PX)
	for pair: Array in [[east, "ViaductPier0"], [west, "ViaductPier1"]]:
		var under := _box(zone.get_node("Ground/" + String(pair[1])))
		var stump := pair[0] as Rect2
		assert_float(under.position.y).is_equal(stump.end.y)
		assert_bool(under.position.x >= stump.position.x and under.end.x <= stump.end.x).override_failure_message(String(pair[1])).is_true()
	for i: int in 2:
		# the rails end where the stumps end: nothing is drawn across the gap but the fallen span below
		assert_float(_box(zone.get_node("Ground/Rail0_%d" % i)).end.x).is_equal(west.end.x)
		assert_float(_box(zone.get_node("Ground/Rail1_%d" % i)).position.x).is_equal(east.position.x)
		assert_bool(east.grow(0.5).intersects(_box(zone.get_node("Ground/Rail1_%d" % i)))).is_true()
	var fallen := _box(zone.get_node("Ground/ViaductFallenSpan"))
	assert_bool(gorge.encloses(fallen)).is_true()
	assert_float(fallen.position.x).is_greater(west.end.x)
	assert_float(fallen.end.x).is_less(east.position.x)
	# it lies between the stumps, down in the gorge: inside the line's band, askew, and in the darker stone
	assert_float(fallen.position.y).is_greater_equal(east.position.y)
	assert_float(fallen.end.y).is_less_equal(east.end.y)
	var span := zone.get_node("Ground/ViaductFallenSpan") as Polygon2D
	assert_bool(is_equal_approx(span.polygon[0].y, span.polygon[1].y)).is_false()
	assert_bool(span.color.is_equal_approx((zone.get_node("Ground/ViaductEastStump") as Polygon2D).color)).is_false()
	assert_bool(stream.intersects(fallen)).is_true()
	# the train: the engine at least 96 long with its tender and 52 tall, a carriage at least 64 long and 36 tall
	# (docs/vision/size-guide.md), the very rectangles it has at Cogsworth's platform, moved; wholly inside the zone;
	# on the line; its buffer between it and the crossing; and no floor behind it or under it
	var ground := zone.get_node("Ground") as Node2D
	assert_int(ground.z_index).is_less(0)
	var engine := _box(ground.get_node("TrainEngine")).merge(_box(ground.get_node("TrainTender")))
	assert_float(engine.size.x).is_greater_equal(96.0 * PX)
	assert_float(_box(ground.get_node("TrainEngine")).size.y).is_greater_equal(52.0 * PX)
	var carriage := _box(ground.get_node("TrainCarriage0"))
	assert_float(carriage.size.x).is_greater_equal(64.0 * PX)
	assert_float(carriage.size.y).is_greater_equal(36.0 * PX)
	var theirs: Dictionary = _plan(TOWN).desert_train
	var mine: Dictionary = plan.train
	var shift := Vector2(float(mine.engine[0]) - float(theirs.engine[0]), float(mine.engine[1]) - float(theirs.engine[1]))
	for key: String in ["engine", "tender"]:
		assert_bool(_rect(mine[key]).is_equal_approx(Rect2(_rect(theirs[key]).position + shift * PX, _rect(theirs[key]).size))).override_failure_message(key).is_true()
	assert_bool(_rect(mine.carriages[0]).is_equal_approx(Rect2(_rect(theirs.carriages[0]).position + shift * PX, _rect(theirs.carriages[0]).size))).is_true()
	assert_int(int(mine.engine_height)).is_equal(int(theirs.engine_height))
	assert_int(int(mine.height)).is_equal(int(theirs.height))
	var band := _rect(mine.band)
	var parts := 0
	for n: Node in ground.get_children():
		if String(n.name).begins_with("Train") and n.name != "TrainStep":
			parts += 1
			var b := _box(n)
			assert_bool(zone.bounds.encloses(b)).override_failure_message("%s is drawn outside the zone" % n.name).is_true()
			assert_bool(band.encloses(b)).override_failure_message("%s is drawn off the line's bed" % n.name).is_true()
	assert_int(parts).is_greater(4)
	for room: Dictionary in plan.rooms:
		assert_bool(band.intersects(_rect(room.rect))).override_failure_message("%s lies behind the train" % room.id).is_false()
	assert_float(band.end.y).is_equal(_room(plan, "trackside").position.y)
	var rail_ys: Array = plan.rails.ys
	assert_float(_rect(mine.engine).position.y).is_equal(float(rail_ys[0]) * PX)
	var buffer := _rect(plan.buffer.rect)
	assert_float(buffer.position.x).is_greater_equal(_room(plan, "crossing").end.x)
	assert_float(buffer.end.x).is_less_equal(_rect(mine.engine).position.x)
	# the handcart: 28 to 44 long, its parasol 36 to 40 high, a barrel 14 (size guide); flush with the road's north
	# edge, so nobody stands behind it, and 40 px of road left to pass it
	var cart := _rect(plan.cart.foot)
	var head := _room(plan, "bridgehead_east")
	assert_float(cart.size.x).is_between(28.0 * PX, 44.0 * PX)
	assert_float(float(plan.cart.parasol)).is_between(36.0, 40.0)
	assert_float(float(plan.cart.barrel)).is_equal(14.0)
	assert_float(cart.position.y).is_equal(head.position.y)
	assert_float(head.end.y - cart.end.y).is_greater_equal(40.0 * PX)
	var cart_pic := _box(actors.get_node("Pic_Cart"))
	assert_float(cart_pic.size.y).is_greater_equal(36.0 * PX)
	# the gate shuts the far pier's west edge, 48 px between its posts on the road's line, and the road goes on behind it
	var gate := _block(plan, "drovers_gate")
	var far := _room(plan, "pier_west")
	assert_float(gate.position.x).is_equal(far.position.x)
	assert_float(gate.size.y).is_between(32.0 * PX, 48.0 * PX)
	assert_float(gate.position.y).is_equal(_box(zone.get_node("Ground/RoadWest")).position.y)
	# nothing a person uses is shorter than it should be: the standing figure is 26 px, the parapets and rails 9, the
	# gate 14 with posts 18, the waymark 16
	var figure := _box(zone.get_node(SELLER + "/Body")).merge(_box(zone.get_node(SELLER + "/Head")))
	assert_float(figure.size.y).is_equal(26.0 * PX)

## The Look at the gap describes what is drawn, and all of it is in the picture from where it is read: both stumps,
## their piers, the fallen span and the foot of its pier, inside the camera's view with the feet anywhere in the
## Look's reach on the crossing, wherever the aim's look-ahead has moved the camera (48 px any way: the first play
## of the route had the far stump off the picture's west edge with the mouse left to the east).
func test_the_look_at_the_gap_has_both_stumps_and_the_fallen_span_in_the_picture() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var look := zone.get_node("Actors/BrokenSpan") as Interactable
	assert_str(look.speaker_id).is_equal("broken_span")
	assert_str(look.verb).is_equal("Look")
	var crossing := _room(plan, "crossing")
	var seen := _reach(zone, zone.spawn_position("start"))
	var stood := 0
	for k: Vector2i in seen:
		var feet := Vector2(k) * STEP
		if not crossing.has_point(feet) or feet.distance_to(look.global_position) > look.reach():
			continue
		stood += 1
		for lx: float in [-1.0, 0.0, 1.0]:
			for ly: float in [-1.0, 0.0, 1.0]:
				var ahead := Vector2(lx, ly) * LOOK_MAX
				var view := _view(zone, feet, ahead).grow(-9.0)
				for name: String in ["ViaductEastStump", "ViaductWestStump", "ViaductPier0", "ViaductPier1", "ViaductFallenSpan", "ViaductFallenPier", "Rail0_0", "Rail1_1"]:
					var drawn := _box(zone.get_node("Ground/" + name)).intersection(Rect2(_rect(plan.low.rects[0]).position.x, 0, _rect(plan.low.rects[0]).size.x, zone.bounds.size.y))
					assert_bool(drawn.has_area() and view.encloses(drawn)).override_failure_message("%s is out of the picture from %s with the camera looking %s" % [name, feet / PX, ahead / PX]).is_true()
	assert_int(stood).is_greater(20)
	assert_float(LOOK_MAX).is_equal(48.0 * PX)
	# its words name only what is drawn there
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
	var words := _said("broken_span")
	for named: String in ["stump", "far stump", "span", "stream", "red board", "path follows the rim north"]:
		assert_str(words).contains(named)
	assert_object(zone.get_node_or_null("Actors/Pic_LineClosed")).is_not_null()

# --- the bridge --------------------------------------------------------------------------------------
## Drover's bridge is the outline's camp: Codex's creatures in its roles (two rushers on the deck, a shooter on the
## far pier), each at a home it can stand on. Every home is out of notice of every arrival, of the trackside, the
## crossing, the rim path and both legs of its bend, the road east and the east bridgehead but its mouth, and beyond
## a leash from the water-seller; the bridge's mouth wakes it.
func test_the_bridge_is_codexs_and_wakes_only_at_its_mouth() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var seen := _reach(zone, zone.spawn_position("start"))
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	var node := zone.get_node(CAMP) as Camp
	assert_str(node.camp_id).is_equal("drovers_bridge")
	assert_array(Camp.rooms_of("drovers_bridge")).is_empty()
	assert_int(zone.find_children("*", "Camp", true, false).size()).is_equal(1)
	var deck := _room(plan, "deck")
	var far := _room(plan, "pier_west")
	var head := _room(plan, "bridgehead_east")
	var mouth := Rect2(head.position, Vector2(56.0 * PX, head.size.y))
	var rest := Rect2(head.position + Vector2(56.0 * PX, 0), head.size - Vector2(56.0 * PX, 0))
	var quiet: Array[Rect2] = [rest]
	for id: String in ["trackside", "crossing", "rim_path", "path_east", "path_north", "road_east"]:
		quiet.append(_room(plan, id))
	var seller := (zone.get_node(SELLER) as Node2D).global_position
	var roles := []
	for c: SliceEnemy in _creatures(zone):
		roles.append(c.role)
		assert_object(c.get_script()).is_same(slice_script)
		assert_int(c.max_hp).is_equal(base_hp)
		var own := _own_radius(c)
		assert_float(own).is_equal(CREATURE_R)
		var home := far if c.role == "shooter" else deck
		assert_bool(home.grow(-own).has_point(c.global_position)).override_failure_message("%s stands off its ground" % c.name).is_true()
		assert_bool(_fits(space, c.global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		for r in quiet:
			assert_float(c.global_position.distance_to(_nearest(r, c.global_position))).override_failure_message("%s notices %s" % [c.name, r]).is_greater(SliceEnemy.NOTICE)
		for sp: Node in zone.get_node("Spawns").get_children():
			if String(sp.name) != "far_pier":
				assert_float(c.global_position.distance_to((sp as Node2D).position)).override_failure_message("%s notices the arrival %s" % [c.name, sp.name]).is_greater(SliceEnemy.NOTICE)
		assert_float(c.global_position.distance_to(seller)).override_failure_message("%s's leash reaches the water-seller" % c.name).is_greater(SliceEnemy.LEASH)
		# and from every spot she is talked to from, it is out of notice
		assert_float(c.global_position.distance_to(seller)).is_greater(SliceEnemy.NOTICE + Interactable.REACH)
	assert_array(roles).is_equal(["rusher", "rusher", "shooter"])
	# the bridge's mouth does wake it
	var woken := false
	for c: SliceEnemy in _creatures(zone):
		if c.global_position.distance_to(_nearest(mouth, c.global_position)) < SliceEnemy.NOTICE:
			woken = true
	assert_bool(woken).is_true()
	# both rushers stand in the wind's lane, so the fight starts on the deck
	var lane := (zone.get_node("Draughts/DeckWind") as Draught).lane_rect()
	for c: SliceEnemy in _creatures(zone):
		assert_bool(lane.has_point(c.global_position)).override_failure_message(String(c.name)).is_equal(c.role == "rusher")

## Wherever the player's body fits, a creature's fits within 15 texels of the feet (docs/physics.md, rule 4: no
## place the player fits and a creature cannot reach), and wherever a creature can walk the player can too, so
## none can be wedged where the fight's pilot or a player cannot come: on the deck, the far pier and all the way
## back to the train.
func test_no_spot_shelters_the_player_from_a_creature_and_none_holds_a_creature() -> void:
	_at_step(3)
	var zone := _go(ZONE)
	var home := (_creatures(zone)[0] as Node2D).global_position
	for c in _creatures(zone):
		(c as Node).queue_free()
	await _ticks(2)
	var mine := _reach(zone, zone.spawn_position("start"))
	var theirs := _reach(zone, home, CREATURE_R, 0.0)
	assert_int(theirs.size()).is_greater(1000)
	for k: Vector2i in mine:
		var feet := Vector2(k) * STEP
		var near := false
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				var at := feet + Vector2(dx, dy) * STEP
				if at.distance_to(feet) <= 15.0 and theirs.has(Vector2i((at / STEP).round())):
					near = true
		assert_bool(near).override_failure_message("the player fits at %s and no creature comes within 15 texels" % (feet / PX)).is_true()
	for k: Vector2i in theirs:
		var at := Vector2(k) * STEP
		var met := false
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				if mine.has(k + Vector2i(dx, dy)) and (Vector2(dx, dy) * STEP).length() <= 15.0:
					met = true
		assert_bool(met).override_failure_message("a creature fits at %s and the player cannot come within 15 texels" % (at / PX)).is_true()
	# no slot a body just fits beside a prop: every block and the handcart stands against its floor's edge
	var plan := _plan()
	var props: Array = (plan.blocks as Array).map(func(b: Dictionary) -> Rect2: return _rect(b.rect))
	props.append(_rect(plan.cart.foot))
	for r: Rect2 in props:
		var flush := false
		for room: Dictionary in plan.rooms:
			var f := _rect(room.rect)
			if f.intersects(r) and (is_equal_approx(r.position.x, f.position.x) or is_equal_approx(r.end.x, f.end.x)
					or is_equal_approx(r.position.y, f.position.y) or is_equal_approx(r.end.y, f.end.y)):
				flush = true
		assert_bool(flush).override_failure_message("%s stands off every edge" % r).is_true()

## One Draught crosses the deck: the ice caves' draught with a dust look, blowing down the gorge over the 40 px
## between the parapets. Nothing gives a lee, so it shoves wherever its dust is drawn. A gust shoves the player
## south until the downwind parapet stops him, on the deck, and costs no heart, at full hearts and at one; it
## shoves nobody off the deck or on the banks; under reduced motion the shove is the same.
func test_the_gorges_wind_shoves_to_the_downwind_parapet_and_costs_no_heart() -> void:
	_at_step(4)
	var plan := _plan()
	var zone := _go(ZONE, "bridgehead")
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	var winds := zone.find_children("*", "Draught", true, false)
	assert_int(winds.size()).is_equal(1)
	var d := winds[0] as Draught
	assert_str(String(d.get_path())).ends_with("Draughts/DeckWind")
	assert_vector(d.wind).is_equal(Vector2.DOWN)
	assert_float(d.push).is_equal(180.0)
	assert_float(d.period()).is_equal(4.5)
	assert_float(d.tell).is_greater_equal(0.9)
	assert_int(d.lee_mask).is_equal(0)
	# dust, not the ice caves' snow
	assert_bool(d.streak_colour == Draught.STREAK).is_false()
	assert_bool(d.tell_colour == Draught.TELL).is_false()
	# the lane: the open deck, parapet to parapet and rim to rim, and nothing else
	var deck := _room(plan, "deck")
	var north := _block(plan, "parapet_north")
	var south := _block(plan, "parapet_south")
	var lane := d.lane_rect()
	assert_bool(lane.is_equal_approx(Rect2(deck.position.x, north.end.y, deck.size.x, south.position.y - north.end.y))).is_true()
	# drawn where it shoves: every point of the lane a body can stand on is exposed, the upwind parapet's foot too
	var stood := 0
	var y := lane.position.y
	while y <= lane.end.y:
		var x := lane.position.x + 3.0
		while x < lane.end.x:
			if _stands(zone.get_world_2d().direct_space_state, Vector2(x, y)) and lane.has_point(Vector2(x, y)):
				stood += 1
				assert_bool(d.exposed(Vector2(x, y), [_player.get_rid()])).override_failure_message("sheltered at %s" % (Vector2(x, y) / PX)).is_true()
			x += STEP
		y += STEP
	assert_int(stood).is_greater(200)
	for still: bool in [false, true]:
		SaveGame.data.settings["reduced_motion"] = still
		for hearts: int in [_player.max_hp, 1]:
			_player.hp = hearts
			var from := Vector2(lane.get_center().x, lane.position.y + 18.0)
			_player.global_position = from
			d.clock = d.calm + d.tell + 0.02
			await _ticks(70)                 # the whole gust and more
			assert_str(d.state()).is_not_equal("gust")
			# shoved south, stopped by the parapet: still on the deck, his body against its north face, not in the gorge
			assert_float(_player.global_position.y).is_greater(from.y + 30.0 * PX)
			assert_float(_player.global_position.y).is_less(south.position.y)
			assert_float(south.position.y - _player.global_position.y).is_less(PLAYER_R + PLAYER_UP + 1.5)
			assert_float(absf(_player.global_position.x - from.x)).is_less(1.0)
			assert_bool(deck.has_point(_player.global_position)).is_true()
			assert_int(_player.hp).override_failure_message("a gust cost a heart").is_equal(hearts)
			assert_bool(_player.is_defeated()).is_false()
	SaveGame.data.settings["reduced_motion"] = false
	# off the deck nobody is shoved: on the east bridgehead at the mouth and on the far pier
	for at: Vector2 in [Vector2(deck.end.x + 12.0, deck.get_center().y), Vector2(deck.position.x - 12.0, deck.get_center().y)]:
		_player.global_position = at
		d.clock = d.calm + d.tell + 0.02
		await _ticks(30)
		assert_float(_player.global_position.distance_to(at)).is_less(1.0)
	# none of it cost a heart: still the one heart the last gusts were taken at
	assert_int(_player.hp).is_equal(1)
	# at the lane's two ends, the bridge's mouths, a gust shoves nobody off the deck: he ends against the south
	# parapet, on the deck, where a body stands, as in its middle
	var space := zone.get_world_2d().direct_space_state
	for x: float in [lane.position.x + 1.0, lane.position.x + PLAYER_R, lane.end.x - PLAYER_R, lane.end.x - 1.0]:
		var from := Vector2(x, lane.position.y + 18.0)
		assert_bool(_stands(space, from)).override_failure_message("no standing at %s" % (from / PX)).is_true()
		_player.global_position = from
		d.clock = d.calm + d.tell + 0.02
		await _ticks(70)
		var to := _player.global_position
		assert_float(to.y).override_failure_message("not shoved at the lane's end %s" % (from / PX)).is_greater(from.y + 30.0 * PX)
		assert_float(to.y).override_failure_message("shoved off the deck from %s to %s" % [from / PX, to / PX]).is_less(south.position.y)
		assert_float(south.position.y - to.y).is_less(PLAYER_R + PLAYER_UP + 1.5)
		assert_float(absf(to.x - from.x)).is_less(1.0)
		assert_bool(deck.has_point(to)).override_failure_message("shoved off the deck from %s to %s" % [from / PX, to / PX]).is_true()
		assert_bool(_stands(space, to)).is_true()
		assert_int(_player.hp).is_equal(1)
	# and the creatures keep their footing: only the player is shoved (world/draught.gd). The bridge held again, all
	# three of its creatures stood in the lane and held still, the player in it too: gust after gust shoves him to
	# the parapet and moves none of them
	_player.hp = _player.max_hp
	SaveGame.data.flags.erase("camp_cleared:drovers_bridge")
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 3}
	zone = _go(ZONE, "bridgehead")
	await _ticks(2)
	d = zone.get_node("Draughts/DeckWind") as Draught
	lane = d.lane_rect()
	var beasts := _creatures(zone)
	assert_int(beasts.size()).is_equal(3)
	var stood_at: Array[Vector2] = []
	for i: int in beasts.size():
		var c := beasts[i] as SliceEnemy
		c.set_physics_process(false)             # it neither walks nor strikes: whatever moves it now is the wind
		if not lane.has_point(c.global_position):
			c.global_position = Vector2(lane.position.x + 36.0 + 48.0 * i, lane.position.y + 30.0)   # the shooter, off its pier
		assert_bool(d.exposed(c.global_position)).override_failure_message("%s is out of the wind" % c.name).is_true()
		stood_at.append(c.global_position)
	var shoved: Array = []
	d.pushed.connect(func(who: Node2D) -> void: shoved.append(who))
	for gusts: int in 3:
		var from := Vector2(lane.end.x - 24.0, lane.position.y + 18.0)
		_player.global_position = from
		d.clock = d.calm + d.tell + 0.02
		await _ticks(70)
		assert_float(_player.global_position.y).override_failure_message("the gust did not blow").is_greater(from.y + 30.0 * PX)
		for i: int in beasts.size():
			assert_vector((beasts[i] as Node2D).global_position).override_failure_message("the gust moved %s" % beasts[i].name).is_equal(stood_at[i])
	assert_int(shoved.size()).is_greater(0)
	for who: Node2D in shoved:
		assert_object(who).is_same(_player)

# --- the quest ---------------------------------------------------------------------------------------
## The quest is the outline's row: main, started at the stationmaster once The desert line is done in a build with
## the zone, five steps on the row's events in the row's order, 30 Glint and rift_crossed.
func test_the_quest_is_the_outlines_row() -> void:
	var def: Dictionary = Quests.defs[QUEST]
	assert_str(String(def.title)).is_equal("The broken span")
	assert_str(String(def.kind)).is_equal("main")
	assert_str(String(def.start.on)).is_equal("talk:stationmaster")
	assert_dict(def.start["if"]).is_equal({"done": [DESERT], "flags": ["zone_built:rift_crossing"]})
	assert_array((def.steps as Array).map(func(s: Dictionary) -> String: return String(s.id))).is_equal(STEPS)
	assert_array((def.steps as Array).map(func(s: Dictionary) -> String: return String(s.on))).is_equal(EVENTS)
	for i: int in STEPS.size():
		# only the bridge can be done early, and it is passed over when it has been
		assert_bool((def.steps[i] as Dictionary).has("done_if")).override_failure_message(STEPS[i]).is_equal(STEPS[i] == "camp")
		assert_bool((def.steps[i] as Dictionary).has("if")).is_false()
	assert_dict(def.steps[3].done_if).is_equal({"flags": ["camp_cleared:drovers_bridge"]})
	assert_int(int(def.rewards.glint)).is_equal(30)
	assert_array(def.rewards.flags).is_equal(["rift_crossed"])
	assert_int((def.rewards as Dictionary).size()).is_equal(2)
	# not before The desert line is done, whatever else is; and only in a build with the zone
	_after_act2()
	SaveGame.data.quests[DESERT] = {"state": "active", "step": 0}
	assert_bool(Quests.notify("talk:stationmaster")).is_true()           # act 2's own step, not this quest
	assert_str(Quests.state(QUEST)).is_equal("none")
	SaveGame.data.quests.erase(DESERT)
	assert_bool(Quests.notify("talk:stationmaster")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	_finish([DESERT])
	Zones.table.erase(ZONE)
	assert_bool(Quests.notify("talk:stationmaster")).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_bool(Quests.notify("talk:stationmaster")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("active")

## No step can be skipped and none can be lost: at each step only its own event moves the quest, exactly one step;
## every other event of the quest, in any order, moves nothing. The tracker names the step in every state.
func test_no_step_is_skipped_and_the_tracker_names_each() -> void:
	for step: int in STEPS.size():
		_at_step(step)
		SaveGame.data.flags.erase("camp_cleared:drovers_bridge")
		assert_str(Quests.tracked_text()).override_failure_message(str(step)).is_equal(TRACKER[step])
		for other: String in ["talk:stationmaster", "talk:desert_train", "talk:rails_end_train", "talk:drovers_gate", "talk:rift_waymark",
				"enter:cogsworth", "enter:rift_crossing", "talk:broken_span", "talk:water_seller", "camp:drovers_bridge"]:
			if other == EVENTS[step]:
				continue
			assert_bool(Quests.notify(other)).override_failure_message("%s moved step %s" % [other, STEPS[step]]).is_false()
			assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(STEPS[step])
		assert_bool(Quests.notify(EVENTS[step])).is_true()
		if step == STEPS.size() - 1:
			assert_str(Quests.state(QUEST)).is_equal("done")
		else:
			assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(STEPS[step + 1])
		SaveGame.reset()
	# the bridge freed before she is asked: her first talk is still the asking, her second the telling; one talk
	# never does both
	_at_step(2)
	SaveGame.set_flag("camp_cleared:drovers_bridge")
	assert_str(_said("water_seller")).contains("Was that you on the bridge just now")
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("tell")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[4])
	assert_str(_said("water_seller")).contains("Clear? All of it")
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")
	# the bridge freed before the gap is looked at: the Look is still next
	SaveGame.reset()
	_at_step(1)
	SaveGame.set_flag("camp_cleared:drovers_bridge")
	assert_bool(Quests.notify("talk:water_seller")).is_false()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("broken_span")
	# and she says so: the deck is quiet, which is true, and the gap at the rail's end comes first (the audit of
	# #601, 1: she said the bridge was still held seconds after it was freed). Her two lines, word for word; not the
	# line she has while the bridge is held, and not the asking or the thanks, which are the next steps'
	assert_array(Array(Dialogue.lines_for("water_seller"))).is_equal([
		"The deck has gone quiet. Was that you? Then you walked straight past the viaduct to get here.",
		"Go back down the rim path to the rail's end and look at the gap where the rails run out. Then come and tell me the bridge is clear."])
	assert_str(Quests.tracked_text()).is_equal(TRACKER[1])
	# the Look done, she asks as she does of anyone who freed the bridge first
	assert_bool(Quests.notify("talk:broken_span")).is_true()
	assert_str(_said("water_seller")).contains("Was that you on the bridge just now")
	# while the bridge is held she still says what she said, at this step
	SaveGame.reset()
	_at_step(1)
	assert_str(_said("water_seller")).is_equal("Water for Palm Spring, if I ever get it over that bridge. Don't go near the deck unless you mean it.")

func test_the_broken_span_from_the_stationmaster_to_the_water_seller_with_its_own_rewards() -> void:
	_after_act2()
	SaveGame.data.glint = 0
	var town := _go(TOWN, "platform")
	await _ticks(2)
	assert_str(Quests.tracked_text()).is_equal("The way west: " + MY_LEAD)
	var master := town.get_node("Actors/If_stationmaster/Stationmaster") as Interactable
	assert_bool(master.wants_talk()).is_true()
	assert_str(_said("stationmaster")).contains("as far as the Rift's east rim")
	assert_str(_said("desert_train")).contains("A train stands cold")
	master.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[0])
	assert_str(_said("stationmaster")).contains("carriage door is at the east end of the platform")
	assert_str(_said("desert_train")).contains("goes as far as the Rift")
	# the train: down at the rail's end, the gap next
	var door := town.get_node("Doors/ToRiftCrossing") as Door
	var zone := _go(door.target_zone, door.target_spawn)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("broken_span")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[1])
	var gap := zone.get_node("Actors/BrokenSpan") as Interactable
	var seller := zone.get_node(SELLER) as Interactable
	assert_bool(gap.wants_talk()).is_true()
	assert_bool(seller.wants_talk()).is_false()
	assert_str(_said("water_seller")).contains("if I ever get it over that bridge")
	seller.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("broken_span")
	assert_str(_said("broken_span")).contains("end in the air")
	gap.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[2])
	assert_bool(gap.wants_talk()).is_false()
	assert_bool(seller.wants_talk()).is_true()
	# the water-seller: why she is held up, Palm Spring's pool, and the wind
	assert_str(_said("water_seller")).contains("Their pool has gone to mud")
	assert_str(_said("water_seller")).contains("Mind the wind on the deck")
	seller.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("camp")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[3])
	assert_bool(seller.wants_talk()).is_false()
	assert_str(_said("water_seller")).contains("They're still on the bridge")
	assert_bool(Quests.notify("talk:water_seller")).is_false()
	# the bridge freed: Glint once a creature, the beat, and her last talk next
	assert_int(_creatures(zone).size()).is_equal(3)
	_free(zone)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:drovers_bridge")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("tell")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[4])
	assert_int(int(SaveGame.data.glint)).is_equal(3 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("drovers_bridge/Shooter3", "creature")).is_equal(0)
	assert_str(String(Quests.beat("camp:drovers_bridge").get("title", ""))).is_equal("Drover's bridge is clear")
	assert_bool(seller.wants_talk()).is_true()
	var glint := int(SaveGame.data.glint)
	var flags_before: Dictionary = (SaveGame.data.flags as Dictionary).duplicate()
	seller.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)
	assert_bool(SaveGame.has_flag("rift_crossed")).is_true()
	assert_int((SaveGame.data.flags as Dictionary).size() - flags_before.size()).is_equal(1)
	assert_str(Quests.tracked_text()).is_equal("The Rift: " + AFTER_LEAD)
	# she stays where she is and promises nothing that is not there; the gate says the road is not built
	await _ticks(1)
	assert_bool(seller.is_visible_in_tree()).is_true()
	assert_bool(seller.wants_talk()).is_false()
	assert_str(_said("water_seller")).contains("The drovers keep a gate shut on the far side")
	assert_str(_said("drovers_gate")).contains("That road is not built yet")
	assert_str(_said("rift_waymark")).contains("not built yet")
	assert_str(_said("stationmaster")).contains("Drover's bridge is clear, they tell me")
	# the words are words: nobody here sells anything, and the Looks move nothing, cost nothing and pay nothing
	for speaker: String in ["water_seller", "stationmaster", "rails_end_train", "drovers_gate", "rift_waymark", "broken_span"]:
		assert_dict(Gear.offer(speaker)).override_failure_message(speaker).is_empty()
		glint = int(SaveGame.data.glint)
		assert_bool(Quests.notify("talk:" + speaker)).override_failure_message(speaker).is_false()
		assert_int(int(SaveGame.data.glint)).is_equal(glint)

## Going down on the bridge costs Glint, never progress: the game's own rule. The bridge freed stays freed, and the
## water-seller stands where she stood on a later visit.
func test_a_bridge_freed_stays_freed() -> void:
	_at_step(3)
	var zone := _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(3)
	_free(zone)
	await _ticks(2)
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("tell")
	assert_bool((zone.get_node(SELLER) as Interactable).is_visible_in_tree()).is_true()
	# where a downed player gets up is the rail's end, out of the bridge's notice
	assert_bool(_room(_plan(), "trackside").has_point(zone.spawn_position("start"))).is_true()

## Nothing that was said before is hidden: in every state of act 2's last quest the stationmaster, the train, Moss
## (on Cogsworth's platform and on the halt's) and the tinkerer say exactly what they say in a build without the
## zone, and the stationmaster's talk still moves The desert line. With act 2 done and this quest in each of its
## states, Moss and the tinkerer still say their own lines; only the stationmaster and the train have new ones.
func test_no_earlier_line_of_the_stationmaster_moss_or_the_tinkerer_is_hidden() -> void:
	var speakers: Array = ["stationmaster", "desert_train", "moss_cogsworth", "moss_halt", "moss", "tinkerer"]
	var states: Array = [["none", 0], ["active", 0], ["active", 1], ["active", 2]]
	for st: Array in states:
		_after_act2()
		for f: String in ["act2_done", "seen:act2_end"]:
			SaveGame.data.flags.erase(f)
		SaveGame.data.quests.erase(DESERT)
		if st[0] == "active":
			SaveGame.data.quests[DESERT] = {"state": "active", "step": st[1]}
		var with: Array = speakers.map(func(s: String) -> String: return _said(s))
		Zones.table.erase(ZONE)
		var without: Array = speakers.map(func(s: String) -> String: return _said(s))
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		assert_array(with).override_failure_message(str(st)).is_equal(without)
		for line: String in with:
			assert_str(line).is_not_empty()
		SaveGame.reset()
	_after_act2()
	SaveGame.data.quests[DESERT] = {"state": "active", "step": 0}
	assert_str(_said("stationmaster")).contains("That train? The desert line's, bound west")
	Quests.notify("talk:stationmaster")
	assert_str(Quests.current_step(DESERT).get("id", "")).is_equal("train")
	assert_str(Quests.state(QUEST)).is_equal("none")
	# act 2 done: in each state of this quest Moss and the tinkerer are untouched by it
	for state: int in STEPS.size() + 2:
		SaveGame.reset()
		_after_act2()
		if state >= 1 and state <= STEPS.size():
			SaveGame.data.quests[QUEST] = {"state": "active", "step": state - 1}
		elif state > STEPS.size():
			_finish([QUEST])
			SaveGame.set_flag("rift_crossed")
		var with: Array = ["moss_cogsworth", "moss_halt", "moss", "tinkerer"].map(func(s: String) -> String: return _said(s))
		Zones.table.erase(ZONE)
		var without: Array = ["moss_cogsworth", "moss_halt", "moss", "tinkerer"].map(func(s: String) -> String: return _said(s))
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		assert_array(with).override_failure_message(str(state)).is_equal(without)
		assert_str(_said("stationmaster")).is_not_empty()
		assert_str(_said("stationmaster")).override_failure_message(str(state)).is_not_equal("Pendle went west with the last train. If the viaduct's down, he's somewhere on the far side of it.")
	# every line of this file waits for the zone, but the things that stand only in it
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/rift_crossing.json"))
	for id: String in ["stationmaster", "desert_train"]:
		for entry: Dictionary in file[id].entries:
			assert_bool((entry.get("if", {}).get("flags", []) as Array).has("zone_built:rift_crossing")).override_failure_message(id).is_true()
			# and for act 2's last quest done, so none of them is said while that quest's own lines are due
			assert_bool((entry.get("if", {}).get("done", []) as Array).has(DESERT)).override_failure_message(id).is_true()
			assert_int(int(entry.get("priority", 0))).is_greater(0)

# --- the leads ---------------------------------------------------------------------------------------
## Act 2's last lead ("the journey there is not built yet") gives way to the stationmaster in a build with the zone
## once the card has been seen, keeping its first words; then the quest's steps; after it a lead that says the dry
## road is next and not built. Without the zone act 2's lead stands. Both new leads stand before act 2's and after
## the journeyman's, and a fixture with every quest done and no flags still shows act 1's end.
func test_the_leads_hand_on_from_act_2s_end() -> void:
	_after_act2()
	SaveGame.data.flags.erase("seen:act2_end")
	assert_str(String(Quests.lead().text)).is_equal(ACT2_LEAD)          # until the card has been seen
	SaveGame.set_flag("seen:act2_end")
	assert_str(Quests.tracked_text()).is_equal("The way west: " + MY_LEAD)
	assert_str(MY_LEAD).starts_with("Act 2 is done")
	Zones.table.erase(ZONE)
	assert_str(String(Quests.lead().text)).is_equal(ACT2_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the workshop left over still has its say first, as side quests do
	SaveGame.data.quests.erase("a2_the_workshop")
	assert_str(String(Quests.lead().text)).contains("journeyman")
	_finish(["a2_the_workshop"])
	Quests.notify("talk:stationmaster")
	for step: int in STEPS.size():
		assert_str(Quests.tracked_text()).is_equal(TRACKER[step])
		Quests.notify(EVENTS[step])
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_str(Quests.tracked_text()).is_equal("The Rift: " + AFTER_LEAD)
	assert_str(AFTER_LEAD).contains("not built yet")
	var texts: Array = Quests.leads.map(func(l: Dictionary) -> String: return String(l.text))
	var act2 := texts.find(ACT2_LEAD)
	var journeyman := texts.find("The tinkerer's journeyman has come down to Crossroads. He is waiting on the burnt lot on the halt road")
	assert_int(act2).is_greater(-1)
	for mine: String in [MY_LEAD, AFTER_LEAD]:
		assert_int(texts.find(mine)).override_failure_message(mine).is_between(journeyman + 1, act2 - 1)
	# act 2's card is as it was, and it is the one a build without the zone shows. A build with the zone shows a
	# second card of the same id before it, the same but for its end, which says how far the train goes instead of
	# "The story goes on when it is" (the audit of #601, 3: the card said nothing was built over a tracker that
	# named the train). Both say the journey past the Rift is not built, which is true of both builds
	var ends: Array = Quests.cards.filter(func(c: Dictionary) -> bool: return String(c.id) == "act2_end")
	# Dust Gulch and the Drover's Road precede these two. See test_drovers_road.gd.
	assert_int(ends.size()).is_equal(4)
	var with_zone: Dictionary = ends[2]
	var without_zone: Dictionary = ends[3]
	assert_str(String(without_zone.text)).is_equal("Cogsworth is free and its great shard is home. The desert line west is the way on, after the Company's crates and the marshal who went with the last train. The journey there is not built yet. The story goes on when it is.")
	assert_dict(without_zone["if"]).is_equal({"flags": ["act2_done"]})
	assert_str(String(with_zone.text)).is_equal("Cogsworth is free and its great shard is home. The desert line west is the way on, after the Company's crates and the marshal who went with the last train. The journey there is not built yet past the Rift. The stationmaster at Cogsworth can run the desert line's train as far as its east rim.")
	assert_dict(with_zone["if"]).is_equal({"flags": ["act2_done", "zone_built:rift_crossing"]})
	for key: String in ["id", "title", "subtitle", "seconds"]:
		assert_str(str(with_zone[key])).override_failure_message(key).is_equal(str(without_zone[key]))
	assert_str(String(with_zone.text)).not_contains("The story goes on when it is")
	# which is due: act 2 just done and its card not seen yet, with the zone and without it; game.gd sets seen:<id>
	# for the one it shows, so one flag covers both and neither is shown twice, whichever build loads the save next
	SaveGame.reset()
	_after_act2()
	SaveGame.data.flags.erase("seen:act2_end")
	assert_bool(Quests.has_flag("zone_built:rift_crossing")).is_true()
	assert_dict(Quests.due_card()).is_equal(with_zone)
	# the card and the lead under it no longer contradict each other: both name the stationmaster's train
	SaveGame.set_flag("seen:act2_end")
	assert_dict(Quests.due_card()).is_empty()
	assert_str(String(Quests.lead().text)).is_equal(MY_LEAD)
	var train := "stationmaster at Cogsworth can run the desert line's train as far as"
	assert_str(String(with_zone.text)).contains(train)
	assert_str(MY_LEAD).contains(train)
	Zones.table.erase(ZONE)
	assert_dict(Quests.due_card()).is_empty()                       # seen in a build with the zone, not shown again without it
	SaveGame.data.flags.erase("seen:act2_end")
	assert_dict(Quests.due_card()).is_equal(without_zone)
	assert_str(String(Quests.lead().text)).is_equal(ACT2_LEAD)
	SaveGame.set_flag("seen:act2_end")
	assert_dict(Quests.due_card()).is_empty()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_dict(Quests.due_card()).is_empty()                       # seen without the zone, not shown again with it
	# before act 2 is done neither is due
	SaveGame.data.flags.erase("seen:act2_end")
	SaveGame.data.flags.erase("act2_done")
	assert_str(String(Quests.due_card().get("id", ""))).is_not_equal("act2_end")
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

# --- the words ---------------------------------------------------------------------------------------
const SOUNDS := ["hear", "hears", "heard", "ring", "rings", "rang", "clank", "clanks", "clang", "rattle", "rattles",
	"hiss", "hisses", "roar", "roars", "thud", "boom", "rumble", "rumbles", "creak", "creaks", "tick", "ticking",
	"strikes", "whistle", "whistles", "bang", "sound", "sounds", "noise", "loud", "echo", "echoes", "groan", "groans",
	"squeal", "screech", "chime", "chimes", "knock", "knocks", "clatter", "clatters", "whine", "whines", "toot", "hoot",
	"steam", "chuff", "chuffs", "fizz", "fizzes", "whoosh", "crack", "cracks", "pop", "pops", "caw", "caws", "shriek",
	"shrieks", "howl", "howls", "moan", "moans"]

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/rift_crossing.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	var beat := Quests.beat("camp:drovers_bridge")
	texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains("zone_built:rift_crossing") or cond.contains("rift_crossed"):
			texts.append_array([String(lead.title), String(lead.text)])
	texts.append_array([String(Quests.defs[QUEST].title), String(Quests.defs[QUEST].summary)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	for card: Dictionary in Quests.cards:
		if JSON.stringify(card.get("if", {})).contains("zone_built:rift_crossing"):
			texts.append_array([String(card.title), String(card.subtitle), String(card.text)])
	# the file's 7 names and 35 lines (the stationmaster's 7, the two trains' 4 and 2, the gap's 4, the
	# water-seller's 14, the gate's 2 and the waymark's 2), the beat's 2, the 2 leads' 4, the quest's title, summary
	# and 5 steps, the water-seller's stand-in name, and the 3 of act 2's card as a build with the zone shows it
	assert_int(texts.size()).is_equal(59)
	var words := RegEx.create_from_string("[a-z]+")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")
		# nothing claims a sound the game does not play (the region page: the zone has no sound of its own)
		for m: RegExMatch in words.search_all(text.to_lower()):
			assert_bool(SOUNDS.has(m.get_string())).override_failure_message("\"%s\" claims a sound" % text).is_false()

# --- in the game itself ------------------------------------------------------------------------------
func test_in_the_game_itself_the_tag_the_beat_and_the_file() -> void:
	_at_step(3)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free Drover's bridge")
	_free(zone)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("Drover's bridge is clear")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Tell the water-seller the bridge is clear")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:drovers_bridge")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(4)
	# every talk spot and the door back, with the feet at it, is on the picture and under none of the HUD's top
	# pieces (ui/hud.gd top_panels)
	var spots: Array = zone.find_children("*", "Interactable", true, false).filter(func(n: Node) -> bool: return (n as Node2D).is_visible_in_tree())
	spots.append(zone.get_node("Doors/ToCogsworth"))
	assert_int(spots.size()).is_equal(6)
	for spot: Node2D in spots:
		var on := Rect2(_view(zone, spot.global_position).position, VIEW)
		var at := spot.global_position - on.position
		assert_bool(Rect2(Vector2.ZERO, VIEW).grow(-24.0).has_point(at)).override_failure_message(String(spot.name)).is_true()
		for panel: Rect2 in game.hud.top_panels():
			assert_bool(panel.grow(6.0).has_point(at)).override_failure_message("%s is under the HUD at %s" % [spot.name, panel]).is_false()
			# nor is the head of whoever stands there (26 px up)
			assert_bool(panel.has_point(at + Vector2(0, -26.0 * PX))).override_failure_message("%s's head is under the HUD at %s" % [spot.name, panel]).is_false()

## Going down on the deck with the bridge half fought, in the game itself (game.gd _on_downed): the player gets up at
## the rail's end with full hearts, a share of his Glint lies where he fell, on the deck, where he can walk back to
## it, the quest is where it was, and the bridge is whole again and at rest. From there it is finished as before.
func test_going_down_on_the_deck_mid_camp_leaves_a_state_that_can_be_finished() -> void:
	_at_step(3)
	SaveGame.data.glint = 100
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var deck := _room(_plan(), "deck")
	# one of the deck's is hurt and one is freed, then he goes down between the parapets
	var first := _creatures(zone)
	assert_int(first.size()).is_equal(3)
	for c in first:
		c.set_physics_process(false)
		c.set("target", _player)
	_player.global_position = (first[0] as Node2D).global_position + Vector2(-60, 0)
	assert_bool(first[0].take_hit(1, Vector2.RIGHT, 0.0)).is_true()
	assert_int(int(first[0].get("hp"))).is_less(int(first[0].get("max_hp")))
	_player.global_position = (first[1] as Node2D).global_position + Vector2(-60, 0)
	assert_bool(first[1].take_hit(int(first[1].get("hp")) * 2, Vector2.RIGHT, 0.0)).is_true()
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(2)
	assert_bool(SaveGame.has_flag("camp_cleared:drovers_bridge")).is_false()
	var fell := Vector2(232, 96) * PX
	assert_bool(deck.has_point(fell)).is_true()
	_player.global_position = fell
	var glint := int(SaveGame.data.glint)
	_player.downed.emit()
	await _ticks(4)
	assert_object(Zones.current).is_not_same(zone)
	zone = Zones.current
	assert_str(String(SaveGame.data.zone)).is_equal(ZONE)
	assert_float(_player.global_position.distance_to(zone.spawn_position("start"))).is_less(6.0)
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_bool(_player.is_defeated()).is_false()
	# the quest is where it was and nothing was given or taken but the cache
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("camp")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[3])
	assert_bool(SaveGame.has_flag("camp_cleared:drovers_bridge")).is_false()
	assert_bool(SaveGame.has_flag("rift_crossed")).is_false()
	var caches := GlintCache.in_zone(ZONE)
	assert_int(caches.size()).is_equal(1)
	assert_int(int(caches[0].glint)).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(glint - int(caches[0].glint))
	var lies := Vector2(float(caches[0].x), float(caches[0].y))
	assert_float(lies.distance_to(fell)).is_less(3.0)
	assert_bool(_reached(_reach(zone, zone.spawn_position("start")), lies, 9.0)).override_failure_message("the cache cannot be walked back to").is_true()
	# the bridge is whole again, all three at full strength, and none of them has noticed him at the rail's end
	var again := _creatures(zone)
	assert_int(again.size()).is_equal(3)
	for c: SliceEnemy in again:
		assert_int(c.hp).override_failure_message(String(c.name)).is_equal(c.max_hp)
		assert_float(c.global_position.distance_to(_player.global_position)).override_failure_message("%s notices where he gets up" % c.name).is_greater(SliceEnemy.NOTICE)
	# the water-seller says what she said, and the door back is open: nobody is held at the rail's end
	var seller := zone.get_node(SELLER) as Interactable
	assert_bool(seller.is_visible_in_tree()).is_true()
	assert_str(_said("water_seller")).contains("They're still on the bridge")
	assert_bool((zone.get_node("Doors/ToCogsworth") as Door).is_open()).is_true()
	# and it is finished from here: the bridge freed, her last talk, the quest's own rewards
	_free(zone)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:drovers_bridge")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("tell")
	assert_bool(seller.wants_talk()).is_true()
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_bool(SaveGame.has_flag("rift_crossed")).is_true()
