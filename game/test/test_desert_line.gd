extends GdUnitTestSuite
## The workshop and The desert line, act 2's build order 8 (docs/vision/regions/desert-line.md; docs/story/act2.md;
## game/data/quests/a2_the_workshop.json, a2_the_desert_line.json; game/data/dialogue/desert_line.json): both start
## on the reward flags of The Narrows signal and The diggers, which are built on other branches; the journeyman
## stands on the burnt lot on Crossroads' halt road only in the test build, and the corner tag says unfinished art
## while he does; the workshop's mark shows once he has asked, takes its 60 Glint and goes, and the lot's Look goes
## with it; on Cogsworth's platform the desert line's train is drawn on the wall behind everything that stands on
## the platform, the stationmaster and Moss come once the town is free, every talk there is reached and none meets
## another; The desert line plays from Moss to Moss with its own rewards, ends act 2 with its card and its lead, and
## Moss goes from the platform after the card; switching the test build off changes nothing a player can reach;
## the leads hand on; every word added has no dash and claims no sound.

const SAVE := "user://test_desert_line_save.json"
const WORKSHOP := "a2_the_workshop"
const DESERT := "a2_the_desert_line"
const NARROWS := "a2_the_narrows_signal"
const DIGGERS := "a2_the_diggers"
const ZONE := "cogsworth"
const TOWN := "crossroads"
const JOURNEYMAN := "Actors/If_journeyman/Journeyman"
const MOSS := "Actors/If_moss_cogsworth/MossCogsworth"
const STATIONMASTER := "Actors/If_stationmaster/Stationmaster"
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

