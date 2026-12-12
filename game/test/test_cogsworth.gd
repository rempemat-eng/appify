extends GdUnitTestSuite
## Cogsworth, act 2's second strand (docs/vision/regions/cogsworth-town.md; game/data/plans/cogsworth.json,
## tools/gen_cogsworth.py): in the test build only, under its tag; the scene is what its plan writes; the road on
## past the Foothill Road's fallen pine opens only in a build with the town once The last stop is done, the pine
## staying where it lies, and the doors meet; the place is closed, every way in it leads somewhere and the spoil
## heap is low; the spoil loop is Codex's creatures, each at a home it can stand on and out of notice of the
## people and the arrivals; The stopped clock and The buried bell play to the end with their own rewards, the man
## in the good coat buys nothing, and the bell lies in the coal forest's pocket only while its quest runs;
## switching the test build off leaves every shipped zone as it was and no talk starts either quest; the leads hand
## on from the first strand's; every word added has no dash.

const SAVE := "user://test_cogsworth_save.json"
const QUEST := "a2_the_stopped_clock"
const SIDE := "a2_the_buried_bell"
const ZONE := "cogsworth"
const ROAD := "foothill_road"
const CAMP := "Actors/SpoilLoopCamp"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const ROAD_LEAD := "The line is clear past Fernhollow. Cogsworth is up the Foothill Road, and the town is not built yet"
const BUILT_ROAD_LEAD := "The line is clear past Fernhollow. Go up the Foothill Road, past the fallen pine, to Cogsworth. Find the tinkerer on Workshop Street"
const PINE_FALLBACK := "A pine the storm brought down lies across the road and the crossing. Past it the Foothill Road climbs on through the trees to Cogsworth. That part of the way is not built yet."
const BUILT_PINE := "A pine the storm brought down lies across the road and the crossing. Step past the pine to go up the Foothill Road to Cogsworth. The tinkerer is on Workshop Street."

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

## The first strand done, as the Foothill Road's routes leave it: every quest before this strand done, with the
## flags act 1's end and the first strand set and the camps they freed.
func _after_road() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST and id != SIDE))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"seen:opening", "seen:act1_end", "act1_done", "camp_cleared:millrace_slip", "found:millrace_pay_tin",
			"visited:foothill_road", "camp_cleared:coal_forest", "camp_cleared:runaway_shunter", "camp_cleared:eel_pond",
			"line_open:cogsworth"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The stopped clock at its step `step` (0 loop, 1 wind, 2 buyer, 3 back), with the flags its steps leave.
func _at_step(step: int) -> void:
	_after_road()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	SaveGame.set_flag("visited:" + ZONE)
	if step >= 1:
		SaveGame.set_flag("camp_cleared:spoil_loop")

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _creatures(zone: Zone) -> Array:
	var node := zone.get_node(CAMP) as Camp
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of the loop with hits that count.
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
func test_the_town_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/cogsworth/cogsworth.tscn")
	assert_bool(Quests.has_flag("zone_built:cogsworth")).is_true()
	_at_step(0)
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:cogsworth")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_cogsworth.py", "res://tools/gen_foothill_road.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing for this strand stands in a shipped zone: the town, its people and the way there are in zones of the
## test build. So no shipped scene names them, and with the test zones out of the table neither quest starts,
## whoever is talked to, and the tracker does not send the player to the town.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["zone_built:cogsworth", "zones/cogsworth", QUEST, SIDE, "tinkerer", "bell_forest",
				"company_buyer", "clock_tower", "met_company_buyer", "spoil_loop"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_road()
	SaveGame.set_flag("met_company_buyer")
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:tinkerer", "talk:clock_tower", "talk:company_buyer", "talk:bell_forest", "enter:cogsworth",
			"camp:spoil_loop"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.state(SIDE)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Workshop Street")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("foundry")

func test_a_save_with_the_quests_active_is_shelved_in_a_build_without_the_town() -> void:
	_at_step(2)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was freed stays so: offered again, the freed loop's step is already done
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind")
	# the bell waits for both zones
	_finish([QUEST])
	SaveGame.data.quests[SIDE] = {"state": "active", "step": 1}
	Zones.table.erase(ROAD)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(SIDE)).is_equal("none")

