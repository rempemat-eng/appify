extends GdUnitTestSuite
## The barrow (docs/vision/regions/the-barrow.md; game/data/plans/the_barrow.json, tools/gen_the_barrow.py):
## in the test build only; the scene is what its plan writes; the moor's door and spawn; every place in it can
## be walked to and the seals shut what they shut until they open; the light rule (a brazier is lit by the
## player, catches, burns, burns low, goes out and is cold; the circle drawn is the circle that counts; the
## player's own glow is no light); the creatures of the dark are only hurt in light; each room's ask; Old Fang's
## pattern as the page tells it (never hurt in the dark, dazzled by a lunge that ends in light, the howl, the
## roar and phase 2, home and whole when left, freed at the end); The cut rope plays out on the scene and the
## shard goes home to the lantern; and the fight stepped through by a simulated player: winnable with no
## gear, not trivial with all of it, and not winnable without light.

const SAVE := "user://test_the_barrow_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const ROPE := "a1_the_cut_rope"
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0
const DT := 0.05
const HALL := ["HallBrazierNw", "HallBrazierNe", "HallBrazierSw", "HallBrazierSe"]

var _holder: Node2D
var _player: Player
var _errand: Brazier          ## the simulated player's errand: the spare brazier he has set out to strike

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
	Zones.table.erase("brackens")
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

func _barrow(spawn := "start") -> Zone:
	assert_bool(Zones.go_to("the_barrow", spawn)).is_true()
	return Zones.current

func _brazier(zone: Zone, id: String) -> Brazier:
	return zone.get_node("Actors/" + id) as Brazier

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

## The floor the player can walk to from `from` (a flood over a STEP grid), as {cell: true}.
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
func test_the_barrow_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has("the_barrow")).is_false()
	assert_str(String(TestBuild.zones().get("the_barrow", ""))).is_equal("res://zones/the_barrow/the_barrow.tscn")
	assert_bool(Quests.has_flag("zone_built:the_barrow")).is_true()
	var zone := _barrow()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	TestBuild.forced = false
	Zones.table.erase("the_barrow")
	assert_bool(Quests.has_flag("zone_built:the_barrow")).is_false()
	assert_bool(Zones.has_zone("the_barrow")).is_false()

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_the_barrow.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

func test_the_floor_that_is_drawn_is_the_floor_that_is_walked() -> void:
	# the walls are cut on the plan's 8 px grid (tools/gen_ice_caves.py wall_rects): a room off that grid is drawn
	# in one place and walled in another (the passage was, by 4 px: the audit's pilot found the edge)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/the_barrow.json"))
	for item: Dictionary in (plan.rooms as Array) + (plan.floor_extra as Array) + (plan.seals as Array):
		for v: float in item.rect:
			assert_int(int(v) % 8).override_failure_message("%s is off the 8 px grid: %s" % [item.id, item.rect]).is_equal(0)
	var zone := _barrow("passage")
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	for room: Dictionary in plan.rooms:
		var r := Rect2(room.rect[0], room.rect[1], room.rect[2], room.rect[3])
		for corner: Vector2 in [r.position + Vector2(5, 6), Vector2(r.end.x - 5, r.position.y + 6), r.end - Vector2(5, 3), Vector2(r.position.x + 5, r.end.y - 3)]:
			assert_bool(_stands(space, corner * 3.0)).override_failure_message("%s: its drawn floor is walled at %s" % [room.id, corner]).is_true()
		for outside: Vector2 in [Vector2(r.position.x - 3, r.get_center().y + 20), Vector2(r.end.x + 3, r.get_center().y + 20)]:
			assert_bool(_stands(space, outside * 3.0)).override_failure_message("%s: a body stands in its wall at %s" % [room.id, outside]).is_false()

func test_the_moor_arrives_just_inside_the_mouth_and_the_door_leads_back() -> void:
	var zone := _barrow("brackens")
	await _ticks(2)
	# the moor's door brings the player to the spawn "brackens", in the mouth's daylight
	assert_bool(zone.has_node("Spawns/brackens")).is_true()
	assert_vector(_player.global_position).is_equal(zone.spawn_position("brackens"))
	assert_bool(Dark.lit(get_tree(), _player.global_position)).is_true()
	var door := zone.get_node("Doors/ToBrackens") as Door
	assert_str(door.target_zone).is_equal("brackens")
	assert_str(door.target_spawn).is_equal("the_barrow")
	assert_float(door.global_position.distance_to(zone.spawn_position("brackens"))).is_less(40.0 * 3.0)
	# the arrival is no step onto the door
	var shape := door.get_node("Shape") as CollisionShape2D
	var trigger: Rect2 = shape.global_transform * shape.shape.get_rect()
	assert_bool(trigger.grow(PLAYER_R + 6.0).has_point(_player.global_position)).is_false()
	# in a build without the moor the way out is shut; with the moor in the table, as in the test build, it is open
	assert_bool(Zones.has_zone("brackens")).is_true()
	assert_bool(door.is_open()).is_true()
	var moor_scene := String(Zones.table["brackens"])
	Zones.table.erase("brackens")
	assert_bool(door.is_open()).is_false()
	Zones.table["brackens"] = moor_scene
	assert_bool(door.is_open()).is_true()

func test_the_moors_mouth_leads_in_and_the_barrows_door_leads_back_with_both_built() -> void:
	# both zones of the strand in one build (the test build's own table): the well looked at, the moor's mouth is
	# open and says so, its door brings the player to the barrow's mouth, and the barrow's door back to the moor
	assert_bool(Zones.has_zone("brackens")).is_true()
	assert_bool(Zones.has_zone("the_barrow")).is_true()
	_finish(SLICE + ["a1_the_scattered_flock"])
	SaveGame.set_flag("first_night_won")
	SaveGame.data.quests[ROPE] = {"state": "active", "step": 1}
	assert_bool(Zones.go_to("brackens", "the_barrow")).is_true()
	var moor := Zones.current
	await _ticks(2)
	var mouth := moor.get_node("Doors/ToTheBarrow") as Door
	assert_bool(mouth.is_open()).is_true()
	assert_bool(moor.get_node("Props/If_barrow_unbuilt").visible).is_false()
	assert_bool(moor.get_node("Props/If_barrow_unasked").visible).is_false()
	# the mouth's "still shut" lines do not show in a build that has the barrow
	var said := " ".join(Dialogue.lines_for("barrow_mouth"))
	assert_str(said).contains("The way in is open")
	assert_str(said).not_contains("still shut")
	assert_str(said).not_contains("goes on when it opens")
	var seen := _reach(moor, moor.spawn_position("the_barrow"))
	assert_bool(_reached(seen, mouth.global_position, 18.0)).override_failure_message("the mouth cannot be walked into").is_true()
	# in
	assert_bool(Zones.go_to(mouth.target_zone, mouth.target_spawn)).is_true()
	var barrow := Zones.current
	assert_str(barrow.zone_id).is_equal("the_barrow")
	assert_vector(_player.global_position).is_equal(barrow.spawn_position("brackens"))
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("rooms")
	assert_str(String(SaveGame.data.zone)).is_equal("the_barrow")
	await _ticks(2)
	var back := barrow.get_node("Doors/ToBrackens") as Door
	assert_bool(back.is_open()).is_true()
	seen = _reach(barrow, barrow.spawn_position("brackens"))
	assert_bool(_reached(seen, back.global_position, 18.0)).override_failure_message("the door back cannot be walked into").is_true()
	# and out again, beside the mouth, clear of its trigger (no ping-pong)
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	moor = Zones.current
	assert_str(moor.zone_id).is_equal("brackens")
	assert_vector(_player.global_position).is_equal(moor.spawn_position("the_barrow"))
	var shape := (moor.get_node("Doors/ToTheBarrow") as Door).get_node("Shape") as CollisionShape2D
	var trigger: Rect2 = shape.global_transform * shape.shape.get_rect()
	assert_bool(trigger.grow(PLAYER_R + 6.0).has_point(_player.global_position)).is_false()
	# the strand done, the mouth stands open and says so
	SaveGame.data.quests[ROPE] = {"state": "done", "step": Quests.defs[ROPE].steps.size()}
	assert_str(" ".join(Dialogue.lines_for("barrow_mouth"))).contains("stands open")
	assert_bool((moor.get_node("Doors/ToTheBarrow") as Door).is_open()).is_true()

