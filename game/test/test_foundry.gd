extends GdUnitTestSuite
## Cogsworth's foundry, act 2's third strand (docs/vision/regions/foundry.md; game/data/plans/foundry.json,
## tools/gen_foundry.py): in the test build only, under its tag; the scene is what its plan writes; the gate on
## Workshop Street opens only in a build with the foundry once The stopped clock is done, and the doors meet; the
## place is closed, every way in it leads somewhere, and the crane bay is behind its door until the casting floor is
## quiet; the vents are the ice caves' draughts with a steam look, a push and never a heart; the two rooms are
## Codex's creatures, dug in by the Millrace cutting's rule until their waking, out of notice of the arrivals and of
## Clack; The cold foundry plays from the tinkerer to Clack with its own rewards, and never starts at the talks that
## end The stopped clock or The buried bell; switching the test build off leaves every shipped zone as it was; the
## leads hand on from the second strand's; every word added has no dash and claims no sound.

const SAVE := "user://test_foundry_save.json"
const QUEST := "a2_the_cold_foundry"
const CLOCK := "a2_the_stopped_clock"
const BELL := "a2_the_buried_bell"
const ZONE := "foundry"
const TOWN := "cogsworth"
const CAMP := "Actors/FoundryRoomsCamp"
const FLOOR_ROOM := "foundry_casting_floor"
const BAY_ROOM := "foundry_crane_bay"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const BELL_LEAD := "The clock's bell is back in the belfry. The tinkerer's foundry is cold, and it is not built yet"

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

## The second strand done, as routes/cogsworth.txt leaves it: every quest before this strand done, with the flags
## act 1's end and the first two strands set and the camps they freed. The foundry not yet looked into.
func _after_town() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"seen:opening", "seen:act1_end", "act1_done", "camp_cleared:millrace_slip", "found:millrace_pay_tin",
			"visited:foothill_road", "camp_cleared:coal_forest", "camp_cleared:runaway_shunter", "camp_cleared:eel_pond",
			"line_open:cogsworth", "visited:cogsworth", "camp_cleared:spoil_loop", "met_company_buyer"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The cold foundry at its step `step` (0 enter, 1 rooms, 2 clack), with the flags its steps leave.
func _at_step(step: int) -> void:
	_after_town()
	SaveGame.set_flag("visited:" + ZONE)
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 2:
		for f: String in [FLOOR_ROOM, BAY_ROOM, "foundry_rooms"]:
			SaveGame.set_flag("camp_cleared:" + f)

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _rooms(zone: Zone) -> MillraceSlip:
	return zone.get_node("Rooms") as MillraceSlip

func _creatures(zone: Zone) -> Array:
	var node := zone.get_node(CAMP) as Camp
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

func _room_creatures(zone: Zone, room: int) -> Array:
	var names: Array = Camp.rooms_of("foundry_rooms")[room].creatures
	return _creatures(zone).filter(func(c: Node) -> bool: return names.has(String(c.name)))

## Frees the creatures given with hits that count.
func _free(list: Array) -> void:
	for c in list:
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

# --- in the test build only ------------------------------------------------------------------------
func test_the_foundry_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/foundry/foundry.tscn")
	assert_bool(Quests.has_flag("zone_built:foundry")).is_true()
	_at_step(0)
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:foundry")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_foundry.py", "res://tools/gen_cogsworth.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing of this strand stands in a shipped zone: the foundry, Clack and the gate are in zones of the test build.
## So no shipped scene names them, and with the test zones out of the table the quest never starts, whoever is
## talked to, and the tracker does not send the player to the foundry.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["zone_built:foundry", "zones/foundry", QUEST, "clack", "foundry_rooms", "foundry_free", "ToFoundry"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_town()
	SaveGame.set_flag("visited:" + ZONE)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:tinkerer", "talk:clack", "enter:foundry", "camp:foundry_rooms", "camp:" + FLOOR_ROOM]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("foundry")

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_foundry() -> void:
	_at_step(1)
	SaveGame.set_flag("camp_cleared:" + FLOOR_ROOM)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was freed stays so: offered again, the floor stays cleared and only the bay is left
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_bool(SaveGame.has_flag("camp_cleared:" + FLOOR_ROOM)).is_true()

