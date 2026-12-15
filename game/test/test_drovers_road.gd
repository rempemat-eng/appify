extends GdUnitTestSuite
## The Drover's Road, act 3's second strand (docs/vision/regions/drovers-road.md; docs/story/act3.md, build order 2;
## game/data/plans/drovers_road.json, tools/gen_drovers_road.py): in the test build only, under its tag; the scenes
## are what their plans write; the drovers' gate on the Rift's far pier is shut until The broken span is done and
## then, in a build with the zone, open with the door in it, its Look true in every state, and the doors meet; the
## place is closed and every way leads somewhere; the pool is low, the scrub a wall, everything tall stands where
## nobody walks; it is the one zone under the sun, with its shade drawn where it counts and never further apart on
## the road than a walker covers in the glare's 8 s; the glare stops the roll's charges coming back there and
## nowhere else, and the HUD's sun shows it; the camps are Codex's creatures in the outline's roles; The dry road
## plays from the water-seller on the east bank to the water-seller at Palm Spring in its order with its own
## rewards, cannot be skipped or stuck, and is shelved without the zone; there is one water-seller, in one place;
## nothing said before is hidden; the leads hand on; every word added has no dash and claims no sound.

const SAVE := "user://test_drovers_road_save.json"
const QUEST := "a3_the_dry_road"
const SPAN := "a3_the_broken_span"
const ZONE := "drovers_road"
const RIFT := "rift_crossing"
const RUNNER := "Actors/DustRunnerCamp"
const WRECK := "Actors/WagonWreckCamp"
const SELLER_EAST := "Actors/WaterSeller"
const SELLER_SPRING := "Actors/If_water_seller_spring/WaterSellerSpring"
const PX := 3.0
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const CREATURE_R := 12.0
const STEP := 6.0
const VIEW := Vector2(960, 540)
const RIFT_LEAD := "Drover's bridge is clear and the Rift is crossed. The dry road west to Palm Spring is next, and it is not built yet"
const MY_LEAD := "Drover's bridge is clear and the Rift is crossed. The water-seller at the bridge's east end knows the dry road west to Palm Spring"
const AFTER_LEAD := "The dry road is clear. Ask the water-seller at Palm Spring about the grove beyond the hurdle"
const STEPS := ["enter", "wind_pump", "dust_runner", "wagon_wreck", "water_seller_spring"]
const EVENTS := ["enter:drovers_road", "talk:wind_pump", "camp:dust_runner", "camp:wagon_wreck", "talk:water_seller_spring"]
const TRACKER := [
	"The dry road: Cross Drover's bridge and go through the drovers' gate on to the dry road",
	"The dry road: Look at the wind pump by the road, from its shade",
	"The dry road: Free the dust runner on the road",
	"The dry road: Free the wagon wreck under the mesa",
	"The dry road: Meet the water-seller at Palm Spring's dry pool"]
const GATE_OPEN := {"flags": ["rift_crossed", "zone_built:drovers_road"]}
## She has crossed: the one condition both plans ask (no flag of its own; the audit of #602, F2).
const CROSSED := {"past": [QUEST, "wagon_wreck"]}
## Gone from the Rift's east bank: crossed, in a build where there is a Palm Spring to cross to.
const GONE_EAST := {"past": [QUEST, "wagon_wreck"], "flags": ["zone_built:drovers_road"]}
const CART_EAST := "Actors/Pic_Cart"
const CART_EAST_BODY := "Props/CartBody"
const CART_SPRING := "Ground/If_sellers_cart"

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

## Acts 1 and 2 done and their cards seen, the Rift's bridge freed and The broken span at its last step: every
## quest before act 3 done with its flags. The dry road is not started.
func _before_telling() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not id.begins_with("a3_")))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"shard_home:cogsworth", "seen:opening", "seen:act1_end", "act1_done", "line_open:cogsworth",
			"met_company_buyer", "foundry_free", "foreman_engine_freed", "visited:foothill_road", "visited:cogsworth",
			"camp_cleared:coal_forest", "camp_cleared:runaway_shunter", "camp_cleared:eel_pond", "camp_cleared:spoil_loop",
			"camp_cleared:gorge_head", "folk:clack", "mover:journeyman", "region_free:cogsworth", "diggers_held",
			"workshop_open", "act2_done", "seen:act2_end", "camp_cleared:drovers_bridge"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1
	SaveGame.data.village.restored["workshop"] = 1
	SaveGame.data.quests[SPAN] = {"state": "active", "step": 4}
	SaveGame.data.tracked = SPAN

## The broken span done with its flag, as routes/rift_crossing.txt left it before this road was built: The dry road
## not started.
func _after_span() -> void:
	_before_telling()
	_finish([SPAN])
	SaveGame.set_flag("rift_crossed")
	SaveGame.data.tracked = ""

## The dry road at its step `step` (0 enter, 1 wind_pump, 2 dust_runner, 3 wagon_wreck, 4 water_seller_spring), with
## what the steps before it leave behind.
func _at_step(step: int) -> void:
	_after_span()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
	SaveGame.data.tracked = QUEST
	if step >= 3:
		SaveGame.set_flag("camp_cleared:dust_runner")
	if step >= 4:
		SaveGame.set_flag("camp_cleared:wagon_wreck")

func _done() -> void:
	_at_step(4)
	_finish([QUEST])
	SaveGame.set_flag("road_open:sunstone")
	SaveGame.data.tracked = ""

func _crossed() -> bool:
	return Quests.check(CROSSED)

func _go(zone_id: String, spawn := "start") -> Zone:
	assert_bool(Zones.go_to(zone_id, spawn)).is_true()
	return Zones.current

func _creatures(zone: Zone, camp := "") -> Array:
	var out: Array = []
	for path: String in ([RUNNER, WRECK] if camp == "" else [camp]):
		var node := zone.get_node_or_null(path) as Camp
		if node != null:
			out.append_array(node.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion() and not c.get("dead")))
	return out

## Frees every creature of a camp with hits that count.
func _free(zone: Zone, camp: String) -> void:
	for c in _creatures(zone, camp):
		c.set_physics_process(false)
		c.set("target", _player)
		_player.global_position = c.global_position + Vector2(-60, 0)     # in its reach: a shot from far off glances
		assert_bool(c.take_hit(int(c.get("hp")) * 2, Vector2.RIGHT, 0.0)).override_failure_message("%s was not hurt" % c.name).is_true()

func _plan(id := ZONE) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/%s.json" % id))

func _shade(zone: Zone, at: Vector2) -> bool:
	return (zone.get_node("Glare") as Glare).shaded(at, [_player.get_rid()])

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

func _door_rect(door: Node) -> Rect2:
	var shape := (door.get_node("Shape") as CollisionShape2D).shape as RectangleShape2D
	return Rect2((door as Node2D).position - shape.size / 2.0, shape.size)

# --- in the test build only ------------------------------------------------------------------------
func test_the_drovers_road_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has(ZONE)).is_false()
	assert_str(String(TestBuild.zones().get(ZONE, ""))).is_equal("res://zones/drovers_road/drovers_road.tscn")
	assert_bool(Quests.has_flag("zone_built:drovers_road")).is_true()
	_at_step(0)
	var zone := _go(ZONE, RIFT)
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	assert_bool(Quests.has_flag("zone_built:drovers_road")).is_false()
	assert_bool(Zones.has_zone(ZONE)).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

func test_the_scenes_are_what_their_plans_write() -> void:
	for tool: String in ["res://tools/gen_drovers_road.py", "res://tools/gen_rift_crossing.py"]:
		var output: Array = []
		var code := OS.execute("python3", [ProjectSettings.globalize_path(tool), "--check"], output, true)
		assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## Nothing of this strand stands in a shipped zone, and with the test zones out of the table the quest never
