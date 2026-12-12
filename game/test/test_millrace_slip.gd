extends GdUnitTestSuite
## Valley Halt and the Millrace cutting (docs/vision/regions/millrace-slip.md; game/data/plans/millrace_slip.json,
## tools/gen_millrace_slip.py, world/millrace_slip.gd): in the test build only, under its tag; the scene is what
## its plan writes and its rooms are what data/camps.json lists; Moss offers The Millrace landslip only with the
## wolf moon held and the halt in the build; the halt road's door is shut until the quest has started, the doors
## meet and none of them leads back into another; the platform's restore costs the 60 Glint its lines quote and
## is the only way down to the line; the cutting is closed room by room by the slip's heaps; every creature's
## home and run is ground it can stand on with its own body; a room is dug in until what wakes it, wakes after
## its rest and is cleared by its last creature, which takes its heap away; going down keeps the cleared rooms;
## the camp cleared opens way W3 and Moss's talk ends the quest and act 1 with the quest's own rewards; the card
## and the lead after it promise nothing that is not built.

const SAVE := "user://test_millrace_slip_save.json"
const QUEST := "a1_the_landslip"
const ZONE := "millrace_slip"
const ROOMS := ["millrace_slip_mouth", "millrace_slip_cut", "millrace_slip_head"]
const HEAPS := ["Props/If_rubble_mouth", "Props/If_rubble_cut", "Props/If_the_slip"]
const FIND_FLAG := "found:millrace_pay_tin"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const BUILT_LEAD := "Act 1 is done. Moss is waiting on Valley Halt's platform. Talk to her about the Foothill Road"
const BUILT_CARD := "Valley Halt has a platform again and the Millrace cutting is clear, so the line to Cogsworth is open. Moss is waiting on Valley Halt's platform. Talk to her about the Foothill Road."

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

## The fixture every test here starts from: the slice and every act 1 quest before this one done, the first
## night won, and the wolf moon MARKED done (its siege is another builder's; nothing of it is played here).
func _after_the_wolf_moon() -> void:
	_before_the_wolf_moon()
	_finish(["a1_the_wolf_moon"])

func _before_the_wolf_moon() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST and id != "a1_the_wolf_moon"))
	SaveGame.set_flag("first_night_won")
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)

## The quest at its step `step` (0 slip: the cutting to free, the platform unpaid; 1 halt: the cutting freed and
## its find laid, the platform unpaid; 2 moss: both done).
func _at_step(step: int) -> void:
	_after_the_wolf_moon()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	if step >= 1:
		for id: String in ROOMS:
			SaveGame.set_flag("camp_cleared:" + id)
		SaveGame.set_flag("camp_cleared:" + ZONE)
		SaveGame.set_flag("way_open:W3")
		SaveGame.set_flag(FIND_FLAG)
	if step >= 2:
		SaveGame.data.village.restored["halt"] = 1

func _halt(spawn := "start") -> Zone:
	assert_bool(Zones.go_to(ZONE, spawn)).is_true()
	return Zones.current

func _slip(zone: Zone) -> MillraceSlip:
	return zone.get_node("Slip") as MillraceSlip

func _camp(zone: Zone) -> Camp:
	return zone.get_node("Actors/MillraceSlipCamp") as Camp

## Runs the slip's own clock for `seconds` (its step, by hand, as the circle's tests step the trial).
func _run(slip: MillraceSlip, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		slip.step(0.1)
		t += 0.1

## Frees the creatures of room `i` with hits that count, and lets the slip see it.
func _free_room(slip: MillraceSlip, i: int) -> void:
	for c in slip.creatures(i):
		c.set_physics_process(false)
		c.set("target", _player)
		_player.global_position = c.global_position + Vector2(-60, 0)     # in its reach: a shot from far off glances
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()
	slip.step(0.0)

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

func _plan() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/millrace_slip.json"))

func _room_rect(plan: Dictionary, id: String) -> Rect2:
	for room: Dictionary in plan.rooms:
		if String(room.id) == id:
			return Rect2(room.rect[0] * PX, room.rect[1] * PX, room.rect[2] * PX, room.rect[3] * PX)
	return Rect2()

# --- in the test build only ------------------------------------------------------------------------
func test_the_halt_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/millrace_slip/millrace_slip.tscn")
	assert_bool(Quests.has_flag("zone_built:millrace_slip")).is_true()
	_at_step(0)
	var zone := _halt()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:millrace_slip")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_millrace_slip.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

func test_the_rooms_are_what_the_camp_table_and_the_plan_say() -> void:
	var plan := _plan()
	var rooms := Camp.rooms_of(ZONE)
	assert_int(rooms.size()).is_equal(3)
	assert_str(String(plan.camp.id)).is_equal(ZONE)
	_at_step(0)
	var zone := _halt()
	var camp := _camp(zone)
	assert_str(camp.camp_id).is_equal(ZONE)
	var in_scene: Array = camp.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy).map(func(c: Node) -> String: return String(c.name))
	var listed := {}
	var runners := 0
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var planned: Dictionary = plan.camp.rooms[i]
		assert_str(String(room.id)).is_equal(ROOMS[i])
		assert_str(String(planned.id)).is_equal(ROOMS[i])
		assert_str(String(room.room)).is_equal(String(planned.room))
		assert_bool(_room_rect(plan, String(room.room)).has_area()).override_failure_message("no room %s in the plan" % room.room).is_true()
		assert_int((room.creatures as Array).size()).is_equal((planned.enemies as Array).size())
		for j in (room.creatures as Array).size():
			var creature_name := String(room.creatures[j])
			var e: Dictionary = planned.enemies[j]
			assert_bool(listed.has(creature_name)).override_failure_message("%s is in two rooms" % creature_name).is_false()
			listed[creature_name] = true
			var c := camp.get_node_or_null(creature_name) as SliceEnemy
			assert_object(c).override_failure_message("no %s in the scene" % creature_name).is_not_null()
			assert_str(c.role).is_equal(String(e.role))
			assert_vector(c.position).is_equal(Vector2(e.at[0], e.at[1]) * PX)
			# one that runs a rail is the shepherd's dog's kind with the plan's run; one that stands is not
			assert_bool(c is RoadRunner).override_failure_message(creature_name).is_equal(e.has("run"))
			if e.has("run"):
				runners += 1
				var road := (c as RoadRunner).road
				assert_int(road.size()).is_equal((e.run as Array).size())
				for k in road.size():
					assert_vector(road[k]).is_equal(Vector2(e.run[k][0], e.run[k][1]) * PX)
		# the heap that goes when this room is cleared stands in the scene on this room's flag, with a marker
		var heap := zone.get_node_or_null(HEAPS[i]) as Conditional
		assert_object(heap).override_failure_message(HEAPS[i]).is_not_null()
		var flag: String = "camp_cleared:" + String(ROOMS[i] if i < 2 else ZONE)
		assert_dict(JSON.parse_string(heap.only_if)).is_equal({"not_flags": [flag]})
		assert_object(_slip(zone).get_node_or_null(ROOMS[i]) as Marker2D).is_not_null()
	assert_int(listed.size()).is_equal(in_scene.size())
	# every room has a boar on the rails: the fight's own rule is in each of them
	assert_int(runners).is_equal(4)
	# what wakes a room: the quest started (not the platform: Matt, 7 Dec), then the room before it cleared
	assert_dict(rooms[0].wake_if).is_equal({"started": [QUEST]})
	assert_dict(rooms[1].wake_if).is_equal({"flags": ["camp_cleared:" + ROOMS[0]]})
	assert_dict(rooms[2].wake_if).is_equal({"flags": ["camp_cleared:" + ROOMS[1]]})