# --- the way there -----------------------------------------------------------------------------------
## The gate on Workshop Street's south side opens on to the foundry only in a build with it, once The stopped clock
## is done; its picture says so. It lies on the street's south edge, clear of the line routes/cogsworth.txt walks the
## street along. The doors meet, every arrival 20 px clear of every door, and each is walked to.
func test_the_gate_opens_once_the_clock_is_done_and_the_doors_meet() -> void:
	_after_town()
	SaveGame.data.quests[CLOCK] = {"state": "active", "step": 3}
	SaveGame.data.quests.erase(BELL)
	var town := _go(TOWN, "square")
	await _ticks(2)
	var door := town.get_node("Doors/ToFoundry") as Door
	var open_pic := town.get_node("Ground/If_foundry_gate_open") as Conditional
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(TOWN)
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"done": [CLOCK], "flags": ["zone_built:foundry"]})
	assert_bool(door.is_open()).is_false()
	assert_bool(open_pic.visible).is_false()
	# the tinkerer's talk ends the clock: the gate opens
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(CLOCK)).is_equal("done")
	assert_bool(door.is_open()).is_true()
	assert_bool(open_pic.visible).is_true()
	# shut in a build without the foundry
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the street's south 8 px, under its gate, its whole width the gate's; 11 px or more south of the street's
	# middle, where routes/cogsworth.txt walks (y 206 to 213 px)
	var plan := _plan(TOWN)
	var street := _room(plan, "street")
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	var rect := Rect2(door.position - shape.size / 2.0, shape.size)
	assert_float(rect.end.y).is_equal(street.end.y)
	assert_float(rect.size.y).is_equal(8.0 * PX)
	assert_bool(street.encloses(rect)).is_true()
	assert_float(rect.position.y - 213.0 * PX).is_greater_equal(11.0 * PX)
	var gate := _rect(plan.foundry_gate.rect)
	assert_float(gate.position.x).is_equal(rect.position.x)
	assert_float(gate.size.x).is_equal(rect.size.x)
	var seen := _reach(town, town.spawn_position("start"))
	assert_bool(_reached(seen, door.global_position, 12.0)).is_true()
	assert_bool(_reached(seen, town.spawn_position(ZONE), 12.0)).is_true()
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var here := _go(ZONE, TOWN)
	await _ticks(2)
	var back := here.get_node("Doors/ToCogsworth") as Door
	assert_str(back.target_zone).is_equal(TOWN)
	assert_str(back.target_spawn).is_equal(ZONE)
	assert_str(back.only_if).is_equal("")
	var town_scene: Zone = auto_free((load(String(TestBuild.zones()[TOWN])) as PackedScene).instantiate())
	for pair: Array in [[here, TOWN], [here, "start"], [town_scene, ZONE], [town_scene, "foothill_road"], [town_scene, "start"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var s := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var r := Rect2((d as Node2D).position - s.size / 2.0, s.size).grow(20.0 * PX - 0.01)
			assert_bool(r.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(ZONE))
	var again := Zones.current.get_node("Doors/ToFoundry") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(TOWN))

# --- the place ---------------------------------------------------------------------------------------
## Closed and on the grid; every room, Clack and the door are walked to once the casting floor is quiet, and before
## that the crane bay is behind its door.
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	# the bay door shut: the bay is not walked to
	var before := _reach(zone, zone.spawn_position("start"))
	for k: Vector2i in before:
		assert_bool(_room(plan, "crane_bay").has_point(Vector2(k) * STEP)).override_failure_message("the bay is reached past its shut door").is_false()
	assert_bool(_reached(before, _room(plan, "casting_floor").get_center(), 12.0)).is_true()
	# the floor awake and freed: its door slides open
	_rooms(zone).step(2.2)
	_free(_room_creatures(zone, 0))
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:" + FLOOR_ROOM)).is_true()
	assert_bool((zone.get_node("Props/If_bay_door") as Conditional).visible).is_false()
	_rooms(zone).step(2.2)
	for c in _creatures(zone):
		(c as Node).queue_free()                # the place itself, not its creatures' bodies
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
	for k: Vector2i in seen:
		var at := Vector2(k) * STEP
		assert_bool(zone.bounds.has_point(at)).override_failure_message("walked out of the zone at %s" % at).is_true()
		var on_floor := false
		for r in floors:
			if r.grow(0.5).has_point(at):
				on_floor = true
				break
		assert_bool(on_floor).override_failure_message("walked into a wall at %s" % (at / PX)).is_true()
	for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
		assert_bool(_reached(seen, (node as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
	assert_bool(_reached(seen, (zone.get_node("Doors/ToCogsworth") as Node2D).global_position, 12.0)).is_true()
	# Clack in the pattern shop, the shop off the yard; the floor off the yard, the bay off the floor
	var shop := _room(plan, "pattern_shop")
	assert_bool(shop.has_point((zone.get_node("Actors/Clack") as Node2D).global_position)).is_true()
	assert_bool(_room(plan, "shop_door").grow(1.0).intersects(_room(plan, "yard"))).is_true()
	assert_bool(_room(plan, "shop_door").grow(1.0).intersects(shop)).is_true()
	assert_bool(_room(plan, "floor_door").grow(1.0).intersects(_room(plan, "yard"))).is_true()
	assert_bool(_room(plan, "floor_door").grow(1.0).intersects(_room(plan, "casting_floor"))).is_true()
	assert_bool(_room(plan, "bay_door").grow(1.0).intersects(_room(plan, "casting_floor"))).is_true()
	assert_bool(_room(plan, "bay_door").grow(1.0).intersects(_room(plan, "crane_bay"))).is_true()
	# the shop is no way round to the floor or the bay: walls between
	assert_bool(shop.grow(1.0).intersects(_room(plan, "casting_floor"))).is_false()
	assert_bool(shop.grow(1.0).intersects(_room(plan, "crane_bay"))).is_false()

## Everything that stands up out of the ground is drawn in Actors at its foot line, so it y-sorts with the people
## (the Cogsworth audit's depth fault); Props holds only solids, and the flat pictures lie on walls.
func test_every_standing_picture_sorts_with_the_people_and_props_draws_nothing() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	for c in _creatures(zone):
		(c as Node).queue_free()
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
	assert_array(names).is_equal(["Pic_IngotStack", "Pic_MouldEast", "Pic_MouldWest"])
	assert_array(zone.get_node("Props").find_children("*", "Polygon2D", true, false)).is_empty()
	# the bay door is drawn flat in the wall, as the gate is (the audit of de5b581b, 3): its plate is its doorway's
	# rect exactly, hiding no walked floor beside it, and goes with the solid once the floor is cleared
	var shut_pic := zone.get_node("Ground/If_bay_door_shut") as Conditional
	assert_bool(shut_pic.visible).is_true()
	assert_object(actors.find_child("*BayDoor*", true, false)).is_null()
	var plate := _box(shut_pic)
	var doorway := _room(plan, "bay_door")
	assert_bool(plate.is_equal_approx(doorway)).override_failure_message("%s is not %s" % [plate, doorway]).is_true()
	assert_dict(JSON.parse_string(shut_pic.only_if)).is_equal(plan.bay_door.if_shut)
	assert_str((zone.get_node("Props/If_bay_door") as Conditional).only_if).is_equal(shut_pic.only_if)
	# the flat pictures of the walls (the gate, the vents' grates) lie on no floor
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	for poly: Node in zone.get_node("Ground").get_children():
		var n := String(poly.name)
		if n.begins_with("Gate") or n.contains("Grate"):
			for r in floors:
				assert_bool(_box(poly).grow(-0.5).intersects(r)).override_failure_message("%s lies on %s" % [n, r]).is_false()
	# the blocks are low: they stop feet and let shots over
	for body: Node in zone.get_node("Props").get_children():
		if body is StaticBody2D:
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(String(body.name)).is_equal(1 | 16)
	assert_int((zone.get_node("Props/If_bay_door/BayDoorBody") as StaticBody2D).collision_layer).is_equal(1)

# --- the vents ---------------------------------------------------------------------------------------
## Two steam vents across the casting floor: the ice caves' draughts (world/draught.gd) with their numbers and a
## steam look. A gust shoves an exposed player south and costs no heart; a mould's lee shelters.
func test_the_vents_are_the_ice_caves_draughts_with_a_steam_look() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE, "casting_floor")
	await _ticks(2)
	var floor_rect := _room(plan, "casting_floor")
	var vents := zone.get_node("Draughts").get_children()
	assert_int(vents.size()).is_equal(2)
	var phases := []
	for v: Node in vents:
		var d := v as Draught
		assert_object(d).is_not_null()
		assert_vector(d.wind).is_equal(Vector2.DOWN)
		assert_float(d.push).is_equal(180.0)
		assert_float(d.period()).is_equal(4.0)
		phases.append(d.phase)
		# from the north wall across the floor's north part, inside its width; its south strip, 48 px or more, is
		# out of the steam, so the floor can be crossed between the rooms' doors without a gust
		var lane := d.lane_rect()
		assert_float(lane.position.y).is_equal(floor_rect.position.y)
		assert_float(floor_rect.end.y - lane.end.y).is_greater_equal(48.0 * PX)
		assert_bool(lane.position.x > floor_rect.position.x and lane.end.x < floor_rect.end.x).is_true()
		# steam, not the ice caves' snow
		assert_bool(d.streak_colour == Draught.STREAK).is_false()
		assert_bool(d.tell_colour == Draught.TELL).is_false()
	assert_array(phases).is_equal([0.0, 2.0])
	# a gust: the exposed player is shoved downwind, keeps every heart; under a mould's lee he stays
	var d := zone.get_node("Draughts/VentWest") as Draught
	var mould: Array = plan.blocks[0].rect
	var open := Vector2(148, 24) * PX           # 8 px under the grate: the wall the steam comes out of gives no lee
	var lee := Vector2(mould[0] + mould[2] * 0.5, mould[1] + mould[3] + 6) * PX
	assert_bool(d.exposed(open, [_player.get_rid()])).is_true()
	assert_bool(d.exposed(lee, [_player.get_rid()])).is_false()
	# the steam is drawn where it shoves (the audit of de5b581b, 1): in each lane the west streak column
	# (world/draught.gd draws them 15 and 45 texels in) is on open ground the whole lane down, the east one in its
	# mould's lee below the mould; only the moulds give a lee (lee_mask: the low solids' layer)
	for v: Node in vents:
		var dv := v as Draught
		assert_int(dv.lee_mask).is_equal(16)
		var lane := dv.lane_rect()
		var exposed := 0
		var y := lane.position.y + 15.0
		while y < lane.end.y:
			if dv.exposed(Vector2(lane.position.x + 15.0, y), [_player.get_rid()]):
				exposed += 1
			y += STEP
		assert_float(float(exposed) / floor((lane.size.y - 15.0) / STEP)).override_failure_message("%s: the open streak is sheltered" % v.name).is_greater(0.9)
		var block: Array = plan.blocks[0 if v.name == "VentWest" else 1].rect
		var below := Vector2(lane.position.x + 45.0, (float(block[1]) + float(block[3]) + 6.0) * PX)
		assert_bool(dv.exposed(below, [_player.get_rid()])).override_failure_message("%s: the lee streak is not in the lee" % v.name).is_false()
	var hp := _player.hp
	_player.global_position = open
	d.clock = d.calm + d.tell + 0.05
	await _ticks(10)
	assert_float(_player.global_position.y).is_greater(open.y + 20.0)
	assert_int(_player.hp).is_equal(hp)
	_player.global_position = lee
	d.clock = d.calm + d.tell + 0.05
	await _ticks(10)
	assert_float(_player.global_position.distance_to(lee)).is_less(3.0)
	assert_int(_player.hp).is_equal(hp)

# --- the rooms ---------------------------------------------------------------------------------------
## One camp of two rooms (data/camps.json foundry_rooms): Codex's creatures, each at a home it can stand on, the
## outline's roles room by room, out of notice of the yard's arrival, of where a downed player gets up and of every
## spot from which Clack is talked to, and beyond every leash from Clack.
func test_the_rooms_are_codexs_and_each_home_is_ground_it_can_stand_on() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	var node := zone.get_node(CAMP) as Camp
	assert_str(node.camp_id).is_equal("foundry_rooms")
	var rooms := Camp.rooms_of("foundry_rooms")
	assert_int(rooms.size()).is_equal(2)
	assert_str(String(rooms[0].id)).is_equal(FLOOR_ROOM)
	assert_str(String(rooms[1].id)).is_equal(BAY_ROOM)
	assert_dict(rooms[0].wake_if).is_equal({"started": [QUEST]})
	assert_dict(rooms[1].wake_if).is_equal({"started": [QUEST], "flags": ["camp_cleared:" + FLOOR_ROOM]})
	var clack := (zone.get_node("Actors/Clack") as Node2D).global_position
	var calm: Array[Vector2] = [zone.spawn_position("start"), zone.spawn_position(TOWN)]
	# every spot within talk reach of Clack that a player stands on
	var r := Interactable.REACH
	var y := -r
	while y <= r:
		var x := -r
		while x <= r:
			var spot := clack + Vector2(x, y)
			if Vector2(x, y).length() <= r and _stands(space, spot):
				calm.append(spot)
			x += STEP
		y += STEP
	assert_int(calm.size()).is_greater(4)
	var roles := []
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var floor_rect := _room(plan, String(room.room))
		var room_roles := []
		for n: String in room.creatures:
			var c := node.get_node(n) as SliceEnemy
			room_roles.append(c.role)
			assert_object(c.get_script()).is_same(slice_script)
			if c.role == "rusher" or c.role == "shooter":
				assert_int(c.max_hp).is_equal(base_hp)
			var own := _own_radius(c)
			assert_float(own).is_greater(0.0)
			assert_bool(floor_rect.grow(-own).has_point(c.global_position)).override_failure_message("%s stands off its room" % n).is_true()
			for at: Vector2 in calm:
				assert_float(c.global_position.distance_to(at)).override_failure_message("%s notices %s" % [n, at / PX]).is_greater(SliceEnemy.NOTICE)
			assert_float(c.global_position.distance_to(clack)).override_failure_message("%s's leash reaches Clack" % n).is_greater(SliceEnemy.LEASH)
		roles.append(room_roles)
	assert_array(roles).is_equal([["rusher", "shooter", "shield"], ["shield", "rusher", "rusher", "elite"]])
	# the generator's names are the ones camps.json lists
	var listed: Array = []
	for room: Dictionary in rooms:
		listed.append_array(room.creatures)
	var named: Array = _creatures(zone).map(func(c: Node) -> String: return String(c.name))
	assert_array(named).is_equal(listed)
	# each home stands clear of a solid, once the rooms are awake and their dug-in bodies gone
	_rooms(zone).step(2.2)
	_free(_room_creatures(zone, 0))
	await _ticks(2)
	_rooms(zone).step(2.2)
	await _ticks(2)
	for c: SliceEnemy in _room_creatures(zone, 1):
		assert_bool(_fits(space, c.global_position, _own_radius(c) + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()

## The machines stand still before the tinkerer asks (dug in, the cutting's rule: seen, still, switched off and
## solid), however long the player looks; the floor wakes 2 s after the quest starts, the bay 2 s after the floor
## is cleared, when its door slides open; clearing the bay clears the camp, which is the quest's step.
func test_the_rooms_stand_still_until_the_tinkerer_asks_and_wake_one_after_the_other() -> void:
	_after_town()
	SaveGame.set_flag("visited:" + ZONE)
	var zone := _go(ZONE, TOWN)
	await _ticks(2)
	var rooms := _rooms(zone)
	for c: SliceEnemy in _creatures(zone):
		assert_bool(c.is_visible_in_tree()).is_true()
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_object(rooms.body_of(c)).is_not_null()
	rooms.step(30.0)
	assert_bool(rooms.awake[0]).is_false()
	assert_bool(rooms.awake[1]).is_false()
	# the tinkerer's talk (in Cogsworth; the event is enough here)
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("active")
	rooms.step(1.0)
	assert_bool(rooms.awake[0]).is_false()
	rooms.step(1.2)
	assert_bool(rooms.awake[0]).is_true()
	assert_bool(rooms.awake[1]).is_false()
	for c: SliceEnemy in _room_creatures(zone, 0):
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
		assert_object(rooms.body_of(c)).is_null()
	for c: SliceEnemy in _room_creatures(zone, 1):
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	var door := zone.get_node("Props/If_bay_door") as Conditional
	var door_pic := zone.get_node("Ground/If_bay_door_shut") as Conditional
	assert_bool(door.visible).is_true()
	assert_bool(door_pic.visible).is_true()
	_free(_room_creatures(zone, 0))
	await _ticks(1)
	assert_bool(SaveGame.has_flag("camp_cleared:" + FLOOR_ROOM)).is_true()
	assert_bool(door.visible).is_false()
	assert_bool(door_pic.visible).is_false()
	assert_str(String(Quests.beat("camp:" + FLOOR_ROOM).get("title", ""))).is_equal("The casting floor is still")
	rooms.step(1.0)
	assert_bool(rooms.awake[1]).is_false()
	rooms.step(1.2)
	assert_bool(rooms.awake[1]).is_true()
	# Quests' step "enter" is reported by the door, which this test does not walk: report it here
	Quests.notify("enter:" + ZONE)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("rooms")
	_free(_room_creatures(zone, 1))
	await _ticks(1)
	assert_bool(SaveGame.has_flag("camp_cleared:foundry_rooms")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("clack")
	assert_str(String(Quests.beat("camp:foundry_rooms").get("title", ""))).is_equal("The foundry is quiet")
	# going down in the bay would not bring the floor back; a load of the zone keeps both empty, the door open
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Props/If_bay_door") as Conditional).visible).is_false()

# --- the quest ---------------------------------------------------------------------------------------
## The talks that end The stopped clock and The buried bell never start The cold foundry: routes/cogsworth.txt holds
## that the tracker then shows the bell and, after it, the lead about the cold foundry. The tinkerer offers it once
## the player has looked through the gate (its start asks for visited:foundry), and then at the bell's end too.
func test_the_foundry_never_starts_at_the_talks_that_end_the_clock_or_the_bell() -> void:
	_after_town()
	SaveGame.data.quests[CLOCK] = {"state": "active", "step": 3}
	SaveGame.data.quests.erase(BELL)
	SaveGame.set_flag("met_company_buyer", false)
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(CLOCK)).is_equal("done")
	assert_str(Quests.state(BELL)).is_equal("active")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.tracked_text()).starts_with("The buried bell: ")
	Quests.notify("talk:bell_forest")
	assert_str(_said("tinkerer")).contains("Cogsworth's on time again")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(BELL)).is_equal("done")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.tracked_text()).starts_with("Cogsworth: " + BELL_LEAD)
	assert_str(_said("tinkerer")).contains("The foundry's next")
	assert_bool(Quests.notify("talk:tinkerer")).is_false()
	# a player who looked through the gate before the bell was found is offered it at the bell's end, in words that
	# say both
	SaveGame.data.quests[BELL] = {"state": "active", "step": 1}
	SaveGame.set_flag("visited:" + ZONE)
	assert_str(_said("tinkerer")).contains("back in the belfry")
	assert_str(_said("tinkerer")).contains("he'll be in his pattern shop")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(BELL)).is_equal("done")
	assert_str(Quests.state(QUEST)).is_equal("active")
	# and one who has not found the bell yet hears of the foundry with the bell still asked for
	SaveGame.data.quests.erase(QUEST)
	SaveGame.data.quests[BELL] = {"state": "active", "step": 0}
	assert_str(_said("tinkerer")).contains("The bell can wait")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.state(BELL)).is_equal("active")