## starts, whoever is talked to.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_int(shipped.size()).is_greater(0)
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["zone_built:drovers_road", "zones/drovers_road", QUEST, "dust_runner", "wagon_wreck", "water_seller", "ToDroversRoad",
				"road_open:sunstone", "glare.gd", "shade_pool.gd", "gone_if.gd"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_span()
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for event: String in ["talk:water_seller", "talk:water_seller_spring", "talk:wind_pump", "camp:dust_runner", "camp:wagon_wreck", "enter:drovers_road", "talk:drovers_gate"]:
		assert_bool(Quests.notify(event)).override_failure_message(event).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_bool(SaveGame.has_flag("water_seller_crossed")).is_false()

## A save that holds the quest active is put back to not started in a build without the zone, at every step; what
## was freed stays freed, the Rift's own lead stands again, the gate is shut and its Look says the road is not
## built; offered again in a build with it the quest runs on past the camps already freed.
func test_a_save_with_the_quest_active_is_shelved_in_a_build_without_the_zone() -> void:
	for step: int in STEPS.size():
		_at_step(step)
		Zones.table.erase(ZONE)
		Quests.shelve_unbuilt()
		assert_str(Quests.state(QUEST)).override_failure_message(str(step)).is_equal("none")
		assert_str(String(SaveGame.data.get("tracked", ""))).is_equal("")
		assert_str(String(Quests.lead().get("text", ""))).is_equal(RIFT_LEAD)
		assert_str(_said("drovers_gate")).contains("That road is not built yet")
		assert_bool(Quests.check(GATE_OPEN)).is_false()
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		SaveGame.reset()
	_at_step(3)
	SaveGame.set_flag("camp_cleared:wagon_wreck")           # both camps freed before the save was shelved
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_str(String(Quests.lead().get("text", ""))).is_equal(MY_LEAD)
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	for event: String in ["enter:drovers_road", "talk:wind_pump"]:
		assert_bool(Quests.notify(event)).is_true()
	# both camps already clear: their steps are passed over as they are reached, and she has crossed
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	assert_bool(_crossed()).is_true()
	assert_bool(Quests.notify("talk:water_seller_spring")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")

## The save the audit of #602 shelved (F2): the quest at its last step, the wreck freed and the water-seller at Palm
## Spring, loaded in a build without the zone and then in one with it again. Nothing is set by hand here. Without the
## zone she and her handcart are back on the Rift's east bank and she can be talked to; with the zone back the quest
## is still not started, she is still on the bank and offers it again, in words that are true of a road already
## clear; it runs on past both camps from the wind pump's Look, and only then is she at Palm Spring.
func test_a_save_shelved_at_the_last_step_finds_her_on_the_bank_and_starts_again() -> void:
	_at_step(4)
	assert_bool(_crossed()).is_true()
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_bool(_crossed()).is_false()
	assert_bool(SaveGame.has_flag("water_seller_crossed")).is_false()
	var rift := _go(RIFT, "bridgehead")
	await _ticks(2)
	var east := rift.get_node(SELLER_EAST) as Interactable
	assert_bool(east.is_visible_in_tree()).is_true()
	assert_bool(east.usable()).is_true()
	assert_bool((rift.get_node(CART_EAST) as Node2D).is_visible_in_tree()).is_true()
	assert_int(rift.get_node(CART_EAST_BODY).process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	assert_bool(east.wants_talk()).is_false()                  # nothing to start in a build without the road
	assert_str(_said("water_seller")).is_not_empty()
	assert_str(String(Quests.lead().get("text", ""))).is_equal(RIFT_LEAD)
	# the zone is back: not started, the lead sends the player to her, and she is where the lead says
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(Quests.lead().get("text", ""))).is_equal(MY_LEAD)
	rift = _go(RIFT, "bridgehead")
	await _ticks(2)
	east = rift.get_node(SELLER_EAST) as Interactable
	assert_bool(east.is_visible_in_tree()).is_true()
	assert_bool(east.usable()).is_true()
	assert_bool(east.wants_talk()).is_true()
	assert_bool((rift.get_node(CART_EAST) as Node2D).is_visible_in_tree()).is_true()
	assert_str(_said("water_seller")).contains("the dry road gone quiet")
	east.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	await _ticks(2)
	assert_bool(east.is_visible_in_tree()).is_true()
	var road := _go(ZONE, RIFT)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind_pump")
	var spring := road.get_node(SELLER_SPRING) as Interactable
	assert_bool(spring.is_visible_in_tree()).is_false()
	assert_bool((road.get_node(CART_SPRING) as Node2D).is_visible_in_tree()).is_false()
	assert_bool(Quests.notify("talk:water_seller_spring")).is_false()
	(road.get_node("Actors/WindPump") as Interactable).interact()
	# both camps were freed before: their steps are passed over, and she has come on behind
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	await _ticks(2)
	assert_bool(spring.is_visible_in_tree()).is_true()
	assert_bool(spring.usable()).is_true()
	assert_bool((road.get_node(CART_SPRING) as Node2D).is_visible_in_tree()).is_true()
	var glint := int(SaveGame.data.glint)
	spring.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)

# --- the way there -----------------------------------------------------------------------------------
## The drovers' gate on the Rift's far pier: shut, a low solid across the road, until The broken span is done; then,
## in a build with the zone and only there, open: its solid gone, its leaf drawn back along the road, the door in
## it open. Its Look is true in each state. The doors meet, every arrival stands 20 px clear of every door of its
## zone and beyond the reach of the gate's Look, and the way back is always open.
func test_the_gate_opens_once_the_rift_is_crossed_and_the_doors_meet() -> void:
	_before_telling()
	var rift := _go(RIFT, "far_pier")
	await _ticks(2)
	var plan := _plan(RIFT)
	var door := rift.get_node("Doors/ToDroversRoad") as Door
	assert_str(door.target_zone).is_equal(ZONE)
	assert_str(door.target_spawn).is_equal(RIFT)
	assert_dict(JSON.parse_string(door.only_if)).is_equal(GATE_OPEN)
	var pic := rift.get_node("Actors/Pic_DroversGate") as Node2D
	var open_pic := pic.get_node("Open") as Conditional
	assert_dict(JSON.parse_string(open_pic.only_if)).is_equal(GATE_OPEN)
	var gate := _block(plan, "drovers_gate")
	var far := _room(plan, "pier_west")
	var rect := _door_rect(door)
	# the door: the far pier's west edge between the gate's posts, on the road's line, wholly on the pier's floor
	assert_bool(far.encloses(rect)).is_true()
	assert_float(rect.position.x).is_equal(far.position.x)
	assert_float(rect.position.y).is_equal(gate.position.y)
	assert_float(rect.size.y).is_equal(gate.size.y)
	assert_float(rect.position.y).is_equal(_box(rift.get_node("Ground/RoadWest")).position.y)
	var q := PhysicsPointQueryParameters2D.new()
	q.position = gate.get_center()
	q.collision_mask = 16
	var space := rift.get_world_2d().direct_space_state
	var states: Array = [
		# [rift_crossed, the zone built, open, what the Look says, what it must not say]
		[false, true, false, "The drovers keep it shut while the bridge is not safe to cross", "not built"],
		[false, false, false, "That road is not built yet", "swung back"],
		[true, false, false, "That road is not built yet", "swung back"],
		[true, true, true, "swung back against the fence", "shut"]]
	for st: Array in states:
		if st[0]:
			SaveGame.set_flag("rift_crossed")
		else:
			SaveGame.data.flags.erase("rift_crossed")
		if st[1]:
			Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		else:
			Zones.table.erase(ZONE)
		for cond: Node in rift.find_children("*", "Conditional", true, false):
			(cond as Conditional).refresh()
		await _ticks(3)
		var open := bool(st[2])
		assert_bool(door.is_open()).override_failure_message(str(st)).is_equal(open)
		assert_bool(open_pic.visible).override_failure_message(str(st)).is_equal(open)
		# exactly one leaf is drawn: shut across the road, or open along it; and the solid is there only while shut
		var shut_shown := 0
		for k: int in 2:
			shut_shown += 1 if (pic.get_node("Shut%d" % k) as Conditional).visible else 0
		assert_int(shut_shown).override_failure_message(str(st)).is_equal(0 if open else 1)
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("the gate's solid %s" % str(st)).is_equal(open)
		assert_str(_said("drovers_gate")).override_failure_message(str(st)).contains(String(st[3]))
		assert_str(_said("drovers_gate")).override_failure_message(str(st)).not_contains(String(st[4]))
		# the picture keeps its foot line either way (it sorts with the people by it), and its posts stand
		assert_float(absf(_box(pic).end.y - pic.position.y)).is_less(0.01)
		assert_bool((pic.get_node("DroversGatePost0") as Polygon2D).is_visible_in_tree()).is_true()
		var seen := _reach(rift, rift.spawn_position("far_pier"))
		if open:
			assert_bool(_reached(seen, door.global_position, 12.0)).override_failure_message(str(st)).is_true()
		for k: Vector2i in seen:
			assert_bool(rift.bounds.has_point(Vector2(k) * STEP)).is_true()
	# open: the leaf lies back west of the pier along the road's north side, off every floor
	var leaf := _box(open_pic)
	assert_float(leaf.end.x).is_less_equal(far.position.x)
	for room: Dictionary in plan.rooms:
		assert_bool(_rect(room.rect).intersects(leaf)).override_failure_message(String(room.id)).is_false()
	# through it: on to the dry road, and back to the far pier
	SaveGame.data.quests[SPAN] = {"state": "done", "step": 5}
	var here := _go(door.target_zone, door.target_spawn)
	await _ticks(2)
	assert_str(here.zone_id).is_equal(ZONE)
	var back := here.get_node("Doors/ToRiftCrossing") as Door
	assert_str(back.target_zone).is_equal(RIFT)
	assert_str(back.target_spawn).is_equal("far_pier")
	assert_str(back.only_if).is_equal("")
	assert_int(here.get_node("Doors").get_child_count()).is_equal(2)
	var fan := here.get_node("Doors/ToDustGulch") as Door
	assert_str(fan.target_zone).is_equal("dust_gulch")
	assert_str(fan.target_spawn).is_equal(ZONE)
	var mine := _plan()
	var back_rect := _door_rect(back)
	assert_bool(_room(mine, "road_gate").encloses(back_rect)).is_true()
	assert_float(back_rect.end.x).is_equal(_rect(mine.box).end.x)
	assert_bool(_reached(_reach(here, here.spawn_position("start")), back.global_position, 12.0)).is_true()
	var rift_scene: Zone = auto_free((load(String(TestBuild.zones()[RIFT])) as PackedScene).instantiate())
	for pair: Array in [[here, RIFT], [here, "start"], [rift_scene, "far_pier"], [rift_scene, "cogsworth"], [rift_scene, "start"]]:
		var z := pair[0] as Zone
		var at := (z.get_node("Spawns/" + String(pair[1])) as Node2D).position
		for d in z.get_node("Doors").get_children():
			var r := _door_rect(d).grow(20.0 * PX - 0.01)
			assert_bool(r.has_point(at)).override_failure_message("the arrival %s of %s stands within 20 px of its door %s" % [pair[1], z.zone_id, d.name]).is_false()
	var gate_look := (rift_scene.get_node("Actors/DroversGate") as Node2D).position
	assert_float(gate_look.distance_to((rift_scene.get_node("Spawns/far_pier") as Node2D).position)).is_greater(Interactable.REACH)
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("far_pier"))
	var again := Zones.current.get_node("Doors/ToDroversRoad") as Door
	assert_bool(again.is_open()).is_true()
	# open at every step and once the quest is done
	for step: int in STEPS.size() + 1:
		if step == STEPS.size():
			_finish([QUEST])
		else:
			SaveGame.data.quests[QUEST] = {"state": "active", "step": step}
		assert_bool(again.is_open()).override_failure_message(str(step)).is_true()

# --- the place ---------------------------------------------------------------------------------------
## Closed and on the grid: every room, every thing, the water-seller once she is there and the door are walked to
## from where the player gets up, in every state of the quest; nothing walked is off the floor; the rooms join in a
## row. Every talk spot is seen and no two meet.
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
		SaveGame.reset()
		if state == 0:
			_after_span()
		elif state <= STEPS.size():
			_at_step(state - 1)
		else:
			_done()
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
			assert_bool(on_floor).override_failure_message("walked into a wall or the pool at %s" % (at / PX)).is_true()
		var talks: Array[Interactable] = []
		for node: Node in zone.find_children("*", "Interactable", true, false):
			var it := node as Interactable
			if not it.is_visible_in_tree():
				continue
			talks.append(it)
			assert_bool(_reached(seen, it.global_position, Interactable.REACH * 0.6)).override_failure_message(String(it.name)).is_true()
			for pic: Node2D in pictures:
				if pic.position.y > it.global_position.y:
					assert_bool(_box(pic).has_point(it.global_position)).override_failure_message("%s stands behind %s" % [it.name, pic.name]).is_false()
			assert_bool(floors.any(func(r: Rect2) -> bool: return r.has_point(it.global_position))).override_failure_message(String(it.name)).is_true()
			assert_str(_said(it.speaker_id)).override_failure_message(String(it.name)).is_not_empty()
		# the wind pump and the hurdle, and the water-seller from the last step on
		assert_int(talks.size()).override_failure_message(str(state)).is_equal(3 if state >= STEPS.size() else 2)
		for i in talks.size():
			for j in range(i + 1, talks.size()):
				var d := talks[i].global_position.distance_to(talks[j].global_position)
				assert_float(d).override_failure_message("%s and %s meet" % [talks[i].name, talks[j].name]).is_greater_equal(2.0 * Interactable.REACH)
		assert_bool(_reached(seen, (zone.get_node("Doors/ToRiftCrossing") as Node2D).global_position, 12.0)).is_true()
		for sp: Node in zone.get_node("Spawns").get_children():
			assert_bool(_reached(seen, (sp as Node2D).position, 6.0)).override_failure_message(String(sp.name)).is_true()
	# the rooms join in a row, east to west, and each only with its neighbours
	var order: Array = ["road_gate", "pump_yard", "road_run", "wreck_ground", "road_west", "spring"]
	assert_array((plan.rooms as Array).map(func(r: Dictionary) -> String: return String(r.id))).is_equal(order)
	for i in order.size():
		for j in range(i + 1, order.size()):
			assert_bool(_room(plan, order[i]).grow(1.0).intersects(_room(plan, order[j]))).override_failure_message("%s and %s" % [order[i], order[j]]).is_equal(j == i + 1)
	# the road is one line through all of them, 48 px wide, and reaches the east edge as floor
	var road := _room(plan, "road_gate")
	assert_float(road.size.y).is_equal(48.0 * PX)
	assert_float(road.end.x).is_equal(_rect(plan.box).end.x)
	for id: String in order:
		var r := _room(plan, id)
		assert_bool(r.position.y <= road.position.y and r.end.y >= road.end.y).override_failure_message(id).is_true()
	for pair: Array in [["Actors/WindPump", "pump_yard"], ["Actors/PalmGroveWay", "spring"], [SELLER_SPRING, "spring"]]:
		assert_bool(_room(plan, pair[1]).has_point((zone.get_node(String(pair[0])) as Node2D).global_position)).override_failure_message(str(pair)).is_true()

