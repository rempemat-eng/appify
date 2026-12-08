extends GdUnitTestSuite
## Driftwood's quay and its lighthouse (docs/vision/regions/driftwood.md; game/data/plans/driftwood.json,
## tools/gen_driftwood.py): in the test build only, under its tag; the scene is what its plan writes; Velvet
## waits at the east end of Crossroads' harbour road from Home again on and offers The dark lighthouse only
## with Driftwood in the build; the harbour road's door is shut until the quest has started, and the doors meet;
## the place is closed, every way in it leads somewhere and the lighthouse stands on its rock; the cottages and
## the lighthouse sort with the people at their feet, and nothing in Props is drawn over walked ground; the quay's five
## creatures are Codex's, each at a home it can stand on; the quest plays from Velvet to Velvet with its own
## rewards, and the lit lamp shows; the lead to Velvet takes nothing from any other lead; every word added has
## no dash.

const SAVE := "user://test_driftwood_save.json"
const QUEST := "a1_the_dark_lighthouse"
const ZONE := "driftwood"
const CAMP := "driftwood_quay"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const LAMPS := ["Actors/If_lamp_before/LampBefore", "Actors/If_lamp_ready/LampReady", "Actors/If_lamp_after/LampAfter"]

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
	Raids.reload()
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

const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]

## The end of the slice: Home again and The torn roof done, the first night won (the test build's Crossroads
## as routes/col_path.txt finds it).
func _after_the_slice() -> void:
	_finish(SLICE + ["a1_the_torn_roof"])
	SaveGame.set_flag("shard_home:woodland")
	SaveGame.set_flag("first_night_won")
	SaveGame.set_flag("seen:opening")

## The quest at its step `step` (0 quay, 1 gulls, 2 lamp, 3 velvet), with the flags its steps set.
func _at_step(step: int) -> void:
	_after_the_slice()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 2:
		SaveGame.set_flag("camp_cleared:" + CAMP)
	if step >= 3:
		SaveGame.set_flag("lighthouse_lit")

func _driftwood(spawn := "start") -> Zone:
	assert_bool(Zones.go_to(ZONE, spawn)).is_true()
	return Zones.current

func _camp(zone: Zone) -> Camp:
	return zone.get_node("Actors/DriftwoodQuayCamp") as Camp

func _creatures(zone: Zone) -> Array:
	return _camp(zone).get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of the quay with hits that count.
func _free_quay(zone: Zone) -> void:
	for c in _creatures(zone):
		c.set_physics_process(false)
		c.set("target", _player)
		_player.global_position = c.global_position + Vector2(-60, 0)     # in its reach: a shot from far off glances
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()

func _plan() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/driftwood.json"))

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
func test_driftwood_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/driftwood/driftwood.tscn")
	assert_bool(Quests.has_flag("zone_built:driftwood")).is_true()
	_at_step(1)
	var zone := _driftwood()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:driftwood")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_driftwood.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