func test_the_strands_leads_and_cards_with_both_zones_built() -> void:
	# through the strand no moment is left without a line on the tracker, and Old Fang's freeing has its card
	# (the Frostline's strand runs beside this one and its leads come first in the list: it is taken as far as
	# the ice caves' door here, with Under the snout under way, so what the Brackens' leads say can be read)
	_finish(SLICE + ["a1_the_torn_roof", "a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_training_yard", "a1_the_choked_well"])
	SaveGame.set_flag("first_night_won")
	SaveGame.set_flag("shard_home:woodland")
	assert_str(Quests.lead().get("text", "")).contains("A drover is stuck at the Brackens gap")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).contains("Free the drover's flock")
	SaveGame.set_flag("camp_cleared:gap_flock")
	Quests.notify("camp:gap_flock")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).contains("Look at the drove well")
	Quests.notify("talk:drove_well")
	assert_str(Quests.tracked_text()).contains("Go into the barrow on the Fold spur")
	Quests.notify("enter:the_barrow")
	assert_str(Quests.tracked_text()).contains("Free the shardstruck in the barrow")
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	Quests.notify("camp:barrow_rooms")
	assert_str(Quests.tracked_text()).contains("Free Old Fang")
	var beats: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/leads.json")).beats
	assert_str(String(beats.get("camp:old_fang", {}).get("title", ""))).is_equal("Old Fang is free")
	SaveGame.set_flag("camp_cleared:old_fang")
	Quests.notify("camp:old_fang")
	assert_str(Quests.tracked_text()).contains("Take the great shard")
	Quests.notify("talk:barrow_shard")
	assert_str(Quests.tracked_text()).contains("Set the shard in the lantern")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(ROPE)).is_equal("done")
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).contains("ram")
	SaveGame.set_flag("camp_cleared:spur_tor")
	Quests.notify("camp:spur_tor")
	Quests.notify("talk:iona")
	assert_str(Quests.state("a1_the_road_west")).is_equal("done")
	assert_bool(SaveGame.has_flag("folk:iona")).is_true()
	# two shards home: the Frostline's lead or quest takes the tracker; with all three, in a build without the
	# circle's trial, the circle is still asleep and the lantern does not start a quest that could only wait
	SaveGame.set_flag("shard_home:frostline")
	_finish(["a1_under_the_snout", "a1_a_cup_by_the_stove"])
	var trial := String(Zones.table["circle_trial"])
	Zones.table.erase("circle_trial")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("none")
	assert_str(Quests.lead().get("text", "")).contains("The stone circle is still asleep")
	assert_str(" ".join(Dialogue.lines_for("shard_lantern"))).contains("Three great shards hum together")
	# the test build has the trial (6 Dec, docs/vision/regions/circle-trial.md): the lead sends the player to the
	# lantern, and The circle wakes starts there
	Zones.table["circle_trial"] = trial
	assert_str(Quests.lead().get("text", "")).contains("Look at the lantern on the square")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("active")
	assert_str(Quests.tracked_text()).contains("Carry the lantern's light to the stone circle")

# --- the place --------------------------------------------------------------------------------------
func test_every_place_can_be_walked_to_and_the_seals_hold_until_they_open() -> void:
	var zone := _barrow()
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("start"))
	for sp in ["passage", "chamber"]:
		assert_bool(_reached(seen, zone.spawn_position(sp), 12.0)).override_failure_message("spawn %s" % sp).is_true()
	for path in ["Actors/BarrowPrints", "Actors/BarrowCarving", "Actors/PassageBrazier", "Actors/ChamberBrazierS",
			"Actors/ChamberBrazierE", "Actors/ChamberBrazierW"]:
		var it := zone.get_node(path) as Interactable
		assert_bool(_reached(seen, it.global_position, it.reach() - PLAYER_R)).override_failure_message("%s cannot be walked to" % path).is_true()
	for camp in ["BarrowPassageCamp", "BarrowRoomsCamp"]:
		for e in zone.get_node("Actors/" + camp).get_children():
			if e is SliceEnemy:
				assert_bool(_reached(seen, (e as Node2D).global_position, 40.0)).is_true()
	# the hall's gate stands until the chamber's three are freed: the chamber cannot be run past to Old Fang
	var fang := zone.get_node("Actors/OldFangCamp/OldFang") as OldFang
	assert_bool(_reached(seen, zone.spawn_position("threshold"), 12.0)).override_failure_message("the gate is open").is_false()
	assert_bool(_reached(seen, fang.global_position, 40.0)).override_failure_message("the hall is open before the chamber").is_false()
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	Village.changed.emit("camp_cleared:barrow_rooms")
	await _ticks(2)
	seen = _reach(zone, zone.spawn_position("start"))
	for sp in ["threshold", "hall"]:
		assert_bool(_reached(seen, zone.spawn_position(sp), 12.0)).override_failure_message("spawn %s" % sp).is_true()
	for path in HALL.map(func(n: String) -> String: return "Actors/" + n):
		var it := zone.get_node(path) as Interactable
		assert_bool(_reached(seen, it.global_position, it.reach() - PLAYER_R)).override_failure_message("%s cannot be walked to" % path).is_true()
	# the threshold is outside the arena: standing there does not wake him
	assert_bool(fang.arena_global().grow(OldFang.ARENA_SLACK).has_point(zone.spawn_position("threshold"))).is_false()
	assert_bool(fang.arena_global().has_point(zone.spawn_position("hall"))).is_true()
	# there is no way round the rooms (the dig of the first version was longer than the rooms it went round, and is
	# gone): from the mouth to the hall's doorway is one straight line, and it is short
	assert_object(zone.get_node_or_null("Actors/SlabBar")).is_null()
	var way := zone.spawn_position("start").distance_to(zone.spawn_position("threshold")) / 3.0
	assert_float(way / 26.0).override_failure_message("the walk back to the hall is %.0f px" % way).is_less(16.0)

# --- light and dark ---------------------------------------------------------------------------------
func test_the_barrow_is_dark_but_for_the_daylight_at_its_mouth_and_the_player_is_always_seen() -> void:
	var zone := _barrow()
	await _ticks(2)
	var dark := zone.get_node("Dark") as Dark
	assert_object(dark).is_not_null()
	assert_float(dark.color.get_luminance()).is_less(0.25)
	# daylight at the mouth; nothing else burns on arrival
	assert_bool(Dark.lit(get_tree(), zone.spawn_position("start"))).is_true()
	for sp in ["passage", "chamber", "threshold", "hall"]:
		assert_bool(Dark.lit(get_tree(), zone.spawn_position(sp))).override_failure_message("%s is lit on arrival" % sp).is_false()
	for b in get_tree().get_nodes_in_group("brazier"):
		assert_bool((b as Brazier).burning()).is_false()
	# the player's own glow goes with him and is no light for any rule
	_player.global_position = zone.spawn_position("chamber")
	await get_tree().process_frame
	await get_tree().process_frame
	var glow := dark.get_node("Glow") as PointLight2D
	assert_bool(glow.visible).is_true()
	assert_float(glow.global_position.distance_to(_player.global_position)).is_less(30.0)
	assert_bool(glow.is_in_group(Dark.GROUP)).is_false()
	assert_bool(Dark.lit(get_tree(), _player.global_position)).is_false()
	# what must be seen in the dark draws unshaded: the dark's colour and the lights leave it alone
	assert_int(Dark.unshaded().light_mode).is_equal(CanvasItemMaterial.LIGHT_MODE_UNSHADED)

func test_a_brazier_is_lit_by_the_player_catches_burns_low_goes_out_and_is_cold() -> void:
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	b.set_physics_process(false)             # stepped by hand below
	assert_str(b.verb).is_equal("Light")
	assert_str(b.state).is_equal("out")
	assert_bool(b.can_light()).is_true()
	assert_bool(b.usable()).is_true()
	var foot := b.global_position
	assert_bool(b.lights(foot)).is_false()
	# the player's interact strikes the spark: no dialogue, no quest event, nothing paid
	var glint := int(SaveGame.data.glint)
	b.interact()
	assert_bool(Dialogue.busy).is_false()
	assert_str(b.state).is_equal("kindling")
	assert_bool(b.usable()).is_false()                         # no prompt while it catches or burns
	assert_bool(b.lights(foot)).is_false()
	b.step(Brazier.KINDLE - 0.05)
	assert_bool(b.burning()).is_false()
	b.step(0.1)
	assert_bool(b.burning()).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	# the circle that counts is the circle its light draws: `radius` texels round its foot, to the texel
	assert_float(b.radius).is_equal(32.0 * 3.0)
	assert_bool(b.lights(foot + Vector2(b.radius, 0))).is_true()
	assert_bool(b.lights(foot + Vector2(b.radius + 1.0, 0))).is_false()
	assert_bool(Dark.lit(get_tree(), foot + Vector2(0, -b.radius))).is_true()
	var lamp := b.get_node("Light") as PointLight2D
	assert_bool(lamp.visible).is_true()
	assert_float(lamp.texture.get_size().x * 0.5).is_equal(b.radius)
	assert_bool((b.get_node("Flame") as Node2D).visible).is_true()
	# a burning brazier cannot be fed, and takes no prompt
	assert_bool(b.kindle()).is_false()
	assert_bool(b.usable()).is_false()
	# it burns `burn` seconds, the last LOW of them low (the same circle, dimmer), then is out and cold
	b.step(b.burn - Brazier.LOW - 0.2)
	assert_bool(b.low()).is_false()
	b.step(0.3)
	assert_bool(b.low()).is_true()
	assert_bool(b.lights(foot + Vector2(b.radius, 0))).is_true()
	assert_float(lamp.energy).is_less(0.8)
	b.step(Brazier.LOW)
	assert_bool(b.burning()).is_false()
	assert_bool(lamp.visible).is_false()
	assert_bool(b.lights(foot)).is_false()
	assert_bool(b.can_light()).is_false()
	assert_bool(b.kindle()).is_false()
	b.step(Brazier.COLD - 0.2)
	assert_bool(b.can_light()).is_false()
	b.step(0.3)
	assert_bool(b.can_light()).is_true()
	assert_bool(b.kindle()).is_true()
	# nothing is saved: every brazier is out again when the zone loads
	b.catch_fire()
	zone = _barrow("passage")
	await _ticks(2)
	assert_bool(_brazier(zone, "PassageBrazier").burning()).is_false()

