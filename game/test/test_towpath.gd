extends GdUnitTestSuite
## The Towpath, act 2's sixth strand (docs/vision/regions/towpath.md; game/data/plans/towpath.json,
## tools/gen_towpath.py): in the test build only, under its tag; the scene is what its plan writes; Cogsworth's east
## gate opens only once the tinkerer has started The Narrows signal, in a build with the Towpath, and the doors meet;
## the place is closed, every way in it leads somewhere, the Cog and the Narrows are low; the tipple yard is Codex's
## creatures in the outline's roles, at homes they can stand on, out of notice of the quay, the towpath, the lookout
## and the bridge and beyond a leash from Clack, and it wakes at the stair's top; The Narrows signal plays from the
## tinkerer to Clack's rocket with its own rewards, and Clack joins (folk:clack, mover:journeyman,
## region_free:cogsworth) and stays at his post; switching the test build off leaves every shipped zone as it was; the
## leads hand on from The fenced seam's; every word added has no dash and claims no sound.

const SAVE := "user://test_towpath_save.json"
const QUEST := "a2_the_narrows_signal"
const SEAM := "a2_the_fenced_seam"
const ZONE := "towpath"
const TOWN := "cogsworth"
const CAMP := "Actors/GorgeHeadCamp"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const SEAM_LEAD := "Cogsworth's great shard is home in the lantern, half of it cut away by the Company and sent west. The Narrows and the diggers are next, and they are not built yet"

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

## The Deep Seam done, as routes/deep_seam.txt leaves it: every quest before this strand done, with the flags act
## 1's end and act 2's strands so far set and the camps they freed.
func _after_seam() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return id != QUEST))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"seen:opening", "seen:act1_end", "act1_done", "line_open:cogsworth", "met_company_buyer", "foundry_free",
			"visited:foothill_road", "visited:cogsworth", "visited:deep_seam", "camp_cleared:coal_forest",
			"camp_cleared:runaway_shunter", "camp_cleared:eel_pond", "camp_cleared:spoil_loop",
			"camp_cleared:deep_seam_rooms", "camp_cleared:foreman_engine", "deep_seam_gate_open", "deep_seam_cage_up",
			"shard_taken:cogsworth", "company_cut_shard", "shard_home:cogsworth", "foreman_engine_freed"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The Narrows signal at its step `step` (0 camp, 1 signal_post, 2 clack), with the flags its steps leave.
func _at_step(step: int) -> void:
	_after_seam()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 1:
		SaveGame.set_flag("camp_cleared:gorge_head")

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _creatures(zone: Zone) -> Array:
	var node := zone.get_node_or_null(CAMP) as Camp
	if node == null:
		return []
	return node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead"))

## Frees every creature of the yard with hits that count.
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

# --- in the test build only ------------------------------------------------------------------------
func test_the_towpath_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/towpath/towpath.tscn")
	assert_bool(Quests.has_flag("zone_built:towpath")).is_true()
	_at_step(0)
	var zone := _go(ZONE)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:towpath")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_towpath.py", "res://tools/gen_cogsworth.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing of this strand stands in a shipped zone: the Towpath, Clack's post and the east gate are in zones of the
## test build. So no shipped scene names them, and with the test zones out of the table the quest never starts,
## whoever is talked to, and the tracker does not send the player to the Narrows.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["zone_built:towpath", "zones/towpath", QUEST, "gorge_head", "signal_post", "ToTowpath", "folk:clack"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:tinkerer", "talk:clack", "talk:signal_post", "camp:gorge_head", "enter:towpath"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("towpath")
	assert_str(String(Quests.lead().get("text", ""))).not_contains("Clack")

func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_towpath() -> void:
	_at_step(1)
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# what was freed stays so: offered again, the yard stays cleared and the post is next
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("signal_post")
	assert_bool(SaveGame.has_flag("camp_cleared:gorge_head")).is_true()