## The water-seller is in one place, in every state: on the Rift's east bank until the road behind the player is
## clear (The dry road's step wagon_wreck passed), at Palm Spring from then on, never both and never neither. On the
## east bank her node keeps its path, and gone from there she cannot be talked to or focused.
func test_there_is_one_water_seller_in_one_place() -> void:
	var states: Array = []
	states.append(func() -> void: _before_telling())
	states.append(func() -> void: _after_span())
	for step: int in STEPS.size():
		states.append(func() -> void: _at_step(step))
	states.append(func() -> void: _done())
	for i in states.size():
		SaveGame.reset()
		(states[i] as Callable).call()
		var crossed := _crossed()
		assert_bool(crossed).override_failure_message(str(i)).is_equal(i >= 6)
		var rift := _go(RIFT, "bridgehead")
		await _ticks(2)
		var east := rift.get_node(SELLER_EAST) as Interactable
		assert_bool(east.is_visible_in_tree()).override_failure_message("east bank, state %d" % i).is_equal(not crossed)
		assert_bool(east.usable()).override_failure_message("east bank, state %d" % i).is_equal(not crossed)
		# her handcart goes with her (the audit of #602, F1): its picture and its solid, each node keeping its path
		assert_bool((rift.get_node(CART_EAST) as Node2D).is_visible_in_tree()).override_failure_message("the cart on the east bank, state %d" % i).is_equal(not crossed)
		var cart_body := rift.get_node(CART_EAST_BODY) as StaticBody2D
		assert_int(cart_body.process_mode).override_failure_message("the cart's solid, state %d" % i).is_equal(Node.PROCESS_MODE_DISABLED if crossed else Node.PROCESS_MODE_INHERIT)
		assert_bool(cart_body.can_process()).override_failure_message("the cart's solid, state %d" % i).is_equal(not crossed)
		var hit := PhysicsPointQueryParameters2D.new()
		hit.position = (cart_body.get_node("Shape") as Node2D).global_position
		hit.collision_mask = 1
		assert_bool(rift.get_world_2d().direct_space_state.intersect_point(hit).any(func(h: Dictionary) -> bool: return h.collider == cart_body)) \
			.override_failure_message("the cart's solid in the physics, state %d" % i).is_equal(not crossed)
		if crossed:
			# gone: no prompt where she stood, and nothing holds the focus
			_player.global_position = east.global_position + Vector2(0, 30)
			await _ticks(4)
			assert_object(_player.focus).is_null()
		var road := _go(ZONE, "spring")
		await _ticks(2)
		var spring := road.get_node(SELLER_SPRING) as Interactable
		assert_bool(spring.is_visible_in_tree()).override_failure_message("Palm Spring, state %d" % i).is_equal(crossed)
		assert_bool(spring.usable()).override_failure_message("Palm Spring, state %d" % i).is_equal(crossed)
		# and at Palm Spring the cart and her barrels are drawn only once she is there
		var hers := road.get_node(CART_SPRING) as Conditional
		assert_bool(hers.is_visible_in_tree()).override_failure_message("the cart at Palm Spring, state %d" % i).is_equal(crossed)
		assert_dict(JSON.parse_string(hers.only_if)).is_equal(CROSSED)
		assert_dict(JSON.parse_string((spring.get_parent() as Conditional).only_if)).is_equal(CROSSED)
	# she leaves the bank the moment the wreck is freed, with the player far away on the road
	SaveGame.reset()
	_at_step(3)
	var rift := _go(RIFT, "bridgehead")
	await _ticks(2)
	var east := rift.get_node(SELLER_EAST) as Interactable
	var gone := east.get_node("Gone") as GoneIf
	assert_dict(JSON.parse_string(gone.gone_if)).is_equal(GONE_EAST)
	for path: String in [CART_EAST, CART_EAST_BODY]:
		assert_dict(JSON.parse_string((rift.get_node(path + "/Gone") as GoneIf).gone_if)).override_failure_message(path).is_equal(GONE_EAST)
	assert_bool((rift.get_node(CART_EAST) as Node2D).visible).is_true()
	_player.global_position = east.global_position + Vector2(0, 30)
	await _ticks(4)
	assert_object(_player.focus).is_same(east)
	assert_bool(Quests.notify("camp:wagon_wreck")).is_true()
	assert_bool(gone.gone()).is_true()
	assert_bool(east.visible).is_false()
	assert_object(_player.focus).is_null()
	assert_bool((rift.get_node(CART_EAST) as Node2D).visible).is_false()
	assert_int(rift.get_node(CART_EAST_BODY).process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	# never neither: in a build without the road she and her cart are on the bank whatever the save holds, the quest
	# done included (a done quest is not shelved), since there is no Palm Spring for her to be at
	for state: Callable in [func() -> void: _at_step(4), func() -> void: _done()]:
		SaveGame.reset()
		state.call()
		Zones.table.erase(ZONE)
		rift = _go(RIFT, "bridgehead")
		await _ticks(2)
		east = rift.get_node(SELLER_EAST) as Interactable
		assert_bool(east.is_visible_in_tree()).is_true()
		assert_bool(east.usable()).is_true()
		assert_bool((rift.get_node(CART_EAST) as Node2D).is_visible_in_tree()).is_true()
		assert_int(rift.get_node(CART_EAST_BODY).process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
		assert_str(_said("water_seller")).is_not_empty()
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	# the two never carry the same lines' names apart: one person, one name
	assert_str(String(Dialogue.speakers["water_seller"].name)).is_equal(String(Dialogue.speakers["water_seller_spring"].name))
	# a GoneIf with nothing to wait for touches nothing
	var host: Node2D = auto_free(Node2D.new())
	var idle := GoneIf.new()
	host.add_child(idle)
	add_child(host)
	assert_bool(idle.gone()).is_false()
	assert_bool(host.visible).is_true()
	assert_int(host.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)

## The pool stops feet and lets shots over; the scrub is a full wall; the blocks are low and the wreck is not. The
## road is drawn on past both ends and the sand past every edge (world-rules 9.1, 9.10).
func test_the_pool_is_low_the_scrub_a_wall_and_everything_carries_on_past_the_edges() -> void:
	_at_step(1)
	var plan := _plan()
	var zone := _go(ZONE)
	var low := 0
	var walls := 0
	for body in zone.get_node("Walls").get_children():
		var n := String(body.name)
		if n.begins_with("Pool"):
			low += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1 | 16)
		elif n.begins_with("Bank") or n.begins_with("Edge"):
			walls += 1
			assert_int((body as StaticBody2D).collision_layer).override_failure_message(n).is_equal(1)
	assert_int(low).is_equal(1)
	assert_int(walls).is_greater(4)
	for body: Node in zone.get_node("Props").get_children():
		assert_bool(body is StaticBody2D).is_true()
		assert_int((body as StaticBody2D).collision_layer).override_failure_message(String(body.name)).is_equal(1 if body.name == "WreckBody" else 1 | 16)
	for b: Dictionary in plan.blocks:
		assert_float(float(b.height) * PX).override_failure_message(String(b.id)).is_less(64.0)
	assert_float(float(plan.wreck.height) * PX).is_greater_equal(64.0)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	var pool := _rect(plan.low.rects[0])
	q.position = pool.get_center()
	q.collision_mask = 16
	assert_bool(space.intersect_point(q, 1).is_empty()).is_false()
	for at: Vector2 in [Vector2(40, 40), Vector2(600, 60), Vector2(600, 200), Vector2(900, 200), Vector2(440, 40), Vector2(200, 80), Vector2(20, 128)]:
		q.position = at * PX
		q.collision_mask = 16
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("low ground at %s, a wall" % at).is_true()
		q.collision_mask = 1
		assert_bool(space.intersect_point(q, 1).is_empty()).override_failure_message("no wall at %s" % at).is_false()
	# the pool lies along the bank's north edge and is drawn where it is solid
	var bank := _room(plan, "spring")
	assert_float(pool.end.y).is_equal(bank.position.y)
	assert_bool(pool.position.x >= bank.position.x and pool.end.x <= bank.end.x).is_true()
	assert_bool(pool.is_equal_approx(_box(zone.get_node("Ground/Pool")))).is_true()
	var box := _rect(plan.box)
	var road := _room(plan, "road_gate")
	var east := _box(zone.get_node("Ground/RoadEast"))
	var west := _box(zone.get_node("Ground/RoadWest"))
	assert_float(east.position.x).is_equal(box.end.x)
	assert_float(east.end.x).is_greater(box.end.x + 32.0 * PX)
	assert_float(west.position.x).is_less(box.position.x - 32.0 * PX)
	assert_float(west.end.x).is_equal(bank.position.x)
	for r: Rect2 in [east, west]:
		assert_float(r.position.y).is_equal(road.position.y)
		assert_float(r.size.y).is_equal(road.size.y)
	assert_bool(_box(zone.get_node("Ground/Sand")).encloses(box.grow(32.0 * PX))).is_true()
	assert_float(_box(zone.get_node("Ground/MesaTop")).position.y).is_less(box.position.y)

## Everything that stands on a floor is drawn in Actors at its foot line, so it y-sorts with the people; Props holds
## only solids. Everything tall that is drawn flat with the ground stands wholly off the floors, north of a floor's
## edge, so nobody is ever behind it or under it. The wind pump, the palms, the wreck, the hurdle and the mesa's
## face are the size guide's, and the hurdle shuts the bank's west edge on the road's line.
func test_what_stands_is_sorted_by_its_foot_and_what_is_tall_stands_where_nobody_walks() -> void:
	_at_step(4)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var actors := zone.get_node("Actors") as Node2D
	var ground := zone.get_node("Ground") as Node2D
	assert_bool(actors.y_sort_enabled).is_true()
	assert_int(ground.z_index).is_less(0)
	var names: Array = []
	for n: Node in actors.get_children():
		if String(n.name).begins_with("Pic_"):
			names.append(String(n.name))
			var box := _box(n)
			assert_float(box.size.y).override_failure_message(String(n.name)).is_greater(0.0)
			assert_float(absf(box.end.y - (n as Node2D).position.y)).override_failure_message("%s sorts at %s, its foot is %s" % [n.name, (n as Node2D).position.y, box.end.y]).is_less(0.01)
	names.sort()
	assert_array(names).is_equal(["Pic_GroveHurdle", "Pic_Trough", "Pic_Wreck"])
	assert_array(zone.get_node("Props").find_children("*", "Polygon2D", true, false)).is_empty()
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	# the tall things: every polygon of each lies off every floor, and its foot is on a floor's north edge
	var tall := {"Thorn": 0, "Pump": 0, "Rock": 0, "Palm": 0, "Awning": 0, "Mesa": 0}
	for n: Node in ground.get_children():
		for key: String in tall:
			if String(n.name).begins_with(key):
				tall[key] = int(tall[key]) + 1
				var b := _box(n)
				for f in floors:
					assert_bool(f.grow(-0.5).intersects(b)).override_failure_message("%s is drawn over the floor %s" % [n.name, f]).is_false()
	for key: String in tall:
		assert_int(int(tall[key])).override_failure_message(key).is_greater(1)
	var pump := _box(ground.get_node("PumpLegWest")).merge(_box(ground.get_node("PumpLegEast"))).merge(_box(ground.get_node("PumpWheel")))
	assert_float(pump.size.y).is_between(72.0 * PX, 120.0 * PX)
	assert_float(_box(ground.get_node("PumpLegWest")).merge(_box(ground.get_node("PumpLegEast"))).size.x).is_between(24.0 * PX, 64.0 * PX)
	assert_float(pump.end.y).is_equal(_room(plan, "pump_yard").position.y)
	assert_bool(zone.bounds.encloses(pump.merge(_box(ground.get_node("PumpVane"))))).is_true()
	for i: int in (plan.palms as Array).size():
		var palm := _box(ground.get_node("Palm%dTrunk" % i))
		var crown := palm
		for k: int in 5:
			crown = crown.merge(_box(ground.get_node("Palm%dFrond%d" % [i, k])))
		assert_float(crown.size.y).override_failure_message("palm %d" % i).is_between(56.0 * PX, 104.0 * PX)
		assert_float(crown.size.x).override_failure_message("palm %d" % i).is_between(40.0 * PX, 64.0 * PX)
		assert_float(palm.end.y).is_equal(_room(plan, "spring").position.y)
		assert_bool(zone.bounds.encloses(crown)).is_true()
	assert_float(_box(ground.get_node("MesaFace")).size.y).is_equal(40.0 * PX)
	assert_float(_box(ground.get_node("MesaFace")).end.y).is_equal(_room(plan, "wreck_ground").position.y)
	assert_float(_box(ground.get_node("AwningCanvas")).end.y).is_less_equal(_room(plan, "spring").position.y)
	# the wreck: 56 to 72 long, its bed 14 to 18 high, flush with its ground's north edge, under the mesa's face
	var wreck := _rect(plan.wreck.foot)
	var wg := _room(plan, "wreck_ground")
	assert_float(wreck.size.x).is_between(56.0 * PX, 72.0 * PX)
	assert_float(_box(actors.get_node("Pic_Wreck/WreckBed")).size.y).is_between(14.0 * PX, 18.0 * PX)
	assert_float(wreck.position.y).is_equal(wg.position.y)
	assert_float(_box(actors.get_node("Pic_Wreck")).size.y).is_equal(float(plan.wreck.height) * PX)
	assert_float(wg.end.y - wreck.end.y).is_greater_equal(64.0 * PX)
	# the hurdle: across the road's line at the bank's west edge, 32 to 48 px between its posts, 12 to 22 high
	var hurdle := _block(plan, "grove_hurdle")
	var bank := _room(plan, "spring")
	assert_float(hurdle.position.x).is_equal(bank.position.x)
	assert_float(hurdle.size.y).is_between(32.0 * PX, 48.0 * PX)
	assert_float(hurdle.position.y).is_equal(_box(ground.get_node("RoadWest")).position.y)
	assert_float(_box(actors.get_node("Pic_GroveHurdle")).size.y - hurdle.size.y).is_between(12.0 * PX, 22.0 * PX)
	# no slot a body just fits beside a prop: each stands against its floor's edge
	var props: Array = (plan.blocks as Array).map(func(b: Dictionary) -> Rect2: return _rect(b.rect))
	props.append(wreck)
	for r: Rect2 in props:
		var flush := false
		for f in floors:
			if f.intersects(r) and (is_equal_approx(r.position.x, f.position.x) or is_equal_approx(r.end.x, f.end.x)
					or is_equal_approx(r.position.y, f.position.y) or is_equal_approx(r.end.y, f.end.y)):
				flush = true
		assert_bool(flush).override_failure_message("%s stands off every edge" % r).is_true()
	var figure := _box(zone.get_node(SELLER_SPRING + "/Body")).merge(_box(zone.get_node(SELLER_SPRING + "/Head")))
	assert_float(figure.size.y).is_equal(26.0 * PX)

# --- the sun and the shade ---------------------------------------------------------------------------
## Only the road and Dust Gulch are under the sun. The road has one Glare with the outline's numbers. Its shade
## is the plan's list, each pool drawn by itself where it counts, on the ground south-east of what casts it. Along
## the road no stretch in the open is longer than a walker covers in the glare's 8 s. The wind pump's Look, the spot
## where a downed player gets up and the water-seller stand in shade; the arrival from the gate does not, with shade
## a few steps off. The dust runner's run has shade just past each end and none on it. The mesa's shadow lies across
## about half of the wreck's ground.
func test_the_shade_is_drawn_where_it_counts_and_never_further_apart_than_the_glare_allows() -> void:
	_at_step(4)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var glares := zone.find_children("*", "Glare", true, false)
	assert_int(glares.size()).is_equal(1)
	var glare := glares[0] as Glare
	assert_float(glare.limit).is_equal(8.0)
	assert_float(glare.clear).is_equal(1.0)
	assert_float(glare.lee).is_equal(0.0)
	var sunny: Array[String] = []
	for zone_id: String in Zones.table:
		var path := String(Zones.table[zone_id])
		if path.ends_with(".tscn"):
			var text := FileAccess.get_file_as_string(path)
			if text.contains("glare.gd"):
				sunny.append(zone_id)
				assert_bool(text.contains("shade_pool.gd")).override_failure_message("%s has no shade" % zone_id).is_true()
			else:
				assert_bool(text.contains("shade_pool.gd")).override_failure_message("%s has shade without Glare" % zone_id).is_false()
	sunny.sort()
	assert_array(sunny).is_equal(["drovers_road", "dust_gulch"])
	var pools := zone.get_node("Shades").get_children()
	assert_int(pools.size()).is_equal((plan.shade as Array).size())
	# The bank is visible beyond the closed gate. One shadow per palm, plus the arch.
	var bank_count := (plan.palm_spring.palms as Array).size() + (plan.palm_spring.shade as Array).size()
	assert_int(get_tree().get_nodes_in_group(ShadePool.GROUP).size()).is_equal(pools.size() + bank_count)
	var floors: Array[Rect2] = []
	for room: Dictionary in plan.rooms:
		floors.append(_rect(room.rect))
	for i in pools.size():
		var pool := pools[i] as ShadePool
		var item: Dictionary = plan.shade[i]
		var want := _rect(item.rect) if item.has("rect") else Rect2((Vector2(item.at[0], item.at[1]) - Vector2(item.radius, item.radius)) * PX, Vector2(item.radius, item.radius) * 2.0 * PX)
		assert_bool(pool.box().is_equal_approx(want)).override_failure_message(String(item.id)).is_true()
		assert_bool(pool.is_rect()).is_equal(item.has("rect"))
		assert_bool(pool.is_visible_in_tree()).is_true()
		assert_int(pool.z_index).is_between(-9, -6)            # on the ground, under everyone
		# most of it lies on a floor: shade drawn on the scrub would be shade nobody can stand in
		var on := 0
		var all := 0
		var y := want.position.y + 3.0
		while y < want.end.y:
			var x := want.position.x + 3.0
			while x < want.end.x:
				if pool.shades(Vector2(x, y)):
					all += 1
					on += 1 if floors.any(func(f: Rect2) -> bool: return f.has_point(Vector2(x, y))) else 0
				x += 6.0
			y += 6.0
		assert_float(float(on) / float(all)).override_failure_message(String(item.id)).is_greater(0.85)
	# what casts each: north or west of its shade's middle, never south-east of it (the light is from the upper left)
	var ground := zone.get_node("Ground")
	var casters := {"TreeShadow": "ThornTrunk", "PumpShadow": "PumpLegWest", "RockShadow": "Rock0", "MesaShadow": "MesaFace",
		"PalmShadowWest": "Palm0Trunk", "PalmShadowMid": "Palm1Trunk", "PalmShadowEast": "Palm2Trunk", "AwningShadow": "AwningPole0"}
	assert_int(casters.size()).is_equal(pools.size())
	for pool: ShadePool in pools:
		var caster := _box(ground.get_node(String(casters[String(pool.name)])))
		var mid := pool.box().get_center()
		assert_float(caster.end.y).override_failure_message(String(pool.name)).is_less_equal(mid.y)
		assert_float(caster.position.x).override_failure_message(String(pool.name)).is_less_equal(mid.x)
		assert_float(pool.box().position.y - caster.end.y).override_failure_message("%s lies apart from what casts it" % pool.name).is_less(8.0 * PX)
	# the road, walked along its middle from the gate's door to the hurdle: the longest stretch in the open
	var road := _room(plan, "road_gate")
	var mid_y := road.get_center().y
	var longest := 0.0
	var run := 0.0
	var x := road.end.x - 8.0 * PX
	while x > _room(plan, "spring").position.x + 6.0 * PX:
		run = 0.0 if glare.shaded(Vector2(x, mid_y)) else run + 3.0
		longest = maxf(longest, run)
		x -= 3.0
	assert_float(_player.walk_speed).is_between(70.0, 90.0)
	assert_float(longest / _player.walk_speed).override_failure_message("%s px of open road" % (longest / PX)).is_less(glare.limit - 1.0)
	assert_float(longest).is_greater(100.0 * PX)             # and it is a real stretch: the sun is felt
	# who stands in shade, and who does not
	assert_bool(_shade(zone, (zone.get_node("Actors/WindPump") as Node2D).global_position)).is_true()
	assert_bool(_shade(zone, zone.spawn_position("start"))).is_true()
	assert_bool(_shade(zone, (zone.get_node(SELLER_SPRING) as Node2D).global_position)).is_true()
	var arrival := zone.spawn_position(RIFT)
	assert_bool(_shade(zone, arrival)).is_false()
	assert_bool(_shade(zone, arrival + Vector2(-14.0 * PX, 0))).is_true()
	# the dust runner's run: none on it, some within 20 px past each end
	var runner := _creatures(zone, RUNNER)
	assert_int(runner.size()).is_equal(0)                    # freed at this step; its road is the plan's
	var ends: Array = plan.camps[0].enemies[0].run
	var east := Vector2(ends[0][0], ends[0][1]) * PX
	var west := Vector2(ends[1][0], ends[1][1]) * PX
	var t := 0.0
	while t <= 1.0:
		assert_bool(glare.shaded(east.lerp(west, t))).override_failure_message("shade on the run at %s" % (east.lerp(west, t) / PX)).is_false()
		t += 0.02
	assert_bool(glare.shaded(east + Vector2(20.0 * PX, 0))).is_true()
	assert_bool(glare.shaded(west + Vector2(-20.0 * PX, 0))).is_true()
	# the wreck's ground: about half in the mesa's shadow, the shield's home in it and both rushers' in the sun
	var wg := _room(plan, "wreck_ground")
	var cells := 0
	var dark := 0
	var gy := wg.position.y + 3.0
	while gy < wg.end.y:
		var gx := wg.position.x + 3.0
		while gx < wg.end.x:
			cells += 1
			dark += 1 if glare.shaded(Vector2(gx, gy)) else 0
			gx += 6.0
		gy += 6.0
	assert_float(float(dark) / float(cells)).is_between(0.4, 0.6)
	var homes: Array = plan.camps[1].enemies
	assert_bool(glare.shaded(Vector2(homes[0].at[0], homes[0].at[1]) * PX)).is_true()
	for i in [1, 2]:
		assert_bool(glare.shaded(Vector2(homes[i].at[0], homes[i].at[1]) * PX)).is_false()

## The glare, played in the zone: 8 s in the open by the gate and the roll's charges stop coming back, at full hearts
## and at one, costing no heart; in the thorn tree's shadow they return; through the door to the Rift the player is
## as he is everywhere else, and his charges come back in the open there.
func test_under_the_sun_the_roll_stops_coming_back_until_shade_and_nowhere_else() -> void:
	_at_step(4)
	var zone := _go(ZONE, RIFT)
	await _ticks(2)
	var glare := zone.get_node("Glare") as Glare
	var open := zone.spawn_position(RIFT)
	assert_bool(_player.roll_recharge_paused).is_false()
	_player.hp = 1
	await _ticks(60 * 8 + 20)
	assert_bool(glare.hot()).is_true()
	assert_bool(_player.roll_recharge_paused).is_true()
	assert_bool((glare.get_node("Hot") as Node2D).visible).is_true()
	assert_int(_player.hp).is_equal(1)
	assert_vector(_player.global_position).is_equal(open)
	# both charges spent with real rolls, toward the open east: none comes back while he stands in the sun
	while _player.roll_charges > 0:
		assert_bool(_player.start_roll(Vector2.UP)).is_true()
		await _ticks(30)
		_player.global_position = open
	await _ticks(60 * 3)
	assert_int(_player.roll_charges).is_equal(0)
	assert_bool(_player.start_roll(Vector2.UP)).is_false()
	assert_int(_player.hp).is_equal(1)
	# the thorn tree's shadow
	_player.global_position = zone.spawn_position("start")
	await _ticks(4)
	assert_bool(glare.in_shade).is_true()
	assert_bool(_player.roll_recharge_paused).is_false()
	await _ticks(int(_player.roll_recharge * 60.0) * _player.max_rolls + 10)
	assert_int(_player.roll_charges).is_equal(_player.max_rolls)
	assert_float(glare.count).is_equal(0.0)
	assert_bool((glare.get_node("Hot") as Node2D).visible).is_false()
	# hot again, then out through the door: the Rift is not under the sun
	_player.global_position = open
	glare.count = glare.limit
	await _ticks(3)
	assert_bool(_player.roll_recharge_paused).is_true()
	assert_bool(_player.start_roll(Vector2.UP)).is_true()
	await _ticks(30)
	var rift := _go(RIFT, "far_pier")
	assert_bool(_player.roll_recharge_paused).is_false()
	await _ticks(int(_player.roll_recharge * 60.0) + 10)
	assert_array(rift.find_children("*", "Glare", true, false)).is_empty()
	assert_int(get_tree().get_nodes_in_group(Glare.GROUP).filter(func(g: Node) -> bool: return not g.is_queued_for_deletion()).size()).is_equal(0)
	assert_int(_player.roll_charges).is_equal(_player.max_rolls)
	assert_bool(_player.roll_recharge_paused).is_false()

## Going down under the glare, in the game itself: with the glare on and no charge left he falls in the open; while
## he lies there the count stands still; the game gets him up by the gate in the thorn tree's shadow, in the zone
## loaded afresh, with a new Glare at nothing, the flag cleared, the roll icons their own tone again and both
## charges back at his own rate.
func test_going_down_under_the_glare_he_gets_up_in_shade_and_the_charges_return() -> void:
	_at_step(2)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(ZONE, RIFT)).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	var glare := zone.get_node("Glare") as Glare
	var open := zone.spawn_position(RIFT)
	assert_bool(game.hud.rolls_held_shown()).is_false()
	glare.count = glare.limit
	await _ticks(3)
	assert_bool(_player.roll_recharge_paused).is_true()
	while _player.roll_charges > 0:
		assert_bool(_player.start_roll(Vector2.UP)).is_true()
		await _ticks(30)
		_player.global_position = open
	await _ticks(40)
	assert_int(_player.roll_charges).is_equal(0)
	await get_tree().process_frame
	assert_bool(game.hud.rolls_held_shown()).is_true()
	assert_bool(bool(game.hud.sun_shown().hot)).is_true()
	_player.hp = 1
	assert_bool(_player.take_damage(1)).is_true()
	assert_bool(_player.is_defeated()).is_true()
	await _ticks(6)
	assert_float(glare.count).is_equal(glare.limit)
	assert_int(_player.roll_charges).is_equal(0)
	# the fall plays, then the game gets him up (game.gd _on_downed: the zone again, deferred, at `start`)
	for i in 600:
		if Zones.current != zone:
			break
		await get_tree().physics_frame
	assert_object(Zones.current).is_not_same(zone)
	await _ticks(4)
	var again: Zone = Zones.current
	assert_str(again.zone_id).is_equal(ZONE)
	var fresh := again.get_node("Glare") as Glare
	assert_object(fresh).is_not_same(glare)
	assert_bool(_player.is_defeated()).is_false()
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_float(_player.global_position.distance_to(again.spawn_position("start"))).is_less(1.0)
	assert_bool(fresh.in_shade).is_true()
	assert_float(fresh.count).is_equal(0.0)
	assert_bool(_player.roll_recharge_paused).is_false()
	await _ticks(int(_player.roll_recharge * 60.0) * _player.max_rolls + 10)
	assert_int(_player.roll_charges).is_equal(_player.max_rolls)
	assert_bool(_player.roll_recharge_paused).is_false()
	await get_tree().process_frame
	assert_bool(game.hud.rolls_held_shown()).is_false()
	assert_bool(bool(game.hud.sun_shown().hot)).is_false()