func test_the_prompt_lights_it_through_the_players_focus() -> void:
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	_player.global_position = b.global_position + Vector2(0, 42)
	await _ticks(4)
	assert_object(_player.focus).is_same(b)
	_player.focus.interact()
	assert_str(b.state).is_equal("kindling")
	await _ticks(3)
	# catching, it lets the prompt go (to the carving beside it, for a player standing in reach of both)
	assert_object(_player.focus).is_not_same(b)
	_player.global_position = b.global_position + Vector2(40, 12)
	await _ticks(4)
	assert_object(_player.focus).is_same(zone.get_node("Actors/BarrowCarving"))
	# its prompt reaches as far as every prompt's does: the shared reach, 20 world px round it. (The prompt is E or
	# the pad's Y; nothing in the game takes a prompt by touch yet, so this is no touch target.)
	assert_float(b.reach()).is_greater_equal(Interactable.REACH)

func test_reduced_motion_holds_the_light_and_the_flame_still() -> void:
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	b.set_physics_process(false)
	b.catch_fire()
	var lamp := b.get_node("Light") as PointLight2D
	var seen := {}
	for i in 40:
		b.step(0.07)
		seen[snappedf(lamp.energy, 0.001)] = true
	assert_int(seen.size()).override_failure_message("the light does not flicker with motion on").is_greater(1)
	SaveGame.data.settings["reduced_motion"] = true
	seen.clear()
	b.catch_fire()
	for i in 40:
		b.step(0.07)
		seen[snappedf(lamp.energy, 0.001)] = true
	assert_int(seen.size()).override_failure_message("the light flickers under reduced motion: %s" % [seen.keys()]).is_equal(1)
	# burning low is a steady dimmer light, not a flicker
	b.step(b.burn - 40 * 0.07 - Brazier.LOW + 0.5)
	seen.clear()
	for i in 20:
		b.step(0.07)
		seen[snappedf(lamp.energy, 0.001)] = true
	assert_bool(b.low()).is_true()
	assert_array(seen.keys()).is_equal([snappedf(Brazier.LOW_ENERGY, 0.001)])

func test_a_creature_of_the_dark_is_only_hurt_in_light_and_a_shot_in_the_dark_brings_it() -> void:
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	var c := zone.get_node("Actors/BarrowPassageCamp/Rusher1") as DarkCreature
	c.set_physics_process(false)
	c.target = _player
	# its eyes and its wind-up's lines are children that draw unshaded; the lines show only while it winds up
	assert_object((c.get_node("Eyes") as Node2D).material).is_same(Dark.unshaded())
	assert_object((c.get_node("Tell") as Node2D).material).is_same(Dark.unshaded())
	assert_bool((c.get_node("Tell") as Node2D).visible).is_false()
	c.hsm.dispatch(&"windup")
	c.hsm.update(0.0)
	assert_str(c.state).is_equal("windup")
	assert_bool((c.get_node("Tell") as Node2D).visible).is_true()
	c.hsm.dispatch(&"idle")
	c.hsm.update(0.0)
	assert_str(c.state).is_equal("idle")
	assert_bool((c.get_node("Tell") as Node2D).visible).is_false()
	_player.global_position = b.global_position + Vector2(40, 0)
	assert_bool(c.in_light()).is_false()
	assert_str(c.state).is_equal("idle")
	var glances := [0]
	c.glanced.connect(func() -> void: glances[0] += 1)
	# from the brazier it is further off than a shot wakes any creature (SliceEnemy.WAKE): the arrow glances, it sleeps on
	assert_float(_player.global_position.distance_to(c.global_position)).is_greater(SliceEnemy.WAKE)
	assert_bool(c.take_hit(1, Vector2.UP)).is_false()
	assert_int(glances[0]).is_equal(1)
	assert_str(c.state).is_equal("idle")
	# from nearer, still in the dark: it glances, and it heard the shot and comes
	_player.global_position = c.global_position + Vector2(0, SliceEnemy.WAKE - 12.0)
	assert_bool(Dark.lit(get_tree(), _player.global_position)).is_false()
	assert_bool(c.take_hit(1, Vector2.UP)).is_false()
	assert_int(c.hp).is_equal(c.max_hp)
	assert_int(glances[0]).is_equal(2)
	assert_str(c.state).is_equal("approach")
	# in the brazier's light the same arrow counts
	b.catch_fire()
	c.global_position = b.global_position + Vector2(0, -60)
	assert_bool(c.in_light()).is_true()
	assert_bool(c.take_hit(1, Vector2.UP)).is_true()
	assert_int(c.hp).is_equal(c.max_hp - 1)
	# light is asked at the middle of its body, so what looks lit is what is hurt: at the circle's south rim, its
	# feet outside and its body in, the arrow counts; at the north rim, its feet in and its body out, it glances
	c.global_position = b.global_position + Vector2(0, b.radius + 9.0)
	assert_bool(b.lights(c.global_position)).is_false()
	assert_bool(c.in_light()).is_true()
	assert_bool(c.take_hit(1, Vector2.UP)).is_true()
	c.hp = c.max_hp - 1
	c.global_position = b.global_position + Vector2(0, -(b.radius - 6.0))
	assert_bool(b.lights(c.global_position)).is_true()
	assert_bool(c.in_light()).is_false()
	assert_bool(c.take_hit(1, Vector2.UP)).is_false()
	# a step outside the circle and it glances again
	c.global_position = b.global_position + Vector2(0, -(b.radius + 6.0))
	assert_bool(c.take_hit(1, Vector2.UP)).is_false()
	assert_int(c.hp).is_equal(c.max_hp - 1)
	# freed in the light, its camp pays as any creature's does
	c.global_position = b.global_position + Vector2(0, -60)
	var glint := int(SaveGame.data.glint)
	assert_bool(c.take_hit(c.hp, Vector2.UP)).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:barrow_passage")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint + GlintCache.fight_glint("creature"))

func test_a_creature_that_stands_lit_never_clinks_for_being_asleep() -> void:
	# the chamber's west rusher sleeps 24 px from the west brazier. Lit there and shot from further off than a
	# shot wakes a sleeper (SliceEnemy.WAKE), it clinked while standing in plain light. Now the arrow wakes it and counts
	SaveGame.set_flag("camp_cleared:barrow_passage")
	var zone := _barrow("chamber")
	await _ticks(2)
	var west := _brazier(zone, "ChamberBrazierW")
	west.catch_fire()
	var c := zone.get_node("Actors/BarrowRoomsCamp/Rusher1") as DarkCreature
	c.set_physics_process(false)
	c.target = _player
	assert_bool(c.in_light()).is_true()
	assert_str(c.state).is_equal("idle")
	_player.global_position = c.global_position + Vector2(40, SliceEnemy.WAKE + 30.0)
	assert_float(_player.global_position.distance_to(c.global_position)).is_between(SliceEnemy.WAKE, Arrow.SPEED * Arrow.LIFETIME)
	assert_float(c.home.distance_to(_player.global_position)).is_less(SliceEnemy.LEASH)
	var glances := [0]
	c.glanced.connect(func() -> void: glances[0] += 1)
	assert_bool(c.take_hit(1, Vector2.UP)).is_true()
	assert_int(glances[0]).is_equal(0)
	assert_int(c.hp).is_equal(c.max_hp - 1)
	assert_str(c.state).is_equal("approach")
	# unlit, the same shot from the same place is the old rule: a clink, and it sleeps on
	var e := zone.get_node("Actors/BarrowRoomsCamp/Rusher2") as DarkCreature
	e.set_physics_process(false)
	e.target = _player
	_player.global_position = e.global_position + Vector2(-40, SliceEnemy.WAKE + 30.0)
	assert_bool(e.in_light()).is_false()
	assert_bool(e.take_hit(1, Vector2.UP)).is_false()
	assert_str(e.state).is_equal("idle")

func test_burning_low_warns_in_time_to_reach_the_farthest_next_brazier() -> void:
	# who leaves a brazier as it starts to burn low (from anywhere in its circle's near half) reaches the prompt of
	# the farthest other brazier of the room and has it alight before the first is out
	SaveGame.set_flag("camp_cleared:barrow_passage")
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	var zone := _barrow("chamber")
	await _ticks(2)
	var walk := _player.walk_speed
	for room: Array in [["ChamberBrazierS", "ChamberBrazierE", "ChamberBrazierW"], HALL]:
		for a: String in room:
			for b: String in room:
				if a == b:
					continue
				var from := _brazier(zone, a)
				var to := _brazier(zone, b)
				var steps := from.global_position.distance_to(to.global_position) + 48.0 - (Interactable.REACH + PLAYER_R)
				var needs := steps / walk + Brazier.KINDLE
				assert_float(needs).override_failure_message("%s to %s takes %.1f s, the warning is %.1f s" % [a, b, needs, Brazier.LOW]).is_less(Brazier.LOW)
				assert_float(from.burn).is_greater(Brazier.LOW * 1.5)