func test_the_cold_foundry_from_the_tinkerer_to_clack_with_its_own_rewards() -> void:
	_after_town()
	SaveGame.data.glint = 0
	var town := _go(TOWN, "square")
	await _ticks(2)
	var tinkerer := town.get_node("Actors/Tinkerer") as Interactable
	assert_dict(Quests.defs[QUEST].start["if"]).is_equal({"done": [CLOCK], "flags": ["zone_built:foundry", "visited:foundry"]})
	# before the gate is looked through: words that send the player there, no "!" and no quest
	assert_str(_said("tinkerer")).contains("Go and have a look")
	assert_bool(tinkerer.wants_talk()).is_false()
	tinkerer.interact()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# through the gate: the yard, the still machines and Clack, who asks for the tinkerer
	var zone := _go(ZONE, TOWN)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("visited:" + ZONE)).is_true()
	assert_str(Quests.state(QUEST)).is_equal("none")
	var clack := zone.get_node("Actors/Clack") as Interactable
	assert_str(_said("clack")).contains("Tell the tinkerer Clack's alive")
	clack.interact()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.tracked_text()).is_equal("The foundry: The foundry's machines stand still on the casting floor, a Company cell in every boiler. Tell the tinkerer on Workshop Street")
	# back up: the tinkerer offers it, with his "!"
	town = _go(TOWN, ZONE)
	await _ticks(2)
	tinkerer = town.get_node("Actors/Tinkerer") as Interactable
	assert_bool(tinkerer.wants_talk()).is_true()
	assert_str(_said("tinkerer")).contains("You've been through the foundry's gate")
	tinkerer.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_str(Quests.tracked_text()).is_equal("The cold foundry: Go into the foundry through its gate on Workshop Street")
	assert_bool(tinkerer.wants_talk()).is_false()
	# into the foundry: the step; the floor wakes, then the bay
	zone = _go(ZONE, TOWN)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("rooms")
	assert_str(Quests.tracked_text()).is_equal("The cold foundry: Free the machines on the casting floor and in the crane bay")
	_rooms(zone).step(2.2)
	_free(_room_creatures(zone, 0))
	await _ticks(1)
	_rooms(zone).step(2.2)
	_free(_room_creatures(zone, 1))
	await _ticks(1)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("clack")
	assert_int(int(SaveGame.data.glint)).is_equal(7 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("foundry_rooms/Elite7", "creature")).is_equal(0)
	# Clack: 50 Glint and foundry_free, and he does not join
	clack = zone.get_node("Actors/Clack") as Interactable
	assert_bool(clack.wants_talk()).is_true()
	assert_str(_said("clack")).contains("I'm Clack")
	var glint := int(SaveGame.data.glint)
	var folk_before: Dictionary = SaveGame.data.duplicate(true)
	clack.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(50)
	assert_bool(SaveGame.has_flag("foundry_free")).is_true()
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(50)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["foundry_free"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	assert_bool(SaveGame.has_flag("folk:clack")).is_false()
	assert_int((SaveGame.data.flags as Dictionary).size() - (folk_before.flags as Dictionary).size()).is_equal(1)
	assert_str(_said("clack")).contains("at my patterns")
	assert_str(_said("tinkerer")).contains("Clack's back at his patterns")
	# in a build without the Deep Seam the lead promises nothing; with it (act 2's main line, The fenced seam) the
	# tracker sends the player to the tinkerer with these words still at its head (game/test/test_deep_seam.gd)
	Zones.table.erase("deep_seam")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: The foundry is warm again and Clack is back at his patterns. The Company's fence at the Deep Seam is next, and it is not built yet")
	Zones.table["deep_seam"] = String(TestBuild.zones()["deep_seam"])
	assert_str(Quests.tracked_text()).starts_with("The Deep Seam: The foundry is warm again and Clack is back at his patterns.")
	# the words are words: the tinkerer and Clack sell nothing
	assert_dict(Gear.offer("clack")).is_empty()

## The Draught's new knobs keep every other draught as it was: the ice caves' and the circle's leave the look and the
## lee mask at their defaults (snow, and every solid on layer 1 a lee).
func test_the_ice_caves_and_the_circles_draughts_keep_their_defaults() -> void:
	var found := 0
	for path: String in ["res://zones/ice_caves/ice_caves.tscn", "res://zones/circle_trial/circle_trial.tscn"]:
		var scene: Node = auto_free((load(path) as PackedScene).instantiate())
		for node: Node in scene.find_children("*", "Draught", true, false):
			var d := node as Draught
			found += 1
			assert_int(d.lee_mask).override_failure_message(String(node.name)).is_equal(1)
			assert_bool(d.streak_colour == Draught.STREAK).is_true()
			assert_bool(d.tell_colour == Draught.TELL).is_true()
		assert_bool(FileAccess.get_file_as_string(path).contains("lee_mask")).is_false()
	assert_int(found).is_greater_equal(3)
	assert_int((auto_free(Draught.new()) as Draught).lee_mask).is_equal(1)

## The gate on Workshop Street reads against the wall shut and open (the audit of de5b581b, 2), and its Look says
## who lifted the bar and why then (4).
func test_the_gate_reads_against_the_wall_and_says_why_it_opened() -> void:
	_after_town()
	SaveGame.data.quests[CLOCK] = {"state": "active", "step": 3}
	SaveGame.data.quests.erase(BELL)
	var plan := _plan(TOWN)
	var town := _go(TOWN, ZONE)
	await _ticks(2)
	var wall := Color(String(plan.colours.town))
	var leaf := (town.get_node("Ground/FoundryGate") as Polygon2D).color
	var opening := (town.get_node("Ground/If_foundry_gate_open/FoundryGateOpen") as Polygon2D).color
	assert_float(leaf.get_luminance() - wall.get_luminance()).is_greater(0.15)
	var setts := Color(String(plan.colours.setts))
	# the scene keeps three decimals of each channel
	assert_float(maxf(maxf(absf(opening.r - setts.r), absf(opening.g - setts.g)), absf(opening.b - setts.b))).is_less(0.002)
	for n: String in ["FoundryGatePost0", "FoundryGatePost1", "FoundryGateLintel"]:
		var post := town.get_node("Ground/" + n) as Polygon2D
		assert_float(post.color.get_luminance() - wall.get_luminance()).override_failure_message(n).is_greater(0.2)
		# drawn after the opening, so the frame shows either way, and on the wall, not the street
		assert_int(post.get_index()).is_greater(town.get_node("Ground/If_foundry_gate_open").get_index())
		assert_float(_box(post).position.y).is_greater_equal(_room(plan, "street").end.y - 0.01)
	var look := town.get_node("Actors/If_foundry_gate/FoundryGate") as Interactable
	assert_str(look.speaker_id).is_equal("foundry_gate")
	assert_str(_said("foundry_gate")).contains("barred since the storm")
	Quests.notify("talk:tinkerer")
	assert_str(_said("foundry_gate")).contains("The tinkerer lifted it once the clock was going")
	SaveGame.set_flag("foundry_free")
	assert_str(_said("foundry_gate")).contains("stands open")
	# only with the foundry built
	Zones.table.erase(ZONE)
	assert_bool((town.get_node("Actors/If_foundry_gate") as Conditional).shown()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# a talk at the Look never starts or moves the quest
	assert_bool(Quests.notify("talk:foundry_gate")).is_false()

## A save whose casting floor was cleared and whose quest was shelved (a build without the foundry) keeps the bay
## still until the tinkerer asks again (the audit of de5b581b, 7).
func test_a_shelved_quest_leaves_the_bay_still_until_the_tinkerer_asks() -> void:
	_after_town()
	SaveGame.set_flag("visited:" + ZONE)
	SaveGame.set_flag("camp_cleared:" + FLOOR_ROOM)
	var zone := _go(ZONE, TOWN)
	await _ticks(2)
	var rooms := _rooms(zone)
	rooms.step(30.0)
	assert_bool(rooms.awake[1]).is_false()
	assert_bool((zone.get_node("Props/If_bay_door") as Conditional).visible).is_false()
	Quests.notify("talk:tinkerer")
	rooms.step(2.2)
	assert_bool(rooms.awake[1]).is_true()

# --- the leads ---------------------------------------------------------------------------------------
## The second strand's last lead gives way to the foundry in a build with it, keeping its words at the head
## (routes/cogsworth.txt holds them); then the gate looked through, the quest, and after it a lead that promises
## nothing. A fixture with every quest done and no flags still shows act 1's end.
func test_the_leads_hand_on_from_the_second_strand() -> void:
	_after_town()
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + BELL_LEAD + " past its casting floor, crane bay and pattern shop. Its gate is open on the south side of Workshop Street")
	Zones.table.erase(ZONE)
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + BELL_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	SaveGame.set_flag("visited:" + ZONE)
	assert_str(Quests.tracked_text()).starts_with("The foundry: ")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.tracked_text()).starts_with("The cold foundry: ")
	_finish([QUEST])
	SaveGame.set_flag("foundry_free")
	assert_str(Quests.tracked_text()).starts_with("Cogsworth: The foundry is warm again")
	assert_str(Quests.tracked_text()).contains("not built yet")
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