func test_no_creature_number_is_new() -> void:
	# the boars are Codex's rusher and the shepherd's dog's kind, as they are everywhere: nothing set in the scene
	_at_step(0)
	var zone := _halt()
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	plain.free()
	for c in _camp(zone).get_children():
		if c is RoadRunner:
			assert_int((c as RoadRunner).max_hp).is_equal(RoadRunner.STRENGTH)
		elif c is SliceEnemy:
			assert_int((c as SliceEnemy).max_hp).is_equal(base_hp)

# --- the quest at Moss's stall -----------------------------------------------------------------------
func test_moss_offers_the_quest_only_after_the_wolf_moon_and_with_the_halt_built() -> void:
	_before_the_wolf_moon()
	# before the wolf moon: nothing
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("none")
	_finish(["a1_the_wolf_moon"])
	# held, in a build without the halt: still nothing, and the lead says where the story stands
	var path := String(Zones.table[ZONE])
	Zones.table.erase(ZONE)
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.lead().get("text", "")).contains("Valley Halt and the Millrace cutting are still down")
	# with the halt built: the lead sends the player to Moss, and it starts at her talk
	Zones.table[ZONE] = path
	assert_str(Quests.lead().get("text", "")).contains("Moss at the stall is talking about the train")
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("Valley Halt's platform is matchwood")
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("active")
	# the cutting first, which pays for the platform (Matt, 7 Dec: "Earn it in the cutting")
	assert_str(Quests.tracked_text()).is_equal("The Millrace landslip: Free the shardstruck boars dug into the Millrace landslip")
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("The Millrace cutting first")
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("will pay for the halt's platform")
	assert_array(Quests.defs[QUEST].steps.map(func(st: Dictionary) -> String: return String(st.id))).is_equal(["slip", "halt", "moss"])

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_halt() -> void:
	_at_step(1)
	SaveGame.data.village.restored["halt"] = 1
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was freed and paid stays so, and counts when Moss offers the quest again: straight to its last step
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:moss")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("moss")

# --- the way in --------------------------------------------------------------------------------------
func test_the_halt_roads_door_is_shut_until_the_quest_starts() -> void:
	_after_the_wolf_moon()
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var town: Zone = Zones.current
	await _ticks(2)
	var door := town.get_node("Doors/ToMillraceSlip") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal("crossroads")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:millrace_slip"], "started": [QUEST]})
	# shut with the wolf moon held and the quest not yet taken: the road still leads to the moor
	assert_bool(door.is_open()).is_false()
	var moor := town.get_node("Doors/ToBrackens") as Door
	assert_bool(moor.is_open()).is_true()
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_bool(door.is_open()).is_true()
	# and it stays open afterwards: the halt stands
	_finish([QUEST])
	assert_bool(door.is_open()).is_true()
	# on the halt road, against the inside of the Brackens door, which is as it was, as is the refused halt door
	assert_float(door.global_position.y).is_equal(moor.global_position.y)
	var width := ((door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D).size.x
	assert_float(door.global_position.x - width / 2.0).is_equal(moor.global_position.x + 4.0 * PX)
	assert_dict(JSON.parse_string(moor.only_if)).is_equal({"flags": ["zone_built:brackens", "first_night_won"], "done": ["home_again"]})
	var refused := town.get_node("Doors/ToHalt") as Door
	assert_str(refused.target_zone).is_equal("halt")
	assert_str(refused.only_if).is_equal("")
	# it can be walked to from the square, and so can where the halt's door back puts the player
	var seen := _reach(town, town.spawn_position("square"))
	assert_bool(_reached(seen, door.global_position, 30.0)).is_true()
	assert_bool(_reached(seen, town.spawn_position("millrace_slip"), 12.0)).is_true()
	# an open door is no unfinished art: Crossroads keeps the plain tag
	assert_bool(TestBuild.shows_piece(town)).is_false()
	# shut in a build without the halt, whatever the save says
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()

## Every door's arrival is a spawn of the zone it leads to and stands at least 20 px clear of every door of
## that zone (the Brackens door's own margin: no walk in, straight back out), and the zones' doors carry the
## player there and back.
func test_the_doors_meet_and_none_leads_back_into_another() -> void:
	_at_step(0)
	var zone := _halt("crossroads")
	await _ticks(2)
	assert_str(String(SaveGame.data.zone)).is_equal(ZONE)
	var back := zone.get_node("Doors/ToCrossroads") as Door
	var west := zone.get_node("Doors/ToBrackens") as Door
	assert_str(back.target_zone).is_equal("crossroads")
	assert_str(back.target_spawn).is_equal("millrace_slip")
	assert_str(back.only_if).is_equal("")
	assert_str(west.target_zone).is_equal("brackens")
	assert_str(west.target_spawn).is_equal("crossroads")
	assert_bool(west.is_open()).is_true()
	var pairs := [[zone, "crossroads"], [zone, "brackens"], [zone, "start"]]
	var town: Zone = auto_free((load("res://zones/crossroads/crossroads.tscn") as PackedScene).instantiate())
	var moor: Zone = auto_free((load(String(TestBuild.zones().brackens)) as PackedScene).instantiate())
	assert_object(town.get_node_or_null("Spawns/" + back.target_spawn)).is_not_null()
	assert_object(moor.get_node_or_null("Spawns/" + west.target_spawn)).is_not_null()
	pairs.append([town, back.target_spawn])
	pairs.append([town, "brackens"])
	pairs.append([moor, west.target_spawn])
	for pair: Array in pairs:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var shape := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var rect := Rect2((d as Node2D).position - shape.size / 2.0, shape.size).grow(20.0 * PX - 0.01)
			assert_bool(rect.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	# there and back again, through the real doors' targets
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("millrace_slip"))
	var again := Zones.current.get_node("Doors/ToMillraceSlip") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("crossroads"))
	# on west to the moor, whose own door back leads to Crossroads as it did
	assert_bool(Zones.go_to(west.target_zone, west.target_spawn)).is_true()
	assert_str(String(SaveGame.data.zone)).is_equal("brackens")
	var home := Zones.current.get_node("Doors/ToCrossroads") as Door
	assert_str(home.target_zone).is_equal("crossroads")
	assert_str(home.target_spawn).is_equal("brackens")