# --- each room's ask --------------------------------------------------------------------------------
func test_the_passage_lets_the_player_light_the_brazier_before_the_eyes_come() -> void:
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	var c := zone.get_node("Actors/BarrowPassageCamp/Rusher1") as DarkCreature
	# everywhere the brazier's prompt reaches is further from the creature than it notices (the light comes
	# first), and inside its leash (it comes to whoever stands at the brazier)
	var seen := _reach(zone, zone.spawn_position("passage"))
	var spots := 0
	for k: Vector2i in seen:
		var at := Vector2(k) * STEP
		if at.distance_to(b.global_position) <= b.reach() - PLAYER_R:
			spots += 1
			assert_float(at.distance_to(c.home)).override_failure_message("noticed from the brazier at %s" % at).is_greater(SliceEnemy.NOTICE)
			assert_float(at.distance_to(c.home)).override_failure_message("out of its leash at %s" % at).is_less(SliceEnemy.LEASH)
			assert_bool(b.global_position.distance_to(at) < b.radius).is_true()
	assert_int(spots).is_greater(3)
	# the carving beside the brazier says the rule without a word of instruction
	var carving := zone.get_node("Actors/BarrowCarving") as Interactable
	assert_float(carving.global_position.distance_to(b.global_position)).is_less(b.radius + Interactable.REACH)
	assert_str(" ".join(Dialogue.lines_for("barrow_carving"))).contains("ring of flame")

func test_the_chamber_asks_for_light_kept_alight() -> void:
	_finish(SLICE + ["a1_the_scattered_flock"])
	SaveGame.data.quests[ROPE] = {"state": "active", "step": 2}
	var zone := _barrow("chamber")
	await _ticks(2)
	var camp := zone.get_node("Actors/BarrowRoomsCamp") as Camp
	var three: Array = camp.get_children().filter(func(c: Node) -> bool: return c is DarkCreature)
	assert_int(three.size()).is_equal(3)
	var hp := 0
	for c: DarkCreature in three:
		hp += c.max_hp
	var braziers: Array[Brazier] = [_brazier(zone, "ChamberBrazierS"), _brazier(zone, "ChamberBrazierE"), _brazier(zone, "ChamberBrazierW")]
	# from the door the first brazier is in reach before any of the three notices
	var first := braziers[0]
	var door := zone.spawn_position("chamber")
	for c: DarkCreature in three:
		assert_float(door.distance_to(c.home)).is_greater(SliceEnemy.NOTICE)
	assert_float(door.distance_to(first.global_position)).is_less(SliceEnemy.NOTICE * 0.5)
	# every brazier stands where all three can come to it: its foot is inside each one's leash, with room
	for b in braziers:
		for c: DarkCreature in three:
			assert_float(c.home.distance_to(b.global_position)).override_failure_message("%s cannot come to %s" % [c.name, b.name]).is_less(SliceEnemy.LEASH - 30.0)
	# one brazier does not carry the room: the chamber's burn 12 s, and 16 strength at an arrow every 0.65 s is
	# 10 s if every arrow counted and none was dodged for (test_the_barrow_played.gd plays it: a second is lit)
	assert_float(first.burn).is_equal(12.0)
	assert_float(float(hp) * 0.65).is_greater(first.burn * 0.8)
	# and the braziers' circles do not make one lit room: between any two there is dark to cross
	for i in braziers.size():
		for j in range(i + 1, braziers.size()):
			assert_float(braziers[i].global_position.distance_to(braziers[j].global_position)).is_greater(braziers[i].radius + braziers[j].radius)
	# freeing the three opens the hall's gate
	assert_bool(zone.get_node("Props/If_hall_gate").visible).is_true()
	first.catch_fire()
	for c: DarkCreature in three:
		c.set_physics_process(false)
		c.target = _player
		_player.global_position = first.global_position + Vector2(40, 0)
		c.global_position = first.global_position + Vector2(-40, 0)
		assert_bool(c.take_hit(c.hp * 2, Vector2.LEFT)).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:barrow_rooms")).is_true()
	await _ticks(2)
	assert_bool(zone.get_node("Props/If_hall_gate").visible).is_false()

## Brings `c` (woken, coming for the player at `stand`) to its wind-up with its own steps and its own steering,
## moved as its velocity says (the room has no solid in its way), and returns where it winds up; Vector2.INF when
## it has not wound up after `limit` seconds.
func _winds_up_at(c: DarkCreature, stand: Vector2, limit := 12.0) -> Vector2:
	c.set_physics_process(false)
	c.target = _player
	_player.global_position = stand
	c.hear_alert(stand)
	var t := 0.0
	while c.state != "windup" and t < limit:
		c.step(1.0 / 60.0)
		c.global_position += c.velocity / 60.0
		t += 1.0 / 60.0
	return c.global_position if c.state == "windup" else Vector2.INF

func test_whoever_stands_behind_a_lit_brazier_is_struck_at_from_inside_its_light() -> void:
	# the rooms' answer, with the creatures' own behaviour: they come for the player wherever he stands, so he
	# stands where they must cross a light to reach him, and there every arrow counts
	var zone := _barrow("passage")
	await _ticks(2)
	var b := _brazier(zone, "PassageBrazier")
	b.set_physics_process(false)
	b.burn = 600.0
	b.catch_fire()
	var c := zone.get_node("Actors/BarrowPassageCamp/Rusher1") as DarkCreature
	var at := _winds_up_at(c, b.global_position + Vector2(42, 42))
	assert_bool(at != Vector2.INF).override_failure_message("the passage's creature never winds up").is_true()
	assert_bool(c.in_light()).override_failure_message("it winds up in the dark at %s" % at).is_true()
	assert_bool(c.take_hit(1, Vector2.UP)).is_true()
	# and where it lands after its strike is in the light too: the arrow as it recovers counts
	var t := 0.0
	while c.state != "recover" and t < 3.0:
		c.step(1.0 / 60.0)
		c.global_position += c.velocity / 60.0
		t += 1.0 / 60.0
	assert_str(c.state).is_equal("recover")
	assert_bool(c.in_light()).is_true()
	# the chamber: from the stand behind the door's brazier the west rusher and the shield bearer both wind up in
	# its light; the east rusher will not come that far (its leash), and winds up in the east brazier's light
	SaveGame.set_flag("camp_cleared:barrow_passage")
	zone = _barrow("chamber")
	await _ticks(2)
	var south := _brazier(zone, "ChamberBrazierS")
	var east := _brazier(zone, "ChamberBrazierE")
	for lit: Brazier in [south, east]:
		lit.set_physics_process(false)
		lit.burn = 600.0
		lit.catch_fire()
	var stand := south.global_position + Vector2(-42, 42)
	for id: String in ["Rusher1", "Shield3"]:
		var e := zone.get_node("Actors/BarrowRoomsCamp/" + id) as DarkCreature
		var where := _winds_up_at(e, stand)
		assert_bool(where != Vector2.INF).override_failure_message("%s never winds up" % id).is_true()
		assert_bool(south.lights(where)).override_failure_message("%s winds up in the dark at %s" % [id, where]).is_true()
		assert_bool(e.take_hit(1, Vector2.UP)).is_true()
	# (both are freed there, which also gives back their two attack slots: SliceAttackSlots lets two wind up at once)
	for id: String in ["Rusher1", "Shield3"]:
		var e := zone.get_node("Actors/BarrowRoomsCamp/" + id) as DarkCreature
		assert_bool(e.take_hit(e.hp, Vector2.UP)).is_true()
	var far := zone.get_node("Actors/BarrowRoomsCamp/Rusher2") as DarkCreature
	assert_float(far.home.distance_to(stand)).is_greater(SliceEnemy.LEASH)
	assert_bool(_winds_up_at(far, stand, 6.0) == Vector2.INF).override_failure_message("the east rusher came to the south stand").is_true()
	far.global_position = far.home
	var home_t := 0.0
	while far.state != "idle" and home_t < 4.0:
		far.step(1.0 / 60.0)
		home_t += 1.0 / 60.0
	assert_str(far.state).is_equal("idle")
	var where_east := _winds_up_at(far, east.global_position + Vector2(42, 42))
	assert_bool(where_east != Vector2.INF).is_true()
	assert_bool(east.lights(where_east)).override_failure_message("the east rusher winds up in the dark at %s" % where_east).is_true()
	assert_bool(far.take_hit(1, Vector2.UP)).is_true()
	# and the same creature met in the open dark, a body's length from any light, cannot be hurt at all
	var open := Vector2(far.home.x - 150.0, far.home.y + 30.0)
	assert_bool(Dark.lit(get_tree(), open)).is_false()
	far.global_position = open
	assert_bool(far.take_hit(5, Vector2.UP)).is_false()

# --- Old Fang ---------------------------------------------------------------------------------------
func _fang() -> OldFang:
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	var zone := _barrow("threshold")
	var w := zone.get_node("Actors/OldFangCamp/OldFang") as OldFang
	w.set_physics_process(false)          # stepped by hand below, and the hall's braziers with him
	w.target = _player
	for b in w.braziers():
		b.set_physics_process(false)
	return w