# --- the way there -----------------------------------------------------------------------------------
## The road's north end at the fallen pine opens on to the town only in a build with it, once The last stop is
## done; the pine stays drawn and its Look stays, saying the climb past it is not built (routes/foothill_road.txt
## holds "That part of the way is not built yet"). The doors meet, every arrival 20 px clear of every door.
func test_the_road_on_opens_past_the_pine_once_the_last_stop_is_done_and_the_doors_meet() -> void:
	_after_road()
	SaveGame.data.quests["a2_the_last_stop"] = {"state": "active", "step": 4}
	SaveGame.set_flag("line_open:cogsworth", false)
	var road := _go(ROAD, "clearing")
	await _ticks(2)
	var door := road.get_node("Doors/ToCogsworth") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(ROAD)
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:cogsworth", "line_open:cogsworth"]})
	assert_bool(door.is_open()).is_false()
	var pine := road.get_node("Actors/FallenPine") as Interactable
	assert_bool(pine.is_visible_in_tree()).is_true()
	assert_str(_said("fallen_pine")).contains("That part of the way is not built yet")
	assert_str(_said("fallen_pine")).not_contains("up to the town")
	assert_str(_said("fallen_pine")).is_equal(PINE_FALLBACK)
	# the burner's talk ends The last stop and sets line_open:cogsworth: the way opens, the pine stays
	Quests.notify("talk:charcoal_burner")
	assert_str(Quests.state("a2_the_last_stop")).is_equal("done")
	assert_bool(door.is_open()).is_true()
	assert_bool(pine.is_visible_in_tree()).is_true()
	assert_str(_said("fallen_pine")).is_equal(BUILT_PINE)
	assert_str(_said("fallen_pine")).not_contains("not built yet")
	# shut in a build without the town, and the pine says what it said before
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	assert_str(_said("fallen_pine")).not_contains("up to the town")
	assert_str(_said("fallen_pine")).is_equal(PINE_FALLBACK)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# at the road's north end, under the pine, against the zone's north edge, walked to from where he gets up
	var plan := _plan(ROAD)
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	var droad := _room(plan, "road")
	assert_float(door.global_position.y - shape.size.y / 2.0).is_equal(droad.position.y)
	assert_float(door.global_position.x).is_equal(droad.get_center().x)
	assert_float(shape.size.x).is_equal(droad.size.x)
	var seen := _reach(road, road.spawn_position("start"))
	assert_bool(_reached(seen, door.global_position, 30.0)).is_true()
	assert_bool(_reached(seen, road.spawn_position(ZONE), 12.0)).is_true()
	# the arrival from the town is out of the shunter's notice; the clearing beside it is freed before the door
	# opens (The last stop's steps), and both camps stay empty
	var run: Array = plan.camps[1].enemies[0].run
	for p: Array in run:
		assert_float((Vector2(p[0], p[1]) * PX).distance_to(road.spawn_position(ZONE))).is_greater(SliceEnemy.NOTICE)
	var steps: Array = Quests.defs["a2_the_last_stop"].steps.map(func(s: Dictionary) -> String: return String(s.on))
	assert_bool(steps.has("camp:coal_forest")).is_true()
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var town := _go(ZONE, ROAD)
	await _ticks(2)
	var back := town.get_node("Doors/ToFoothillRoad") as Door
	assert_str(back.target_zone).is_equal(ROAD)
	assert_str(back.target_spawn).is_equal(ZONE)
	assert_str(back.only_if).is_equal("")
	var road_scene: Zone = auto_free((load(String(TestBuild.zones()[ROAD])) as PackedScene).instantiate())
	for pair: Array in [[town, ROAD], [town, "start"], [road_scene, ZONE], [road_scene, "start"], [road_scene, "halt"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var s := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var rect := Rect2((d as Node2D).position - s.size / 2.0, s.size).grow(20.0 * PX - 0.01)
			assert_bool(rect.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ZONE))
	var again := Zones.current.get_node("Doors/ToCogsworth") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ROAD))