# --- the platform ------------------------------------------------------------------------------------
## Matt, 7 Dec 2026: "Earn it in the cutting". The platform keeps its price and is no gate: the way down to the
## line is open beside the matchwood from the start of the quest, and the mark can be paid before the fight or
## after it.
func test_the_platform_costs_what_its_lines_quote_and_does_not_gate_the_cutting() -> void:
	_after_the_wolf_moon()
	# the restore is this plan's, with the 60 Glint the mark's lines and the story quote; it is a site in the
	# test build only (core/village.gd add_test_restores): a shipped build has no halt and no such site. The test
	# build's other restore is act 2's workshop, kept in data/plans/cogsworth.json for the same reason
	assert_array(Array(_restores)).is_equal(["halt", "workshop"])
	assert_str(String(Village.sites.halt.plan)).is_equal(ZONE)
	Village.sites.clear()
	Village.load_dir(Village.DIR)
	assert_bool(Village.sites.has("halt")).is_false()
	assert_bool(Village.sites.has("forge")).is_true()
	assert_array(Array(Village.add_test_restores())).is_equal(["halt", "workshop"])
	assert_int(Village.cost("halt")).is_equal(60)
	assert_str(" ".join(Dialogue.lines_for("restore_halt"))).contains("60 Glint")
	# not offered before Moss has asked, however much Glint there is
	SaveGame.data.glint = 200
	assert_bool(Village.can_restore("halt")).is_false()
	Quests.notify("talk:moss")
	assert_bool(Village.can_restore("halt")).is_true()
	var zone := _halt()
	await _ticks(2)
	var site := zone.get_node("Actors/If_halt_site/HaltSite") as RestoreSite
	assert_str(site.restore_id).is_equal("halt")
	assert_str(site.verb).is_equal("Restore")
	assert_bool(site.asked()).is_true()
	assert_bool(site.wants_talk()).is_false()      # no "!" yet: the quest asks for the cutting first
	var wreck := zone.get_node("Props/If_platform_wreck") as Conditional
	var mended := zone.get_node("Props/If_platform_mended") as Conditional
	assert_bool(wreck.visible).is_true()
	assert_bool(mended.visible).is_false()
	# the mark, the name board, both doors and the line can be walked to: the matchwood lies beside the way down,
	# not across it. Only the matchwood itself cannot be stood on, and the rooms behind the first heap
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, site.global_position, Interactable.REACH * 0.6)).is_true()
	assert_bool(_reached(seen, (zone.get_node("Actors/HaltBoard") as Node2D).global_position, Interactable.REACH * 0.6)).is_true()
	for spawn: String in ["crossroads", "brackens"]:
		assert_bool(_reached(seen, zone.spawn_position(spawn), 9.0)).override_failure_message(spawn).is_true()
	assert_bool(_reached(seen, zone.spawn_position("mouth"), 9.0)).is_true()
	var plan := _plan()
	var way := Rect2(plan.platform.way[0] * PX, plan.platform.way[1] * PX, plan.platform.way[2] * PX, plan.platform.way[3] * PX)
	assert_bool(_reached(seen, way.get_center(), 9.0)).override_failure_message("the way down beside the matchwood").is_true()
	assert_bool(_reached(seen, zone.spawn_position("platform"), 9.0)).is_true()
	var on_wreck := Vector2(plan.platform.wreck[0] + plan.platform.wreck[2] / 2.0, plan.platform.wreck[1] + plan.platform.wreck[3] / 2.0) * PX
	assert_bool(_reached(seen, on_wreck, 9.0)).is_false()
	for spawn: String in ["cut", "head"]:
		assert_bool(_reached(seen, zone.spawn_position(spawn), 9.0)).override_failure_message(spawn).is_false()
	# too poor: the mark says what it needs and nothing is taken
	SaveGame.data.glint = 59
	assert_bool(Village.can_restore("halt")).is_false()
	assert_str(" ".join(Dialogue.lines_for("restore_halt"))).contains("needs 60 Glint")
	SaveGame.data.glint = 100
	assert_str(" ".join(Dialogue.lines_for("restore_halt"))).contains("You pay 60 Glint")
	# paid before the fight: 60 Glint and no more, the matchwood gone and the planks, the lamp and the board
	# there. The quest still asks for the cutting; its step for the platform is done the moment the cutting is
	assert_bool(Village.restore("halt")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	assert_bool(Village.is_restored("halt")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("slip")
	assert_bool(site.wants_talk()).is_false()
	assert_bool(wreck.visible).is_false()
	assert_bool(mended.visible).is_true()
	for part: String in ["Planks", "LampPost", "LampHead", "Board"]:
		assert_object(mended.get_node_or_null(part)).override_failure_message(part).is_not_null()
	assert_bool((zone.get_node("Actors/If_halt_site") as Conditional).visible).is_false()
	assert_bool(Village.restore("halt")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	await _ticks(2)
	# and now the whole platform is walked over: the first room as before, and no further
	seen = _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, on_wreck, 9.0)).is_true()
	for spawn: String in ["platform", "mouth"]:
		assert_bool(_reached(seen, zone.spawn_position(spawn), 9.0)).override_failure_message(spawn).is_true()
	for spawn: String in ["cut", "head"]:
		assert_bool(_reached(seen, zone.spawn_position(spawn), 9.0)).override_failure_message(spawn).is_false()

func _to_rect(at: Vector2, poly: Polygon2D) -> float:
	var box := Rect2(poly.to_global(poly.polygon[0]), Vector2.ZERO)
	for p in poly.polygon:
		box = box.expand(poly.to_global(p))
	return at.distance_to(at.clamp(box.position, box.end))

## The name board's prompt is at the board as it is drawn, before the restore (lying in the grass) and after
## (on its posts on the bank), and can be had from ground the player walks (the audit of 7 Dec, 5).
func test_the_name_boards_prompt_is_at_the_board_as_drawn_before_and_after_the_restore() -> void:
	_at_step(0)
	SaveGame.data.glint = 60
	var zone := _halt()
	await _ticks(2)
	var board := zone.get_node("Actors/HaltBoard") as Interactable
	assert_str(board.verb).is_equal("Look")
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, board.global_position, Interactable.REACH * 0.6)).is_true()
	var fallen := zone.get_node("Props/If_platform_wreck/BoardFallen") as Polygon2D
	assert_bool(fallen.is_visible_in_tree()).is_true()
	assert_float(_to_rect(board.global_position, fallen)).is_less(Interactable.REACH)
	assert_str(" ".join(Dialogue.lines_for("halt_board"))).contains("a board lying in the grass")
	# it is the yard's own thing, clear of the platform's mark: two prompts never share a spot
	var mark := zone.get_node("Actors/If_halt_site/HaltSite") as Node2D
	assert_float(mark.global_position.distance_to(board.global_position)).is_greater(2.0 * Interactable.REACH)
	assert_bool(Village.restore("halt")).is_true()
	await _ticks(2)
	var standing := zone.get_node("Props/If_platform_mended/Board") as Polygon2D
	assert_bool(fallen.is_visible_in_tree()).is_false()
	assert_bool(standing.is_visible_in_tree()).is_true()
	assert_float(_to_rect(board.global_position, standing)).is_less(Interactable.REACH)
	assert_str(" ".join(Dialogue.lines_for("halt_board"))).contains("The board is back on its posts")

func _find_caches() -> Array:
	return (SaveGame.data.caches as Array).filter(func(c: Dictionary) -> bool: return String(c.get("zone", "")) == ZONE and int(c.get("glint", 0)) == 45)

func _pickups(zone: Zone) -> Array:
	return zone.actors.get_children().filter(func(n: Node) -> bool: return n is GlintCachePickup and not n.is_queued_for_deletion())