func _run(w: OldFang, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		_tick(w, DT)

func _tick(w: OldFang, dt: float) -> void:
	for b in w.braziers():
		b.step(dt)
	w.step(dt)

## Steps until Old Fang is in `state`; returns the seconds it took (-1 after `limit`).
func _until(w: OldFang, state: String, limit := 12.0) -> float:
	var t := 0.0
	while w.state != state:
		if t > limit:
			return -1.0
		_tick(w, DT)
		t += DT
	return t

func _wake(w: OldFang, at: Vector2) -> void:
	_player.global_position = at
	assert_float(_until(w, "waking", 0.2)).is_greater_equal(0.0)
	assert_float(_until(w, "prowl")).is_equal_approx(OldFang.WAKE_TIME, DT * 1.5)

func _hall_brazier(id: String) -> Brazier:
	return _brazier(Zones.current, id)

## A lunge at the player standing at `at`: runs from the prowl to the landing, with the player stepping
## `aside` texels off the spot once the crouch has locked it. Returns the state he is in after landing.
func _lunge_at(w: OldFang, at: Vector2, aside := Vector2(120, 0)) -> String:
	_player.global_position = at
	assert_float(_until(w, "windup", 20.0)).is_greater_equal(0.0)
	assert_vector(w.spot).is_equal(at)
	_player.global_position = at + aside
	assert_float(_until(w, "lunge")).is_greater_equal(0.0)
	var t := 0.0
	while w.state == "lunge" and t < 2.0:
		_tick(w, DT)
		t += DT
	return w.state

func test_old_fang_lies_by_the_hearth_until_the_player_steps_into_the_hall() -> void:
	var w := _fang()
	_run(w, 2.0)
	assert_str(w.state).is_equal("asleep")
	assert_bool(w.is_in_group("enemy")).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_object((w.get_node("Eyes") as Node2D).material).is_same(Dark.unshaded())
	assert_bool((w.get_node("Eyes") as Node2D).visible).is_true()         # two eyes by the hearth
	assert_bool((w.get_node("Tell") as Node2D).visible).is_false()
	_wake(w, Zones.current.spawn_position("hall"))
	assert_bool(w.is_in_group("enemy")).is_true()
	assert_int(w.collision_layer).is_equal(4)

func test_old_fang_prowls_in_the_dark_and_cannot_be_hurt_there() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	sw.catch_fire()
	var stand := sw.global_position + Vector2(40, 20)
	_wake(w, stand)
	var glances := [0]
	w.glanced.connect(func() -> void: glances[0] += 1)
	var t := 0.0
	var moved := 0.0
	var last := w.global_position
	while w.state == "prowl" and t < 6.0:
		_tick(w, DT)
		t += DT
		moved += w.global_position.distance_to(last)
		last = w.global_position
		if t > 1.0 and w.state == "prowl":
			# out of every lit circle, inside the hall, and about ORBIT from the player
			assert_bool(Dark.lit(get_tree(), w.global_position)).override_failure_message("he prowls in the light at %s" % w.global_position).is_false()
			assert_bool(w.arena_global().has_point(w.global_position)).is_true()
			assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_float(t).is_equal_approx(OldFang.PROWL[0], DT * 1.5)
	assert_float(moved).override_failure_message("he does not circle").is_greater(100.0)
	assert_int(w.hp).is_equal(OldFang.MAX_HP)
	assert_int(glances[0]).is_greater(10)

func test_the_crouch_locks_the_spot_and_a_lunge_that_ends_in_the_dark_is_not_a_window() -> void:
	var w := _fang()
	var at := Zones.current.spawn_position("hall") + Vector2(-240, -60)
	assert_bool(Dark.lit(get_tree(), at)).is_false()
	_wake(w, at)
	var tells := []
	w.telegraph_started.connect(func(attack: String, seconds: float) -> void: tells.append([attack, seconds]))
	var landed := []
	w.landed.connect(func(spot: Vector2, in_light: bool) -> void: landed.append([spot, in_light]))
	assert_float(_until(w, "windup")).is_greater(0.0)
	assert_array(tells).is_equal([["lunge", OldFang.TELL[0]]])
	assert_bool((w.get_node("Tell") as Node2D).visible).is_true()           # the line and the ring, unshaded
	assert_vector(w.spot).is_equal(at)
	assert_vector(w.attack_dir).is_equal(w.from.direction_to(at))
	# the spot is locked: the player walks on, the spot stays
	_player.global_position = at + Vector2(0, 90)
	assert_float(_until(w, "lunge")).is_equal_approx(OldFang.TELL[0], DT * 1.5)
	assert_vector(w.spot).is_equal(at)
	assert_int(w.collision_layer).is_equal(0)
	var hp := _player.hp
	assert_float(_until(w, "recover")).is_equal_approx(OldFang.LUNGE, DT * 1.5)
	assert_vector(w.global_position).is_equal(at)
	assert_array(landed).is_equal([[at, false]])
	assert_int(_player.hp).is_equal(hp)                                   # she had left the ring
	assert_bool((w.get_node("Dazzle") as Node2D).visible).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()                     # in the dark: nothing
	assert_float(_until(w, "prowl")).is_equal_approx(OldFang.RECOVER, DT * 1.5)
	assert_int(w.hp).is_equal(OldFang.MAX_HP)

func test_a_lunge_that_lands_on_the_player_costs_two_hearts() -> void:
	var w := _fang()
	var at := Zones.current.spawn_position("hall") + Vector2(-240, -60)
	_wake(w, at)
	_player._iframe_t = 0.0
	var hp := _player.hp
	assert_str(_lunge_at(w, at, Vector2.ZERO)).is_equal("recover")
	assert_int(_player.hp).is_equal(hp - OldFang.BITE)
	assert_int(OldFang.BITE).is_equal(2)
	# a roll's invulnerable frames carry her through the landing
	_player._iframe_t = 0.0
	hp = _player.hp
	assert_float(_until(w, "windup", 20.0)).is_greater_equal(0.0)
	assert_float(_until(w, "lunge")).is_greater_equal(0.0)
	_player._iframe_t = Player.ROLL_IFRAMES
	assert_float(_until(w, "recover")).is_greater_equal(0.0)
	assert_int(_player.hp).is_equal(hp)

func test_the_ring_can_be_walked_out_of_in_phase_one_and_rolled_out_of_in_phase_two() -> void:
	# from the middle, at Bramble's own walk, with a quarter of a second to see it start
	var react := 0.25
	var walk := _player.walk_speed
	assert_float(walk).is_greater(70.0)
	assert_float(walk * (OldFang.TELL[0] + OldFang.LUNGE - react)).is_greater(OldFang.BITE_RADIUS)
	# phase 2: the walk alone still clears it, by less than a tenth of a second; a roll clears it with room
	assert_float(walk * (OldFang.TELL[1] + OldFang.LUNGE - react)).is_greater(OldFang.BITE_RADIUS)
	assert_float(Player.ROLL_SPEED * Player.ROLL_TIME * 0.7).is_greater(OldFang.BITE_RADIUS * 1.5)
	# and on the real floor: he crouches at her feet, she walks straight out and is not touched
	var w := _fang()
	var at := Zones.current.spawn_position("hall") + Vector2(-240, -60)
	_wake(w, at)
	assert_float(_until(w, "windup")).is_greater(0.0)
	_player._iframe_t = 0.0
	var hp := _player.hp
	var t := 0.0
	while w.state == "windup" or w.state == "lunge":
		if t >= react:
			_player.global_position = at + Vector2(0, walk * (t - react))
		_tick(w, DT)
		t += DT
	assert_int(_player.hp).is_equal(hp)

func test_a_lunge_that_ends_in_light_dazzles_him_and_only_then_do_arrows_count() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	sw.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	assert_bool(sw.lights(at)).is_true()
	_wake(w, at)
	var landed := []
	w.landed.connect(func(spot: Vector2, in_light: bool) -> void: landed.append([spot, in_light]))
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	assert_array(landed).is_equal([[at, true]])
	assert_bool(w.is_dazzled()).is_true()
	assert_bool(w.has_body()).is_true()                       # dazzled he stands there: no walking through him
	assert_bool((w.get_node("Dazzle") as Node2D).visible).is_true()
	assert_int(w.collision_layer).is_equal(4)
	assert_bool(w.take_hit(1, Vector2.UP)).is_true()
	assert_int(w.hp).is_equal(OldFang.MAX_HP - 1)
	# the window is DAZZLE long, then he is gone into the dark and arrows glance again
	assert_float(_until(w, "prowl")).is_equal_approx(OldFang.DAZZLE[0], DT * 1.5)
	assert_bool(w.has_body()).is_false()
	assert_bool((w.get_node("Dazzle") as Node2D).visible).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_int(w.hp).is_equal(OldFang.MAX_HP - 1)

func test_the_dazzle_ends_when_its_light_goes_out() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	sw.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	_run(w, 0.5)
	assert_str(w.state).is_equal("dazzled")
	sw.put_out()
	_tick(w, DT)
	assert_str(w.state).is_equal("recover")
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()

func test_a_brazier_that_is_still_catching_as_he_lands_does_not_dazzle_him() -> void:
	# the spark is KINDLE seconds from the flame, longer than his crouch: light is kept, not struck on the tell
	assert_float(Brazier.KINDLE).is_greater(float(OldFang.TELL[0]))
	assert_float(Brazier.KINDLE).is_greater(float(OldFang.TELL[1]))
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	_player.global_position = at
	assert_float(_until(w, "lunge", 20.0)).is_greater_equal(0.0)
	assert_bool(sw.kindle()).is_true()                # struck as he leaves the ground: too late
	_player.global_position = at + Vector2(150, 0)
	var t := 0.0
	while w.state == "lunge" and t < 2.0:
		_tick(w, DT)
		t += DT
	assert_str(w.state).is_equal("recover")

func test_the_howl_blows_out_the_brazier_nearest_the_player_before_every_second_lunge() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	var se := _hall_brazier("HallBrazierSe")
	sw.burn = 600.0                          # these two burn through the test: the howl is what is asked about
	se.burn = 600.0
	sw.catch_fire()
	se.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	var tells := []
	w.telegraph_started.connect(func(attack: String, _s: float) -> void: tells.append(attack))
	var blown := []
	w.howled.connect(func(b: Node) -> void: blown.append(b.name))
	# the first lunge comes without a howl
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	assert_array(tells).is_equal(["lunge"])
	assert_float(_until(w, "prowl")).is_greater(0.0)
	# before the second he stops and howls: the burning brazier nearest the player gutters, then is out and cold
	_player.global_position = at
	assert_float(_until(w, "howl")).is_equal_approx(OldFang.PROWL[0], DT * 1.5)
	assert_object(w.howl_target).is_same(sw)
	assert_float(sw.gutter_t).is_greater(0.0)
	assert_bool((w.get_node("Howl") as Node2D).visible).is_true()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_bool(sw.burning()).is_true()                # still alight through the tell
	assert_float(_until(w, "prowl")).is_equal_approx(OldFang.HOWL_TELL[0], DT * 1.5)
	assert_array(blown).is_equal(["HallBrazierSw"])
	assert_bool(sw.burning()).is_false()
	assert_bool(sw.can_light()).is_false()             # cold: it cannot be struck again at once
	assert_float(sw.cold_t).is_equal_approx(OldFang.COLD_HOWL, 0.01)
	assert_bool(se.burning()).is_true()                # the other still burns: a step across the dark
	# then HOWL_AFTER more of prowling before the crouch: time to cross to the light that is left
	var cross := se.global_position + Vector2(-45, -30)
	assert_bool(se.lights(cross)).is_true()
	assert_float(at.distance_to(cross) / _player.walk_speed).is_less(OldFang.HOWL_TELL[0] + OldFang.HOWL_AFTER - 0.25)
	_player.global_position = cross
	assert_float(_until(w, "windup")).is_equal_approx(OldFang.HOWL_AFTER, DT * 1.5)
	assert_array(tells).is_equal(["lunge", "howl", "lunge"])
	# with nothing burning he does not howl
	se.put_out()
	_player.global_position = cross + Vector2(0, -150)
	assert_float(_until(w, "recover")).is_greater(0.0)
	tells.clear()
	for k in 2:
		assert_float(_until(w, "windup", 20.0)).is_greater(0.0)
		_player.global_position += Vector2(60 if k == 0 else -60, 0)
		assert_float(_until(w, "recover")).is_greater(0.0)
	assert_array(tells).is_equal(["lunge", "lunge"])

func test_at_half_strength_he_roars_the_hall_dark_and_hunts_faster() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	var se := _hall_brazier("HallBrazierSe")
	sw.catch_fire()
	se.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	var phases := []
	w.phase_changed.connect(func(p: int) -> void: phases.append(p))
	for i in OldFang.MAX_HP - OldFang.PHASE2_AT - 1:
		assert_bool(w.take_hit(1, Vector2.UP)).is_true()
	assert_int(w.phase).is_equal(1)
	# the hit that takes him to half counts, ends the dazzle and puts every brazier in the hall out
	assert_bool(w.take_hit(1, Vector2.UP)).is_true()
	assert_int(w.hp).is_equal(OldFang.PHASE2_AT)
	assert_array(phases).is_equal([2])
	assert_str(w.state).is_equal("roar")
	assert_int(w.braziers().size()).is_equal(4)
	for b in w.braziers():
		assert_bool(b.burning()).is_false()
		assert_float(b.cold_t).is_equal_approx(OldFang.COLD_ROAR, 0.01)      # lit or not, the whole ring is cold
	assert_bool(w.take_hit(5, Vector2.UP)).is_false()             # however hard the bow hits, the window is shut
	assert_int(w.hp).is_equal(OldFang.PHASE2_AT)
	assert_float(_until(w, "prowl")).is_equal_approx(OldFang.ROAR, DT * 1.5)
	# with the hall dark there is nothing to howl out: the crouch comes after the shorter prowl
	assert_float(_until(w, "windup")).is_equal_approx(OldFang.PROWL[1], DT * 1.5)
	assert_float(OldFang.PROWL[1]).is_less(OldFang.PROWL[0])
	assert_float(OldFang.TELL[1]).is_less(OldFang.TELL[0])
	assert_float(OldFang.DAZZLE[1]).is_less(OldFang.DAZZLE[0])
	_player.global_position = at + Vector2(150, 0)
	assert_float(_until(w, "lunge")).is_equal_approx(OldFang.TELL[1], DT * 1.5)
	assert_float(_until(w, "recover")).is_greater(0.0)
	# the braziers can be struck again COLD_ROAR after the roar; and now he howls before every lunge
	assert_bool(sw.can_light()).is_true()
	sw.catch_fire()
	se.catch_fire()
	sw.burn = 600.0
	se.burn = 600.0
	sw.left = 600.0
	se.left = 600.0
	var tells := []
	w.telegraph_started.connect(func(attack: String, _s: float) -> void: tells.append(attack))
	for k in 2:
		var stand := (sw if k == 0 else se).global_position + Vector2(0, -45)
		_player.global_position = stand
		assert_float(_until(w, "howl", 20.0)).is_greater_equal(0.0)
		assert_float(_until(w, "prowl")).is_equal_approx(OldFang.HOWL_TELL[1], DT * 1.5)
		assert_float(_until(w, "windup")).is_greater(0.0)
		_player.global_position = stand + Vector2(0, -150)
		assert_float(_until(w, "recover", 20.0)).is_greater_equal(0.0)
	assert_array(tells).is_equal(["howl", "lunge", "howl", "lunge"])

func test_from_the_doorway_every_arrow_glances_and_left_alone_he_goes_home_whole() -> void:
	var w := _fang()
	var sw := _hall_brazier("HallBrazierSw")
	sw.burn = 600.0
	sw.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	assert_bool(w.take_hit(3, Vector2.UP)).is_true()
	# dazzled, but the archer has stepped back over the threshold: it glances
	var door := Zones.current.spawn_position("threshold")
	_player.global_position = door
	assert_bool(w.player_in_arena()).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	assert_int(w.hp).is_equal(OldFang.MAX_HP - 3)
	# in and out of the doorway, a frame in for every 2 s out: he still goes home whole
	var t := 0.0
	while t < OldFang.HOME_HEAL_TIME * 3.0 and w.state != "asleep":
		_player.global_position = door if fmod(t, 2.0) > DT else at
		_tick(w, DT)
		t += DT
	assert_str(w.state).is_equal("asleep")
	assert_int(w.hp).is_equal(OldFang.MAX_HP)
	assert_int(w.phase).is_equal(1)
	assert_vector(w.global_position).is_equal(w.home)
	assert_bool(w.is_in_group("enemy")).is_false()

func test_freed_he_lies_quiet_by_the_hearth_the_hall_burns_steady_and_the_shard_can_be_taken() -> void:
	var w := _fang()
	var zone := Zones.current
	var sw := _hall_brazier("HallBrazierSw")
	sw.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	var freed := [false]
	w.died.connect(func() -> void: freed[0] = true)
	var glint := int(SaveGame.data.glint)
	w.take_hit(OldFang.MAX_HP - OldFang.PHASE2_AT, Vector2.UP)       # to half: the roar
	assert_str(w.state).is_equal("roar")
	# phase 2's window: relight, stand, and the rest of his strength
	_run(w, OldFang.ROAR + OldFang.COLD_ROAR)
	sw.catch_fire()
	sw.burn = 600.0
	sw.left = 600.0
	# (he howls it out before every lunge now: the howl has its own test, so here it is simply alight again as he crouches)
	_player.global_position = at
	assert_float(_until(w, "windup", 30.0)).is_greater_equal(0.0)
	sw.catch_fire()
	sw.left = 600.0
	_player.global_position = at + Vector2(150, 0)
	assert_float(_until(w, "lunge")).is_greater_equal(0.0)
	while w.state == "lunge":
		_tick(w, DT)
	assert_str(w.state).is_equal("dazzled")
	w.take_hit(OldFang.PHASE2_AT, Vector2.UP)
	assert_bool(freed[0]).is_true()
	assert_str(w.state).is_equal("freed")
	assert_bool(w.dead).is_false()                          # freed, never killed
	assert_bool(w.is_in_group("enemy")).is_false()
	assert_int(w.collision_layer).is_equal(0)
	# he walks from where he stood to his place by the hearth, in REST_TIME at the most, and lies down there
	assert_bool(w.at_rest).is_false()
	assert_bool(w.has_body()).is_false()
	var from := w.global_position
	assert_float(from.distance_to(w.rest_global())).is_greater(100.0)
	_tick(w, DT)
	assert_float(w.global_position.distance_to(from)).is_between(1.0, 40.0)        # a walk, not a jump
	var walked := DT
	while not w.at_rest and walked < 10.0:
		_tick(w, DT)
		walked += DT
	assert_float(walked).is_less_equal(OldFang.REST_TIME + DT * 2.0)
	assert_vector(w.global_position).is_equal(w.rest_global())
	# at rest he has a body: Bramble walks round him, not over him (a low solid, so no arrow stops at it)
	assert_bool(w.has_body()).is_true()
	await _ticks(2)
	var body := w.get_node("Body") as StaticBody2D
	assert_bool((body.get_node("Shape") as CollisionShape2D).disabled).is_false()
	assert_bool(Arrow.is_low(body)).is_true()
	assert_bool(_stands(zone.get_world_2d().direct_space_state, w.global_position)).override_failure_message("Bramble can stand on him").is_false()
	assert_bool(SaveGame.has_flag("camp_cleared:old_fang")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint + GlintCache.fight_glint("boss"))
	# the hall's braziers catch and burn steady: the dark is over there
	for b in w.braziers():
		assert_bool(b.burning()).is_true()
		assert_bool(b.steady).is_true()
		b.step(1000.0)
		assert_bool(b.burning()).is_true()
		assert_bool(b.usable()).is_false()
	assert_bool(w.take_hit(1, Vector2.UP)).is_false()
	# on every later visit: his node is gone, the calm picture lies by the hearth, the hall is lit
	zone = _barrow("threshold")
	await _ticks(2)
	assert_bool((zone.get_node("Props/If_freed_fang") as Conditional).visible).is_true()
	assert_object(zone.get_node_or_null("Actors/OldFangCamp/OldFang")).is_null()
	for id: String in HALL:
		assert_bool(_brazier(zone, id).burning()).is_true()
	var rest := zone.get_node("Actors/If_old_fang_at_rest/OldFangAtRest") as Interactable
	assert_bool(rest.is_visible_in_tree()).is_true()
	assert_bool(_stands(zone.get_world_2d().direct_space_state, rest.global_position)).override_failure_message("Bramble can stand on the calm picture").is_false()
	assert_str(" ".join(Dialogue.lines_for("old_fang"))).contains("lets you pass")
	# the chamber's and the passage's braziers are as they were: out, to be lit
	assert_bool(_brazier(zone, "ChamberBrazierS").burning()).is_false()

# --- the quest --------------------------------------------------------------------------------------
func test_the_cut_rope_plays_out_on_the_scene_and_the_shard_goes_home_to_the_lantern() -> void:
	_finish(SLICE + ["a1_the_torn_roof", "a1_the_scattered_flock"])
	SaveGame.set_flag("shard_home:woodland")
	Quests.notify("talk:drover")
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("well")
	Quests.notify("talk:drove_well")
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("barrow")
	var zone := _barrow("brackens")
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("rooms")
	await _ticks(2)
	assert_bool(zone.get_node("Actors/If_barrow_shard").visible).is_false()
	# the passage's creature is no part of the quest's step; the chamber's three are
	_brazier(zone, "ChamberBrazierS").catch_fire()
	var first := _brazier(zone, "ChamberBrazierS").global_position
	for e in zone.get_node("Actors/BarrowRoomsCamp").get_children():
		if e is DarkCreature:
			_player.global_position = first + Vector2(48, 0)
			(e as Node2D).global_position = first + Vector2(-30, 0)
			e.take_hit(int(e.hp) * 2, Vector2.RIGHT, 0.0)
	await get_tree().create_timer(0.3).timeout
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("fang")
	var w := zone.get_node("Actors/OldFangCamp/OldFang") as OldFang
	w.set_physics_process(false)
	w.target = _player
	var sw := _brazier(zone, "HallBrazierSw")
	sw.set_physics_process(false)
	sw.burn = 600.0
	sw.catch_fire()
	var at := sw.global_position + Vector2(45, -30)
	_wake(w, at)
	assert_str(_lunge_at(w, at)).is_equal("dazzled")
	w.take_hit(OldFang.MAX_HP - OldFang.PHASE2_AT, Vector2.UP)
	w.hp = 1
	w.state = "dazzled"
	w.take_hit(1, Vector2.UP)
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("shard")
	await _ticks(2)
	# the shard at the hearth: Take, its lines from data/dialogue/brackens.json, and the flag
	var shard := zone.get_node("Actors/If_barrow_shard/BarrowShard") as Interactable
	assert_bool(shard.is_visible_in_tree()).is_true()
	assert_str(shard.verb).is_equal("Take")
	assert_str(shard.speaker_id).is_equal("barrow_shard")
	assert_bool(shard.wants_talk()).is_true()
	assert_str(" ".join(Dialogue.lines_for("barrow_shard"))).contains("like a coal")
	assert_bool(zone.get_node("Props/If_shard").visible).is_true()
	Quests.notify("talk:barrow_shard")
	assert_bool(SaveGame.has_flag("shard_taken:brackens")).is_true()
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("lantern")
	await _ticks(2)
	assert_bool(zone.get_node("Actors/If_barrow_shard").visible).is_false()
	assert_bool(zone.get_node("Props/If_shard").visible).is_false()
	assert_bool(zone.get_node("Actors/If_barrow_hearth/BarrowHearth").is_visible_in_tree()).is_true()
	assert_str(" ".join(Dialogue.lines_for("barrow_shard"))).contains("cold and dark where the shard lay")
	# the lantern in Crossroads takes the moor's shard as it took the Frostline's: its own line, its own flag
	assert_str(" ".join(Dialogue.lines_for("shard_lantern"))).contains("the moor's shard")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state(ROPE)).is_equal("done")
	assert_bool(SaveGame.has_flag("shard_home:brackens")).is_true()
	assert_bool(SaveGame.has_flag("old_fang_freed")).is_true()
	assert_str(" ".join(Dialogue.lines_for("barrow_shard"))).contains("The shard is home")