## Every quest before The Narrows signal and The diggers done, with the flags act 1 and act 2's strands to the Deep
## Seam set.
func _after_seam() -> void:
	_finish(Quests.defs.keys().filter(func(id: String) -> bool: return not [WORKSHOP, DESERT, NARROWS, DIGGERS].has(id)))
	for f: String in ["first_night_won", "shard_home:woodland", "shard_home:frostline", "shard_home:brackens",
			"shard_home:cogsworth", "seen:opening", "seen:act1_end", "act1_done", "line_open:cogsworth",
			"met_company_buyer", "foundry_free", "foreman_engine_freed", "visited:foothill_road", "visited:cogsworth",
			"camp_cleared:coal_forest", "camp_cleared:runaway_shunter", "camp_cleared:eel_pond", "camp_cleared:spoil_loop"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored["halt"] = 1

## The Narrows signal done, with its reward flags.
func _narrows() -> void:
	_finish([NARROWS])
	for f: String in ["folk:clack", "mover:journeyman", "region_free:cogsworth"]:
		SaveGame.set_flag(f)

## The diggers done, with its reward flag.
func _diggers() -> void:
	_finish([DIGGERS])
	SaveGame.set_flag("diggers_held")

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

## The ground the player can walk to from `from` (a flood over a STEP grid), as {cell: true}.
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

# --- the starts ----------------------------------------------------------------------------------------
## Both quests start once The Narrows signal and The diggers are done, only in a build with the town.
func test_both_start_once_the_narrows_and_the_diggers_are_done() -> void:
	for q: String in [WORKSHOP, DESERT]:
		assert_dict(Quests.defs[q].start["if"]).is_equal({"done": [NARROWS, DIGGERS], "flags": ["zone_built:cogsworth"]})
	assert_str(String(Quests.defs[WORKSHOP].start.on)).is_equal("talk:journeyman")
	assert_str(String(Quests.defs[DESERT].start.on)).is_equal("talk:moss_cogsworth")
	_after_seam()
	# before the Narrows: neither starts, whoever is talked to
	for e: String in ["talk:journeyman", "talk:moss_cogsworth", "talk:stationmaster", "talk:desert_train", "talk:moss_halt"]:
		Quests.notify(e)
	assert_str(Quests.state(WORKSHOP)).is_equal("none")
	assert_str(Quests.state(DESERT)).is_equal("none")
	# the Narrows done, the diggers not: neither
	_narrows()
	Quests.notify("talk:moss_cogsworth")
	Quests.notify("talk:journeyman")
	assert_str(Quests.state(DESERT)).is_equal("none")
	assert_str(Quests.state(WORKSHOP)).is_equal("none")
	assert_str(_said("moss_cogsworth")).contains("I'll be here on the platform")
	# the diggers held too, but no town in the build: still not
	_diggers()
	var path := String(Zones.table[ZONE])
	Zones.table.erase(ZONE)
	assert_bool(Quests.notify("talk:moss_cogsworth")).is_false()
	assert_bool(Quests.notify("talk:journeyman")).is_false()
	Zones.table[ZONE] = path
	Quests.notify("talk:journeyman")
	assert_str(Quests.current_step(WORKSHOP).get("id", "")).is_equal("restore")
	assert_str(_said("moss_cogsworth")).contains("Clack's put a green rocket up over the Narrows")
	assert_str(_said("moss_cogsworth")).contains("Ask the stationmaster where it was bound")
	assert_bool(Quests.notify("talk:moss_cogsworth")).is_true()
	assert_str(Quests.current_step(DESERT).get("id", "")).is_equal("stationmaster")
	# the rewards are the outline's
	assert_int(int(Quests.defs[WORKSHOP].rewards.glint)).is_equal(0)
	assert_array(Quests.defs[WORKSHOP].rewards.flags).is_equal(["workshop_open"])
	assert_int(int(Quests.defs[DESERT].rewards.glint)).is_equal(40)
	assert_array(Quests.defs[DESERT].rewards.flags).is_equal(["act2_done"])
	assert_int(Village.cost("workshop")).is_equal(60)

func test_a_save_with_either_quest_active_is_shelved_in_a_build_without_the_town() -> void:
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.quests[DESERT] = {"state": "active", "step": 1}
	SaveGame.data.quests[WORKSHOP] = {"state": "active", "step": 0}
	Zones.table.erase(ZONE)
	Quests.shelve_unbuilt()
	assert_str(Quests.state(DESERT)).is_equal("none")
	assert_str(Quests.state(WORKSHOP)).is_equal("none")

## The workshop's restore is kept in the town's plan, so a shipped build has no such site, and its mark in
## Crossroads, which only The workshop's start shows, is never out there: nothing to pay that can take nothing.
func test_a_shipped_build_has_no_workshop_site_and_no_mark_for_it() -> void:
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.glint = 500
	SaveGame.data.quests[WORKSHOP] = {"state": "active", "step": 0}
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for id: String in _restores:
		Village.sites.erase(id)
	assert_bool(Village.sites.has("workshop")).is_false()
	Village.sites.clear()
	Village.load_dir(Village.DIR)
	assert_bool(Village.sites.has("workshop")).is_false()
	assert_bool(Village.sites.has("forge")).is_true()
	Quests.shelve_unbuilt()
	assert_str(Quests.state(WORKSHOP)).is_equal("none")
	assert_bool(Quests.notify("talk:journeyman")).is_false()
	assert_bool(Village.can_restore("workshop")).is_false()
	var zone := _go(TOWN)
	await _ticks(2)
	for holder: String in ["Actors/If_workshop_site", "Actors/If_journeyman", "Actors/If_workshop_standin", "Actors/If_workshop"]:
		assert_bool((zone.get_node(holder) as Conditional).visible).override_failure_message(holder).is_false()
	assert_bool((zone.get_node("Actors/If_burnt_workshop") as Conditional).visible).is_true()

# --- Crossroads: the journeyman and the workshop -------------------------------------------------------
## The journeyman stands on the burnt lot once The Narrows signal has sent him down, in the test build only; while
## he stands there the corner tag says unfinished art. The mark waits for his asking; every talk there is walked to.
func test_the_journeyman_stands_on_the_lot_in_the_test_build_and_the_tag_says_so() -> void:
	_after_seam()
	var zone := _go(TOWN)
	await _ticks(2)
	var holder := zone.get_node("Actors/If_journeyman") as Conditional
	assert_dict(JSON.parse_string(holder.only_if)).is_equal({"flags": ["mover:journeyman", "diggers_held", "zone_built:millrace_slip"]})
	assert_bool(holder.visible).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG)
	# packed and on his way with Clack after the Narrows, but not on the lot while the diggers' siege is to come
	_narrows()
	zone = _go(TOWN)
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_journeyman") as Conditional).visible).is_false()
	_diggers()
	zone = _go(TOWN)
	await _ticks(2)
	holder = zone.get_node("Actors/If_journeyman") as Conditional
	assert_bool(holder.visible).is_true()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	var man := zone.get_node(JOURNEYMAN) as Interactable
	assert_bool(man.wants_talk()).is_true()
	# at the burnt lot's east edge, by the back lane, and not a body of the cast: a stand-in with his name
	var lot: Dictionary = _plan(TOWN).lots.filter(func(l: Dictionary) -> bool: return String(l.id) == "halt_lot")[0]
	assert_bool(_rect(lot.rect).grow(12.0 * PX).has_point(man.global_position)).is_true()
	assert_str(String((man.get_node("Name") as Label).text)).is_equal("Journeyman")
	# the lot's Look until he asks; then the mark in its place, the Look gone
	var site_holder := zone.get_node("Actors/If_workshop_site") as Conditional
	var look_holder := zone.get_node("Actors/If_burnt_workshop") as Conditional
	var look := look_holder.get_node("BurntWorkshop") as Node2D
	assert_bool(site_holder.visible).is_false()
	assert_bool(look_holder.visible).is_true()
	man.interact()
	assert_str(Quests.current_step(WORKSHOP).get("id", "")).is_equal("restore")
	assert_bool(site_holder.visible).is_true()
	assert_bool(look_holder.visible).is_false()
	var site := zone.get_node("Actors/If_workshop_site/WorkshopSite") as RestoreSite
	assert_bool(site.visible).is_true()
	assert_bool(_rect(lot.rect).has_point(site.global_position)).is_true()
	# each is walked to from where the player gets up, and the journeyman's talk area meets neither the lot's Look,
	# the mark nor the restored workshop's Look
	var seen := _reach(zone, zone.spawn_position("start"))
	var after := zone.get_node("Actors/If_workshop/Workshop") as Node2D
	for node: Node2D in [man, site, look]:
		assert_bool(_reached(seen, node.global_position, Interactable.REACH * 0.6)).override_failure_message(String(node.name)).is_true()
	for other: Node2D in [site, look, after]:
		assert_float(man.global_position.distance_to(other.global_position)).override_failure_message(String(other.name)).is_greater_equal(2.0 * Interactable.REACH)
	# nobody stands where the workshop's walls go up: the mark is paid from outside its solid
	var shed := _rect(_plan(TOWN).stand_ins[0].blocks[0].rect)
	assert_bool(shed.grow(PLAYER_R + PLAYER_UP).has_point(site.global_position)).is_false()