## Matt, 7 Dec 2026: "Earn it in the cutting". In the whole game scene, a save with no Glint at all after the wolf
## moon starts the quest, frees the cutting, picks up the pay tin, pays the platform and finishes act 1; and the
## tin is given exactly once: not again on a load of the zone, on walking out and in, or after a defeat, before
## it is picked up or after.
func test_a_player_with_no_glint_earns_the_platform_in_the_cutting_and_the_find_is_given_once() -> void:
	var plan := _plan()
	var find: Dictionary = plan.find
	# the cutting covers the platform with a little to spare, whatever the purse
	assert_int(7 * GlintCache.fight_glint("creature") + int(find.glint)).is_equal(66)
	assert_int(Village.cost("halt")).is_equal(60)
	assert_str(String(find.flag)).is_equal(FIND_FLAG)
	_after_the_wolf_moon()
	SaveGame.set_flag("seen:opening")
	SaveGame.data.glint = 0
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	Quests.notify("talk:moss")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("slip")
	assert_bool(Zones.go_to(ZONE, "crossroads")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var slip := _slip(zone)
	# the mark is there and says what it needs; nothing can be paid, and nothing has to be yet
	assert_bool((zone.get_node("Actors/If_halt_site/HaltSite") as RestoreSite).asked()).is_true()
	assert_bool(Village.can_restore("halt")).is_false()
	assert_array(_find_caches()).is_empty()
	for i in 3:
		assert_bool(SaveGame.has_flag(FIND_FLAG)).is_false()
		_run(slip, 2.2)
		_free_room(slip, i)
	# the cutting freed: the boars' 21, and the tin lies where the slip was, in the save and on the ground
	assert_int(int(SaveGame.data.glint)).is_equal(21)
	assert_bool(SaveGame.has_flag(FIND_FLAG)).is_true()
	assert_int(_find_caches().size()).is_equal(1)
	var at := Vector2(find.at[0], find.at[1]) * PX
	assert_vector(Vector2(float(_find_caches()[0].x), float(_find_caches()[0].y))).is_equal(at)
	assert_int(_pickups(zone).size()).is_equal(1)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("halt")
	assert_bool(Village.can_restore("halt")).is_false()         # 21 is not 60: the tin is the rest
	assert_bool((zone.get_node("Actors/If_halt_site/HaltSite") as RestoreSite).wants_talk()).is_true()   # the "!" now
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().banner)).is_equal("The landslip is clear")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Rebuild Valley Halt's platform")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has(FIND_FLAG)).is_true()
	assert_int((on_disk.caches as Array).size()).is_equal(1)
	# it can be walked to from where a player gets up
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, at, 9.0)).is_true()
	# NOT AGAIN while it lies: a load of the zone, a walk out and in, a defeat. (Every load here is deferred, as a
	# door's and a defeat's are in the game: world/door.gd, game.gd.)
	Zones.go_to.call_deferred(ZONE, "start")
	await _ticks(3)
	assert_int(_find_caches().size()).is_equal(1)
	assert_int(_pickups(Zones.current).size()).is_equal(1)
	Zones.go_to.call_deferred("circle_trial", "start")
	await _ticks(3)
	Zones.go_to.call_deferred(ZONE, "crossroads")
	await _ticks(3)
	assert_int(_find_caches().size()).is_equal(1)
	assert_int(_pickups(Zones.current).size()).is_equal(1)
	_player.global_position = Zones.current.spawn_position("mouth")
	_player.downed.emit()
	await _ticks(4)
	assert_int(_find_caches().size()).is_equal(1)             # the defeat's own cache is another, of another size
	assert_int(GlintCache.in_zone(ZONE).size()).is_equal(2)
	var lost := 21 - int(SaveGame.data.glint)
	assert_int(lost).is_greater(0)
	# both picked up by walking over them: every Glint of the cutting is in the purse, 66
	zone = Zones.current
	for cache: Dictionary in GlintCache.in_zone(ZONE).duplicate():
		_player.global_position = Vector2(float(cache.x), float(cache.y)) + Vector2(60, 0)
		await _ticks(2)
		_player.global_position = Vector2(float(cache.x), float(cache.y))
		await _ticks(4)
	assert_array(SaveGame.data.caches).is_empty()
	assert_int(int(SaveGame.data.glint)).is_equal(66)
	# the platform paid from it, at its mark's own call; the step done; Moss ends the act
	assert_bool(Village.can_restore("halt")).is_true()
	assert_bool(Village.restore("halt")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(6)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("moss")
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_bool(SaveGame.has_flag("act1_done")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(46)
	# NOT AGAIN once it is taken: a load, a walk out and in, a defeat, and a quit and a load of the file
	for round in 3:
		if round == 1:
			Zones.go_to.call_deferred("circle_trial", "start")
			await _ticks(3)
		Zones.go_to.call_deferred(ZONE, "start")
		await _ticks(3)
		if round == 2:
			_player.downed.emit()
			await _ticks(4)
		assert_array(_find_caches()).override_failure_message("the tin was laid again (round %d)" % round).is_empty()
		assert_object(Zones.current.actors.get_node_or_null("PayTin")).is_null()
	assert_bool(SaveGame.has_flag(FIND_FLAG)).is_true()
	on_disk = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has(FIND_FLAG)).is_true()
	assert_array((on_disk.caches as Array).filter(func(c: Dictionary) -> bool: return int(c.get("glint", 0)) == 45)).is_empty()

## A save whose cutting was cleared before the find existed gets the tin on its next load of the zone, once.
func test_a_save_with_the_cutting_cleared_and_no_find_gets_it_on_load_once() -> void:
	_at_step(1)
	SaveGame.set_flag(FIND_FLAG, false)
	var zone := _halt()
	await _ticks(3)
	assert_bool(SaveGame.has_flag(FIND_FLAG)).is_true()
	assert_int(_find_caches().size()).is_equal(1)
	assert_object(zone.actors.get_node_or_null("PayTin") as GlintCachePickup).is_not_null()
	zone = _halt()
	await _ticks(3)
	assert_int(_find_caches().size()).is_equal(1)
	assert_object(zone.actors.get_node_or_null("PayTin")).is_null()       # no game here to set out the save's caches
	assert_int(GlintCache.collect(_find_caches()[0])).is_equal(45)
	zone = _halt()
	await _ticks(3)
	assert_array(_find_caches()).is_empty()

# --- the place ---------------------------------------------------------------------------------------
## The cutting is closed room by room: with each heap standing the player reaches no room behind it, the
## zone's edges have no hole at any stage, and the line's east end is shut by the bounds once the slip is gone.
func test_the_arena_is_closed_room_by_room_and_at_every_edge() -> void:
	_at_step(0)
	var zone := _halt()
	var plan := _plan()
	var order := ["mouth", "cut", "head"]
	for cleared in 4:
		for i in cleared:
			SaveGame.set_flag("camp_cleared:" + String(ROOMS[i] if i < 2 else ZONE))
		for heap: String in HEAPS:
			(zone.get_node(heap) as Conditional).refresh()
		await _ticks(2)
		var seen := _reach(zone, zone.spawn_position("start"))
		for i in 3:
			var open := i <= cleared
			assert_bool(_reached(seen, zone.spawn_position(order[i]), 9.0)).override_failure_message("%d heaps gone: %s" % [cleared, order[i]]).is_equal(open)
		# nothing walked lies outside the zone, and nothing in the bank: every cell is on the plan's floor
		for k: Vector2i in seen:
			var at := Vector2(k) * STEP
			assert_bool(zone.bounds.has_point(at)).override_failure_message("%d heaps gone: walked out of the zone at %s" % [cleared, at]).is_true()
			var on_floor := false
			for item: Dictionary in (plan.rooms as Array) + (plan.floor_extra as Array):
				if Rect2(item.rect[0] * PX, item.rect[1] * PX, item.rect[2] * PX, item.rect[3] * PX).grow(0.5).has_point(at):
					on_floor = true
					break
			assert_bool(on_floor).override_failure_message("%d heaps gone: walked into the bank at %s" % [cleared, at]).is_true()
		# a heap that stands leaves no way past it: no walked cell lies east of it
		if cleared < 3:
			var seal: Dictionary = plan.seals[cleared]
			var east := float(seal.rect[0]) * PX
			for k: Vector2i in seen:
				var at := Vector2(k) * STEP
				assert_bool(at.x >= east and at.y > 100.0 * PX).override_failure_message("past the standing heap %s at %s" % [seal.id, at]).is_false()

func test_every_home_and_run_can_be_stood_on_with_the_creatures_own_body() -> void:
	_at_step(0)
	var plan := _plan()
	var zone := _halt()
	# the two heaps between the rooms taken away by hand (no room cleared: a cleared room's creatures are gone on
	# load), so one flood sees all three rooms with every creature at home; and the dug-in creatures' own
	# bodies, which are walls while they stand, so each home is measured against the place and not against itself
	for c in _camp(zone).get_children():
		if c is SliceEnemy and _slip(zone).body_of(c) != null:
			_slip(zone).body_of(c).free()
	for heap: String in ["Props/If_rubble_mouth", "Props/If_rubble_cut"]:
		var c := zone.get_node(heap) as Conditional
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("start"))
	var space := zone.get_world_2d().direct_space_state
	var rooms := Camp.rooms_of(ZONE)
	var checked := 0
	for i in rooms.size():
		var rect := _room_rect(plan, String(rooms[i].room))
		for creature_name: String in rooms[i].creatures:
			var c := _camp(zone).get_node(creature_name) as SliceEnemy
			var own := _own_radius(c)
			assert_float(own).override_failure_message("%s has no body" % creature_name).is_greater(0.0)
			var spots: Array[Vector2] = [c.global_position]
			if c is RoadRunner:
				# its whole run, a step at a time, and the run's ends
				var road := (c as RoadRunner).road
				for k in range(1, road.size()):
					var n := int(ceil(road[k - 1].distance_to(road[k]) / STEP))
					for j in n + 1:
						spots.append(road[k - 1].lerp(road[k], float(j) / float(n)))
			for at in spots:
				assert_bool(rect.grow(-own).has_point(at)).override_failure_message("%s at %s is outside its room %s" % [creature_name, at, rooms[i].room]).is_true()
				assert_bool(_fits(space, at, own + 1.0)).override_failure_message("%s at %s stands against a solid" % [creature_name, at]).is_true()
				assert_bool(_reached(seen, at, 9.0)).override_failure_message("%s at %s cannot be walked to" % [creature_name, at]).is_true()
				checked += 1
	assert_int(checked).is_greater(80)
	# every spawn can be stood on by the player, and every refuge is a place to stand off the rails
	for sp in zone.get_node("Spawns").get_children():
		assert_bool(_stands(space, (sp as Node2D).global_position)).override_failure_message("spawn %s" % sp.name).is_true()
	for item: Dictionary in plan.floor_extra:
		if String(item.id).begins_with("refuge_"):
			var mid := Vector2(item.rect[0] + item.rect[2] / 2.0, item.rect[1] + item.rect[3] / 2.0) * PX
			assert_bool(_reached(seen, mid, 9.0)).override_failure_message(String(item.id)).is_true()
			for y: float in plan.rails.ys:
				assert_float(absf(mid.y - y * PX)).is_greater(20.0 * PX)
	# where a downed player gets up is out of the first boar's notice
	var first := _camp(zone).get_node("Runner1") as RoadRunner
	assert_float(first.distance_to_road(zone.spawn_position("start"))).is_greater(SliceEnemy.NOTICE)