# --- the camps ---------------------------------------------------------------------------------------
## The dust runner is a road runner (enemies/road_runner.gd, unchanged) with the rusher's role and the runner's own
## strength, on a run along the road's middle between the wind pump and the wreck. The wagon wreck is the outline's
## camp, a shield bearer and two rushers, Codex's creatures unchanged. Every home is on its ground and out of notice
## of both arrivals, of the road by the gate and of Palm Spring's bank; the runner's whole run is out of notice of
## the wind pump's Look from wherever it is read; nothing's leash reaches the water-seller.
func test_the_camps_are_codexs_and_out_of_notice_of_every_arrival() -> void:
	_at_step(2)
	var plan := _plan()
	var zone := _go(ZONE)
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var plain := SliceEnemy.new()
	var base_hp := plain.max_hp
	var slice_script: Script = plain.get_script()
	plain.free()
	assert_int(zone.find_children("*", "Camp", true, false).size()).is_equal(2)
	assert_str((zone.get_node(RUNNER) as Camp).camp_id).is_equal("dust_runner")
	assert_str((zone.get_node(WRECK) as Camp).camp_id).is_equal("wagon_wreck")
	for id: String in ["dust_runner", "wagon_wreck"]:
		assert_array(Camp.rooms_of(id)).is_empty()
	var runners := _creatures(zone, RUNNER)
	assert_int(runners.size()).is_equal(1)
	var runner := runners[0] as RoadRunner
	assert_object(runner).is_not_null()
	assert_str(runner.role).is_equal("rusher")
	assert_int(runner.max_hp).is_equal(RoadRunner.STRENGTH)
	assert_int(runner.road.size()).is_equal(2)
	var run_room := _room(plan, "road_run")
	for p: Vector2 in runner.road:
		assert_bool(run_room.grow(-CREATURE_R).has_point(p)).is_true()
		assert_float(p.y).is_equal(run_room.get_center().y)
	assert_float(runner.road[0].distance_to(runner.road[1])).is_between(100.0 * PX, 160.0 * PX)
	var look := (zone.get_node("Actors/WindPump") as Node2D).global_position
	for p: Vector2 in runner.road:
		assert_float(p.distance_to(look)).is_greater(SliceEnemy.NOTICE + Interactable.REACH)
	var roles := []
	var wg := _room(plan, "wreck_ground")
	for c: SliceEnemy in _creatures(zone, WRECK):
		roles.append(c.role)
		assert_object(c.get_script()).is_same(slice_script)
		# a rusher's strength is the plain creature's; the shield bearer's is its role's own, more
		assert_bool(c.max_hp == base_hp if c.role == "rusher" else c.max_hp > base_hp).override_failure_message(String(c.name)).is_true()
		assert_bool(wg.grow(-_own_radius(c)).has_point(c.global_position)).override_failure_message("%s stands off its ground" % c.name).is_true()
	assert_array(roles).is_equal(["shield", "rusher", "rusher"])
	var seen := _reach(zone, zone.spawn_position("start"))
	var quiet: Array[Rect2] = [_room(plan, "road_gate"), _room(plan, "spring")]
	var seller := (zone.get_node(SELLER_SPRING) as Node2D).global_position
	var homes: Array = [runner.road[0], runner.road[1]]
	for c: SliceEnemy in _creatures(zone):
		assert_float(_own_radius(c)).is_equal(CREATURE_R)
		assert_bool(_fits(space, c.global_position, CREATURE_R + 1.0)).override_failure_message("%s stands against a solid" % c.name).is_true()
		assert_bool(_reached(seen, c.global_position, 9.0)).override_failure_message("%s cannot be walked to" % c.name).is_true()
		if not c is RoadRunner:
			homes.append(c.global_position)
	for home: Vector2 in homes:
		for r in quiet:
			assert_float(home.distance_to(_nearest(r, home))).override_failure_message("%s notices %s" % [home / PX, r]).is_greater(SliceEnemy.NOTICE)
		for sp: String in ["start", RIFT, "spring"]:
			assert_float(home.distance_to(zone.spawn_position(sp))).override_failure_message("%s notices the arrival %s" % [home / PX, sp]).is_greater(SliceEnemy.NOTICE)
		assert_float(home.distance_to(seller)).override_failure_message("a leash from %s reaches the water-seller" % (home / PX)).is_greater(SliceEnemy.LEASH)
		assert_float(home.distance_to((zone.get_node("Actors/PalmGroveWay") as Node2D).global_position)).is_greater(SliceEnemy.LEASH)