func test_going_down_in_the_barrow_costs_a_little_glint_never_progress() -> void:
	_finish(SLICE + ["a1_the_scattered_flock"])
	SaveGame.data.quests[ROPE] = {"state": "active", "step": 3}
	SaveGame.set_flag("camp_cleared:barrow_passage")
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	SaveGame.data.glint = 100
	var zone := _barrow("hall")
	var left := GlintCache.drop("the_barrow", Vector2(500, 300))
	assert_int(left).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(100 - left)
	zone = _barrow("start")
	await _ticks(2)
	assert_str(Quests.current_step(ROPE).get("id", "")).is_equal("fang")
	for camp in ["BarrowPassageCamp", "BarrowRoomsCamp"]:
		assert_int(zone.get_node("Actors/" + camp).get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion()).size()).is_equal(0)
	assert_bool(zone.get_node("Props/If_hall_gate").visible).is_false()
	# Old Fang is whole again, and the way back to him is open: the freed rooms, straight through
	var w := zone.get_node("Actors/OldFangCamp/OldFang") as OldFang
	assert_int(w.hp).is_equal(OldFang.MAX_HP)
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, zone.spawn_position("hall"), 12.0)).is_true()

# --- the fight, played ------------------------------------------------------------------------------
## The fight played by a simulated player on the real scene, real braziers and the real boss, stepped by hand
## at 60 a second. The player is moved as Bramble moves (his walk speed; a roll's distance, time and
## invulnerable frames; `rolls` charges back after `recharge` each), shoots as he shoots (a draw of SHOT_TIME
## over `draw_speed`, the arrow loosed SHOT_LOOSE into it, as his manifest's primary clip has it, and flying at
## Arrow.SPEED, `arrow_damage` a hit) and
## sees what a player sees REACT seconds late. `lights`: he keeps a light under his feet, as the page says to
## (stand in a burning circle; when it gutters or burns low, cross to another or strike one; a spare when
## there is time). Without it he never strikes a brazier. `dodges`: he leaves the ring. Returns what happened.
const SIM_DT := 1.0 / 60.0
const SHOT_TIME := 0.65
const SHOT_LOOSE := 0.3333
const REACT := 0.25
const BASE := {"max_hp": 5, "arrow_damage": 1, "draw_speed": 1.0, "rolls": 2, "recharge": 1.2}
const ALL_GEAR := {"max_hp": 7, "arrow_damage": 2, "draw_speed": 1.3, "rolls": 3, "recharge": 0.8}