# --- the words ---------------------------------------------------------------------------------------
func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/foundry.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for key: String in ["camp:" + FLOOR_ROOM, "camp:foundry_rooms"]:
		var beat := Quests.beat(key)
		texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		if JSON.stringify(lead.get("if", {})).contains("zone_built:foundry"):
			texts.append_array([String(lead.title), String(lead.text)])
	texts.append_array([String(Quests.defs[QUEST].title), String(Quests.defs[QUEST].summary)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	# 3 names and 25 lines of the file (the tinkerer's 13, Clack's 9, the gate's 3), the 2 beats' 4, the 3 leads' 6,
	# the title and summary, the 3 steps, Clack's stand-in name
	assert_int(texts.size()).is_equal(44)
	for text: String in texts:
		# nothing claims a sound the game does not play (the foundry has no sound of its own)
		for sound: String in ["hear that", "hiss", "clang", "clank", "roar", "whistle", "ticking", "strikes", "rings", "bang"]:
			assert_str(text.to_lower()).override_failure_message("\"%s\" claims a sound" % text).not_contains(sound)
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")

# --- in the game itself ------------------------------------------------------------------------------
func test_in_the_game_itself_the_tag_the_beat_and_the_file() -> void:
	_at_step(1)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	_rooms(zone).step(2.2)
	_free(_room_creatures(zone, 0))
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The casting floor is still")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free the machines on the casting floor and in the crane bay")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:" + FLOOR_ROOM)).is_true()
	assert_bool((zone.get_node("Props/If_bay_door") as Conditional).visible).is_false()