# --- the way there -----------------------------------------------------------------------------------
## Cogsworth's east gate, past the stair at Workshop Street's east end, is shut (its leaf a solid, drawn with its
## bars) until the tinkerer starts The Narrows signal, and its door opens only then and only in a build with the
## Towpath. Workshop Street still ends at the stair; the gate's room is out of the spoil loop's notice. The doors
## meet, every arrival 20 px clear of every door, and each is walked to.
func test_the_east_gate_opens_with_the_quest_and_the_doors_meet() -> void:
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	var town := _go(TOWN, "square")
	await _ticks(2)
	var plan := _plan(TOWN)
	var door := town.get_node("Doors/ToTowpath") as Door
	var leaf := town.get_node("Props/If_east_gate") as Conditional
	var leaf_pic := town.get_node("Ground/If_east_gate_shut") as Conditional
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(TOWN)
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"started": [QUEST], "flags": ["zone_built:towpath"]})
	assert_bool(door.is_open()).is_false()
	assert_bool(leaf.visible).is_true()
	assert_bool(leaf_pic.visible).is_true()
	assert_str(leaf.only_if).is_equal(leaf_pic.only_if)
	# shut, the leaf keeps the player off the door
	var shut_seen := _reach(town, town.spawn_position("start"))
	assert_bool(_reached(shut_seen, door.global_position, 12.0)).is_false()
	assert_str(_said("east_gate")).contains("barred since the storm")
	# the tinkerer's talk starts the quest: the gate opens
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_bool(door.is_open()).is_true()
	assert_bool(leaf.visible).is_false()
	assert_bool(leaf_pic.visible).is_false()
	assert_str(_said("east_gate")).contains("stands open")
	# shut in a build without the Towpath
	Zones.table.erase(ZONE)
	assert_bool(door.is_open()).is_false()
	assert_bool((town.get_node("Actors/If_east_gate") as Conditional).shown()).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	await _ticks(2)
	# the street still ends at the stair; the gate is a room of its own past it, at the box's east edge, and out of
	# the loop's notice; its leaf and posts lie in it and on the walls either side
	var street := _room(plan, "street")
	var gate := _room(plan, "east_gate")
	assert_float(street.end.x).is_equal(_room(plan, "stair").end.x)
	assert_float(gate.position.x).is_equal(street.end.x)
	assert_float(gate.position.y).is_equal(street.position.y)
	assert_float(gate.size.y).is_equal(street.size.y)
	assert_float(gate.end.x).is_equal(float(plan.box[2]) * PX)
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	var rect := Rect2(door.position - shape.size / 2.0, shape.size)
	assert_bool(gate.grow(0.5).encloses(rect)).is_true()
	assert_float(rect.end.x).is_equal(gate.end.x)
	assert_bool(gate.encloses(_rect(plan.east_gate.leaf))).is_true()
	for c: SliceEnemy in town.get_node("Actors/SpoilLoopCamp").get_children().filter(func(n: Node) -> bool: return n is SliceEnemy):
		assert_float(c.global_position.distance_to(_nearest(gate, c.global_position))).override_failure_message("%s notices the gate" % c.name).is_greater(SliceEnemy.NOTICE)
		assert_float(c.global_position.distance_to(town.spawn_position(ZONE))).is_greater(SliceEnemy.NOTICE)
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
	var again := Zones.current.get_node("Doors/ToTowpath") as Door
	assert_bool(Zones.go_to(again.target_zone, again.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position(TOWN))

# --- the place ---------------------------------------------------------------------------------------
## Closed and on the grid: every room, Clack (on the quay, then at his post), every thing and the door are walked
## to; the yard is reached only up the stair, the lookout only along the towpath (walls between them).
func test_the_place_is_closed_and_every_way_leads_somewhere() -> void:
	_at_step(0)
	var plan := _plan()
	var zone := _go(ZONE)
	for c in _creatures(zone):
		(c as Node).queue_free()                # the place itself, not its creatures' bodies
	await _ticks(2)
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	for at_step: int in [0, 1]:
		if at_step == 1:
			SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
			SaveGame.set_flag("camp_cleared:gorge_head")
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
			assert_bool(on_floor).override_failure_message("walked into a wall or the water at %s" % (at / PX)).is_true()
		var talks := 0
		for node: Node in zone.get_node("Actors").find_children("*", "Interactable", true, false):
			if (node as Node2D).is_visible_in_tree():
				talks += 1
				assert_bool(_reached(seen, (node as Node2D).global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
		# the post, the bridge and one Clack
		assert_int(talks).is_equal(3)
		assert_bool(_reached(seen, (zone.get_node("Doors/ToCogsworth") as Node2D).global_position, 12.0)).is_true()
	# Clack on the quay, then at his post on the lookout; the stair joins the towpath to the yard, 40 px wide
	assert_bool(_room(plan, "quay").has_point((zone.get_node("Actors/If_clack_quay/ClackQuay") as Node2D).global_position)).is_true()
	assert_bool(_room(plan, "lookout").has_point((zone.get_node("Actors/If_clack_post/ClackPost") as Node2D).global_position)).is_true()
	assert_bool(_room(plan, "lookout").has_point((zone.get_node("Actors/SignalPost") as Node2D).global_position)).is_true()
	var stair := _room(plan, "stair")
	assert_bool(stair.grow(1.0).intersects(_room(plan, "towpath"))).is_true()
	assert_bool(stair.grow(1.0).intersects(_room(plan, "tipple_yard"))).is_true()
	assert_float(stair.size.x).is_greater_equal(34.0 * PX)
	assert_bool(_room(plan, "lookout").grow(1.0).intersects(_room(plan, "tipple_yard"))).is_false()
	assert_bool(_room(plan, "quay").grow(1.0).intersects(_room(plan, "towpath"))).is_true()
	assert_bool(_room(plan, "bridge").grow(1.0).intersects(_room(plan, "towpath"))).is_true()
	var door := zone.get_node("Doors/ToCogsworth") as Node2D
	assert_bool(_room(plan, "gate").has_point(door.global_position)).is_true()
	assert_bool(_room(plan, "gate").grow(1.0).intersects(_room(plan, "quay"))).is_true()
	# the gate opens 48 px between its two posts, as on Cogsworth's side, the posts on the wall either side of it
	var gate := _room(plan, "gate")
	assert_float(gate.size.y).is_equal(_room(_plan(TOWN), "east_gate").size.y)
	var posts: Array = plan.town_wall.posts
	assert_float(_rect(posts[0]).end.y).is_equal(gate.position.y)
	assert_float(_rect(posts[1]).position.y).is_equal(gate.end.y)

## The Cog and the Narrows stop feet and let shots over (tools/gen_physics.py: low, as water); the hills are full
## walls, and so are the tipple and the signal post's foot; the blocks are low.
func test_the_water_is_low_and_the_hills_a_wall() -> void:
	_at_step(0)
	var zone := _go(ZONE)
	var low := 0
	var walls := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Water"):
			low += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Hill"):
			walls += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(low).is_greater(1)
	assert_int(walls).is_greater(0)
	for body: Node in zone.get_node("Props").get_children():
		if body is StaticBody2D:
			var full := ["TippleBody", "SignalPostBody"].has(String(body.name))
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(String(body.name)).is_equal(1 if full else 1 | 16)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	for at: Vector2 in [Vector2(200, 250), Vector2(430, 100), Vector2(48, 276), Vector2(412, 250)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no low water at %s" % at).is_false()
	for at: Vector2 in [Vector2(100, 100), Vector2(300, 160), Vector2(16, 250), Vector2(200, 276)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()
	# no water meets the zone's west border (world-rules 9.1): the Cog turns away south at the town wall's corner
	var plan := _plan()
	for r: Array in plan.low.rects:
		assert_float(float(r[0])).override_failure_message("water at the west border: %s" % [r]).is_greater(0.0)
	# the Cog's last fall is as wide as the Cog, at its east end, on the gorge's side (world-rules 7.2)
	var cog: Array = plan.low.rects[0]
	var fall: Array = plan.fall.rect
	assert_int(int(fall[1])).is_equal(int(cog[1]))
	assert_int(int(fall[3])).is_equal(int(cog[3]))
	assert_int(int(fall[0]) + int(fall[2])).is_equal(int(cog[0]) + int(cog[2]))
	assert_int(int(fall[0]) + int(fall[2])).is_equal(int(plan.low.rects[2][0]))

## Everything that stands up out of the ground is drawn in Actors at its foot line, so it y-sorts with the people;
## Props holds only solids, and nothing in it is drawn. The tipple stands in the Cog, taller than a storey, its chute
## ending over the barge on the Cog's calm water; the lookout is railed over the drop and the fall; the foot bridge is
## railed and its near span ends on a pier. The rocket stands on the rail until Clack has fired it.
func test_every_standing_picture_sorts_with_the_people_and_props_draws_nothing() -> void:
	_at_step(1)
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
	var plan := _plan()
	var want: Array = ["Pic_SignalPost", "Pic_Tipple"]
	for b: Dictionary in plan.blocks:
		want.append("Pic_" + "".join(Array(String(b.id).split("_")).map(func(w: String) -> String: return w.capitalize())))
	want.sort()
	assert_array(names).is_equal(want)
	assert_array(zone.get_node("Props").find_children("*", "Polygon2D", true, false)).is_empty()
	# the tipple: its legs' solid in the Cog, its deck 32 px or more above its foot, the chute's end over the barge,
	# and the barge on the Cog west of the fall, not in the Narrows
	var cog := _rect(plan.low.rects[0])
	var tp: Dictionary = plan.tipple
	assert_bool(cog.encloses(_rect(tp.foot))).is_true()
	var tipple := _box(actors.get_node("Pic_Tipple"))
	assert_float(_rect(tp.foot).end.y - tipple.position.y).is_greater_equal(32.0 * PX)
	var barge := _rect(tp.barge)
	assert_bool(cog.encloses(barge)).is_true()
	assert_float(barge.end.x).is_less_equal(float(plan.fall.rect[0]) * PX)
	assert_bool(barge.grow(0.5).has_point(Vector2(float(tp.chute_to[0]), float(tp.chute_to[1])) * PX)).is_true()
	assert_float(tipple.end.y).is_equal(float(tp.chute_to[1]) * PX)
	# the lookout's rails along its east edge on the gorge and its south edge over the fall, 9 px high
	var lookout := _room(plan, "lookout")
	var rails := {}
	for b: Dictionary in plan.blocks:
		if String(b.id).begins_with("rail_"):
			rails[String(b.id)] = b
			assert_int(int(b.height)).is_equal(9)
	assert_float(_rect(rails.rail_lookout_east.rect).end.x).is_equal(lookout.end.x)
	assert_float(_rect(rails.rail_lookout_east.rect).size.y).is_equal(lookout.size.y)
	assert_float(_rect(rails.rail_lookout_south.rect).end.y).is_equal(lookout.end.y)
	# the foot bridge railed both sides, its near span ending on its pier
	var bridge := _room(plan, "bridge")
	assert_float(_rect(rails.rail_bridge_west.rect).position.x).is_equal(bridge.position.x)
	assert_float(_rect(rails.rail_bridge_east.rect).end.x).is_equal(bridge.end.x)
	assert_float(_rect(plan.bridge.pier).position.y).is_equal(bridge.end.y)
	var rocket := zone.get_node("Actors/Pic_SignalPost/If_rocket") as Conditional
	assert_bool(rocket.visible).is_true()
	SaveGame.set_flag("folk:clack")
	rocket.refresh()
	assert_bool(rocket.visible).is_false()

# --- the yard ----------------------------------------------------------------------------------------
## The tipple yard is the region plan's camp gorge_head: Codex's creatures in its roles (two shooters, a rusher and
## the elite on the rim), each at a home it can stand on in the yard. Every home is out of notice of every point of
## the quay, the towpath, the lookout and the bridge, and of every arrival, and beyond a leash from Clack on the quay;
## the stair's top wakes it.
func test_the_yard_is_codexs_and_wakes_only_at_the_stairs_top() -> void:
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
	var node := zone.get_node(CAMP) as Camp
	assert_str(node.camp_id).is_equal("gorge_head")
	assert_array(Camp.rooms_of("gorge_head")).is_empty()
	var yard := _room(plan, "tipple_yard")
	var below: Array[Rect2] = [_room(plan, "gate"), _room(plan, "quay"), _room(plan, "towpath"), _room(plan, "lookout"), _room(plan, "bridge")]
	# the stair below its top 8 px
	var stair_low := _room(plan, "stair")
	stair_low.position.y += 8.0 * PX
	stair_low.size.y -= 8.0 * PX
	below.append(stair_low)
	var clack := (zone.get_node("Actors/If_clack_quay/ClackQuay") as Node2D).global_position
	var roles := []
	for c: SliceEnemy in _creatures(zone):
		roles.append(c.role)
		assert_object(c.get_script()).is_same(slice_script)
		if c.role != "elite":
			assert_int(c.max_hp).is_equal(base_hp)
		var own := _own_radius(c)
		assert_float(own).is_greater(0.0)
		assert_bool(yard.grow(-own).has_point(c.global_position)).override_failure_message("%s stands off the yard" % c.name).is_true()
		assert_bool(_fits(space, c.global_position, own + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		for r in below:
			assert_float(c.global_position.distance_to(_nearest(r, c.global_position))).override_failure_message("%s notices %s" % [c.name, r]).is_greater(SliceEnemy.NOTICE)
		for sp: Node in zone.get_node("Spawns").get_children():
			if String(sp.name) != "yard":
				assert_float(c.global_position.distance_to((sp as Node2D).position)).override_failure_message("%s notices the arrival %s" % [c.name, sp.name]).is_greater(SliceEnemy.NOTICE)
		assert_float(c.global_position.distance_to(clack)).override_failure_message("%s's leash reaches Clack" % c.name).is_greater(SliceEnemy.LEASH)
	assert_array(roles).is_equal(["shooter", "shooter", "rusher", "elite"])
	# the elite on the rim: the nearest of them to the Narrows
	var rim := float(plan.low.rects[2][0]) * PX
	var elite: SliceEnemy = _creatures(zone).filter(func(c: SliceEnemy) -> bool: return c.role == "elite")[0]
	for c: SliceEnemy in _creatures(zone):
		assert_float(rim - elite.global_position.x).is_less_equal(rim - c.global_position.x)
	# the elite stands clearly out of the lookout's notice, through the wall
	assert_float(elite.global_position.distance_to(_nearest(_room(plan, "lookout"), elite.global_position))).is_greater(110.0 * PX)
	# the stair's top does wake it
	var stair := _room(plan, "stair")
	var woken := false
	for c: SliceEnemy in _creatures(zone):
		if c.global_position.distance_to(_nearest(Rect2(stair.position, Vector2(stair.size.x, 0.0)), c.global_position)) < SliceEnemy.NOTICE:
			woken = true
	assert_bool(woken).is_true()

# --- the quest ---------------------------------------------------------------------------------------
## The tinkerer offers it once The fenced seam is done, in a build with the Towpath, and not before.
func test_the_tinkerer_offers_it_only_after_the_seam() -> void:
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	assert_dict(Quests.defs[QUEST].start["if"]).is_equal({"done": [SEAM], "flags": ["zone_built:towpath"]})
	SaveGame.data.quests[SEAM] = {"state": "active", "step": 6}
	assert_str(_said("tinkerer")).not_contains("Clack was by")
	assert_bool(Quests.notify("talk:tinkerer")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# the seam ends at the lantern in Crossroads, not at him: his next talk is the offer
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(SEAM)).is_equal("done")
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(_said("tinkerer")).contains("Clack was by")
	Zones.table.erase(ZONE)
	assert_bool(Quests.notify("talk:tinkerer")).is_false()
	assert_str(_said("tinkerer")).not_contains("Clack was by")
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_bool(Quests.notify("talk:tinkerer")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("active")

func test_the_narrows_signal_from_the_tinkerer_to_clacks_rocket_with_its_own_rewards() -> void:
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	SaveGame.data.glint = 0
	var town := _go(TOWN, "square")
	await _ticks(2)
	var tinkerer := town.get_node("Actors/Tinkerer") as Interactable
	assert_bool(tinkerer.wants_talk()).is_true()
	assert_str(_said("tinkerer")).contains("I've unbarred the east gate")
	tinkerer.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("camp")
	assert_str(Quests.tracked_text()).is_equal("The Narrows signal: Free the tipple yard above the Narrows, out of the east gate and up the towpath")
	assert_bool(tinkerer.wants_talk()).is_false()
	assert_str(_said("tinkerer")).contains("Clack's waiting on the quay")
	# out of the gate: Clack on the quay, not at his post, the rocket on its rail
	var zone := _go(ZONE, TOWN)
	await _ticks(2)
	var quay := zone.get_node("Actors/If_clack_quay") as Conditional
	var post := zone.get_node("Actors/If_clack_post") as Conditional
	assert_bool(quay.visible).is_true()
	assert_bool(post.visible).is_false()
	assert_str(_said("clack")).contains("Clear the yard and I'll meet you at the lookout")
	# he has met the player in his foundry's pattern shop: no stranger's greeting
	assert_str(_said("clack")).starts_with("You again.")
	assert_bool((zone.get_node("Actors/If_clack_quay/ClackQuay") as Interactable).wants_talk()).is_false()
	assert_bool(Quests.notify("talk:clack")).is_false()
	assert_bool(Quests.notify("talk:signal_post")).is_false()
	assert_str(_said("signal_post")).contains("watching it")
	# the yard freed: Clack at his post, the post next
	_free(zone)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:gorge_head")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("signal_post")
	assert_int(int(SaveGame.data.glint)).is_equal(4 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("gorge_head/Elite4", "creature")).is_equal(0)
	assert_bool(quay.visible).is_false()
	assert_bool(post.visible).is_true()
	assert_str(String(Quests.beat("camp:gorge_head").get("title", ""))).is_equal("The tipple yard is quiet")
	var signal_post := zone.get_node("Actors/SignalPost") as Interactable
	var clack := zone.get_node("Actors/If_clack_post/ClackPost") as Interactable
	assert_bool(signal_post.wants_talk()).is_true()
	assert_bool(clack.wants_talk()).is_false()
	assert_str(_said("clack")).contains("Have a look at the rail")
	assert_bool(Quests.notify("talk:clack")).is_false()
	signal_post.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("clack")
	assert_bool(clack.wants_talk()).is_true()
	assert_str(_said("clack")).contains("That's the first since the storm")
	assert_str(_said("signal_post")).contains("Clack is waiting to fire")
	# Clack fires his rocket and joins: 40 Glint, folk:clack, mover:journeyman and region_free:cogsworth
	var glint := int(SaveGame.data.glint)
	var flags_before: Dictionary = (SaveGame.data.flags as Dictionary).duplicate()
	clack.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(40)
	assert_int(int(Quests.defs[QUEST].rewards.glint)).is_equal(40)
	assert_array(Quests.defs[QUEST].rewards.flags).is_equal(["folk:clack", "mover:journeyman", "region_free:cogsworth"])
	assert_int((Quests.defs[QUEST].rewards as Dictionary).size()).is_equal(2)
	for f: String in ["folk:clack", "mover:journeyman", "region_free:cogsworth"]:
		assert_bool(SaveGame.has_flag(f)).override_failure_message(f).is_true()
	assert_int((SaveGame.data.flags as Dictionary).size() - flags_before.size()).is_equal(3)
	# the rocket is off its rail; Clack stays at his post and says he will follow: nothing on screen is promised
	# that is not there
	await _ticks(1)
	assert_bool((zone.get_node("Actors/Pic_SignalPost/If_rocket") as Conditional).visible).is_false()
	assert_bool(post.visible).is_true()
	assert_bool(clack.is_visible_in_tree()).is_true()
	assert_str(_said("clack")).contains("follow you down to Crossroads")
	assert_str(_said("signal_post")).contains("black from the rocket")
	assert_str(_said("tinkerer")).contains("journeyman's packing")
	# the words are words: Clack and the post sell nothing, and a talk at the post or the bridge moves nothing
	assert_dict(Gear.offer("clack")).is_empty()
	assert_bool(Quests.notify("talk:signal_post")).is_false()
	assert_bool(Quests.notify("talk:cog_foot")).is_false()
	assert_bool(Quests.notify("talk:east_gate")).is_false()

## Going down in the yard costs Glint, never progress: the game's own rule. A yard partly freed and left comes
## back whole; a yard freed stays freed, and Clack stays at his post on a later visit.
func test_a_yard_freed_stays_freed_and_clack_stays_at_his_post() -> void:
	_at_step(0)
	var zone := _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(4)
	_free(zone)
	await _ticks(2)
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_bool((zone.get_node("Actors/If_clack_post") as Conditional).visible).is_true()
	_finish([QUEST])
	for f: String in Quests.defs[QUEST].rewards.flags:
		SaveGame.set_flag(f)
	zone = _go(ZONE)
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_clack_post") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/If_clack_quay") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/Pic_SignalPost/If_rocket") as Conditional).visible).is_false()

## The buried bell can still be running when The Narrows signal is offered, while it runs and after it: its hand-in
## at the tinkerer says the bell's own words in every one of those states, and the same talk ends it (the audit of
## 8da52612, 1).
func test_the_bells_hand_in_is_heard_whatever_the_narrows_signals_state() -> void:
	const BELL := "a2_the_buried_bell"
	for state: String in ["none", "active", "done"]:
		_after_seam()
		SaveGame.data.quests.erase(QUEST)
		if state == "active":
			SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
		elif state == "done":
			_finish([QUEST])
			for f: String in Quests.defs[QUEST].rewards.flags:
				SaveGame.set_flag(f)
		SaveGame.data.quests[BELL] = {"state": "active", "step": 1}
		SaveGame.data.glint = 0
		assert_str(_said("tinkerer")).override_failure_message(state).contains("it's back in the belfry")
		match state:
			"none":
				assert_str(_said("tinkerer")).contains("I've unbarred the east gate")
			"active":
				assert_str(_said("tinkerer")).contains("is that rocket up yet")
			"done":
				assert_str(_said("tinkerer")).contains("journeyman's packing")
		Quests.notify("talk:tinkerer")
		assert_str(Quests.state(BELL)).override_failure_message(state).is_equal("done")
		assert_int(int(SaveGame.data.glint)).is_equal(15)
		# the offer and the bell share the talk: the quest starts at it, and after it the tinkerer says his own lines
		assert_str(Quests.state(QUEST)).is_equal("active" if state != "done" else "done")
		assert_str(_said("tinkerer")).not_contains("belfry")
		SaveGame.reset()

## And before the bell is found (its step `bell`), the tinkerer's hint where it fell is heard in every state of The
## Narrows signal, beside that quest's own words; the talk moves neither the bell nor (once started) the quest.
func test_the_bells_hint_is_heard_whatever_the_narrows_signals_state() -> void:
	const BELL := "a2_the_buried_bell"
	for state: String in ["none", "active", "done"]:
		_after_seam()
		SaveGame.data.quests.erase(QUEST)
		if state == "active":
			SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
		elif state == "done":
			_finish([QUEST])
			for f: String in Quests.defs[QUEST].rewards.flags:
				SaveGame.set_flag(f)
		SaveGame.data.quests[BELL] = {"state": "active", "step": 0}
		assert_str(_said("tinkerer")).override_failure_message(state).contains("Ask the burner where it came down")
		match state:
			"none":
				assert_str(_said("tinkerer")).contains("I've unbarred the east gate")
			"active":
				assert_str(_said("tinkerer")).contains("Is that rocket up yet")
			"done":
				assert_str(_said("tinkerer")).contains("journeyman's packing")
		Quests.notify("talk:tinkerer")
		assert_str(Quests.current_step(BELL).get("id", "")).override_failure_message(state).is_equal("bell")
		assert_str(Quests.state(QUEST)).is_equal("active" if state != "done" else "done")
		SaveGame.reset()

## The rocket sends the journeyman on his way. He stands on the halt road only after the diggers are held.
func test_the_tinkerer_knows_when_his_journeyman_has_arrived() -> void:
	_after_seam()
	_finish([QUEST])
	SaveGame.data.quests.erase("a2_the_workshop")
	SaveGame.data.quests.erase("a2_the_desert_line")
	for f: String in Quests.defs[QUEST].rewards.flags:
		SaveGame.set_flag(f)
	assert_str(_said("tinkerer")).contains("journeyman's packing")
	SaveGame.set_flag("diggers_held")
	assert_str(_said("tinkerer")).contains("halt road")
	assert_str(_said("tinkerer")).not_contains("packing")
	assert_str(_said("tinkerer")).not_contains("second door")
	SaveGame.data.village.restored["workshop"] = 1
	_finish(["a2_the_workshop"])
	SaveGame.set_flag("workshop_open")
	assert_str(_said("tinkerer")).contains("second door")
	assert_str(_said("tinkerer")).not_contains("packing")
	assert_str(_said("tinkerer")).not_contains("follow you down")
	SaveGame.set_flag("mover:journeyman", false)
	assert_str(_said("tinkerer")).contains("journeyman's packing")
	SaveGame.set_flag("mover:journeyman")
	Zones.table.erase("millrace_slip")
	assert_str(_said("tinkerer")).contains("journeyman's packing")

func test_the_journeymans_arrival_keeps_the_bell_hint_and_hand_in() -> void:
	const BELL := "a2_the_buried_bell"
	_after_seam()
	_finish([QUEST])
	for f: String in Quests.defs[QUEST].rewards.flags:
		SaveGame.set_flag(f)
	SaveGame.set_flag("diggers_held")
	SaveGame.set_flag("workshop_open")
	SaveGame.data.quests[BELL] = {"state": "active", "step": 0}
	assert_str(_said("tinkerer")).contains("Ask the burner where it came down")
	assert_str(_said("tinkerer")).contains("Crossroads")
	assert_str(_said("tinkerer")).not_contains("packing")
	SaveGame.data.quests[BELL].step = 1
	assert_str(_said("tinkerer")).contains("it's back in the belfry")
	assert_str(_said("tinkerer")).contains("Crossroads")
	assert_str(_said("tinkerer")).not_contains("packing")
	SaveGame.data.glint = 0
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(BELL)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(15)
	assert_str(_said("tinkerer")).contains("second door")
	assert_str(_said("tinkerer")).not_contains("belfry")

## The foundry's Clack stands in his pattern shop only until The Narrows signal starts: from then on he waits on the
## Towpath, so he is in one place at a time and a talk in the shop can never answer this quest's step talk:clack.
func test_the_foundrys_clack_leaves_his_shop_once_the_narrows_signal_starts() -> void:
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	var foundry := _go("foundry", "start")
	await _ticks(2)
	var shop := foundry.get_node("Actors/If_clack") as Conditional
	assert_dict(JSON.parse_string(shop.only_if)).is_equal({"not_started": [QUEST]})
	assert_bool(shop.visible).is_true()
	assert_str((foundry.get_node("Actors/If_clack/Clack") as Interactable).speaker_id).is_equal("clack")
	Quests.notify("talk:tinkerer")
	assert_str(Quests.state(QUEST)).is_equal("active")
	assert_bool(shop.visible).is_false()
	assert_bool((foundry.get_node("Actors/If_clack/Clack") as Interactable).is_visible_in_tree()).is_false()
	# on later visits too, at every step and once he has joined
	for step: int in [0, 1, 2, 3]:
		if step == 3:
			_finish([QUEST])
		else:
			SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
		foundry = _go("foundry", "start")
		await _ticks(2)
		assert_bool((foundry.get_node("Actors/If_clack") as Conditional).visible).override_failure_message(str(step)).is_false()
	# the one Clack this quest's last step can be talked to is on the Towpath
	var counted := 0
	for zone_id: String in ["foundry", ZONE]:
		SaveGame.data.quests[QUEST] = {"state": "active", "step": 2}
		var z := _go(zone_id, "start")
		await _ticks(2)
		for it: Node in z.find_children("*", "Interactable", true, false):
			if (it as Interactable).speaker_id == "clack" and (it as Node2D).is_visible_in_tree():
				counted += 1
				assert_str(zone_id).is_equal(ZONE)
	assert_int(counted).is_equal(1)

# --- the leads ---------------------------------------------------------------------------------------
## The Deep Seam's last lead gives way to the Narrows in a build with the Towpath, keeping its words at the head
## (routes/deep_seam.txt holds them); then the quest, and after it a lead that promises nothing. A fixture with every
## quest done and no flags still shows act 1's end.
func test_the_leads_hand_on_from_the_seam() -> void:
	_after_seam()
	SaveGame.data.quests.erase(QUEST)
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + SEAM_LEAD + ", all but the towpath out to the Narrows lookout. The tinkerer on Workshop Street has news of Clack")
	Zones.table.erase(ZONE)
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: " + SEAM_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:tinkerer")
	assert_str(Quests.tracked_text()).starts_with("The Narrows signal: ")
	_finish([QUEST])
	for f: String in Quests.defs[QUEST].rewards.flags:
		SaveGame.set_flag(f)
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: Clack has joined, and the tinkerer's journeyman is packing for Crossroads. The diggers and the workshop are next, and they are not built yet")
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
	"screech", "chime", "chimes", "knock", "knocks", "clatter", "clatters", "whine", "whines", "fizz", "fizzes",
	"whoosh", "crack", "cracks", "pop", "pops", "caw", "caws", "shriek", "shrieks"]

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/towpath.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	var beat := Quests.beat("camp:gorge_head")
	texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains("zone_built:towpath") or cond.contains("folk:clack"):
			texts.append_array([String(lead.title), String(lead.text)])
	texts.append_array([String(Quests.defs[QUEST].title), String(Quests.defs[QUEST].summary)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	# the file's 5 names and 47 lines (the tinkerer's 29, Clack's 10, the post's 4, the bridge's 1, the gate's 3), the
	# beat's 2, the 2 leads' 4, the quest's title, summary and 3 steps, and Clack's two stand-in names; and the 10 of
	# the diggers' 5 leads that name the Towpath or Clack in their conditions (docs/vision/regions/diggers.md), held to
	# the same rules
	assert_int(texts.size()).is_equal(75)
	var words := RegEx.create_from_string("[a-z]+")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")
		# nothing claims a sound the game does not play (the region page: the Towpath has no sound of its own)
		for m: RegExMatch in words.search_all(text.to_lower()):
			assert_bool(SOUNDS.has(m.get_string())).override_failure_message("\"%s\" claims a sound" % text).is_false()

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
	assert_str(String(game.hud.shown_text().banner)).is_equal("The tipple yard is quiet")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Check Clack's signal post on the Narrows lookout")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("camp_cleared:gorge_head")).is_true()
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(1)
	assert_bool((zone.get_node("Actors/If_clack_post") as Conditional).visible).is_true()