## Wherever the player's body fits, a creature's fits within 15 texels of the feet (docs/physics.md, rule 4), and
## wherever a creature can walk the player can too: nobody is wedged where the pilot or a player cannot come.
func test_no_spot_shelters_the_player_from_a_creature_and_none_holds_a_creature() -> void:
	_at_step(2)
	var zone := _go(ZONE)
	var home := (_creatures(zone, WRECK)[0] as Node2D).global_position
	for c in _creatures(zone):
		(c as Node).queue_free()
	await _ticks(2)
	var mine := _reach(zone, zone.spawn_position("start"))
	var theirs := _reach(zone, home, CREATURE_R, 0.0)
	assert_int(theirs.size()).is_greater(2000)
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
		var met := false
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				if mine.has(k + Vector2i(dx, dy)) and (Vector2(dx, dy) * STEP).length() <= 15.0:
					met = true
		assert_bool(met).override_failure_message("a creature fits at %s and the player cannot come within 15 texels" % (Vector2(k) * STEP / PX)).is_true()

# --- the quest ---------------------------------------------------------------------------------------
## The quest is the outline's row: main, started at the water-seller once The broken span is done in a build with
## the zone, five steps on the row's events in the row's order, 30 Glint and road_open:sunstone.
func test_the_quest_is_the_outlines_row() -> void:
	var def: Dictionary = Quests.defs[QUEST]
	assert_str(String(def.title)).is_equal("The dry road")
	assert_str(String(def.kind)).is_equal("main")
	assert_str(String(def.region)).is_equal("sunstone")
	assert_str(String(def.start.on)).is_equal("talk:water_seller")
	assert_dict(def.start["if"]).is_equal({"done": [SPAN], "flags": ["zone_built:drovers_road"]})
	assert_array((def.steps as Array).map(func(s: Dictionary) -> String: return String(s.id))).is_equal(STEPS)
	assert_array((def.steps as Array).map(func(s: Dictionary) -> String: return String(s.on))).is_equal(EVENTS)
	for i: int in STEPS.size():
		# only the two camps can be done early, and each is passed over when it has been
		assert_bool((def.steps[i] as Dictionary).has("done_if")).override_failure_message(STEPS[i]).is_equal(i == 2 or i == 3)
		assert_bool((def.steps[i] as Dictionary).has("if")).is_false()
		# no step sets a flag of its own: the water-seller's crossing is read from the quest's own step (CROSSED)
		assert_bool((def.steps[i] as Dictionary).has("set_flags")).override_failure_message(STEPS[i]).is_false()
	assert_dict(def.steps[2].done_if).is_equal({"flags": ["camp_cleared:dust_runner"]})
	assert_dict(def.steps[3].done_if).is_equal({"flags": ["camp_cleared:wagon_wreck"]})
	assert_bool(FileAccess.get_file_as_string("res://data/quests/a3_the_dry_road.json").contains("water_seller_crossed")).is_false()
	assert_int(int(def.rewards.glint)).is_equal(30)
	assert_array(def.rewards.flags).is_equal(["road_open:sunstone"])
	assert_int((def.rewards as Dictionary).size()).is_equal(2)
	# not before The broken span is done, at any of its steps; and only in a build with the zone
	for step: int in 5:
		SaveGame.reset()
		_before_telling()
		SaveGame.data.quests[SPAN] = {"state": "active", "step": step}
		if step == 3:
			SaveGame.data.flags.erase("camp_cleared:drovers_bridge")
		Quests.notify("talk:water_seller")
		assert_str(Quests.state(QUEST)).override_failure_message(str(step)).is_equal("active" if step == 4 else "none")
	SaveGame.reset()
	_after_span()
	Zones.table.erase(ZONE)
	assert_bool(Quests.notify("talk:water_seller")).is_false()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_bool(Quests.notify("talk:water_seller")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("active")

## No step can be skipped and none can be lost: at each step only its own event moves the quest, exactly one step;
## every other event of the strand moves nothing. The tracker names the step in every state. A camp freed early is
## passed over when its step is reached, and not before.
func test_no_step_is_skipped_and_the_tracker_names_each() -> void:
	for step: int in STEPS.size():
		_at_step(step)
		assert_str(Quests.tracked_text()).override_failure_message(str(step)).is_equal(TRACKER[step])
		for other: String in ["talk:water_seller", "talk:drovers_gate", "talk:palm_grove_way", "enter:rift_crossing", "enter:cogsworth",
				"enter:drovers_road", "talk:wind_pump", "camp:dust_runner", "camp:wagon_wreck", "talk:water_seller_spring", "camp:drovers_bridge"]:
			if other == EVENTS[step]:
				continue
			assert_bool(Quests.notify(other)).override_failure_message("%s moved step %s" % [other, STEPS[step]]).is_false()
			assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(STEPS[step])
		assert_bool(Quests.notify(EVENTS[step])).is_true()
		if step == STEPS.size() - 1:
			assert_str(Quests.state(QUEST)).is_equal("done")
		else:
			assert_str(Quests.current_step(QUEST).get("id", "")).is_equal(STEPS[step + 1])
		assert_bool(_crossed()).override_failure_message(str(step)).is_equal(step >= 3)
		SaveGame.reset()
	# the wreck freed before the runner: the runner's step still waits for the runner, then both are passed
	_at_step(1)
	SaveGame.set_flag("camp_cleared:wagon_wreck")
	assert_bool(Quests.notify("talk:wind_pump")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("dust_runner")
	assert_bool(_crossed()).is_false()
	SaveGame.set_flag("camp_cleared:dust_runner")
	assert_bool(Quests.notify("camp:dust_runner")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	assert_bool(_crossed()).is_true()
	# both freed before the pump is looked at: the Look is still next
	SaveGame.reset()
	_at_step(1)
	SaveGame.set_flag("camp_cleared:dust_runner")
	SaveGame.set_flag("camp_cleared:wagon_wreck")
	assert_bool(Quests.notify("talk:water_seller_spring")).is_false()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind_pump")

## The strand played: telling the water-seller the bridge is clear ends The broken span and starts The dry road in
## the one talk; the gate opens; the road, the wind pump's Look, the dust runner, the wreck, and the water-seller at
## Palm Spring, with the quest's own rewards and nothing else.
func test_the_dry_road_from_the_east_bank_to_palm_spring_with_its_own_rewards() -> void:
	_before_telling()
	SaveGame.data.glint = 0
	var rift := _go(RIFT, "bridgehead")
	await _ticks(2)
	var east := rift.get_node(SELLER_EAST) as Interactable
	var gate := rift.get_node("Doors/ToDroversRoad") as Door
	assert_bool(gate.is_open()).is_false()
	assert_bool(east.wants_talk()).is_true()
	assert_str(_said("water_seller")).contains("Clear? All of it")
	assert_str(_said("water_seller")).contains("Something runs the dry road past the wind pump")
	assert_str(_said("water_seller")).contains("mind the sun out there")
	var flags_before: Dictionary = (SaveGame.data.flags as Dictionary).duplicate()
	east.interact()
	assert_str(Quests.state(SPAN)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(30)                       # The broken span's own, once
	assert_bool(SaveGame.has_flag("rift_crossed")).is_true()
	assert_int((SaveGame.data.flags as Dictionary).size() - flags_before.size()).is_equal(1)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[0])
	await _ticks(2)
	assert_bool(gate.is_open()).is_true()
	assert_bool(east.wants_talk()).is_false()
	assert_bool(east.is_visible_in_tree()).is_true()
	assert_str(_said("water_seller")).contains("It stands open for you now")
	assert_str(_said("drovers_gate")).contains("swung back against the fence")
	assert_bool(Quests.notify("talk:water_seller")).is_false()
	# through the gate
	var zone := _go(gate.target_zone, gate.target_spawn)
	await _ticks(2)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wind_pump")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[1])
	var pump := zone.get_node("Actors/WindPump") as Interactable
	var hurdle := zone.get_node("Actors/PalmGroveWay") as Interactable
	var spring := zone.get_node(SELLER_SPRING) as Interactable
	assert_bool(pump.wants_talk()).is_true()
	assert_bool(hurdle.wants_talk()).is_false()
	assert_bool(spring.is_visible_in_tree()).is_false()
	assert_str(pump.verb).is_equal("Look")
	# the Look teaches the glare: the roll, the shade, the sun by the meter, and that it takes no heart
	var taught := _said("wind_pump")
	for word: String in ["your roll stops coming back", "shade", "small sun by your roll meter", "takes no heart"]:
		assert_str(taught).contains(word)
	pump.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("dust_runner")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[2])
	assert_bool(pump.wants_talk()).is_false()
	assert_str(_said("wind_pump")).contains("small sun by your roll meter")
	# the dust runner: Glint once, the beat, the wreck next
	assert_int(_creatures(zone, RUNNER).size()).is_equal(1)
	assert_int(_creatures(zone, WRECK).size()).is_equal(3)
	_free(zone, RUNNER)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:dust_runner")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wagon_wreck")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[3])
	assert_int(int(SaveGame.data.glint)).is_equal(30 + GlintCache.fight_glint("creature"))
	assert_str(String(Quests.beat("camp:dust_runner").get("title", ""))).is_equal("The dust runner is free")
	assert_bool(_crossed()).is_false()
	assert_bool(spring.is_visible_in_tree()).is_false()
	# the wreck: three more, the beat, and she is at Palm Spring
	_free(zone, WRECK)
	await _ticks(2)
	assert_bool(SaveGame.has_flag("camp_cleared:wagon_wreck")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	assert_str(Quests.tracked_text()).is_equal(TRACKER[4])
	assert_int(int(SaveGame.data.glint)).is_equal(30 + 4 * GlintCache.fight_glint("creature"))
	assert_int(GlintCache.pay_once("wagon_wreck/Shield1", "creature")).is_equal(0)
	assert_int(GlintCache.pay_once("dust_runner/Rusher1", "creature")).is_equal(0)
	assert_str(String(Quests.beat("camp:wagon_wreck").get("title", ""))).is_equal("The wagon wreck is clear")
	assert_bool(_crossed()).is_true()
	assert_bool(spring.is_visible_in_tree()).is_true()
	assert_bool(spring.wants_talk()).is_true()
	assert_str(_said("water_seller_spring")).contains("I came on behind you with the cart")
	var glint := int(SaveGame.data.glint)
	flags_before = (SaveGame.data.flags as Dictionary).duplicate()
	spring.interact()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)
	assert_bool(SaveGame.has_flag("road_open:sunstone")).is_true()
	assert_int((SaveGame.data.flags as Dictionary).size() - flags_before.size()).is_equal(1)
	assert_str(Quests.tracked_text()).is_equal("Palm Spring: " + AFTER_LEAD)
	await _ticks(1)
	assert_bool(spring.is_visible_in_tree()).is_true()
	assert_bool(spring.wants_talk()).is_true()   # the next talk offers both jobs
	assert_str(_said("water_seller_spring")).contains("The grove and the orchard are past the hurdle")
	assert_str(_said("palm_grove_way")).contains("That part of Palm Spring is not built yet")
	# the words are words: nobody here sells anything, and the Looks move nothing, cost nothing and pay nothing
	for speaker: String in ["water_seller_spring", "wind_pump", "palm_grove_way", "drovers_gate", "water_seller"]:
		assert_dict(Gear.offer(speaker)).override_failure_message(speaker).is_empty()
		glint = int(SaveGame.data.glint)
		assert_bool(Quests.notify("talk:" + speaker)).override_failure_message(speaker).is_false()
		assert_int(int(SaveGame.data.glint)).is_equal(glint)
	# a save that crossed the Rift before the road was built: her next talk on the east bank starts it
	SaveGame.reset()
	_after_span()
	assert_str(Quests.tracked_text()).is_equal("The Rift: " + MY_LEAD)
	rift = _go(RIFT, "bridgehead")
	await _ticks(2)
	east = rift.get_node(SELLER_EAST) as Interactable
	assert_bool(east.wants_talk()).is_true()
	assert_bool((rift.get_node("Doors/ToDroversRoad") as Door).is_open()).is_true()
	assert_str(_said("water_seller")).contains("You again, and the bridge still clear behind you")
	glint = int(SaveGame.data.glint)
	east.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	# the same save after its player walked through the open gate and freed both camps before she asked (the audit
	# of #602, F4): her words are true of a road already clear, the quest starts, and it runs on past both camps
	for freed: Array in [["dust_runner"], ["wagon_wreck"], ["dust_runner", "wagon_wreck"]]:
		SaveGame.reset()
		_after_span()
		for camp: String in freed:
			SaveGame.set_flag("camp_cleared:" + camp)
		var words := _said("water_seller")
		if freed.size() == 2:
			assert_str(words).contains("You again, and the dry road gone quiet behind you")
			assert_str(words).contains("look at the wind pump")
			assert_str(words).contains("Palm Spring's dry pool")
			for untrue: String in ["Something runs the dry road", "there are more of them", "Clear the road"]:
				assert_str(words).override_failure_message(untrue).not_contains(untrue)
		else:
			# one camp still stands: the road is not clear, and she says what she says to any older save
			assert_str(words).override_failure_message(str(freed)).contains("You again, and the bridge still clear behind you")
	assert_str(Quests.tracked_text()).is_equal("The Rift: " + MY_LEAD)
	rift = _go(RIFT, "bridgehead")
	await _ticks(2)
	east = rift.get_node(SELLER_EAST) as Interactable
	assert_bool(east.wants_talk()).is_true()
	glint = int(SaveGame.data.glint)
	east.interact()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("enter")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	assert_bool(_crossed()).is_false()
	assert_bool(Quests.notify("enter:drovers_road")).is_true()
	assert_bool(Quests.notify("talk:wind_pump")).is_true()
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	assert_bool(_crossed()).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)