func _play(w: OldFang, gear: Dictionary, lights := true, dodges := true, limit := 240.0) -> Dictionary:
	_player.max_hp = int(gear.max_hp)
	_player.hp = int(gear.max_hp)
	var walk := _player.walk_speed
	var room := w.arena_global().grow(-12.0)
	var pos := Zones.current.spawn_position("hall")
	var rolls := int(gear.rolls)
	var recharge_t := 0.0
	var roll_t := 0.0
	var roll_dir := Vector2.ZERO
	var iframe := 0.0
	var shot_t := -1.0                 # seconds into the draw (-1: not drawing)
	var arrows: Array[float] = []      # seconds until each arrow in flight arrives
	var history: Array = []            # what he saw, newest last: [state, spot, attack_dir]
	var out := {"won": false, "time": 0.0, "dazzles": 0, "lunges": 0, "bitten": 0, "howls": 0, "arrows": 0, "hits": 0,
		"phase2_at": -1.0, "struck": 0}
	w.landed.connect(func(_s: Vector2, in_light: bool) -> void:
		out.lunges += 1
		if in_light:
			out.dazzles += 1)
	w.howled.connect(func(_b: Node) -> void: out.howls += 1)
	w.phase_changed.connect(func(_p: int) -> void: out.phase2_at = out.time)
	_errand = null
	var t := 0.0
	while t < limit and not w.freed and _player.hp > 0:
		history.append([w.state, w.spot, w.attack_dir])
		var seen: Array = history[maxi(history.size() - 1 - int(round(REACT / SIM_DT)), 0)]
		var saw := String(seen[0])
		var move := Vector2.ZERO
		var want_roll := false
		var shoot := false
		if dodges and (saw == "windup" or saw == "lunge") and pos.distance_to(seen[1]) < OldFang.BITE_RADIUS + 18.0:
			# out of the ring, across the lunge's line, to the side with more room; a roll when the walk is too slow
			var away: Vector2 = (seen[2] as Vector2).orthogonal()
			if pos.distance_to(seen[1]) > 3.0:
				away = (seen[1] as Vector2).direction_to(pos)
			elif not room.has_point(pos + away * 90.0) or room.get_center().distance_to(pos + away * 90.0) > room.get_center().distance_to(pos - away * 90.0):
				away = -away
			move = away
			var landing := (float(OldFang.TELL[w.phase_index()]) - w.elapsed + OldFang.LUNGE) if w.state == "windup" else (OldFang.LUNGE - w.elapsed)
			var needs := (OldFang.BITE_RADIUS + 6.0 - pos.distance_to(seen[1])) / walk
			want_roll = needs > landing - 0.1
		elif saw == "dazzled" and w.player_in_arena():
			shoot = true
		elif lights and saw != "windup" and saw != "lunge":
			var plan := _keep_light(w, pos, saw)
			move = plan.move
			if plan.strike != null and (plan.strike as Brazier).kindle():
				out.struck += 1
		# his body: a roll under way, else the walk; a draw roots him
		if roll_t > 0.0:
			var ease := 0.55 + 0.45 * (roll_t / Player.ROLL_TIME)
			pos += roll_dir * Player.ROLL_SPEED * ease * SIM_DT
			roll_t -= SIM_DT
		elif want_roll and rolls > 0 and move != Vector2.ZERO:
			rolls -= 1
			if recharge_t <= 0.0:
				recharge_t = float(gear.recharge)
			roll_t = Player.ROLL_TIME
			roll_dir = move
			iframe = maxf(iframe, Player.ROLL_IFRAMES)
			shot_t = -1.0
		elif shoot:
			if shot_t < 0.0:
				shot_t = 0.0
		elif move != Vector2.ZERO:
			shot_t = -1.0
			pos += move * walk * SIM_DT
		pos = Vector2(clampf(pos.x, room.position.x, room.end.x), clampf(pos.y, room.position.y, room.end.y))
		if shot_t >= 0.0:
			var before := shot_t
			shot_t += SIM_DT * float(gear.draw_speed)
			if before < SHOT_LOOSE and shot_t >= SHOT_LOOSE:
				arrows.append(pos.distance_to(w.global_position) / Arrow.SPEED)
				out.arrows += 1
			if shot_t >= SHOT_TIME:
				shot_t = -1.0
		if rolls < int(gear.rolls):
			recharge_t -= SIM_DT
			if recharge_t <= 0.0:
				rolls += 1
				recharge_t = float(gear.recharge) if rolls < int(gear.rolls) else 0.0
		for i in range(arrows.size() - 1, -1, -1):
			arrows[i] -= SIM_DT
			if arrows[i] <= 0.0:
				arrows.remove_at(i)
				if w.take_hit(int(gear.arrow_damage), Vector2.UP):
					out.hits += 1
		# the world's step: the player where he stands, his invulnerable frames as the sim counts them
		_player.global_position = pos
		iframe = maxf(iframe - SIM_DT, 0.0)
		_player._iframe_t = iframe
		var hp := _player.hp
		_tick(w, SIM_DT)
		if _player.hp < hp:
			out.bitten += 1
			iframe = Player.MERCY_TIME
		t += SIM_DT
		out.time = t
	out.won = w.freed
	out.hearts_left = _player.hp
	return out