# --- the fight ---------------------------------------------------------------------------------------
func test_every_room_is_dug_in_until_the_quest_starts_and_the_first_wakes_with_the_platform_unpaid() -> void:
	_after_the_wolf_moon()
	var zone := _halt()          # no door leads here before Moss has asked; the zone itself is as quiet
	await _ticks(2)
	var slip := _slip(zone)
	_run(slip, 6.0)
	for i in 3:
		assert_bool(slip.awake[i]).is_false()
		for c in slip.creatures(i):
			# seen, still and out of the physics: nothing to hit and nothing that comes
			assert_bool(c.visible).is_true()
			assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
			assert_object(c.modulate).is_equal(MillraceSlip.DUG_IN)
	assert_int(slip.creatures(0).size() + slip.creatures(1).size() + slip.creatures(2).size()).is_equal(7)
	# Moss has asked: the first room waits its rest, then wakes, with the platform still matchwood; the others
	# stay dug in behind their heaps
	var woke: Array = []
	slip.room_woke.connect(func(id: String) -> void: woke.append(id))
	Quests.notify("talk:moss")
	assert_bool(Village.is_restored("halt")).is_false()
	_run(slip, 1.5)
	assert_bool(slip.awake[0]).is_false()
	_run(slip, 0.7)
	assert_bool(slip.awake[0]).is_true()
	assert_array(woke).is_equal([ROOMS[0]])
	for c in slip.creatures(0):
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
		assert_object(c.modulate).is_equal(Color.WHITE)
	_run(slip, 6.0)
	for i in [1, 2]:
		assert_bool(slip.awake[i]).is_false()
		for c in slip.creatures(i):
			assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)

## All four runners, each in its own room with the rooms before it cleared, on the game's own physics: with the
## player standing in the room's refuge (inside its notice, so it darts in and strikes) it never leaves its room;
## with nobody near (the player back in the yard) it is on its rail again, running it to and fro.
func test_every_boar_keeps_to_its_room_with_the_player_near_and_runs_its_rail_with_nobody_near() -> void:
	var plan := _plan()
	var rooms := Camp.rooms_of(ZONE)
	var seen_runners := 0
	for i in rooms.size():
		for creature_name: String in rooms[i].creatures:
			if not creature_name.begins_with("Runner"):
				continue
			seen_runners += 1
			SaveGame.reset()
			SaveGame.path = SAVE
			_at_step(0)
			for k in i:
				SaveGame.set_flag("camp_cleared:" + ROOMS[k])
			var zone := _halt()
			await _ticks(2)
			var slip := _slip(zone)
			_run(slip, 2.2)
			assert_bool(slip.awake[i]).override_failure_message(creature_name).is_true()
			var runner := _camp(zone).get_node(creature_name) as RoadRunner
			var room := _room_rect(plan, String(rooms[i].room))
			var refuge := Rect2()
			for item: Dictionary in plan.floor_extra:
				if String(item.id) == "refuge_" + String(rooms[i].room):
					refuge = Rect2(item.rect[0] * PX, item.rect[1] * PX, item.rect[2] * PX, item.rect[3] * PX)
			assert_bool(refuge.has_area()).is_true()
			# the player in the refuge: inside its notice of the rail, so it comes off its run for him
			_player.global_position = refuge.get_center()
			assert_float(runner.distance_to_road(_player.global_position)).is_less(SliceEnemy.NOTICE)
			var ground := room.merge(refuge).grow(1.0)
			var darted := false
			for f in 360:
				await get_tree().physics_frame
				if not is_instance_valid(runner) or runner.dead:
					break
				darted = darted or runner.state != "leash"
				assert_bool(ground.has_point(runner.global_position)).override_failure_message("%s left its room at %s (%s)" % [creature_name, runner.global_position, runner.state]).is_true()
			assert_bool(darted).override_failure_message("%s never came off its run for a player in its notice" % creature_name).is_true()
			# nobody near: back on its rail within its give-up time, and it runs it end to end
			_player.global_position = zone.spawn_position("start")
			var back := -1
			for f in 600:
				await get_tree().physics_frame
				assert_bool(ground.has_point(runner.global_position)).override_failure_message("%s left its room at %s on its way back" % [creature_name, runner.global_position]).is_true()
				if runner.state == "leash" and absf(runner.global_position.y - runner.road[0].y) < 2.0 * PX:
					back = f
					break
			assert_int(back).override_failure_message("%s was not back on its rail after 10 s (%s at %s)" % [creature_name, runner.state, runner.global_position]).is_greater(-1)
			var xs: Array[float] = []
			for f in 300:
				await get_tree().physics_frame
				xs.append(runner.global_position.x)
				assert_float(absf(runner.global_position.y - runner.road[0].y)).override_failure_message("%s off its rail at %s" % [creature_name, runner.global_position]).is_less(4.0 * PX)
				assert_bool(room.has_point(runner.global_position)).is_true()
			assert_float(xs.max() - xs.min()).override_failure_message("%s did not run its rail" % creature_name).is_greater(40.0 * PX)
	assert_int(seen_runners).is_equal(4)