## Going down on the road costs Glint, never progress: the game's own rule. A camp freed stays freed, and a downed
## player gets up by the gate, in shade, out of every creature's notice.
func test_a_camp_freed_stays_freed() -> void:
	_at_step(2)
	var zone := _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(4)
	_free(zone, RUNNER)
	await _ticks(2)
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone, RUNNER).size()).is_equal(0)
	assert_int(_creatures(zone, WRECK).size()).is_equal(3)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("wagon_wreck")
	_free(zone, WRECK)
	await _ticks(2)
	zone = _go(ZONE)
	await _ticks(2)
	assert_int(_creatures(zone).size()).is_equal(0)
	assert_str(Quests.current_step(QUEST).get("id", "")).is_equal("water_seller_spring")
	assert_bool(_room(_plan(), "road_gate").has_point(zone.spawn_position("start"))).is_true()
	assert_bool(_shade(zone, zone.spawn_position("start"))).is_true()

## Nothing that was said before is hidden: until the bridge is clear and she is told, the water-seller and the gate
## say exactly what they say in a build without the road, at every step of The broken span but its last, and the
## stationmaster says what he said in every state. Every line this strand adds to the two of them waits for the zone.
func test_no_earlier_line_of_the_water_seller_or_the_gate_is_hidden() -> void:
	var speakers: Array = ["water_seller", "stationmaster", "desert_train", "rails_end_train", "broken_span", "rift_waymark"]
	for step: int in 4:
		for early: bool in [false, true]:
			SaveGame.reset()
			_before_telling()
			SaveGame.data.quests[SPAN] = {"state": "active", "step": step}
			if not early:
				SaveGame.data.flags.erase("camp_cleared:drovers_bridge")
			var with: Array = speakers.map(func(s: String) -> String: return _said(s))
			Zones.table.erase(ZONE)
			var without: Array = speakers.map(func(s: String) -> String: return _said(s))
			Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
			assert_array(with).override_failure_message("%s %s" % [step, early]).is_equal(without)
			for line: String in with:
				assert_str(line).is_not_empty()
	# from her last step on, only she and the gate have new lines
	for state: int in STEPS.size() + 3:
		SaveGame.reset()
		if state == 0:
			_before_telling()
		elif state == 1:
			_after_span()
		elif state <= STEPS.size() + 1:
			_at_step(state - 2)
		else:
			_done()
		var others: Array = ["stationmaster", "desert_train", "rails_end_train", "broken_span", "rift_waymark", "moss_halt", "tinkerer"]
		var with: Array = others.map(func(s: String) -> String: return _said(s))
		Zones.table.erase(ZONE)
		var without: Array = others.map(func(s: String) -> String: return _said(s))
		Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
		assert_array(with).override_failure_message(str(state)).is_equal(without)
		assert_str(_said("water_seller")).is_not_empty()
		assert_str(_said("drovers_gate")).is_not_empty()
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/drovers_road.json"))
	for id: String in ["water_seller", "drovers_gate"]:
		for entry: Dictionary in file[id].entries:
			assert_bool((entry.get("if", {}).get("flags", []) as Array).has("zone_built:drovers_road")).override_failure_message(id).is_true()
			assert_int(int(entry.get("priority", 0))).is_greater(0)
	# and the Rift's own file is as it was written: this strand's lines are all in its own
	var rift_file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/rift_crossing.json"))
	assert_int((rift_file["water_seller"].entries as Array).size()).is_equal(7)
	assert_int((rift_file["drovers_gate"].entries as Array).size()).is_equal(1)