func test_the_workshop_keeps_the_players_body_clear_from_every_paying_position() -> void:
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.glint = Village.cost("workshop")
	var zone := _go(TOWN)
	await _ticks(2)
	(zone.get_node(JOURNEYMAN) as Interactable).interact()
	var site := zone.get_node("Actors/If_workshop_site/WorkshopSite") as RestoreSite
	# South of the mark, where the old wall went up through the player.
	var at := site.global_position + Vector2(0, 48)
	_player.global_position = at
	await _ticks(3)
	var space := zone.get_world_2d().direct_space_state
	assert_bool(_stands(space, at)).is_true()
	assert_object(_player.focus).is_same(site)
	await site.interact()
	await _ticks(2)
	assert_bool(Village.is_restored("workshop")).is_true()
	assert_bool(_stands(space, at)).is_true()
	# A body can touch the reach circle with one edge. Its far edge is a full diameter beyond it.
	assert_bool(_fits(space, site.global_position, site.reach() + 2.0 * PLAYER_R)).is_true()

func test_the_workshop_from_the_journeyman_to_the_journeyman_for_its_60_glint() -> void:
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.glint = 59
	var zone := _go(TOWN)
	await _ticks(2)
	assert_str(_said("journeyman")).contains("The mark's on the lot")
	(zone.get_node(JOURNEYMAN) as Interactable).interact()
	assert_str(Quests.tracked_text()).is_equal("The workshop: Restore the burnt lot on the halt road as the workshop")
	# short of the Glint: the mark says what it needs and takes nothing
	assert_bool(Village.can_restore("workshop")).is_false()
	assert_str(_said("restore_workshop")).contains("needs 60 Glint")
	assert_bool(Village.restore("workshop")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(59)
	assert_str(_said("restore_workshop")).contains("Moss is on Cogsworth's platform")
	SaveGame.data.glint = 60
	assert_str(_said("restore_workshop")).contains("You pay 60 Glint")
	assert_str(_said("restore_workshop")).not_contains("Moss")
	SaveGame.data.glint = 100
	assert_str(_said("restore_workshop")).contains("You pay 60 Glint")
	assert_bool(Village.restore("workshop")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	assert_str(Quests.current_step(WORKSHOP).get("id", "")).is_equal("journeyman")
	await _ticks(1)
	# the mark is gone and the burnt lot's Look stays gone; the journeyman stays; the stand-in workshop stands on the
	# lot, roof, chimney, door and bench, each sorting at its foot, and the corner tag says unfinished art
	assert_bool((zone.get_node("Actors/If_workshop_site") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_burnt_workshop") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_journeyman") as Conditional).visible).is_true()
	var standin := zone.get_node("Actors/If_workshop_standin") as Conditional
	assert_bool(standin.visible).is_true()
	assert_dict(JSON.parse_string(standin.only_if)).is_equal({"restored": ["workshop"], "flags": ["zone_built:millrace_slip"]})
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	var lot := _rect(_plan(TOWN).lots.filter(func(l: Dictionary) -> bool: return String(l.id) == "halt_lot")[0].rect)
	var pics := standin.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pic_"))
	assert_int(pics.size()).is_equal(2)
	for pic: Node2D in pics:
		var b := _box(pic)
		assert_float(absf(b.end.y - pic.position.y)).override_failure_message(String(pic.name)).is_less(0.01)
		assert_bool(lot.grow(24.0 * PX).encloses(b)).override_failure_message(String(pic.name)).is_true()
	# its Look carries the mark's restored line, and is walked to
	var after := zone.get_node("Actors/If_workshop/Workshop") as Interactable
	assert_bool((zone.get_node("Actors/If_workshop") as Conditional).visible).is_true()
	assert_str(after.speaker_id).is_equal("restore_workshop")
	assert_str(_said("restore_workshop")).contains("The workshop on the halt road is open")
	var seen := _reach(zone, zone.spawn_position("start"))
	assert_bool(_reached(seen, after.global_position, Interactable.REACH * 0.6)).is_true()
	assert_bool(_reached(seen, (zone.get_node(JOURNEYMAN) as Node2D).global_position, Interactable.REACH * 0.6)).is_true()
	assert_str(_said("journeyman")).contains("forge-pit drawing again")
	Quests.notify("talk:journeyman")
	assert_str(Quests.state(WORKSHOP)).is_equal("done")
	assert_bool(SaveGame.has_flag("workshop_open")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	assert_str(_said("journeyman")).contains("My own bench")
	assert_str(_said("restore_workshop")).contains("is open")
	assert_bool(after.visible).is_true()
	# paid before he asks is impossible: the mark's own condition waits for the quest
	SaveGame.reset()
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.glint = 100
	assert_bool(Village.can_restore("workshop")).is_false()

# --- Cogsworth's platform ------------------------------------------------------------------------------
func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_cogsworth.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

## The train is drawn on the wall north of the platform, under everything that stands on it (Ground), with no solid
## of its own, wholly inside the zone, east of the HUD's corner and of the clock tower's picture; its Look is on the
## platform. The stationmaster and Moss (drawn from the cast) come once the town is free; every talk on and below
## the platform is walked to, none meets another, and none lies inside a picture that sorts in front of it.
func test_the_train_stands_behind_the_platform_and_its_people_come_once_the_town_is_free() -> void:
	_after_seam()
	var plan := _plan()
	var platform := _room(plan, "platform")
	var zone := _go(ZONE)
	await _ticks(2)
	var ground := zone.get_node("Ground") as Node2D
	assert_int(ground.z_index).is_less(0)
	var parts := 0
	for n: Node in ground.get_children():
		if String(n.name).begins_with("Train"):
			parts += 1
			var b := _box(n)
			assert_float(b.end.y).override_failure_message(String(n.name)).is_less_equal(platform.position.y)
			assert_bool(zone.bounds.encloses(b)).override_failure_message("%s is drawn outside the zone" % n.name).is_true()
	assert_int(parts).is_greater(4)
	# to the size guide's lower end: the engine at least 96 long with its tender and 52 tall, a carriage at least 64
	# long and 36 tall, an adult 25 (docs/vision/size-guide.md); clear of the HUD's corner and the clock tower
	var engine := _box(ground.get_node("TrainEngine")).merge(_box(ground.get_node("TrainTender")))
	assert_float(engine.size.x).is_greater_equal(96.0 * PX)
	assert_float(_box(ground.get_node("TrainEngine")).size.y).is_greater_equal(52.0 * PX)
	var carriage := _box(ground.get_node("TrainCarriage0"))
	assert_float(carriage.size.x).is_greater_equal(64.0 * PX)
	assert_float(carriage.size.y).is_greater_equal(36.0 * PX)
	assert_float(_box(ground.get_node("TrainChimney")).position.x).is_greater_equal(80.0 * PX)
	var tower := _box(zone.get_node("Actors/Pic_ClockTower"))
	for n: Node in ground.get_children():
		if String(n.name).begins_with("Train"):
			assert_bool(_box(n).intersects(tower)).override_failure_message("the tower hides %s" % n.name).is_false()
	assert_object(zone.get_node_or_null("Props/DesertTrainBody")).is_null()
	var train := zone.get_node("Actors/DesertTrain") as Interactable
	assert_str(train.speaker_id).is_equal("desert_train")
	assert_bool(platform.has_point(train.global_position)).is_true()
	# before the town is free: neither the stationmaster nor Moss
	var moss_holder := zone.get_node("Actors/If_moss_cogsworth") as Conditional
	var master_holder := zone.get_node("Actors/If_stationmaster") as Conditional
	assert_bool(moss_holder.visible).is_false()
	assert_bool(master_holder.visible).is_false()
	assert_dict(JSON.parse_string(moss_holder.only_if)).is_equal({"flags": ["region_free:cogsworth"], "not_flags": ["seen:act2_end"]})
	assert_dict(JSON.parse_string(master_holder.only_if)).is_equal({"flags": ["region_free:cogsworth"]})
	_narrows()
	zone = _go(ZONE, "platform")
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_moss_cogsworth") as Conditional).visible).is_true()
	assert_bool((zone.get_node("Actors/If_stationmaster") as Conditional).visible).is_true()
	var moss := zone.get_node(MOSS) as Interactable
	assert_str(moss.speaker_id).is_equal("moss_cogsworth")
	assert_str(String(moss.get_node("Body").get("character"))).is_equal("moss")
	assert_str(String(Dialogue.speakers.moss_cogsworth.name)).is_equal("Moss")
	# not before the diggers are held does she offer anything
	assert_bool(moss.wants_talk()).is_false()
	_diggers()
	assert_bool(moss.wants_talk()).is_true()
	var talks: Array[Node2D] = [zone.get_node("Actors/StationBoard"), zone.get_node("Actors/DesertTrain"), moss,
		zone.get_node(STATIONMASTER), zone.get_node("Actors/CompanyBuyer")]
	var seen := _reach(zone, zone.spawn_position("start"))
	var square := _room(plan, "square")
	var pictures: Array = zone.get_node("Actors").get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Pic_"))
	for t: Node2D in talks:
		assert_bool(platform.has_point(t.global_position) or square.has_point(t.global_position)).override_failure_message(String(t.name)).is_true()
		assert_bool(_reached(seen, t.global_position, Interactable.REACH * 0.6)).override_failure_message(String(t.name)).is_true()
		# no picture that sorts in front of it (its foot further south) is drawn over the spot (the audit of #588, F1:
		# the clock tower hid the train's Look and the player at it)
		for pic: Node2D in pictures:
			if pic.position.y > t.global_position.y:
				assert_bool(_box(pic).has_point(t.global_position)).override_failure_message("%s stands behind %s" % [t.name, pic.name]).is_false()
	for i in talks.size():
		for j in range(i + 1, talks.size()):
			var d := talks[i].global_position.distance_to(talks[j].global_position)
			assert_float(d).override_failure_message("%s and %s meet" % [talks[i].name, talks[j].name]).is_greater_equal(2.0 * Interactable.REACH)

# --- the desert line -----------------------------------------------------------------------------------
func test_the_desert_line_still_ends_act_2_after_spending_the_workshop_money_on_gear() -> void:
	_after_seam()
	_narrows()
	_diggers()
	SaveGame.data.glint = Village.cost("workshop")
	var purchase := Gear.buy("coat", get_tree())
	assert_bool(purchase.ok and purchase.applied).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(10)

	var town := _go(TOWN)
	await _ticks(2)
	(town.get_node(JOURNEYMAN) as Interactable).interact()
	var site := town.get_node("Actors/If_workshop_site/WorkshopSite") as RestoreSite
	assert_bool(site.usable()).is_true()
	assert_bool(Village.can_restore("workshop")).is_false()
	assert_str(_said("restore_workshop")).contains("needs 60 Glint")
	assert_str(_said("restore_workshop")).contains("The roof can wait. Moss is on Cogsworth's platform")
	await site.interact()
	assert_int(int(SaveGame.data.glint)).is_equal(10)
	assert_bool(Village.is_restored("workshop")).is_false()
	assert_str(Quests.tracked_id()).is_equal(WORKSHOP)

	# Follow the mark's lead. Once Moss has offered the journey, the mark gives only the cost.
	var platform := _go(ZONE, "platform")
	await _ticks(2)
	var moss := platform.get_node(MOSS) as Interactable
	assert_bool(moss.usable() and moss.wants_talk()).is_true()
	moss.interact()
	assert_str(Quests.tracked_id()).is_equal(DESERT)
	assert_str(_said("restore_workshop")).contains("needs 60 Glint")
	assert_str(_said("restore_workshop")).not_contains("Moss")
	(platform.get_node(STATIONMASTER) as Interactable).interact()
	(platform.get_node("Actors/DesertTrain") as Interactable).interact()
	moss.interact()
	assert_str(Quests.state(DESERT)).is_equal("done")
	assert_str(Quests.due_card().get("id", "")).is_equal("act2_end")
	assert_int(int(SaveGame.data.glint)).is_equal(50)

	assert_int(SaveGame.save()).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_int(Gear.tier("coat")).is_equal(1)
	assert_array(SaveGame.data.gear.receipts).is_equal([purchase.receipt])
	assert_bool(SaveGame.has_flag("act2_done")).is_true()
	assert_str(Quests.state(DESERT)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(50)
	assert_bool(Quests.notify("talk:moss_cogsworth")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(50)
	assert_str(Quests.tracked_id()).is_equal(WORKSHOP)
	assert_str(Quests.current_step(WORKSHOP).get("id", "")).is_equal("restore")
	assert_bool(Village.is_restored("workshop")).is_false()
	assert_bool(SaveGame.has_flag("workshop_open")).is_false()
	assert_str(_said("restore_workshop")).contains("needs 60 Glint")
	assert_str(_said("restore_workshop")).not_contains("Moss")

func test_the_desert_line_from_moss_to_moss_ends_act_2() -> void:
	_after_seam()
	_narrows()
	_diggers()
	_finish([WORKSHOP])                   # its lead, a side quest left over, would have its say first
	SaveGame.data.village.restored["workshop"] = 1
	SaveGame.data.glint = 10
	var zone := _go(ZONE, "platform")
	await _ticks(2)
	assert_dict(Quests.due_card()).is_empty()
	(zone.get_node(MOSS) as Interactable).interact()
	assert_str(Quests.tracked_text()).is_equal("The desert line: Ask the stationmaster where the train at the platform was bound")
	# the train before the stationmaster moves nothing
	Quests.notify("talk:desert_train")
	assert_str(Quests.current_step(DESERT).get("id", "")).is_equal("stationmaster")
	var master := _said("stationmaster")
	assert_str(master).contains("Pendle went west with the last train")
	assert_str(master).contains("viaduct over the Rift is down")
	assert_str(master).contains("labelled for this line")
	Quests.notify("talk:stationmaster")
	assert_str(Quests.current_step(DESERT).get("id", "")).is_equal("train")
	assert_str(_said("stationmaster")).contains("far side of it")
	assert_str(_said("desert_train")).contains("WEST")
	Quests.notify("talk:desert_train")
	assert_str(Quests.current_step(DESERT).get("id", "")).is_equal("moss")
	assert_str(_said("moss_cogsworth")).contains("everything on this line was going west")
	Quests.notify("talk:moss_cogsworth")
	assert_str(Quests.state(DESERT)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(50)
	assert_bool(SaveGame.has_flag("act2_done")).is_true()
	assert_int((Quests.defs[DESERT].rewards as Dictionary).size()).is_equal(2)
	# the card, in act 1's words: the desert line west is the way on, and the journey there is not built
	var card := Quests.due_card()
	assert_str(String(card.get("id", ""))).is_equal("act2_end")
	assert_str(String(card.subtitle)).is_equal("Here act 2 ends")
	assert_str(String(card.text)).contains("The desert line west is the way on")
	assert_str(String(card.text)).contains("The journey there is not built yet")
	assert_str(Quests.tracked_text()).is_equal("The way west: Act 2 is done. The desert line west is the way on, and the journey there is not built yet")
	# Moss stays for the talk after it, in this visit, and is gone from the next load after the card
	await _ticks(1)
	assert_bool((zone.get_node("Actors/If_moss_cogsworth") as Conditional).visible).is_true()
	assert_str(_said("moss_cogsworth")).contains("going back down to the halt")
	SaveGame.set_flag("seen:act2_end")
	assert_dict(Quests.due_card()).is_empty()
	zone = _go(ZONE, "platform")
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_moss_cogsworth") as Conditional).visible).is_false()
	assert_bool((zone.get_node("Actors/If_stationmaster") as Conditional).visible).is_true()

## Exactly one Moss stands anywhere (Matt, 8 Dec 2026, as Claude A reads it; decided for act 2 at the audit of #588,
## N2): on the halt's platform after act 1, on Cogsworth's once the town is free, and back on the halt's after act 2's
## card, the halt's two entries' conditions disjoint.
func _mosses() -> Array:
	var seen := []
	for pair: Array in [["crossroads", "Actors/If_moss"], ["millrace_slip", "Actors/If_moss_halt"],
			["millrace_slip", "Actors/If_moss_halt_back"], [ZONE, "Actors/If_moss_cogsworth"]]:
		var zone := _go(String(pair[0]))
		await _ticks(1)
		if (zone.get_node(String(pair[1])) as Conditional).visible:
			seen.append(pair[1])
	return seen

func test_moss_at_the_halt_remembers_the_way_west_after_the_card() -> void:
	assert_str(_said("moss_halt")).is_equal("The platform's mended, and the timetable under the board is still blank.")
	_after_seam()
	var early := _said("moss_halt")
	assert_str(early).contains("The line's clear past Fernhollow?")
	_narrows()
	_diggers()
	_finish([WORKSHOP, DESERT])
	SaveGame.set_flag("act2_done")
	# Completing the strand alone does not replace the earlier halt reply or move Moss.
	assert_str(_said("moss_halt")).is_equal(early)
	var halt := _go("millrace_slip")
	await _ticks(2)
	assert_bool((halt.get_node("Actors/If_moss_halt_back") as Conditional).visible).is_false()
	SaveGame.set_flag("seen:act2_end")
	halt = _go("millrace_slip")
	await _ticks(2)
	var back := halt.get_node("Actors/If_moss_halt_back/MossHaltBack") as Interactable
	assert_bool((halt.get_node("Actors/If_moss_halt_back") as Conditional).visible).is_true()
	assert_bool((halt.get_node("Actors/If_moss_halt") as Conditional).visible).is_false()
	assert_vector(back.position).is_equal(Vector2(192, 396))
	assert_str(back.speaker_id).is_equal("moss_halt")
	var progress := SaveGame.data.duplicate(true)
	assert_str(_said(back.speaker_id)).is_equal("Good to be back at the halt. When the way west opens, come and tell me first.")
	assert_dict(SaveGame.data).is_equal(progress)
	# The existing quest instructions keep priority, even over a retained final-card flag.
	SaveGame.data.quests["a2_the_last_stop"] = {"state": "active", "step": 0}
	assert_str(_said(back.speaker_id)).contains("The train's standing where the rails leave the cutting")
	SaveGame.data.quests["a2_the_last_stop"].step = 1
	assert_str(_said(back.speaker_id)).is_equal("Up the Foothill Road from Fernhollow, through the coal forest. Tinkerers always have news.")

func test_exactly_one_moss_stands_anywhere_through_act_2() -> void:
	_after_seam()
	var halt := _go("millrace_slip")
	assert_dict(JSON.parse_string((halt.get_node("Actors/If_moss_halt") as Conditional).only_if)).is_equal(
		{"flags": ["seen:act1_end", "zone_built:foothill_road"], "not_flags": ["region_free:cogsworth"]})
	assert_dict(JSON.parse_string((halt.get_node("Actors/If_moss_halt_back") as Conditional).only_if)).is_equal(
		{"flags": ["seen:act1_end", "zone_built:foothill_road", "seen:act2_end"]})
	assert_str((halt.get_node("Actors/If_moss_halt_back/MossHaltBack") as Interactable).speaker_id).is_equal("moss_halt")
	assert_array(await _mosses()).is_equal(["Actors/If_moss_halt"])
	_narrows()
	assert_array(await _mosses()).is_equal(["Actors/If_moss_cogsworth"])
	_diggers()
	assert_array(await _mosses()).is_equal(["Actors/If_moss_cogsworth"])
	_finish([DESERT])
	SaveGame.set_flag("act2_done")
	assert_array(await _mosses()).is_equal(["Actors/If_moss_cogsworth"])
	SaveGame.set_flag("seen:act2_end")
	assert_array(await _mosses()).is_equal(["Actors/If_moss_halt_back"])

# --- in the test build only ----------------------------------------------------------------------------
## The platform's people and the train's Look are in a zone of the test build; Crossroads' journeyman waits for a
## zone of the test build too. With the test zones out, nothing starts and nobody new stands anywhere.
func test_switching_the_test_build_off_changes_nothing_a_player_can_reach() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	for id: String in shipped:
		var path := String(shipped[id])
		if not path.ends_with(".tscn"):
			continue
		var text := FileAccess.get_file_as_string(path)
		for word: String in ["moss_cogsworth", "stationmaster", "desert_train", DESERT, "act2_done"]:
			assert_bool(text.contains(word)).override_failure_message("%s names %s" % [id, word]).is_false()
	_after_seam()
	_narrows()
	_diggers()
	TestBuild.forced = false
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	for e: String in ["talk:moss_cogsworth", "talk:stationmaster", "talk:desert_train"]:
		assert_bool(Quests.notify(e)).override_failure_message(e).is_false()
	assert_str(Quests.state(DESERT)).is_equal("none")
	var zone := _go(TOWN)
	await _ticks(2)
	assert_bool((zone.get_node("Actors/If_journeyman") as Conditional).visible).is_false()
	assert_str(TestBuild.tag(zone)).is_equal("")

# --- the leads -----------------------------------------------------------------------------------------
## The tracker always names the next real step: the strands' own leads until The Narrows signal and The diggers are
## both done; then the journeyman, Moss and act 2's end, before the merged lead that said the workshop was not built.
func test_the_leads_hand_on_to_the_journeyman_moss_and_the_end() -> void:
	Raids.add_test_raids()                  # the diggers' siege, a raid of the test build (after_test reloads)
	_after_seam()
	assert_str(String(Quests.lead().text)).contains("Cogsworth's great shard is home in the lantern")
	_narrows()
	assert_str(String(Quests.lead().text)).contains("Hale wants a word on the square")
	_diggers()
	# the side quest left over has its say first, as act 1's do
	assert_str(Quests.tracked_text()).is_equal("Crossroads: The tinkerer's journeyman has come down to Crossroads. He is waiting on the burnt lot on the halt road")
	# the merged lead from before the workshop was built stands after all three of these and is never reached
	var texts: Array = Quests.leads.map(func(l: Dictionary) -> String: return String(l.text))
	var stale := texts.find("Clack has joined and the diggers are held, and the tinkerer's journeyman is packing for Crossroads. The workshop is next, and it is not built yet")
	assert_int(stale).is_greater(-1)
	for mine: String in ["The tinkerer's journeyman has come down to Crossroads. He is waiting on the burnt lot on the halt road",
			"Act 2 is done. The desert line west is the way on, and the journey there is not built yet",
			"Cogsworth is free and the diggers are held. Moss is waiting on Cogsworth's platform"]:
		assert_int(texts.find(mine)).override_failure_message(mine).is_between(0, stale - 1)
	SaveGame.data.quests[WORKSHOP] = {"state": "active", "step": 0}
	assert_str(Quests.tracked_text()).starts_with("The workshop: ")
	_finish([WORKSHOP])
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: Cogsworth is free and the diggers are held. Moss is waiting on Cogsworth's platform")
	Quests.notify("talk:moss_cogsworth")
	assert_str(Quests.tracked_text()).starts_with("The desert line: ")
	for e: String in ["talk:stationmaster", "talk:desert_train", "talk:moss_cogsworth"]:
		Quests.notify(e)
	assert_str(String(Quests.lead().text)).is_equal("Act 2 is done. The desert line west is the way on, and the journey there is not built yet")
	# the desert line done before the workshop: the workshop still has its say
	SaveGame.data.quests.erase(WORKSHOP)
	assert_str(String(Quests.lead().text)).contains("journeyman")
	# a fixture with every quest marked done and no flags set shows act 1's end, as before, and no card of act 2
	SaveGame.reset()
	_finish(Quests.defs.keys())
	for region: String in ["woodland", "frostline", "brackens"]:
		SaveGame.set_flag("shard_home:" + region)
	assert_str(String(Quests.lead().text)).is_equal("Act 1 is done. The line to Cogsworth is open, and the journey there is not built yet")
	for card: Dictionary in Quests.cards:
		if String(card.id) == "act2_end":
			assert_bool(Quests.check(card.get("if"))).is_false()

# --- the words -----------------------------------------------------------------------------------------
const SOUNDS := ["hear", "hears", "heard", "ring", "rings", "rang", "clank", "clanks", "clang", "rattle", "rattles",
	"hiss", "hisses", "roar", "roars", "thud", "boom", "rumble", "rumbles", "creak", "creaks", "tick", "ticking",
	"strikes", "whistle", "whistles", "bang", "sound", "sounds", "noise", "loud", "echo", "echoes", "groan", "groans",
	"squeal", "screech", "chime", "chimes", "knock", "knocks", "clatter", "clatters", "whine", "whines", "toot", "hoot",
	"steam", "chuff", "chuffs"]

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var texts: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/desert_line.json"))
	for id: String in file:
		texts.append(String(file[id].name))
		for entry: Dictionary in file[id].entries:
			texts.append_array(entry.lines)
	for card: Dictionary in Quests.cards:
		if String(card.id) == "act2_end":
			texts.append_array([String(card.title), String(card.subtitle), String(card.text)])
	for lead: Dictionary in Quests.leads:
		var cond := JSON.stringify(lead.get("if", {}))
		if cond.contains(WORKSHOP) or cond.contains(DESERT) or cond.contains("act2_done"):
			texts.append_array([String(lead.title), String(lead.text)])
	for q: String in [WORKSHOP, DESERT]:
		texts.append_array([String(Quests.defs[q].title), String(Quests.defs[q].summary)])
		for step: Dictionary in Quests.defs[q].steps:
			texts.append(String(step.text))
	for p: Dictionary in _plan().people:
		if ["stationmaster", "moss_cogsworth"].has(String(p.id)):
			texts.append(String(p.name))
	texts.append(String(_plan(TOWN).people.filter(func(p: Dictionary) -> bool: return String(p.id) == "journeyman")[0].name))
	# the file's 5 names and 26 lines, the card's 3, the 3 leads' 6, the 2 quests' titles and summaries (4) and 5
	# steps, the stationmaster's, Moss's and the journeyman's names in the plans
	assert_int(texts.size()).is_equal(52)
	var words := RegEx.create_from_string("[a-z]+")
	for text: String in texts:
		assert_str(text).is_not_empty()
		assert_str(text).not_contains("—")
		assert_str(text).not_contains("–")
		assert_str(text).not_contains(" - ")
		for m: RegExMatch in words.search_all(text.to_lower()):
			assert_bool(SOUNDS.has(m.get_string())).override_failure_message("\"%s\" claims a sound" % text).is_false()

# --- in the game itself --------------------------------------------------------------------------------
func test_in_the_game_itself_the_tag_in_crossroads_and_the_card() -> void:
	_after_seam()
	_narrows()
	_diggers()
	_finish([WORKSHOP])
	SaveGame.data.village.restored["workshop"] = 1
	SaveGame.set_flag("workshop_open")
	SaveGame.data.quests[DESERT] = {"state": "active", "step": 2}
	SaveGame.data.tracked = DESERT
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks(2)
	assert_bool(Zones.go_to(TOWN, "start")).is_true()
	await _ticks(2)
	assert_str(game.test_tag.text).is_equal(TestBuild.TAG_UNFINISHED)
	assert_bool(Zones.go_to(ZONE, "platform")).is_true()
	await _ticks(2)
	Quests.notify("talk:moss_cogsworth")
	await get_tree().create_timer(0.4).timeout
	assert_str(String(game.hud.shown_text().banner)).is_equal("The way west")
	assert_bool(SaveGame.has_flag("seen:act2_end")).is_true()
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	assert_bool(on_disk.flags.has("act2_done")).is_true()
	assert_str(String(on_disk.quests[DESERT].state)).is_equal("done")