## A hit in one room alerts the camp mates within 100 px (enemies/slice_enemy.gd), and a dug-in mate behind the
## heap hears it though it is switched off. It must not wake already coming (the audit of 7 Dec, 3): every room
## wakes from idle, the runner onto its rail.
func test_a_hit_in_one_room_does_not_wake_the_next_room_already_coming() -> void:
	_at_step(0)
	var zone := _halt()
	await _ticks(2)
	var slip := _slip(zone)
	_run(slip, 2.2)
	var hit := _camp(zone).get_node("Rusher2") as SliceEnemy
	var next := _camp(zone).get_node("Runner3") as RoadRunner
	assert_float(hit.global_position.distance_to(next.global_position)).is_less(SliceEnemy.ALERT)
	var at := next.global_position
	_player.global_position = hit.global_position + Vector2(-60, 0)
	hit.set("target", _player)
	assert_bool(hit.take_hit(1, Vector2.RIGHT, 0.0)).is_true()
	# the alert reaches it, dug in as it is. If this ever stops being so this test proves nothing: say so
	assert_str(next.state).override_failure_message("the alert no longer reaches a dug-in camp mate: this test and the reset in MillraceSlip._wake have nothing to guard").is_equal("approach")
	# and it does nothing with it: switched off, where it stood, for as long as its room is dug in
	await _ticks(30)
	assert_int(next.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_vector(next.global_position).is_equal(at)
	# the mouth cleared, the cutting wakes: both of its boars from idle
	var states := {}
	slip.room_woke.connect(func(id: String) -> void:
		for c in slip.creatures(ROOMS.find(id)):
			states[String(c.name)] = str(c.get("state")))
	_free_room(slip, 0)
	_player.global_position = zone.spawn_position("start")
	_run(slip, 2.2)
	assert_dict(states).is_equal({"Runner3": "idle", "Runner4": "idle"})
	# and with nobody near both are on their runs, not coming for anyone
	await _ticks(20)
	for runner_name: String in ["Runner3", "Runner4"]:
		var runner := _camp(zone).get_node(runner_name) as RoadRunner
		assert_str(runner.state).override_failure_message(runner_name).is_equal("leash")
		assert_float(absf(runner.global_position.y - runner.road[0].y)).is_less(4.0 * PX)

## For the rest between a heap going and its room waking the room's boars stand in the open (the audit of
## 7 Dec, 4): each is solid, as a stone is, and cannot be hurt; nobody stands in one, and none wakes on top of
## the player.
func test_a_dug_in_boar_in_the_open_is_solid_and_cannot_be_reached_until_it_wakes() -> void:
	_at_step(0)
	var zone := _halt()
	await _ticks(2)
	var slip := _slip(zone)
	_run(slip, 2.2)
	_free_room(slip, 0)
	await _ticks(2)
	assert_bool((zone.get_node(HEAPS[0]) as Conditional).visible).is_false()
	assert_bool(slip.awake[1]).is_false()
	var space := zone.get_world_2d().direct_space_state
	var homes := {}
	for c in slip.creatures(1):
		homes[c] = c.global_position
		var body := slip.body_of(c)
		assert_object(body).override_failure_message("%s has no body while dug in" % c.name).is_not_null()
		assert_int(body.collision_layer).is_equal(1)
		assert_vector(body.global_position).is_equal(c.global_position)
		assert_float(_own_radius(body)).is_equal(_own_radius(c))
		# the creature itself is out of the physics; what is there is the wall's body
		assert_bool(PhysicsServer2D.body_get_space((c as CollisionObject2D).get_rid()).is_valid()).is_false()
		# the player cannot stand in it, nor anywhere his body would overlap it
		assert_bool(_stands(space, c.global_position)).override_failure_message("the player can stand in %s" % c.name).is_false()
		assert_bool(_stands(space, c.global_position + Vector2(-(PLAYER_R + MillraceSlip.BODY - 3.0), PLAYER_UP))).is_false()
		# an arrow's line to it, from the room before, ends on the wall's body: on layers 1 (walls) and 4 (creatures)
		var ray := PhysicsRayQueryParameters2D.create(c.global_position + Vector2(-150, 0), c.global_position, 1 | 4)
		var met := space.intersect_ray(ray)
		assert_object(met.get("collider")).override_failure_message("a shot at %s meets %s" % [c.name, met.get("collider")]).is_same(body)
	assert_int(homes.size()).is_equal(2)
	# the player right beside one as the room wakes: the body goes, and the boar is where it stood, not in him
	var first := slip.creatures(1)[0]
	_player.global_position = first.global_position + Vector2(-(PLAYER_R + MillraceSlip.BODY + 2.0), PLAYER_UP)
	assert_bool(_stands(space, _player.global_position)).is_true()
	_run(slip, 2.2)
	assert_bool(slip.awake[1]).is_true()
	for c: Node2D in homes:
		assert_object(slip.body_of(c)).is_null()
		assert_vector(c.global_position).is_equal(homes[c])
	assert_float(_player.global_position.distance_to(first.global_position)).is_greater_equal(PLAYER_R + MillraceSlip.BODY)
	await _ticks(2)
	assert_int(slip.get_children().filter(func(n: Node) -> bool: return n is StaticBody2D and not n.is_queued_for_deletion()).size()).is_equal(3)   # the head's three, still dug in

func test_the_rooms_one_after_another_each_takes_its_heap_away() -> void:
	_at_step(0)
	SaveGame.data.glint = 0
	var zone := _halt()
	await _ticks(2)
	var slip := _slip(zone)
	var told: Array = []
	var changed: Array = []
	slip.room_cleared.connect(func(id: String) -> void: told.append(id))
	var note := func(id: String) -> void: changed.append(id)
	Village.changed.connect(note)
	_run(slip, 2.2)
	for i in 3:
		assert_bool(slip.awake[i]).override_failure_message("room %d" % i).is_true()
		for j in range(i + 1, 3):
			assert_bool(slip.awake[j]).is_false()
		assert_bool((zone.get_node(HEAPS[i]) as Conditional).visible).is_true()
		var n := slip.creatures(i).size()
		var glint := int(SaveGame.data.glint)
		_free_room(slip, i)
		# cleared: its flag, told once, its heap gone (and no longer a solid), every creature paid once
		assert_bool(SaveGame.has_flag("camp_cleared:" + ROOMS[i])).is_true()
		assert_array(told).is_equal(ROOMS.slice(0, i + 1))
		assert_bool(changed.has("camp_cleared:" + ROOMS[i])).is_true()
		assert_bool((zone.get_node(HEAPS[i]) as Conditional).visible).is_false()
		assert_int((zone.get_node(HEAPS[i]) as Conditional).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
		assert_int(int(SaveGame.data.glint) - glint).is_equal(n * GlintCache.fight_glint("creature"))
		if i < 2:
			# the dust where the heap stood is the camps' own settling: finite
			var settle := slip.get_node_or_null("HeapSettle") as CampSettle
			assert_object(settle).is_not_null()
			assert_vector(settle.global_position).is_equal((slip.get_node(ROOMS[i]) as Node2D).global_position)
			settle.free()
			assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("slip")
			assert_bool(SaveGame.has_flag("camp_cleared:" + ZONE)).is_false()
			# the next room waits its rest, then wakes
			_run(slip, 1.5)
			assert_bool(slip.awake[i + 1]).is_false()
			_run(slip, 0.7)
	Village.changed.disconnect(note)
	# the last room cleared is the camp cleared: the quest's step, with way W3 open, and the slip gone. The
	# platform is next, and what pays for it lies where the slip was
	assert_bool(SaveGame.has_flag("camp_cleared:" + ZONE)).is_true()
	assert_bool(SaveGame.has_flag("way_open:W3")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("halt")
	assert_str(Quests.tracked_text()).is_equal("The Millrace landslip: Rebuild Valley Halt's platform")
	assert_bool(changed.has(FIND_FLAG)).is_true()
	assert_int(_find_caches().size()).is_equal(1)
	# seven creatures paid once each, and never again; the tin is not in the purse until it is picked up
	assert_int(int(SaveGame.data.glint)).is_equal(7 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("millrace_slip/Runner1", "creature")).is_equal(0)
	# the rails run clear to the east edge, where the line says what is true
	await _ticks(2)
	var line := zone.get_node("Actors/If_millrace_line") as Conditional
	assert_bool(line.visible).is_true()
	assert_str(" ".join(Dialogue.lines_for("millrace_line"))).contains("No train has come down it yet")
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, (line.get_node("MillraceLine") as Node2D).global_position, Interactable.REACH * 0.6)).is_true()

func test_going_down_in_the_game_itself_keeps_the_cleared_rooms_and_is_tried_again_from_the_halt() -> void:
	# the whole game scene, and the game's own answer to the player's `downed` (game.gd _on_downed): a cache of
	# Glint where he fell, full hearts, and the zone again from its start
	_at_step(0)
	SaveGame.set_flag("seen:opening")
	SaveGame.data.glint = 100
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var slip := _slip(zone)
	_run(slip, 2.2)
	_free_room(slip, 0)
	_run(slip, 2.2)
	assert_bool(slip.awake[1]).is_true()
	# hurt one of the second room's, then go down among them
	var hurt := slip.creatures(1)[0]
	hurt.set("target", _player)
	hurt.take_hit(1, Vector2.RIGHT, 0.0)
	var fell := zone.spawn_position("cut")
	_player.global_position = fell
	var glint := int(SaveGame.data.glint)
	_player.downed.emit()
	await _ticks(4)
	assert_object(Zones.current).is_not_same(zone)
	zone = Zones.current
	slip = _slip(zone)
	assert_str(String(SaveGame.data.zone)).is_equal(ZONE)
	assert_float(_player.global_position.distance_to(zone.spawn_position("start"))).is_less(6.0)
	assert_int(_player.hp).is_equal(_player.max_hp)
	# the cache lies where he fell, in the second room, which he can walk back to: nothing of it is lost
	var caches := GlintCache.in_zone(ZONE)
	assert_int(caches.size()).is_equal(1)
	assert_int(int(caches[0].glint)).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(glint - int(caches[0].glint))
	assert_float(Vector2(float(caches[0].x), float(caches[0].y)).distance_to(fell)).is_less(3.0)
	# no chore: the quest is where it was, the first room stays empty and its heap gone
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("slip")
	assert_int(slip.creatures(0).size()).is_equal(0)
	assert_bool((zone.get_node(HEAPS[0]) as Conditional).visible).is_false()
	# the second room is whole again and dug in for its rest, then wakes; the third waits behind its heap
	assert_int(slip.creatures(1).size()).is_equal(2)
	assert_bool(slip.awake[1]).is_false()
	for c in slip.creatures(1):
		assert_int(int(c.get("hp"))).is_equal(int(c.get("max_hp")))
		assert_int(c.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	_run(slip, 2.2)
	assert_bool(slip.awake[1]).is_true()
	assert_bool(slip.awake[2]).is_false()
	assert_bool((zone.get_node(HEAPS[1]) as Conditional).visible).is_true()
	# the creatures freed before pay nothing a second time
	assert_int(GlintCache.pay_once("millrace_slip/Runner1", "creature")).is_equal(0)

func test_no_clock_runs_while_a_talk_is_open() -> void:
	_at_step(0)
	var zone := _halt()
	await _ticks(2)
	var slip := _slip(zone)
	Dialogue.busy = true
	_run(slip, 6.0)
	assert_bool(slip.awake[0]).is_false()
	Dialogue.busy = false
	_run(slip, 2.2)
	assert_bool(slip.awake[0]).is_true()

# --- the end of act 1 --------------------------------------------------------------------------------
func test_moss_ends_the_quest_and_the_act_with_the_quests_own_rewards() -> void:
	Zones.table.erase("foothill_road")       # the original absent-road fallback, word for word
	_at_step(2)
	SaveGame.set_flag("seen:opening")
	SaveGame.data.glint = 10
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("Then the line to Cogsworth runs")
	assert_dict(Quests.due_card()).is_empty()
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(50)          # the quest's 40 and nothing else
	assert_bool(SaveGame.has_flag("act1_done")).is_true()
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(40)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["act1_done"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	# the card says the act is over and the line open, and that the journey is not built
	var card := Quests.due_card()
	assert_str(String(card.get("id", ""))).is_equal("act1_end")
	assert_str(String(card.subtitle)).is_equal("Here act 1 ends")
	assert_str(String(card.text)).contains("the line to Cogsworth is open")
	assert_str(String(card.text)).contains("The journey there is not built yet")
	# and so does the lead, which leaves the tracker neither blank nor promising
	assert_str(Quests.tracked_text()).is_equal("The line is open: Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")
	assert_str(" ".join(Dialogue.lines_for("moss"))).contains("A train to Cogsworth")
	assert_str(" ".join(Dialogue.lines_for("halt_board"))).contains("No train has come yet")
	# the halt after act 1: nothing in the cutting, every heap gone, both doors as they were
	var zone := _halt()
	await _ticks(2)
	assert_int(_camp(zone).get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion()).size()).is_equal(0)
	for heap: String in HEAPS:
		assert_bool((zone.get_node(heap) as Conditional).visible).is_false()
	assert_bool((zone.get_node("Doors/ToCrossroads") as Door).is_open()).is_true()

func test_the_built_road_uses_the_same_end_card_once_across_builds_and_reload() -> void:
	_at_step(2)
	for id: String in Quests.defs:
		if id.begins_with("a2_"):
			SaveGame.data.quests.erase(id)       # the actual first handoff, before any act 2 quest
	SaveGame.set_flag("seen:opening")
	assert_dict(Quests.due_card()).is_empty()
	Quests.notify("talk:moss")
	var card := Quests.due_card()
	assert_str(String(card.id)).is_equal("act1_end")
	assert_str(String(card.title)).is_equal("The line is open")
	assert_str(String(card.subtitle)).is_equal("Here act 1 ends")
	assert_int(int(card.seconds)).is_equal(14)
	assert_str(String(card.text)).is_equal(BUILT_CARD)
	assert_str(Quests.tracked_text()).is_equal("The line is open: " + BUILT_LEAD)
	assert_int(Quests.cards.filter(func(c: Dictionary) -> bool: return c.id == "act1_end" and Quests.check(c["if"])).size()).is_equal(1)
	Zones.table.erase("foothill_road")
	var fallback := Quests.due_card()
	assert_str(String(fallback.id)).is_equal("act1_end")
	assert_str(String(fallback.text)).is_equal("Valley Halt has a platform again and the Millrace cutting is clear, so the line to Cogsworth is open. The journey there is not built yet. The story goes on when it is.")
	assert_int(int(fallback.seconds)).is_equal(14)
	assert_int(Quests.cards.filter(func(c: Dictionary) -> bool: return c.id == "act1_end" and Quests.check(c["if"])).size()).is_equal(1)
	# A card seen without the road stays seen when the road is added, including after a reload.
	SaveGame.set_flag("seen:act1_end")
	assert_int(SaveGame.save()).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_bool(SaveGame.has_flag("seen:act1_end")).is_true()
	assert_dict(Quests.due_card()).is_empty()
	Zones.table["foothill_road"] = String(TestBuild.zones().foothill_road)
	assert_dict(Quests.due_card()).is_empty()
	assert_str(Quests.tracked_text()).is_equal("The last stop: " + BUILT_LEAD)
	for text: String in [BUILT_CARD, BUILT_LEAD]:
		assert_str(text.to_lower()).not_contains("train")
		assert_str(text.to_lower()).not_contains("not built")
		assert_str(text).not_contains("\u2014")
		assert_str(text).not_contains("\u2013")

## The original absent-road copy: the zone's dialogue, three beats, end card and leads. The built-road
## card and tracker have exact-copy assertions above.
func _lines_added() -> Array:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/millrace_slip.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for key: String in ["camp:millrace_slip_mouth", "camp:millrace_slip_cut", "camp:millrace_slip"]:
		var beat := Quests.beat(key)
		texts.append_array([String(beat.get("title", "")), String(beat.get("subtitle", ""))])
	for card: Dictionary in Quests.cards:
		if "zone_built:foothill_road" in card.get("if", {}).get("flags", []):
			continue                        # this inventory retains the original absent-road lines
		if String(card.id) == "act1_end":
			texts.append_array([String(card.title), String(card.subtitle), String(card.text)])
	for lead: Dictionary in Quests.leads:
		if "zone_built:foothill_road" in lead.get("if", {}).get("flags", []):
			continue
		if JSON.stringify(lead.get("if", {})).contains(QUEST):
			texts.append_array([String(lead.title), String(lead.text)])
	return texts

func test_the_words_added_have_no_dash_and_none_offers_the_journey_that_is_not_built() -> void:
	Zones.table.erase("foothill_road")
	var texts := _lines_added()
	assert_int(texts.size()).is_equal(24)        # 2 names and 7 lines, the 3 beats' 6, the card's 3, the 3 leads' 6
	# nothing a player could take for a train to catch: no time, day, fare or boarding in any line
	var offers := RegEx.create_from_string("(?i)\\b(tickets?|fares?|boards?\\s+the|boarding|departs?|departures?|leaves|leaving|arrives?|arrivals?|due|tomorrow|tonight|today|soon|mornings?|evenings?|noon|o'clock|every\\s+(day|hour|week)|daily|next\\s+train|first\\s+train|catch|ride|whistle|steam|passengers?|all\\s+aboard|platform\\s+\\d)\\b|\\d")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("\u2014")
		assert_str(text).not_contains("\u2013")
		var found := offers.search(text.replace("act 1", "the act").replace("Act 1", "The act"))     # the act's number is no time
		assert_str(found.get_string() if found != null else "").override_failure_message("'%s' offers the journey: '%s'" % [text, found.get_string() if found != null else ""]).is_empty()
		# a line that names a train or a timetable says in the same breath that there is none yet, or is about
		# Moss's talk before the work is done
		var low := text.to_lower()
		if low.contains("train"):
			assert_bool(low.contains("no train has come") or low.contains("talking about the train")).override_failure_message("'%s' names a train without saying none has come" % text).is_true()
		if low.contains("timetable"):
			assert_bool(low.contains("blank")).override_failure_message("'%s' names a timetable that is not blank" % text).is_true()
		# and Cogsworth is only ever a line that is open or a journey that is not built
		if low.contains("cogsworth"):
			assert_bool(low.contains("the line to cogsworth")).override_failure_message("'%s'" % text).is_true()
	# after the act, every line that is shown says the journey is not there: the card, the lead, the board, the line
	var card: Dictionary = Quests.cards.filter(func(c: Dictionary) -> bool: return String(c.id) == "act1_end")[0]
	assert_str(String(card.text)).contains("The journey there is not built yet")
	_at_step(2)
	_finish([QUEST])
	assert_str(String(Quests.lead().text)).contains("the journey there is not built yet")
	assert_str(" ".join(Dialogue.lines_for("halt_board"))).contains("No train has come yet")
	assert_str(" ".join(Dialogue.lines_for("millrace_line"))).contains("No train has come down it yet")

func test_the_whole_quest_on_the_scene_from_moss_to_moss() -> void:
	_after_the_wolf_moon()
	SaveGame.set_flag("seen:opening")
	SaveGame.data.glint = 60
	Quests.notify("talk:moss")
	var zone := _halt("crossroads")
	await _ticks(2)
	var slip := _slip(zone)
	# the other order: the platform first, from a purse that has it, then the cutting
	assert_bool(Village.restore("halt")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("slip")
	for i in 3:
		_run(slip, 2.2)
		_free_room(slip, i)
	# the platform's step was done before it was asked for: straight to Moss
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("moss")
	Quests.notify("talk:moss")
	assert_str(Quests.state(QUEST)).is_equal("done")
	# 60 paid, seven creatures' Glint and the quest's 40 in the purse, the tin's 45 on the ground: nothing else
	assert_int(int(SaveGame.data.glint)).is_equal(60 - 60 + 7 * GlintCache.fight_glint("creature") + 40)
	assert_int(GlintCache.collect(_find_caches()[0])).is_equal(45)
	assert_array(SaveGame.data.caches).is_empty()
	assert_bool(SaveGame.has_flag("act1_done")).is_true()

func test_in_the_game_itself_the_cards_show_and_the_file_is_saved() -> void:
	# the whole game scene (game.gd, the HUD), not only the zone: what the player has on screen and on disk
	_at_step(0)
	SaveGame.set_flag("seen:opening")
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, "start")).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var slip := _slip(zone)
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	# dug in means out of the physics too, as a Conditional leaves what it hides
	for c in slip.creatures(1):
		assert_bool(PhysicsServer2D.body_get_space((c as CollisionObject2D).get_rid()).is_valid()).override_failure_message(String(c.name)).is_false()
	_run(slip, 2.2)
	await _ticks(2)
	for c in slip.creatures(0):
		assert_bool(PhysicsServer2D.body_get_space((c as CollisionObject2D).get_rid()).is_valid()).is_true()
	_free_room(slip, 0)
	# the room's card, and the room is in the file
	assert_str(String(game.hud.shown_text().banner)).is_equal("The first heap slides")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:" + ROOMS[0])).is_true()
	_run(slip, 2.2)
	_free_room(slip, 1)
	assert_str(String(game.hud.shown_text().banner)).is_equal("The cutting opens")
	_run(slip, 2.2)
	_free_room(slip, 2)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	# the camp's own card (game.gd), the step, and the file
	assert_str(String(game.hud.shown_text().banner)).is_equal("The landslip is clear")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Rebuild Valley Halt's platform")
	on_disk = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:" + ZONE)).is_true()
	assert_bool(on_disk.flags.has("way_open:W3")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(1)
	# the platform, then Moss's talk: the end-of-act card on the HUD, once
	SaveGame.data.glint = 60
	assert_bool(Village.restore("halt")).is_true()
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Tell Moss the line to Cogsworth is open")
	Quests.notify("talk:moss")
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().banner)).is_equal("The line is open")
	assert_str(String(game.hud.shown_text().banner_text)).is_equal(BUILT_CARD)
	assert_bool(SaveGame.has_flag("seen:act1_end")).is_true()
	assert_dict(Quests.due_card()).is_empty()
	Zones.table.erase("foothill_road")
	assert_dict(Quests.due_card()).is_empty()       # the built card cannot show the fallback again