## Where the simulated player goes between lunges to keep a light under his feet, and the brazier he strikes
## now, if any: {move: Vector2 (unit or zero), strike: Brazier or null}.
func _keep_light(w: OldFang, pos: Vector2, saw: String) -> Dictionary:
	var here: Brazier = null         # the good light he stands in
	var good: Brazier = null         # the nearest good light: burning, not guttering, not about to go out
	var coming: Brazier = null       # the nearest one catching
	var cold: Brazier = null         # the nearest one that can be struck
	var others := 0                  # good or catching lights other than the one he stands in
	for b in w.braziers():
		var ok := b.burning() and b.gutter_t <= 0.0 and (b.steady or b.left > 2.5)
		if ok and pos.distance_to(b.global_position) <= b.radius - 12.0:
			here = b
		if ok and (good == null or pos.distance_to(b.global_position) < pos.distance_to(good.global_position)):
			good = b
		if b.state == "kindling" and (coming == null or pos.distance_to(b.global_position) < pos.distance_to(coming.global_position)):
			coming = b
		if b.can_light() and (cold == null or pos.distance_to(b.global_position) < pos.distance_to(cold.global_position)):
			cold = b
	for b in w.braziers():
		if b != here and ((b.burning() and b.gutter_t <= 0.0 and (b.steady or b.left > 2.5)) or b.state == "kindling"):
			others += 1
	var goal := pos
	var strike: Brazier = null
	if _errand != null and (not is_instance_valid(_errand) or not _errand.can_light() or others > 0):
		_errand = null
	# in a good light with no other burning or catching: a spare, set out for when he has just landed or the
	# prowl is young, and seen through once begun
	if _errand == null and here != null and others == 0 and cold != null \
			and (saw == "recover" or saw == "roar" or saw == "waking" or saw == "dazzled" or (saw == "prowl" and w.elapsed < 0.8)):
		_errand = cold
	if _errand != null:
		if pos.distance_to(_errand.global_position) <= Interactable.REACH - 6.0:
			strike = _errand
			_errand = null
		else:
			goal = _errand.global_position
	elif here != null:
		pass
	elif good != null:
		goal = good.global_position + good.global_position.direction_to(pos) * (good.radius - 30.0)
	elif coming != null:
		goal = coming.global_position + coming.global_position.direction_to(pos) * 40.0
	elif cold != null:
		if pos.distance_to(cold.global_position) <= Interactable.REACH - 6.0:
			strike = cold
		else:
			goal = cold.global_position
	var to := goal - pos
	return {"move": to.normalized() if to.length() > 4.0 else Vector2.ZERO, "strike": strike}

func test_the_fight_is_winnable_with_no_gear_and_takes_about_as_long_as_the_wyrm() -> void:
	var w := _fang()
	var r := _play(w, BASE)
	print("the_barrow sim, no gear: ", r)
	assert_bool(r.won).override_failure_message("lost with no gear: %s" % r).is_true()
	assert_int(r.hearts_left).is_greater(0)
	# four windows and more (12 strength, three arrows a window and the roar between), as the Wyrm's four surfacings
	assert_int(r.dazzles).is_greater_equal(4)
	assert_int(r.howls).is_greater_equal(1)
	assert_float(r.phase2_at).is_greater(0.0)
	# the Wyrm: about four surfacings of 7.3 s and its waking, 30 s played perfectly and two or three times that
	# by hand; Old Fang, played by this careful player, lands in the same band
	assert_float(r.time).is_between(30.0, 110.0)

func test_the_fight_is_not_trivial_with_all_gear() -> void:
	var w := _fang()
	var r := _play(w, ALL_GEAR)
	print("the_barrow sim, all gear: ", r)
	assert_bool(r.won).is_true()
	# bodkins and the waxed string cannot end it in one window: the roar shuts the first at half strength and
	# puts the hall out, so he must be made to land in light again, in phase 2
	assert_int(r.dazzles).is_greater_equal(2)
	assert_float(r.phase2_at).is_greater(0.0)
	assert_float(r.time - r.phase2_at).is_greater(OldFang.ROAR + OldFang.COLD_ROAR)
	assert_float(r.time).is_greater(15.0)
	# and gear makes it shorter than no gear, as it should
	var w2 := _fang()
	var base := _play(w2, BASE)
	assert_float(r.time).is_less(base.time)

func test_without_light_the_fight_cannot_be_won_whatever_the_gear() -> void:
	# dodging every lunge and shooting whenever he could: no brazier struck, no window, no strength lost
	var w := _fang()
	var r := _play(w, ALL_GEAR, false, true, 90.0)
	print("the_barrow sim, all gear, no light: ", r)
	assert_bool(r.won).is_false()
	assert_int(r.dazzles).is_equal(0)
	assert_int(w.hp).is_equal(OldFang.MAX_HP)
	assert_int(r.lunges).is_greater(10)
	# and standing still in the dark is going down: his lunges land
	var w2 := _fang()
	var still := _play(w2, BASE, false, false, 90.0)
	print("the_barrow sim, no gear, standing still in the dark: ", still)
	assert_bool(still.won).is_false()
	assert_int(_player.hp).is_equal(0)