# --- Velvet and the quest's start --------------------------------------------------------------------
func test_velvet_waits_in_crossroads_from_home_again_and_offers_the_quest_only_with_driftwood_built() -> void:
	_finish(SLICE.slice(0, 4))
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var town: Zone = Zones.current
	await _ticks(2)
	var holder := town.get_node("Actors/If_velvet") as Conditional
	var velvet := town.get_node("Actors/If_velvet/Velvet") as Interactable
	assert_str(velvet.speaker_id).is_equal("velvet")
	assert_dict(JSON.parse_string(holder.only_if)).is_equal({"flags": ["zone_built:driftwood"], "done": ["home_again"], "not_past": [QUEST, "quay"]})
	# before Home again she is not there, and talking to her name starts nothing
	assert_bool(holder.visible).is_false()
	assert_bool(Quests.notify("talk:velvet")).is_false()
	_finish(["home_again"])
	holder.refresh()
	assert_bool(holder.visible).is_true()
	assert_bool(velvet.wants_talk()).is_true()
	# where the harbour road leaves town: beside the road at its east end, off it, and walked to from the square
	var road_y := 312.0 * PX
	assert_float(velvet.global_position.x).is_greater(560.0 * PX)
	assert_float(velvet.global_position.y).is_greater(road_y + 16.0 * PX - 0.1)
	var seen := _reach(town, town.spawn_position("square"))
	assert_bool(_reached(seen, velvet.global_position, Interactable.REACH * 0.8)).is_true()
	# drawn from the cast, as Moss and Morel are: she waits for Driftwood, yet is no unfinished art, so
	# Crossroads keeps the plain tag (Matt, 8 Dec 2026: "Fix the tag rule")
	assert_str(String(velvet.get_node("Body").get("character"))).is_equal("velvet")
	assert_bool(TestBuild.shows_piece(town)).is_false()
	assert_str(TestBuild.tag(town)).is_equal(TestBuild.TAG)
	# in a build without Driftwood she is not in town at all, and talking to her name starts nothing
	var path := String(Zones.table[ZONE])
	Zones.table.erase(ZONE)
	holder.refresh()
	assert_bool(holder.visible).is_false()
	assert_bool(Quests.notify("talk:velvet")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# with it: she is back, her offer, and the quest starts at her talk
	Zones.table[ZONE] = path
	holder.refresh()
	assert_bool(holder.visible).is_true()
	assert_str(" ".join(Dialogue.lines_for("velvet"))).contains("Help me light it again")
	velvet.interact()
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_str(Quests.tracked_text()).is_equal("The dark lighthouse: Go down to Driftwood")
	assert_str(" ".join(Dialogue.lines_for("velvet"))).contains("Driftwood's down the harbour road")
	# she stays in town until she has gone down with the player
	assert_bool(holder.visible).is_true()
	assert_array(Quests.defs[QUEST].start["if"].flags).is_equal(["zone_built:driftwood"])

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_driftwood() -> void:
	_at_step(2)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was freed stays so: offered again, the quay's step is already done
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:velvet")
	Quests.notify("enter:driftwood")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("lamp")

# --- the way in --------------------------------------------------------------------------------------
func test_the_harbour_roads_door_is_shut_until_the_quest_starts_and_the_doors_meet() -> void:
	_after_the_slice()
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var town: Zone = Zones.current
	await _ticks(2)
	var door := town.get_node("Doors/ToDriftwood") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal("crossroads")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:driftwood"], "started": [QUEST]})
	assert_bool(door.is_open()).is_false()
	Quests.notify("talk:velvet")
	assert_bool(door.is_open()).is_true()
	_finish([QUEST])
	assert_bool(door.is_open()).is_true()
	# at the harbour road's east end, on the road, against the zone's east edge
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	assert_float(door.global_position.x + shape.size.x / 2.0).is_equal(640.0 * PX)
	assert_float(door.global_position.y).is_equal(312.0 * PX)
	# the door can be walked to from the square, and so can where Driftwood's door back puts the player
	var seen := _reach(town, town.spawn_position("square"))
	assert_bool(_reached(seen, door.global_position, 30.0)).is_true()
	assert_bool(_reached(seen, town.spawn_position("driftwood"), 12.0)).is_true()
	# an open door is no unfinished art
	assert_bool(TestBuild.shows_piece(town)).is_false()
	# shut in a build without Driftwood, whatever the save says
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# every arrival stands 20 px clear of every door of its zone, and the doors carry the player there and back
	var zone := _driftwood("crossroads")
	await _ticks(2)
	var back := zone.get_node("Doors/ToCrossroads") as Door
	assert_str(back.target_zone).is_equal("crossroads")
	assert_str(back.target_spawn).is_equal("driftwood")
	assert_str(back.only_if).is_equal("")
	var town_scene: Zone = auto_free((load("res://zones/crossroads/crossroads.tscn") as PackedScene).instantiate())
	for pair: Array in [[zone, "crossroads"], [zone, "start"], [town_scene, "driftwood"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var s := ((d as Node).get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
			var rect := Rect2((d as Node2D).position - s.size / 2.0, s.size).grow(20.0 * PX - 0.01)
			assert_bool(rect.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("driftwood"))
	var again := Zones.current.get_node("Doors/ToDriftwood") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("crossroads"))

# --- the place ---------------------------------------------------------------------------------------
## art-faults.md row 10 (the old harbour): the lighthouse stood in the sea, the jetties ended in open water, the
## quay was a trapezoid and the sea ended at a straight line. Here every floor is a rectangle on the grid, the
## tower stands on its rock and the rock on the shore (joined to the quay), the jetty ends at its ladder with the
## boat at its foot, the road runs straight from its door to the quay steps, and the sea is drawn past the edges.
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _driftwood()
	for c in _creatures(zone):
		(c as Node).queue_free()                # the place itself, not its creatures' bodies (gone by the ticks below)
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
		assert_bool(on_floor).override_failure_message("walked into the sea or the cliff at %s" % at).is_true()
	# the tower on its rock, its door facing the quay, and the rock on the shore: it meets the quay
	var rock := _room(plan, "rock")
	var tower := _rect(plan.lighthouse.rect)
	assert_bool(rock.encloses(tower)).is_true()
	assert_bool(rock.intersects(_room(plan, "quay").grow(1.0))).is_true()
	var apron := Rect2(tower.position.x, tower.end.y, tower.size.x, rock.end.y - tower.end.y)
	assert_float(apron.size.y).is_greater(30.0 * PX)       # rock to stand on before the door
	for lamp: String in LAMPS:
		assert_bool(_reached(seen, (zone.get_node(lamp) as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(lamp).is_true()
	# the jetty ends at its ladder, and the boat lies at its foot, in the water
	var jetty := _room(plan, "jetty")
	var ladder := zone.get_node("Actors/JettyLadder") as Node2D
	assert_float(jetty.end.y - ladder.global_position.y).is_less(10.0 * PX)
	assert_bool(_reached(seen, ladder.global_position, Interactable.REACH * 0.6)).is_true()
	var boat := _rect(plan.boat.rect)
	assert_float(absf(boat.position.x - jetty.end.x)).is_less(4.0 * PX)
	assert_bool(boat.position.y < jetty.end.y and boat.end.y > jetty.end.y - 16.0 * PX).is_true()
	for r in floors:
		assert_bool(r.intersects(boat)).override_failure_message("the boat lies on the floor").is_false()
	# the road runs straight from the door to the steps, and each cottage's path from its door to the road
	var road := _rect(plan.road.rect)
	var door := zone.get_node("Doors/ToCrossroads") as Node2D
	assert_bool(road.has_point(door.global_position)).is_true()
	assert_float(road.end.y).is_equal(_room(plan, "steps").position.y)
	assert_float(road.position.x).is_equal(_room(plan, "steps").position.x)
	for b: Dictionary in plan.buildings:
		var at := Vector2(float(b.door[0]), float(b.door[1]) + 8.0) * PX
		var path_found := false
		for p: Dictionary in plan.paths:
			var r := _rect(p.rect)
			if r.grow(1.0).has_point(at) and r.grow(1.0).intersects(road):
				path_found = true
		assert_bool(path_found).override_failure_message("%s has no path to the road" % b.id).is_true()
		assert_bool(_reached(seen, at, 9.0)).override_failure_message("%s's door cannot be walked to" % b.id).is_true()

## Everything that stands up out of the ground (the keeper's cottage, the net loft, the lighthouse) is drawn in
## Actors at its foot line, so it y-sorts with the people and a walker north of it is drawn behind it (before, all
## three were drawn in Props, under the people, and the player was drawn over each where he walked behind it).
## Their parts ride in them: doors, windows, roofs, the tower's bands, gallery and cap, and the lamp room in both
## its states. Props keeps the solids and the still beam, light lying across the bay that people walk through;
## nothing else in it is drawn over ground the player can walk to.
func test_every_standing_picture_sorts_at_its_foot_and_nothing_in_props_is_drawn_over_walked_ground() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _driftwood()
	for c in _creatures(zone):
		(c as Node).queue_free()                # the place itself, not its creatures' bodies (gone by the ticks below)
	await _ticks(2)
	var actors := zone.get_node("Actors") as Node2D
	assert_bool(actors.y_sort_enabled).is_true()
	# the player sorts in the same y-sort, by his feet, on the same z
	assert_object(_player.get_parent()).is_same(actors)
	assert_int(_player.z_index).is_equal(0)
	var seen := _reach(zone, zone.spawn_position("start"))
	var walked: Array[Vector2] = []
	for k: Vector2i in seen:
		walked.append(Vector2(k) * STEP)
	var names: Array = []
	for n: Node in actors.get_children():
		if not String(n.name).begins_with("Pic_"):
			continue
		names.append(String(n.name))
		var pic := n as Node2D
		var box := _box(pic)
		assert_float(box.size.y).override_failure_message(String(n.name)).is_greater(0.0)
		# it sorts by its foot: the bottom of its picture
		assert_float(absf(box.end.y - pic.position.y)).override_failure_message("%s sorts at %s, its foot is %s" % [n.name, pic.position.y, box.end.y]).is_less(0.01)
		assert_int(pic.z_index).override_failure_message(String(n.name)).is_equal(0)
		# walked ground lies in its picture north of its foot (where the player was drawn over it), and a walker
		# there sorts behind it
		var behind := 0
		for at: Vector2 in walked:
			if box.has_point(at) and at.y < pic.position.y:
				behind += 1
		assert_int(behind).override_failure_message("no walked ground behind %s" % n.name).is_greater(0)
	names.sort()
	assert_array(names).is_equal(["Pic_KeepersCottage", "Pic_Lighthouse", "Pic_NetLoft"])
	# each foot is its solid's south edge, and the solid stays in Props
	for b: Dictionary in plan.buildings:
		var name := String(b.id).to_pascal_case()
		assert_float((actors.get_node("Pic_" + name) as Node2D).position.y).is_equal(_rect(b.rect).end.y)
		# drawn as tall as the plan says, its wall rising from its solid's south edge
		assert_float(_box(actors.get_node("Pic_%s/%s" % [name, name])).size.y).is_equal((float(b.get("height", 26)) + float(b.rect[3])) * PX)
		assert_object(zone.get_node_or_null("Props/%sBody" % name)).override_failure_message(name).is_not_null()
		for part: String in ["", "Roof", "Door", "Window0", "Window1"]:
			assert_object(actors.get_node_or_null("Pic_%s/%s%s" % [name, name, part])).override_failure_message(name + part).is_not_null()
	var tower := actors.get_node("Pic_Lighthouse") as Node2D
	assert_float(tower.position.y).is_equal(_rect(plan.lighthouse.rect).end.y)
	assert_float(_box(tower.get_node("Tower")).size.y).is_equal((float(plan.lighthouse.height) + float(plan.lighthouse.rect[3])) * PX)
	assert_object(zone.get_node_or_null("Props/TowerBody")).is_not_null()
	for part: String in ["Tower", "TowerBand0", "TowerBand1", "TowerDoor", "Gallery", "If_lamp_dark/LampRoom", "If_lamp_lit/LampRoom", "Cap"]:
		assert_object(tower.get_node_or_null(part)).override_failure_message(part).is_not_null()
	# the lamp room keeps its conditions, and the zone's lamp states in Props (which routes/driftwood.txt reads)
	# have the same ones, so they show as it does; the dark one holds nothing
	for state: String in ["If_lamp_dark", "If_lamp_lit"]:
		var own := tower.get_node(state) as Conditional
		var zone_state := zone.get_node("Props/" + state) as Conditional
		assert_str(zone_state.only_if).is_equal(own.only_if)
		assert_bool(zone_state.visible).override_failure_message(state).is_equal(own.visible)
	assert_dict(JSON.parse_string((tower.get_node("If_lamp_lit") as Conditional).only_if)).is_equal({"flags": ["lighthouse_lit"]})
	assert_dict(JSON.parse_string((tower.get_node("If_lamp_dark") as Conditional).only_if)).is_equal({"not_flags": ["lighthouse_lit"]})
	assert_bool((tower.get_node("If_lamp_dark") as Conditional).visible).is_true()
	assert_int(zone.get_node("Props/If_lamp_dark").get_child_count()).is_equal(0)
	# Props: solids, and of pictures only the beam, which lies on the bay under the people
	var drawn: Array = []
	for poly: Node in zone.get_node("Props").find_children("*", "Polygon2D", true, false):
		drawn.append(String(zone.get_path_to(poly)))
		if poly.name == "Beam":
			continue
		var b := _box(poly)
		for at: Vector2 in walked:
			assert_bool(b.has_point(at)).override_failure_message("%s is drawn over walked ground at %s" % [poly.name, at / PX]).is_false()
	assert_array(drawn).is_equal(["Props/If_lamp_lit/Beam"])
	for body: Node in zone.get_node("Props").get_children():
		assert_bool(body is StaticBody2D or body is Conditional).override_failure_message(String(body.name)).is_true()

## The sea stops feet and lets shots over (tools/gen_physics.py: water is low terrain), so the jetty's shooter
## and the player shoot across the cove; the quay face, the cove's rock and the headland are full walls.
func test_the_sea_is_low_and_the_cliffs_are_walls() -> void:
	_at_step(1)
	var zone := _driftwood()
	var water := 0
	var cliffs := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Water"):
			water += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Cliff"):
			cliffs += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(water).is_greater(0)
	assert_int(cliffs).is_greater(0)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 16
	for at: Vector2 in [Vector2(160, 270), Vector2(300, 300), Vector2(436, 200)]:
		q.position = at * PX
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no low water at %s" % at).is_false()
	for at: Vector2 in [Vector2(200, 160), Vector2(8, 200), Vector2(400, 100)]:
		q.position = at * PX
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()
		q.collision_mask = 16

func test_the_quays_creatures_are_codexs_and_each_home_is_ground_it_can_stand_on() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _driftwood()
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var seen := _reach(zone, zone.spawn_position("start"))
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	var roles := []
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	var creatures := _creatures(zone)
	assert_int(creatures.size()).is_equal(5)
	assert_str(_camp(zone).camp_id).is_equal(CAMP)
	assert_array(Camp.rooms_of(CAMP)).is_empty()          # one camp, no rooms
	for c: SliceEnemy in creatures:
		roles.append(c.role)
		# no number is new: every one is a plain SliceEnemy of its role, with that role's strength
		assert_object(c.get_script()).is_same(slice_script)
		if c.role == "rusher" or c.role == "shooter":
			assert_int(c.max_hp).is_equal(base_hp)
		var own := 0.0
		for shape in c.get_children():
			if shape is CollisionShape2D and (shape as CollisionShape2D).shape is CircleShape2D:
				own = ((shape as CollisionShape2D).shape as CircleShape2D).radius
		assert_float(own).is_greater(0.0)
		var inside := false
		for r in floors:
			if r.grow(-own).has_point(c.global_position):
				inside = true
		assert_bool(inside).override_failure_message("%s stands off the floor" % c.name).is_true()
		assert_bool(_fits(space, c.global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		# where a downed player gets up, and where he arrives, are out of every creature's notice
		for sp: String in ["start", "crossroads"]:
			assert_float(c.global_position.distance_to(zone.spawn_position(sp))).is_greater(SliceEnemy.NOTICE)
	roles.sort()
	assert_array(roles).is_equal(["rusher", "rusher", "rusher", "shield", "shooter"])
	# two groups along the quay, out of each other's alert of a hit: the west pair with the jetty's shooter, then
	# the east pair at the rock's foot, met one after the other
	var at := {}
	for c: SliceEnemy in creatures:
		at[String(c.name)] = c.global_position
	for west: String in ["Rusher1", "Rusher2", "Shooter3"]:
		for east: String in ["Rusher4", "Shield5"]:
			assert_float((at[west] as Vector2).distance_to(at[east])).override_failure_message("%s and %s" % [west, east]).is_greater(SliceEnemy.ALERT)

# --- the quest ---------------------------------------------------------------------------------------
func test_the_quest_from_velvet_to_velvet_with_its_own_rewards() -> void:
	_after_the_slice()
	SaveGame.data.glint = 0
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	await _ticks(2)
	(Zones.current.get_node("Actors/If_velvet/Velvet") as Interactable).interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("quay")
	# down the harbour road: the step quay is done on arrival, and Velvet has come down too
	var zone := _driftwood("crossroads")
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("gulls")
	assert_str(Quests.tracked_text()).is_equal("The dark lighthouse: Free the shardstruck on Driftwood's quay")
	var keeper := zone.get_node("Actors/If_velvet") as Conditional
	assert_bool(keeper.visible).is_true()
	assert_str(" ".join(Dialogue.lines_for("velvet"))).contains("The lighthouse is on the rock at the far end")
	# before the quay is freed the lamp is only looked at, dark, and lights nothing
	var lamp_before := zone.get_node(LAMPS[0]) as Interactable
	assert_bool((zone.get_node("Actors/If_lamp_before") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/If_lamp_ready") as Conditional).visible).is_false()
	assert_str(lamp_before.verb).is_equal("Look")
	assert_bool(lamp_before.wants_talk()).is_false()
	lamp_before.interact()
	assert_bool(SaveGame.has_flag("lighthouse_lit")).is_false()
	assert_bool((zone.get_node("Props/If_lamp_dark") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Props/If_lamp_lit") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/Pic_Lighthouse/If_lamp_dark") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/Pic_Lighthouse/If_lamp_lit") as Conditional).visible).is_false()
	# the quay freed: its flag, the step, its beat, and each creature's Glint once
	var changed: Array = []
	var note := func(id: String) -> void: changed.append(id)
	Village.changed.connect(note)
	_free_quay(zone)
	Village.changed.disconnect(note)
	assert_bool(SaveGame.has_flag("camp_cleared:" + CAMP)).is_true()
	assert_bool(changed.has("camp_cleared:" + CAMP)).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("lamp")
	assert_int(int(SaveGame.data.glint)).is_equal(5 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once(CAMP + "/Rusher1", "creature")).is_equal(0)
	var beat := Quests.beat("camp:" + CAMP)
	assert_str(String(beat.get("title", ""))).is_equal("The quay is clear")
	assert_str(" ".join(Dialogue.lines_for("velvet"))).contains("The lamp only wants a light")
	# the lamp: now it is lit, at its prompt, with the brazier's verb and the "!"
	await _ticks(1)
	var ready := zone.get_node(LAMPS[1]) as Interactable
	assert_bool((zone.get_node("Actors/If_lamp_ready") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/If_lamp_before") as Conditional).visible).is_false()
	assert_str(ready.verb).is_equal("Light")
	assert_bool(ready.wants_talk()).is_true()
	assert_str(" ".join(Dialogue.lines_for("lighthouse_lamp"))).contains("You trim the wick and light the lamp")
	ready.interact()
	assert_bool(SaveGame.has_flag("lighthouse_lit")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("velvet")
	# the lit lighthouse shows: the lamp room lit and its beam over the bay, the dark one gone
	assert_bool((zone.get_node("Props/If_lamp_dark") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Props/If_lamp_lit") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/Pic_Lighthouse/If_lamp_dark") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/Pic_Lighthouse/If_lamp_lit") as Conditional).visible).is_true()
	var beam := zone.get_node("Props/If_lamp_lit/Beam") as Polygon2D
	assert_bool(Geometry2D.triangulate_polygon(beam.polygon).is_empty()).override_failure_message("the beam does not draw").is_false()
	assert_str((zone.get_node(LAMPS[2]) as Interactable).verb).is_equal("Look")
	assert_str(" ".join(Dialogue.lines_for("lighthouse_lamp"))).contains("throwing its beam across the bay")
	# Velvet, at the head of the steps: 30 Glint and she joins
	var glint := int(SaveGame.data.glint)
	assert_bool((zone.get_node("Actors/If_velvet/Velvet") as Interactable).wants_talk()).is_true()
	(zone.get_node("Actors/If_velvet/Velvet") as Interactable).interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)
	assert_bool(SaveGame.has_flag("folk:velvet")).is_true()
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(30)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["folk:velvet"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	# afterwards she stays by her light; in town she is gone, and the door stays open
	assert_bool(keeper.visible).is_true()
	assert_str(" ".join(Dialogue.lines_for("velvet"))).contains("The light's burning")
	assert_bool(Zones.go_to("crossroads", "driftwood")).is_true()
	await _ticks(2)
	assert_bool((Zones.current.get_node("Actors/If_velvet") as Conditional).visible).is_false()
	assert_bool((Zones.current.get_node("Doors/ToDriftwood") as Door).is_open()).is_true()
	# and the quay is empty from then on: a cleared camp stays cleared
	zone = _driftwood("crossroads")
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Props/If_lamp_lit") as Conditional).visible).is_true()

func test_the_quay_freed_before_the_quest_reaches_it_counts() -> void:
	_at_step(0)
	SaveGame.set_flag("camp_cleared:" + CAMP)
	Quests.notify("enter:driftwood")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("lamp")

# --- the lead ----------------------------------------------------------------------------------------
func test_the_lead_names_velvet_when_nothing_else_has_a_word_and_takes_nothing_from_any_other_lead() -> void:
	# the lead is the last entry, so it can hide no other
	var last: Dictionary = Quests.leads[Quests.leads.size() - 1]
	assert_str(String(last.text)).contains("Velvet is waiting where the harbour road leaves Crossroads")
	assert_dict(last["if"]).is_equal({"done": ["home_again"], "not_started": [QUEST], "flags": ["zone_built:driftwood"]})
	# a state where it shows: the Brackens strand done before the Frostline's ring, no quest under way
	_after_the_slice()
	_finish(["a1_bread_for_the_bothy", "a1_the_choked_well", "a1_the_scattered_flock", "a1_the_cut_rope", "a1_the_road_west"])
	SaveGame.set_flag("shard_home:brackens")
	SaveGame.data.tracked = ""
	assert_str(Quests.tracked_text()).is_equal("The harbour road: Velvet is waiting where the harbour road leaves Crossroads. Her lighthouse at Driftwood is dark")
	# not in a build without Driftwood, and not once the quest has started
	Zones.table.erase(ZONE)
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Velvet")
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	SaveGame.data.quests[QUEST] = {"state": "done", "step": 4}
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Velvet")
	# the leads the routes read stand where they stood, with the lighthouse never started: the loaf, the
	# circle, the wolf moon, the landslip and act 1's end
	Raids.add_test_raids()
	SaveGame.reset()
	_after_the_slice()
	assert_str(String(Quests.lead().text)).contains("Moss has a loaf")
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id.begins_with("a1_") and not [QUEST, "a1_the_circle_wakes", "a1_the_wolf_moon", "a1_the_landslip"].has(id)))
	for region: String in ["frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).contains("Look at the lantern on the square")
	_finish(["a1_the_circle_wakes"])
	assert_str(String(Quests.lead().text)).contains("Hale wants a word on the square")
	_finish(["a1_the_wolf_moon"])
	assert_str(String(Quests.lead().text)).contains("Moss at the stall is talking about the train")
	_finish(["a1_the_landslip"])
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

# --- the words ---------------------------------------------------------------------------------------
func test_the_words_added_have_no_dash() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/driftwood.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	var beat := Quests.beat("camp:" + CAMP)
	texts.append_array([String(beat.title), String(beat.subtitle)])
	var last: Dictionary = Quests.leads[Quests.leads.size() - 1]
	texts.append_array([String(last.title), String(last.text)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	assert_int(texts.size()).is_equal(17)       # the file's 3 names and 6 lines, the beat's 2, the lead's 2, the quest's 4 steps
	for text: String in texts:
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
	_free_quay(zone)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The quay is clear")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Light the lighthouse lamp")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:" + CAMP)).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(2)
	# a talk at the lamp lights it, and Velvet's ends the quest (as the talks report them: the game's dialogue
	# box waits for a key): the file has both, and the lit lamp room shows
	Quests.notify("talk:lighthouse_lamp")
	await _ticks(2)
	assert_bool((zone.get_node("Props/If_lamp_lit") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/Pic_Lighthouse/If_lamp_lit") as Conditional).visible).is_true()
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Tell Velvet her light is burning")
	Quests.notify("talk:velvet")
	await get_tree().create_timer(0.4).timeout
	on_disk = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("lighthouse_lit")).is_true()
	assert_bool(on_disk.flags.has("folk:velvet")).is_true()
	assert_str(String(on_disk.quests[QUEST].state)).is_equal("done")