# --- the leads ---------------------------------------------------------------------------------------
## The Rift's lead ("the dry road ... is not built yet") gives way, in a build with the road, to one that sends a
## save back to the water-seller, keeping its first words; then the quest's steps; after it a lead that says the
## seller has work beyond the hurdle. Without the zone the Rift's lead stands. Both new leads stand before the Rift's, and
## a fixture with every quest done and no flags still shows act 1's end.
func test_the_leads_hand_on_from_the_rift() -> void:
	_after_span()
	assert_str(Quests.tracked_text()).is_equal("The Rift: " + MY_LEAD)
	assert_str(MY_LEAD).starts_with("Drover's bridge is clear and the Rift is crossed.")
	assert_str(RIFT_LEAD).starts_with("Drover's bridge is clear and the Rift is crossed.")
	Zones.table.erase(ZONE)
	assert_str(String(Quests.lead().text)).is_equal(RIFT_LEAD)
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Quests.notify("talk:water_seller")
	for step: int in STEPS.size():
		assert_str(Quests.tracked_text()).is_equal(TRACKER[step])
		Quests.notify(EVENTS[step])
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_str(Quests.tracked_text()).is_equal("Palm Spring: " + AFTER_LEAD)
	assert_str(AFTER_LEAD).contains("Ask the water-seller at Palm Spring about the grove")
	Zones.table.erase(ZONE)
	assert_str(String(Quests.lead().text)).is_equal(AFTER_LEAD)     # what was done stays done
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	var texts: Array = Quests.leads.map(func(l: Dictionary) -> String: return String(l.text))
	var rift_lead := texts.find(RIFT_LEAD)
	var journeyman := texts.find("The tinkerer's journeyman has come down to Crossroads. He is waiting on the burnt lot on the halt road")
	assert_int(rift_lead).is_greater(-1)
	assert_int(texts.find(AFTER_LEAD)).is_between(journeyman + 1, texts.find(MY_LEAD) - 1)
	assert_int(texts.find(MY_LEAD)).is_between(journeyman + 1, rift_lead - 1)
	# a fixture with every quest marked done and no flags set shows act 1's end, as before
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")