# --- the place ---------------------------------------------------------------------------------------
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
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
		assert_bool(on_floor).override_failure_message("walked into a wall or the heap at %s" % at).is_true()
	# every person, every thing and the door can be had from ground the player walks
	for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
		assert_bool(_reached(seen, (node as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
	assert_bool(_reached(seen, (zone.get_node("Doors/ToFoothillRoad") as Node2D).global_position, 12.0)).is_true()
	# the workshop's door opens onto Workshop Street, the tinkerer stands before it
	var street := _room(plan, "street")
	var b: Dictionary = plan.buildings[0]
	var door_at := Vector2(float(b.door[0]), float(b.door[1]) + 4.0) * PX
	assert_bool(street.has_point(door_at)).is_true()
	assert_bool(street.has_point((zone.get_node("Actors/Tinkerer") as Node2D).global_position)).is_true()
	# the square opens on the platform and the street; the stair runs from the street up to the loop, 40 px wide
	var square := _room(plan, "square")
	assert_bool(square.grow(1.0).intersects(_room(plan, "platform"))).is_true()
	assert_bool(square.grow(1.0).intersects(street)).is_true()
	var stair := _room(plan, "stair")
	assert_bool(stair.grow(1.0).intersects(street)).is_true()
	assert_bool(stair.grow(1.0).intersects(_room(plan, "loop_s"))).is_true()
	assert_float(stair.size.x).is_greater_equal(34.0 * PX)
	# the waystone stands in the square, the clock tower at its corner, the door back at the street's west end
	assert_bool(square.has_point((zone.get_node("Actors/Waystone") as Node2D).global_position)).is_true()
	assert_bool(square.encloses(_rect(plan.tower.rect))).is_true()
	var door := zone.get_node("Doors/ToFoothillRoad") as Node2D
	assert_bool(street.has_point(door.global_position)).is_true()
	assert_float(street.position.x).is_equal(0.0)

## Everything that stands up out of the ground is drawn in Actors at its foot line, so it y-sorts with the people
## and a walker behind it is drawn behind it (the audit of c5bcee49: the player was drawn over the clock tower and
## walked on the workshop's roof). Nothing else draws a picture over walked ground, and the workshop's picture,
## roof included, covers none at all.
func test_every_standing_picture_sorts_with_the_people_and_no_floor_lies_under_another() -> void:
	_at_step(0)
	var plan := _plan()
	var zone := _go(ZONE)
	for c in _creatures(zone):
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
			# it sorts by its foot: the bottom of its picture
			assert_float(absf(box.end.y - (n as Node2D).position.y)).override_failure_message("%s sorts at %s, its foot is %s" % [n.name, (n as Node2D).position.y, box.end.y]).is_less(0.01)
	names.sort()
	assert_array(names).is_equal(["Pic_ClockTower", "Pic_SleeperStack", "Pic_StationBoard", "Pic_TippedTubs", "Pic_Waystone", "Pic_Workshop"])
	assert_int(plan.buildings.size() + plan.blocks.size() + 2).is_equal(names.size())
	var seen := _reach(zone, zone.spawn_position("start"))
	var walked: Array[Vector2] = []
	for k: Vector2i in seen:
		walked.append(Vector2(k) * STEP)
	# no picture outside Actors stands over walked ground (only the solids are in Props)
	for poly: Node in zone.get_node("Props").find_children("*", "Polygon2D", true, false):
		var b := _box(poly)
		for at: Vector2 in walked:
			assert_bool(b.has_point(at)).override_failure_message("%s is drawn over walked ground at %s" % [poly.name, at / PX]).is_false()
	# the workshop's picture covers no walked ground at all
	var wb := _box(actors.get_node("Pic_Workshop"))
	for at: Vector2 in walked:
		assert_bool(wb.has_point(at)).override_failure_message("someone walks on the workshop at %s" % (at / PX)).is_false()
	# the station board is drawn on its posts at the platform's west end, a solid at their foot, its prompt south of it
	var board := _box(actors.get_node("Pic_StationBoard"))
	assert_bool(_room(plan, "platform").encloses(board)).is_true()
	assert_object(zone.get_node_or_null("Props/StationBoardBody")).is_not_null()
	var look := (zone.get_node("Actors/StationBoard") as Node2D).global_position
	assert_float(look.y).is_greater(board.end.y)
	assert_float(look.y - board.end.y).is_less(12.0 * PX)
	assert_bool(look.x > board.position.x and look.x < board.end.x).is_true()
	# the clock face sits below the belfry, clear of it and of the bell hung in it
	var tower := actors.get_node("Pic_ClockTower")
	var face := _box(tower.get_node("ClockFace"))
	assert_bool(face.intersects(_box(tower.get_node("Belfry")))).is_false()
	assert_bool(face.intersects(_box(tower.get_node("If_bell_hung")))).is_false()

## Workshop Street never wakes the loop (a creature notices the player in a straight line, through the hill), and the
## tinkerer stands beyond every creature's leash, so a fight never spills onto him. The street ends at the stair.
func test_workshop_street_never_wakes_the_loop_and_a_fight_never_reaches_the_tinkerer() -> void:
	_at_step(0)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var street := _room(plan, "street")
	var stair := _room(plan, "stair")
	assert_float(street.end.x).is_equal(stair.end.x)
	var tinkerer := (zone.get_node("Actors/Tinkerer") as Node2D).global_position
	assert_int(_creatures(zone).size()).is_equal(4)
	for c: SliceEnemy in _creatures(zone):
		var home := c.global_position
		var nearest := Vector2(clampf(home.x, street.position.x, street.end.x), clampf(home.y, street.position.y, street.end.y))
		assert_float(home.distance_to(nearest)).override_failure_message("%s notices the street" % c.name).is_greater(SliceEnemy.NOTICE)
		assert_float(home.distance_to(tinkerer)).override_failure_message("%s's leash reaches the tinkerer" % c.name).is_greater(SliceEnemy.LEASH)
	# the stair's top does wake it
	var top := Vector2(stair.get_center().x, stair.position.y)
	var woken := false
	for c: SliceEnemy in _creatures(zone):
		if c.global_position.distance_to(top) < SliceEnemy.NOTICE:
			woken = true
	assert_bool(woken).is_true()

## The spoil heap stops feet and lets shots over (tools/gen_physics.py: low, as water), so the shooter by its crown
## throws across it; the town and the hill are full walls.
func test_the_heap_is_low_and_the_town_a_wall() -> void:
	_at_step(0)
	var zone := _go(ZONE)
	var low := 0
	var walls := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Heap"):
			low += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Town"):
			walls += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(low).is_greater(0)
	assert_int(walls).is_greater(0)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 16
	q.position = Vector2(400, 76) * PX
	assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no low heap").is_false()
	for at: Vector2 in [Vector2(280, 100), Vector2(20, 120), Vector2(300, 60)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()

func test_the_spoil_loop_is_codexs_and_each_home_is_ground_it_can_stand_on() -> void:
	_at_step(0)
	var plan := _plan()
	var zone := _go(ZONE)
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
	var node := zone.get_node(CAMP) as Camp
	assert_str(node.camp_id).is_equal("spoil_loop")
	assert_array(Camp.rooms_of("spoil_loop")).is_empty()
	var roles := []
	# where the player gets up and arrives, and where each person stands, are out of every creature's notice, so a
	# talk never wakes the loop
	var calm: Array[Vector2] = [zone.spawn_position("start"), zone.spawn_position(ROAD)]
	for p: String in ["Actors/Tinkerer", "Actors/If_porter/Porter", "Actors/CompanyBuyer", "Actors/Waystone", "Actors/TownClock"]:
		calm.append((zone.get_node(p) as Node2D).global_position)
	for c: SliceEnemy in _creatures(zone):
		roles.append(c.role)
		assert_object(c.get_script()).is_same(slice_script)
		assert_int(c.max_hp).is_equal(base_hp)
		var own := _own_radius(c)
		assert_float(own).is_greater(0.0)
		var inside := false
		for r in floors:
			if r.grow(-own).has_point(c.global_position):
				inside = true
		assert_bool(inside).override_failure_message("%s stands off the floor" % c.name).is_true()
		assert_bool(_fits(space, c.global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		for at: Vector2 in calm:
			assert_float(c.global_position.distance_to(at)).override_failure_message("%s notices %s" % [c.name, at / PX]).is_greater(SliceEnemy.NOTICE)
	assert_array(roles).is_equal(["rusher", "rusher", "rusher", "shooter"])

# --- the quests --------------------------------------------------------------------------------------
func test_the_stopped_clock_from_the_tinkerer_to_the_tinkerer_with_its_own_rewards() -> void:
	_after_road()
	SaveGame.data.glint = 0
	var zone := _go(ZONE, ROAD)
	await _ticks(2)
	var tinkerer := zone.get_node("Actors/Tinkerer") as Interactable
	var porter := zone.get_node("Actors/If_porter") as Conditional
	var stopped := zone.get_node("Actors/Pic_ClockTower/If_clock_stopped") as Conditional
	var running := zone.get_node("Actors/Pic_ClockTower/If_clock_running") as Conditional
	assert_dict(Quests.defs[QUEST].start["if"]).is_equal({"done": ["a2_the_last_stop"], "flags": ["zone_built:cogsworth"]})
	assert_bool(porter.visible).is_false()
	assert_bool(stopped.visible).is_true()
	assert_bool(running.visible).is_false()
	assert_str(_said("town_clock")).contains("stopped at ten to four")
	# the tinkerer offers it, with his "!"
	assert_bool(tinkerer.wants_talk()).is_true()
	assert_str(_said("tinkerer")).contains("So Moss is still there")
	tinkerer.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("loop")
	assert_str(Quests.tracked_text()).is_equal("The stopped clock: Free the spoil loop above Workshop Street")
	assert_bool(tinkerer.wants_talk()).is_false()
	# the loop freed: its flag, the step, its beat, each creature's Glint once, the porter back at his tower
	_free(zone)
	await _ticks(1)
	assert_bool(SaveGame.has_flag("camp_cleared:spoil_loop")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind")
	assert_int(int(SaveGame.data.glint)).is_equal(4 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("spoil_loop/Rusher1", "creature")).is_equal(0)
	assert_str(String(Quests.beat("camp:spoil_loop").get("title", ""))).is_equal("The spoil loop is quiet")
	assert_bool(porter.visible).is_true()
	# the porter winds the clock: the hands go
	var winder := zone.get_node("Actors/If_porter/Porter") as Interactable
	assert_str(winder.speaker_id).is_equal("clock_tower")
	assert_bool(winder.wants_talk()).is_true()
	assert_str(_said("clock_tower")).contains("the hands jump")
	winder.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("buyer")
	assert_bool(stopped.visible).is_false()
	assert_bool(running.visible).is_true()
	assert_str(_said("town_clock")).contains("the belfry above it is empty")
	# the man in the good coat: words only, he offers nothing and nothing changes hands
	var buyer := zone.get_node("Actors/CompanyBuyer") as Interactable
	assert_bool(buyer.wants_talk()).is_true()
	assert_dict(Gear.offer("company_buyer")).is_empty()
	assert_str(_said("company_buyer")).contains("I buy starlight")
	var glint := int(SaveGame.data.glint)
	buyer.interact()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("back")
	assert_bool(SaveGame.has_flag("met_company_buyer")).is_false()
	# back to the tinkerer: 40 Glint and met_company_buyer, and the same talk starts The buried bell
	assert_bool(tinkerer.wants_talk()).is_true()
	assert_str(_said("tinkerer")).contains("Find it for me?")
	tinkerer.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(40)
	assert_bool(SaveGame.has_flag("met_company_buyer")).is_true()
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(40)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["met_company_buyer"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	assert_str(Quests.state(SIDE)).is_equal("active")
	assert_str(Quests.tracked_text()).is_equal("The buried bell: Find the clock's bell in the coal forest below the town, off the burners' clearing")
	# the loop stays empty
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Actors/If_porter") as Conditional).visible).is_true()

## A player who frees the loop before he meets the tinkerer hears it acknowledged, and the quest goes straight to
## the porter.
func test_the_tinkerer_knows_when_the_loop_is_already_freed() -> void:
	_after_road()
	SaveGame.set_flag("camp_cleared:spoil_loop")
	assert_str(_said("tinkerer")).contains("already quietened the spoil heap")
	assert_str(_said("tinkerer")).not_contains("won't come down")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind")

func test_the_buried_bell_lies_in_the_coal_forest_only_while_its_quest_runs() -> void:
	_after_road()
	SaveGame.set_flag("camp_cleared:spoil_loop")
	var road := _go(ROAD, "pocket")
	await _ticks(2)
	var holder := road.get_node("Actors/If_bell_forest") as Conditional
	var bell := road.get_node("Actors/If_bell_forest/BellForest") as Interactable
	assert_dict(JSON.parse_string(holder.only_if)).is_equal({"active": [SIDE]})
	assert_bool(holder.visible).is_false()
	# not before the clock is going, nor at the tinkerer's other talks
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 3}
	assert_bool(Quests.notify("talk:bell_forest")).is_false()
	assert_str(Quests.state(SIDE)).is_equal("none")
	# in the coal forest's pocket off the clearing, walked to from where the player gets up
	var plan := _plan(ROAD)
	assert_bool(_room(plan, "pocket").has_point(bell.global_position)).is_true()
	assert_bool(_room(plan, "pocket").grow(1.0).intersects(_room(plan, "clearing"))).is_true()
	var seen := _reach(road, road.spawn_position("start"))
	assert_bool(_reached(seen, bell.global_position, Interactable.REACH * 0.6)).is_true()
	# the tinkerer's talk that ends the clock starts it, and the bell shows with its "!"
	SaveGame.data.glint = 0
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_str(Quests.state(SIDE)).is_equal("active")
	assert_bool(holder.visible).is_true()
	assert_bool(bell.wants_talk()).is_true()
	assert_str(_said("charcoal_burner")).contains("Something big came down")
	assert_str(_said("bell_forest")).contains("as big as a barrel")
	bell.interact()
	assert_str(Quests.current_step(SIDE).get("id", "")).is_equal("back")
	assert_bool(holder.visible).is_true()
	assert_str(_said("bell_forest")).contains("waiting for the tinkerer's cart")
	# back to the tinkerer: 15 Glint, the bell gone from the forest and hung in the tower
	var glint := int(SaveGame.data.glint)
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(SIDE)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(15)
	assert_int(int(Quests.defs[SIDE].rewards.glint)).is_equal(15)
	assert_array((Quests.defs[SIDE].rewards as Dictionary).keys()).is_equal(["glint"])
	assert_bool(holder.visible).is_false()
	assert_str(_said("town_clock")).contains("hangs in the belfry again")
	var town := _go(ZONE)
	await _ticks(2)
	assert_bool((town.get_node("Actors/Pic_ClockTower/If_bell_hung") as Conditional).visible).is_true()
	assert_bool((town.get_node("Actors/Pic_ClockTower/If_clock_running") as Conditional).visible).is_true()
	# no talk starts anything more: the foundry is not built
	assert_bool(Quests.notify("talk:tinkerer")).is_false()
	assert_str(_said("tinkerer")).contains("The foundry's next")

# --- the leads ---------------------------------------------------------------------------------------
## The first strand's last lead gives useful directions to the tinkerer when the town is built and the way
## is open, while keeping the exact absent-town fallback (routes/foothill_road.txt follows those directions),
## then the quests track themselves, then the foundry, honest that it is not built. A fixture with every quest
## done and no flags still shows act 1's end.
func test_the_leads_hand_on_from_the_first_strand() -> void:
	_after_road()
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + BUILT_ROAD_LEAD)
	assert_str(Quests.tracked_text().to_lower()).contains("the foothill road")
	SaveGame.set_flag("line_open:cogsworth", false)
	assert_str(Quests.tracked_text()).not_contains(BUILT_ROAD_LEAD)
	SaveGame.set_flag("line_open:cogsworth")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + BUILT_ROAD_LEAD)
	Zones.table.erase(ZONE)
	assert_str(Quests.tracked_text()).is_equal("The Foothill Road: " + ROAD_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the eel-catcher's side quest, if left, still has its say first, as in the first strand
	SaveGame.data.quests.erase("a2_the_eel_catchers_trap")
	assert_str(Quests.tracked_text()).starts_with("Fernhollow: ")
	assert_str(Quests.tracked_text()).is_equal("Fernhollow: The line is clear past Fernhollow. The eel-catcher at the pond has lost her trap in the reeds")
	_finish(["a2_the_eel_catchers_trap"])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.tracked_text()).starts_with("The stopped clock: ")
	_finish([QUEST])
	SaveGame.set_flag("met_company_buyer")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: The clock over the square runs again, but its bell is gone. The tinkerer on Workshop Street knows where it fell")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.tracked_text()).starts_with("The buried bell: ")
	_finish([SIDE])
	# in a build without the foundry the lead promises nothing; with it (act 2's third strand) the tracker sends the
	# player through its gate with these words still at its head (game/test/test_foundry.gd)
	Zones.table.erase("foundry")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: The clock's bell is back in the belfry. The tinkerer's foundry is cold, and it is not built yet")
	Zones.table["foundry"] = String(TestBuild.zones()["foundry"])
	assert_str(Quests.tracked_text()).starts_with("Cogsworth: The clock's bell is back in the belfry. The tinkerer's foundry is cold, and it is not built yet")
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

# --- the words ---------------------------------------------------------------------------------------
const SPEAKERS := ["tinkerer", "clock_tower", "company_buyer", "town_clock", "cogsworth_waystone", "cogsworth_board", "bell_forest"]

func test_the_words_added_have_no_dash() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/cogsworth.json"))
	for id: String in SPEAKERS:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	# the lines this strand added to the first strand's speakers: the burner's on the bell, the pine's on the way
	for id: String in ["charcoal_burner", "fallen_pine"]:
		for entry: Dictionary in file[id].entries:
			var cond := JSON.stringify(entry.get("if", {}))
			if cond.contains(SIDE) or cond.contains("zone_built:cogsworth"):
				texts.append_array(entry.lines)
	var beat := Quests.beat("camp:spoil_loop")
	texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains("zone_built:cogsworth") or cond.contains("met_company_buyer"):
			texts.append_array([String(lead.title), String(lead.text)])
	for q: String in [QUEST, SIDE]:
		texts.append_array([String(Quests.defs[q].title), String(Quests.defs[q].summary)])
		for step: Dictionary in Quests.defs[q].steps:
			texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	# 7 names and 35 lines of the town's speakers, 3 lines added to the burner and the pine, the beat's 2, the 3
	# leads' 6, the 2 quests' titles and summaries (4) and 6 steps, the 3 stand-ins' names, and the 2 names act 2's
	# last strand added to the plan (the stationmaster and Moss: game/test/test_desert_line.gd holds their words)
	assert_int(texts.size()).is_equal(68)
	for text: String in texts:
		# nothing claims a sound the game does not play (the region page: no sound of its own, the bell does not ring)
		for sound: String in ["hear that", "ticking", "strikes", "rings"]:
			assert_str(text.to_lower()).override_failure_message("\"%s\" claims a sound" % text).not_contains(sound)
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")

# --- in the game itself ------------------------------------------------------------------------------
func test_in_the_game_itself_the_tag_the_beat_and_the_file() -> void:
	_at_step(0)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	_free(zone)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The spoil loop is quiet")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Ask the porter at the clock tower to wind the clock")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:spoil_loop")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(1)
	assert_bool((zone.get_node("Actors/If_porter") as Conditional).visible).is_true()