## One seen flag covers all four ends of the line. Each build names its furthest stop.
func test_act_2s_end_card_says_how_far_this_build_goes() -> void:
	var ends: Array = Quests.cards.filter(func(c: Dictionary) -> bool: return String(c.id) == "act2_end")
	assert_int(ends.size()).is_equal(4)
	var gulch: Dictionary = ends[0]
	var road: Dictionary = ends[1]
	var rift: Dictionary = ends[2]
	var bare: Dictionary = ends[3]
	assert_dict(gulch["if"]).is_equal({"flags": ["act2_done", "zone_built:dust_gulch"]})
	assert_str(String(gulch.text)).is_equal(String(road.text).replace("the edge of Palm Spring", "Dust Gulch"))
	assert_dict(road["if"]).is_equal({"flags": ["act2_done", "zone_built:drovers_road"]})
	assert_dict(rift["if"]).is_equal({"flags": ["act2_done", "zone_built:rift_crossing"]})
	assert_dict(bare["if"]).is_equal({"flags": ["act2_done"]})
	assert_str(String(road.text)).is_equal("Cogsworth is free and its great shard is home. The desert line west is the way on, after the Company's crates and the marshal who went with the last train. The journey there is not built yet past the edge of Palm Spring. The stationmaster at Cogsworth can run the desert line's train as far as the Rift.")
	assert_str(String(road.text)).not_contains("past the Rift")
	assert_str(String(road.text)).not_contains("The story goes on when it is")
	assert_str(String(rift.text)).contains("not built yet past the Rift")
	for key: String in ["id", "title", "subtitle", "seconds"]:
		assert_str(str(road[key])).override_failure_message(key).is_equal(str(gulch[key]))
		assert_str(str(road[key])).override_failure_message(key).is_equal(str(rift[key]))
		assert_str(str(road[key])).override_failure_message(key).is_equal(str(bare[key]))
	# The fan opens north. The orchard to the west is still shut.
	assert_str(_said("palm_grove_way")).contains("That part of Palm Spring is not built yet")
	_before_telling()
	SaveGame.data.flags.erase("seen:act2_end")
	assert_dict(Quests.due_card()).is_equal(gulch)
	Zones.table.erase("dust_gulch")
	assert_dict(Quests.due_card()).is_equal(road)
	Zones.table.erase(ZONE)
	assert_dict(Quests.due_card()).is_equal(rift)
	var rift_scene := String(Zones.table[RIFT])
	Zones.table.erase(RIFT)
	assert_dict(Quests.due_card()).is_equal(bare)
	Zones.table[RIFT] = rift_scene
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	assert_dict(Quests.due_card()).is_equal(road)
	SaveGame.set_flag("seen:act2_end")
	assert_dict(Quests.due_card()).is_empty()
	Zones.table.erase(ZONE)
	assert_dict(Quests.due_card()).is_empty()
	Zones.table[ZONE] = String(TestBuild.zones()[ZONE])
	Zones.table["dust_gulch"] = TestBuild.zones()["dust_gulch"]
	assert_dict(Quests.due_card()).is_empty()
	# before act 2 is done none is due
	SaveGame.data.flags.erase("seen:act2_end")
	SaveGame.data.flags.erase("act2_done")
	assert_str(String(Quests.due_card().get("id", ""))).is_not_equal("act2_end")

# --- the words ---------------------------------------------------------------------------------------
const SOUNDS := ["hear", "hears", "heard", "ring", "rings", "rang", "clank", "clanks", "clang", "rattle", "rattles",
	"hiss", "hisses", "roar", "roars", "thud", "boom", "rumble", "rumbles", "creak", "creaks", "tick", "ticking",
	"strikes", "whistle", "whistles", "bang", "sound", "sounds", "noise", "loud", "echo", "echoes", "groan", "groans",
	"squeal", "screech", "chime", "chimes", "knock", "knocks", "clatter", "clatters", "whine", "whines", "toot", "hoot",
	"steam", "chuff", "chuffs", "fizz", "fizzes", "whoosh", "crack", "cracks", "pop", "pops", "caw", "caws", "shriek",
	"shrieks", "howl", "howls", "moan", "moans"]

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/drovers_road.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for event: String in ["camp:dust_runner", "camp:wagon_wreck"]:
		var beat := Quests.beat(event)
		texts.append_array([String(beat.title), String(beat.subtitle)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains("zone_built:drovers_road") or cond.contains("road_open:sunstone"):
			texts.append_array([String(lead.title), String(lead.text)])
	texts.append_array([String(Quests.defs[QUEST].title), String(Quests.defs[QUEST].summary)])
	for step: Dictionary in Quests.defs[QUEST].steps:
		texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		texts.append(String(p.name))
	for card: Dictionary in Quests.cards:
		if JSON.stringify(card.get("if", {})).contains("zone_built:drovers_road"):
			texts.append_array([String(card.title), String(card.subtitle), String(card.text)])
	# the file's 5 names and 28 lines (the water-seller's 12 on the east bank, the gate's 3, the wind pump's 5, the
	# water-seller's 6 at Palm Spring and the hurdle's 2), the 2 beats' 4, the 2 leads' 4, the quest's title, summary
	# and 5 steps, the water-seller's stand-in name, and the 3 of act 2's card as a build with the road shows it
	assert_int(texts.size()).is_equal(5 + 12 + 3 + 5 + 6 + 2 + 4 + 4 + 2 + 5 + 1 + 3)
	var words := RegEx.create_from_string("[a-z]+")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")
		for m: RegExMatch in words.search_all(text.to_lower()):
			assert_bool(SOUNDS.has(m.get_string())).override_failure_message("\"%s\" claims a sound" % text).is_false()

# --- in the game itself ------------------------------------------------------------------------------
## In the whole game scene: the tag, the tracker, the beat and the save file; the HUD's sun beside the roll meter on
## this road and on no other zone, filling in the open, hot when the glare is on, clear of the meters and counted
## among the HUD's top pieces; and every talk spot and the door, with the feet at it, under none of them.
func test_in_the_game_itself_the_tag_the_beat_the_sun_and_the_file() -> void:
	_at_step(2)
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(RIFT, "far_pier")).is_true()
	await get_tree().create_timer(0.2).timeout
	assert_dict(game.hud.sun_shown()).is_empty()                         # the Rift is not under the sun
	var panels_before: int = game.hud.top_panels().size()
	assert_bool(Zones.go_to(ZONE, RIFT)).is_true()
	await _ticks(2)
	_player = game.player
	var zone: Zone = Zones.current
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free the dust runner on the road")
	var glare := zone.get_node("Glare") as Glare
	await get_tree().create_timer(0.6).timeout
	var sun: Dictionary = game.hud.sun_shown()
	assert_bool(sun.is_empty()).is_false()
	assert_bool(bool(sun.hot)).is_false()
	assert_float(float(sun.fill)).is_between(0.02, 0.2)
	assert_bool(game.hud.rolls_held_shown()).is_false()
	assert_int(game.hud.top_panels().size()).is_equal(panels_before + 1)
	var dial := game.hud.get_node("SunDial") as Control
	assert_bool(dial.is_visible_in_tree()).is_true()
	var dial_rect := dial.get_global_rect()
	assert_bool(Rect2(Vector2.ZERO, VIEW).encloses(dial_rect)).is_true()
	# beside the roll meter: right of its last icon, within a few texels of it, on its line, and over no heart, no
	# roll icon and no panel
	var icons: Array = game.hud.find_children("*", "TextureRect", true, false).filter(func(n: Node) -> bool: return (n as Control).is_visible_in_tree())
	var rolls: Array = icons.filter(func(n: Node) -> bool: return String((n as TextureRect).texture.resource_path).contains("roll_"))
	assert_int(rolls.size()).is_equal(_player.max_rolls)
	var last_roll := (rolls[rolls.size() - 1] as Control).get_global_rect()
	assert_float(dial_rect.position.x - last_roll.end.x).is_between(1.0, 8.0)
	assert_float(absf(dial_rect.get_center().y - last_roll.get_center().y)).is_less(2.0)
	for icon: Control in icons:
		assert_bool(icon.get_global_rect().intersects(dial_rect)).override_failure_message("the sun lies over %s" % icon.get_global_rect()).is_false()
	for panel: Node in game.hud.find_children("*", "PanelContainer", true, false):
		if (panel as Control).is_visible_in_tree():
			assert_bool((panel as Control).get_global_rect().intersects(dial_rect)).override_failure_message("the sun lies over the panel %s" % panel.name).is_false()
	glare.count = glare.limit - 0.05
	await get_tree().create_timer(0.3).timeout
	sun = game.hud.sun_shown()
	assert_bool(bool(sun.hot)).is_true()
	assert_float(float(sun.fill)).is_equal(1.0)
	assert_bool(_player.roll_recharge_paused).is_true()
	# on: the roll rims light up, steadily, and the dial keeps its box (its rays are drawn inside it)
	assert_bool(game.hud.rolls_held_shown()).is_true()
	for icon: TextureRect in rolls:
		assert_bool(icon.get_parent_control().modulate == Color.WHITE).is_true()
		assert_bool(icon.modulate == Color.WHITE and icon.self_modulate == Color.WHITE).is_true()
		var rim := icon.get_node("HeldRim") as Node2D
		assert_bool(rim.is_visible_in_tree()).is_true()
		assert_bool(rim.modulate.is_equal_approx(Glare.HOT)).is_true()
	assert_bool(dial.get_global_rect().is_equal_approx(dial_rect)).is_true()
	assert_bool(bool(dial.hot)).is_true()
	# the fights and the file
	_free(zone, RUNNER)
	await get_tree().create_timer(0.4).timeout          # the HUD writes the tracker on its own frame
	assert_str(String(game.hud.shown_text().banner)).is_equal("The dust runner is free")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Free the wagon wreck under the mesa")
	_free(zone, WRECK)
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().banner)).is_equal("The wagon wreck is clear")
	assert_str(String(game.hud.shown_text().quest_step)).is_equal("Meet the water-seller at Palm Spring's dry pool")
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for f: String in ["camp_cleared:dust_runner", "camp_cleared:wagon_wreck"]:
		assert_bool(on_disk.flags.has(f)).override_failure_message(f).is_true()
	assert_bool(on_disk.flags.has("water_seller_crossed")).is_false()     # her crossing is the quest's step, below
	assert_int(int(on_disk.quests[QUEST].step)).is_equal(4)
	# nothing of the glare is in the save: it is the zone's, counted afresh on every visit
	assert_bool(JSON.stringify(on_disk).contains("glare")).is_false()
	assert_bool(JSON.stringify(on_disk).contains("recharge")).is_false()
	var spots: Array = zone.find_children("*", "Interactable", true, false).filter(func(n: Node) -> bool: return (n as Node2D).is_visible_in_tree())
	spots.append(zone.get_node("Doors/ToRiftCrossing"))
	assert_int(spots.size()).is_equal(4)
	for spot: Node2D in spots:
		var on := Rect2(_view(zone, spot.global_position).position, VIEW)
		var at := spot.global_position - on.position
		# a talk spot 24 texels inside the picture; the door is the road's own east end, at the zone's edge
		assert_bool(Rect2(Vector2.ZERO, VIEW).grow(-6.0 if spot is Door else -24.0).has_point(at)).override_failure_message(String(spot.name)).is_true()
		for panel: Rect2 in game.hud.top_panels():
			assert_bool(panel.grow(6.0).has_point(at)).override_failure_message("%s is under the HUD at %s" % [spot.name, panel]).is_false()
			assert_bool(panel.has_point(at + Vector2(0, -26.0 * PX))).override_failure_message("%s's head is under the HUD at %s" % [spot.name, panel]).is_false()
	# back on the Rift the sun is gone from the HUD and the player is as he is everywhere. The zone is changed on a
	# physics step, as a door changes it: loaded from the idle step, a zone whose camp is already freed loses the
	# looks its dresser had just made for the creatures it removes (enemies/creature_dresser.gd adds them deferred,
	# after the idle step's deletions), which is the game's as it was and none of this strand's
	await _ticks(1)
	assert_bool(Zones.go_to(RIFT, "far_pier")).is_true()
	await get_tree().create_timer(0.3).timeout
	assert_dict(game.hud.sun_shown()).is_empty()
	assert_bool(game.player.roll_recharge_paused).is_false()
	assert_bool(game.hud.rolls_held_shown()).is_false()
