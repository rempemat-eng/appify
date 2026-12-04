extends GdUnitTestSuite
## The Brackens moor (docs/vision/regions/brackens.md; game/data/plans/brackens.json, tools/gen_brackens.py):
## in the test build only; one door from Crossroads' halt road, open only while the moor is in the build;
## the scene is what its plan writes; every place on it can be walked to; the three camps stand where the
## page says (the flock out of notice of the road, the dog in the open, the ram among the stones), the
## dog's and the ram's only once their quests ask; each camp moves its quest; the barrow's door waits for
## the barrow and for the well, and its mouth says why; the leads; Iona joins; the shepherd's hearth rests
## for nothing.

const SAVE := "user://test_brackens_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const FROSTLINE := ["a1_the_torn_roof", "a1_bread_for_the_bothy", "a1_the_ring_is_shut", "a1_the_choked_well",
	"a1_under_the_snout", "a1_a_cup_by_the_stove", "a1_the_training_yard"]
const FLOCK := "a1_the_scattered_flock"
const DOG := "a1_the_shepherds_dog"
const ROPE := "a1_the_cut_rope"
const WEST := "a1_the_road_west"
const FIXTURE := "res://test/fixtures/zone_a.tscn"
const PX := 3.0                ## texels to the world px
const PLAYER_R := 9.0
const PLAYER_UP := 4.0
const STEP := 6.0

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
	Zones.table.erase("the_barrow")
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

func _moor(spawn := "crossroads") -> Zone:
	assert_bool(Zones.go_to("brackens", spawn)).is_true()
	return Zones.current

func _step(q: String) -> String:
	return Quests.current_step(q).get("id", "")

func _lines(speaker: String) -> String:
	return " ".join(Dialogue.lines_for(speaker))

## A build with the barrow in it: a fixture stands in for the other builder's zone.
func _build_the_barrow() -> void:
	Zones.table["the_barrow"] = FIXTURE
	Village.changed.emit("zone_built:the_barrow")     # the Conditionals look again, as on any change

func _creatures(camp: Node) -> Array:
	return camp.get_children().filter(func(c: Node) -> bool: return c is SliceEnemy and not c.is_queued_for_deletion())

## Switched off means not processing and out of the physics space (Conditional): neither thinks nor can be hit.
func _active(e: SliceEnemy) -> bool:
	return e.is_visible_in_tree() and e.can_process() and PhysicsServer2D.body_get_space(e.get_rid()).is_valid()

func _free_all(camp: Node) -> void:
	for e: SliceEnemy in _creatures(camp):
		_player.global_position = e.global_position + Vector2(48, 0)
		e.target = _player
		e.take_hit(int(e.hp) * 2, Vector2.RIGHT, 0.0)

func _fits(space: PhysicsDirectSpaceState2D, at: Vector2, r: float) -> bool:
	var circle := CircleShape2D.new()
	circle.radius = r
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = circle
	q.transform = Transform2D(0.0, at)
	q.collision_mask = 1
	q.collide_with_areas = false
	return space.intersect_shape(q, 1).is_empty()

## The ground the player can walk to from `from` (a flood over a STEP grid), as {cell: true}.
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
			if _fits(space, Vector2(n) * STEP + Vector2(0, -PLAYER_UP), PLAYER_R):
				seen[n] = true
				todo.append(n)
	return seen

func _reached(seen: Dictionary, at: Vector2, within: float) -> bool:
	for k: Vector2i in seen:
		if (Vector2(k) * STEP).distance_to(at) <= within:
			return true
	return false

# --- in the test build only ------------------------------------------------------------------------
func test_the_moor_is_in_the_test_build_and_not_shipped() -> void:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(listed.has("brackens")).is_false()
	assert_str(String(TestBuild.zones().get("brackens", ""))).is_equal("res://zones/brackens/brackens.tscn")
	assert_bool(Quests.has_flag("zone_built:brackens")).is_true()
	var zone := _moor()
	assert_str(zone.zone_id).is_equal("brackens")
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	assert_bool(SaveGame.has_flag("visited:brackens")).is_true()
	# a shipped build: the zone is not in the table, and nothing waits on it
	TestBuild.forced = false
	Zones.table.erase("brackens")
	assert_bool(Zones.has_zone("brackens")).is_false()
	assert_bool(Quests.has_flag("zone_built:brackens")).is_false()

func test_the_scene_is_what_its_plan_writes() -> void:
	var output: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/gen_brackens.py"), "--check"], output, true)
	assert_int(code).override_failure_message("\n".join(output)).is_equal(0)

# --- the way there ---------------------------------------------------------------------------------
func test_the_halt_road_door_opens_only_with_the_moor_in_the_build() -> void:
	_finish(SLICE)
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var town := Zones.current
	var door := town.get_node("Doors/ToBrackens") as Door
	assert_str(door.target_zone).is_equal("brackens")
	assert_str(door.target_spawn).is_equal("crossroads")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:brackens"]})
	assert_bool(door.is_open()).is_true()
	assert_bool(TestBuild.shows_piece(town)).is_true()       # an open door to unfinished art: the corner tag says so
	# a spawn on each side, and the moor's door back
	assert_bool(town.has_node("Spawns/brackens")).is_true()
	var moor: Zone = load(TestBuild.zones().brackens).instantiate()
	assert_bool(moor.has_node("Spawns/" + door.target_spawn)).is_true()
	var back := moor.get_node("Doors/ToCrossroads") as Door
	assert_str(back.target_zone).is_equal("crossroads")
	assert_str(back.target_spawn).is_equal("brackens")
	assert_str(back.only_if).is_equal("")
	moor.free()
	# the door can be walked to along the halt road, and its arrival stood on, clear of both west doors
	await _ticks(2)
	var seen := _reach(town, town.spawn_position("square"))
	assert_bool(_reached(seen, door.global_position, 30.0)).override_failure_message("the Brackens door cannot be walked to").is_true()
	var arrival := town.spawn_position("brackens")
	assert_bool(_reached(seen, arrival, 12.0)).override_failure_message("the arrival from the moor cannot be stood on").is_true()
	assert_float(arrival.x - (door.global_position.x + 4.0 * PX)).is_greater(20.0 * PX)
	# the halt door is as it was, and the player meets the Brackens door first
	var halt := town.get_node("Doors/ToHalt") as Door
	assert_str(halt.target_zone).is_equal("halt")
	assert_float(door.global_position.x).is_greater(halt.global_position.x)
	# a shipped build: the moor is not built and the door stays shut
	TestBuild.forced = false
	Zones.table.erase("brackens")
	assert_bool(door.is_open()).is_false()
	assert_bool(TestBuild.shows_piece(town)).is_false()

func test_both_doors_between_the_town_and_the_moor_carry_the_player() -> void:
	_finish(SLICE)
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var door := Zones.current.get_node("Doors/ToBrackens") as Door
	assert_bool(Zones.go_to(door.target_zone, door.target_spawn)).is_true()
	assert_str(SaveGame.data.zone).is_equal("brackens")
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("crossroads"))
	var back := Zones.current.get_node("Doors/ToCrossroads") as Door
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("brackens"))

# --- the place --------------------------------------------------------------------------------------
func test_every_place_on_the_moor_can_be_walked_to_and_the_barrow_is_shut() -> void:
	var zone := _moor()
	await _ticks(2)
	var seen := _reach(zone, zone.spawn_position("crossroads"))
	for sp in ["start", "moor", "heather_spur", "the_barrow"]:
		assert_bool(_reached(seen, zone.spawn_position(sp), 12.0)).override_failure_message("spawn %s" % sp).is_true()
	for path in ["Actors/Drover", "Actors/Iona", "Actors/Shepherd", "Actors/Hermit", "Actors/DroveWell",
			"Actors/BarrowMouth", "Actors/TorStones", "Actors/DroveMarker", "Actors/ShepherdsHearth"]:
		var it := zone.get_node(path) as Interactable
		assert_bool(it.is_visible_in_tree()).override_failure_message(path).is_true()
		assert_bool(_reached(seen, it.global_position, it.reach())).override_failure_message("%s cannot be walked to" % path).is_true()
	for path in ["Actors/GapFlockCamp", "Actors/If_stray_dog/StrayDogCamp", "Actors/If_spur_tor/SpurTorCamp"]:
		for e: SliceEnemy in _creatures(zone.get_node(path)):
			assert_bool(_reached(seen, e.global_position, 30.0)).override_failure_message("%s/%s" % [path, e.name]).is_true()
	# the west edge is the zone's end: the road reaches it
	assert_bool(_reached(seen, Vector2(12, 248 * PX), 20.0)).is_true()
	# the hurdle stands across the mouth: the barrow's door cannot be reached
	var door := zone.get_node("Doors/ToTheBarrow") as Node2D
	assert_bool(_reached(seen, door.global_position, 18.0)).override_failure_message("the barrow's door is open").is_false()

func test_the_camps_stand_where_the_page_says() -> void:
	var zone := _moor()
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/brackens.json"))
	# the flock: four rushers, each out of notice (100 px) of the road's whole run on the valley side, of the
	# drover, of Iona and of the arrival, and each within earshot (100 px) of another, so they wake together
	var flock := _creatures(zone.get_node("Actors/GapFlockCamp"))
	assert_array(flock.map(func(e: SliceEnemy) -> String: return e.role)).is_equal(["rusher", "rusher", "rusher", "rusher"])
	var quiet: Array[Vector2] = [zone.spawn_position("crossroads"),
		(zone.get_node("Actors/Drover") as Node2D).global_position + Vector2(0, 14 * PX),
		(zone.get_node("Actors/Iona") as Node2D).global_position + Vector2(0, 14 * PX)]
	for x in range(696, 864, 8):
		quiet.append(Vector2(x, 296) * PX)
	for e: SliceEnemy in flock:
		for at in quiet:
			assert_float(e.global_position.distance_to(at)).override_failure_message(
				"%s notices someone at %s" % [e.name, (at / PX).round()]).is_greater(SliceEnemy.NOTICE)
		assert_bool(flock.any(func(o: SliceEnemy) -> bool:
			return o != e and o.global_position.distance_to(e.global_position) <= SliceEnemy.ALERT)).is_true()
	# the gorse stops an arrow from the road at a rusher behind it, and lets one through a gap
	assert_bool(Arrow.walled_off(space, Vector2(720, 300) * PX, Vector2(720, 420) * PX)).is_true()
	assert_bool(Arrow.walled_off(space, Vector2(744, 300) * PX, Vector2(744, 400) * PX)).is_false()
	# the dog: one rusher on the road with open ground all round (no solid within its notice)
	var dog := _creatures(zone.get_node("Actors/If_stray_dog/StrayDogCamp"))
	assert_array(dog.map(func(e: SliceEnemy) -> String: return e.role)).is_equal(["rusher"])
	assert_bool(_fits(space, (dog[0] as SliceEnemy).global_position, SliceEnemy.NOTICE)).override_failure_message(
		"something solid stands within 100 px of the dog").is_true()
	# the ram: one elite under the tor; from the spur's mouth each standing stone breaks the line to a point
	# straight behind it, and the open spur beside the stones does not
	var ram := _creatures(zone.get_node("Actors/If_spur_tor/SpurTorCamp"))
	assert_array(ram.map(func(e: SliceEnemy) -> String: return e.role)).is_equal(["elite"])
	var stones: Array = plan.stones.filter(func(s: Dictionary) -> bool: return String(s.id).begins_with("stone_"))
	assert_int(stones.size()).is_equal(3)
	for s: Dictionary in stones:
		var mid := Vector2(s.rect[0] + s.rect[2] / 2.0, s.rect[1] + s.rect[3] / 2.0) * PX
		var probe: Node2D = auto_free(Node2D.new())
		zone.add_child(probe)
		probe.global_position = mid + Vector2(0, -14 * PX)
		assert_bool(EnemySteer.line_clear(probe, mid + Vector2(0, 14 * PX))).override_failure_message(String(s.id)).is_false()
		probe.global_position = mid + Vector2(-14 * PX, -14 * PX)
		assert_bool(EnemySteer.line_clear(probe, mid + Vector2(-14 * PX, 14 * PX))).override_failure_message(String(s.id)).is_true()
	# the spur is narrow: 88 px, under one screen's third
	var spur: Dictionary = plan.ground.filter(func(g: Dictionary) -> bool: return g.id == "heather_spur")[0]
	assert_int(int(spur.rect[2])).is_less_equal(96)
	# the hearth is out of fight range of every camp's home, so a camp at home never forbids the rest
	var hearth := zone.get_node("Actors/ShepherdsHearth") as RestSpot
	for e: SliceEnemy in flock + dog + ram:
		assert_float(e.global_position.distance_to(hearth.global_position)).is_greater(RestSpot.FIGHT_RANGE)

# --- the quests -------------------------------------------------------------------------------------
func test_the_flock_plays_from_the_drover_to_the_drover() -> void:
	_finish(SLICE)
	var zone := _moor()
	assert_str(Quests.state(FLOCK)).is_equal("none")
	assert_bool((zone.get_node("Actors/Drover") as Interactable).wants_talk()).is_true()
	Quests.notify("talk:drover")
	assert_str(_step(FLOCK)).is_equal("flock")
	assert_str(_lines("iona")).contains("I'm holding the gap")
	await _ticks(2)
	assert_bool(zone.get_node("Props/If_flock_calm").visible).is_false()
	var glint := int(SaveGame.data.glint)
	_free_all(zone.get_node("Actors/GapFlockCamp"))
	await get_tree().create_timer(0.3).timeout
	assert_bool(SaveGame.has_flag("camp_cleared:gap_flock")).is_true()
	assert_str(_step(FLOCK)).is_equal("drover")
	assert_bool(zone.get_node("Props/If_flock_calm").visible).is_true()
	# the camps pay the existing fight Glint (3 a creature, once), nothing new
	assert_int(int(SaveGame.data.glint) - glint).is_equal(4 * GlintCache.fight_glint("creature"))
	assert_dict(Quests.beat("camp:gap_flock")).is_not_empty()
	glint = int(SaveGame.data.glint)
	Quests.notify("talk:drover")
	assert_str(Quests.state(FLOCK)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)
	assert_bool(SaveGame.has_flag("met_drover")).is_true()
	# the same talk sends the player to the well
	assert_str(_step(ROPE)).is_equal("well")
	assert_bool((zone.get_node("Actors/DroveWell") as Interactable).wants_talk()).is_true()
	# a freed camp stays free on the next visit (from a physics step, as a door's change is: straight after the
	# timer above, the cleared camp's creatures would be deleted before their looks are added, and be orphans)
	await _ticks(1)
	zone = _moor("start")
	await _ticks(2)
	assert_int(_creatures(zone.get_node("Actors/GapFlockCamp")).size()).is_equal(0)

func test_the_dog_is_on_the_road_once_the_shepherd_asks_and_comes_home() -> void:
	_finish(SLICE)
	var zone := _moor("moor")
	await _ticks(3)
	var camp := zone.get_node("Actors/If_stray_dog/StrayDogCamp") as Camp
	var dog := _creatures(camp)[0] as SliceEnemy
	assert_bool(_active(dog)).override_failure_message("the dog is live before the shepherd asks").is_false()
	assert_bool(zone.get_node("Props/If_dog_home").visible).is_false()
	Quests.notify("talk:shepherd")
	assert_str(_step(DOG)).is_equal("dog")
	await _ticks(3)
	assert_bool(_active(dog)).is_true()
	var glint := int(SaveGame.data.glint)
	_free_all(camp)
	await get_tree().create_timer(0.3).timeout
	assert_bool(SaveGame.has_flag("camp_cleared:stray_dog")).is_true()
	assert_str(_step(DOG)).is_equal("home")
	assert_str(_lines("shepherd")).contains("Is he all right?")
	Quests.notify("talk:shepherd")
	assert_str(Quests.state(DOG)).is_equal("done")
	assert_bool(SaveGame.has_flag("dog_home")).is_true()
	assert_int(int(SaveGame.data.glint) - glint).is_equal(GlintCache.fight_glint("creature") + 20)
	await _ticks(2)
	assert_bool(zone.get_node("Props/If_dog_home").visible).is_true()
	assert_str(_lines("shepherds_hearth")).contains("The dog shifts over")

func test_the_well_and_the_barrow_door_wait_for_each_other() -> void:
	_finish(SLICE + [FLOCK])
	var zone := _moor()
	var door := zone.get_node("Doors/ToTheBarrow") as Door
	assert_str(door.target_zone).is_equal("the_barrow")
	assert_str(door.target_spawn).is_equal("brackens")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:the_barrow"], "past": [ROPE, "well"]})
	assert_bool(zone.has_node("Spawns/the_barrow")).is_true()
	# its arrival stands beside the mouth, near enough that the player comes out facing away from it
	assert_float(zone.spawn_position("the_barrow").distance_to(door.global_position)).is_less(Zones.ARRIVAL_DOOR)
	var unbuilt := zone.get_node("Props/If_barrow_unbuilt") as Conditional
	var unasked := zone.get_node("Props/If_barrow_unasked") as Conditional
	var prints := zone.get_node("Props/If_paw_prints") as Conditional
	# before the drover speaks of the well: shut, and the mouth is a fold's hurdle
	assert_bool(door.is_open()).is_false()
	assert_str(_lines("barrow_mouth")).contains("shepherd's hurdle")
	Quests.notify("talk:drover")
	assert_str(_step(ROPE)).is_equal("well")
	await _ticks(2)
	assert_bool(door.is_open()).is_false()
	assert_bool(unasked.visible).is_true()
	assert_bool(prints.visible).is_false()
	assert_str(_lines("barrow_mouth")).contains("shepherd's hurdle")
	# the well looked at, and no barrow in the build: still shut, the hurdle still stands, the mouth says why
	assert_str(_lines("drove_well")).contains("bitten through")
	Quests.notify("talk:drove_well")
	assert_str(_step(ROPE)).is_equal("barrow")
	await _ticks(2)
	assert_bool(Zones.has_zone("the_barrow")).is_false()
	assert_bool(door.is_open()).is_false()
	assert_bool(unbuilt.visible).is_true()
	assert_bool(unasked.visible).is_false()
	assert_bool(prints.visible).is_true()
	assert_str(_lines("barrow_mouth")).contains("The story goes on when it opens")
	assert_str(Quests.tracked_text()).contains("Go into the barrow on the Fold spur")
	assert_bool(TestBuild.shows_piece(zone)).is_false()
	var seen := _reach(zone, zone.spawn_position("the_barrow"))
	assert_bool(_reached(seen, door.global_position, 18.0)).override_failure_message("the barrow's door is open without the barrow").is_false()
	# the barrow in the build: the door opens, the hurdle is gone, the mouth can be walked into
	_build_the_barrow()
	await _ticks(2)
	assert_bool(door.is_open()).is_true()
	assert_bool(unbuilt.visible).is_false()
	assert_bool(unasked.visible).is_false()
	assert_str(_lines("barrow_mouth")).contains("The way in is open")
	seen = _reach(zone, zone.spawn_position("the_barrow"))
	assert_bool(_reached(seen, door.global_position, 18.0)).override_failure_message("the open barrow cannot be walked into").is_true()
	# going in is the quest's next step
	Quests.notify("enter:the_barrow")
	assert_str(_step(ROPE)).is_equal("rooms")

func test_the_barrow_in_the_build_is_not_enough_without_the_well() -> void:
	_finish(SLICE + [FLOCK])
	_build_the_barrow()
	var zone := _moor()
	var door := zone.get_node("Doors/ToTheBarrow") as Door
	await _ticks(2)
	assert_bool(door.is_open()).is_false()
	assert_bool(zone.get_node("Props/If_barrow_unbuilt").visible).is_false()
	assert_bool(zone.get_node("Props/If_barrow_unasked").visible).is_true()
	Quests.notify("talk:drover")
	assert_bool(door.is_open()).is_false()
	Quests.notify("talk:drove_well")
	assert_bool(door.is_open()).is_true()
	# and once the rope is done the way stays open
	_finish([ROPE])
	assert_bool(door.is_open()).is_true()
	assert_str(_lines("barrow_mouth")).contains("stands open")

func test_the_ram_waits_for_the_road_west_and_iona_joins() -> void:
	_finish(SLICE + FROSTLINE + [FLOCK])
	SaveGame.set_flag("first_night_won")
	var zone := _moor("heather_spur")
	await _ticks(3)
	var camp := zone.get_node("Actors/If_spur_tor/SpurTorCamp") as Camp
	var ram := _creatures(camp)[0] as SliceEnemy
	assert_bool(_active(ram)).override_failure_message("the ram is live before the drover asks").is_false()
	assert_str(_lines("tor_stones")).contains("Grey wool")
	# the drover does not ask until the rope is done
	Quests.notify("talk:drover")
	assert_str(Quests.state(WEST)).is_equal("none")
	_finish([ROPE])
	SaveGame.set_flag("shard_home:brackens")
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	Quests.notify("talk:drover")
	assert_str(_step(WEST)).is_equal("ram")
	await _ticks(3)
	assert_bool(_active(ram)).is_true()
	assert_int(ram.max_hp).is_equal(12)
	var glint := int(SaveGame.data.glint)
	_free_all(camp)
	await get_tree().create_timer(0.3).timeout
	assert_bool(SaveGame.has_flag("camp_cleared:spur_tor")).is_true()
	assert_str(_step(WEST)).is_equal("iona")
	assert_str(_lines("iona")).contains("Let me come")
	assert_bool((zone.get_node("Actors/Iona") as Interactable).wants_talk()).is_true()
	assert_bool(zone.get_node("Props/If_ram_calm").visible).is_true()
	Quests.notify("talk:iona")
	assert_str(Quests.state(WEST)).is_equal("done")
	for f in ["folk:iona", "mover:drover_niece", "region_free:brackens"]:
		assert_bool(SaveGame.has_flag(f)).override_failure_message(f).is_true()
	assert_int(int(SaveGame.data.glint) - glint).is_equal(GlintCache.fight_glint("creature") + 30)
	assert_str(_lines("iona")).contains("next storm")
	assert_str(_lines("tor_stones")).contains("gone down to the flock")

# --- the leads --------------------------------------------------------------------------------------
func test_the_leads_point_at_the_moor_and_back_to_the_drover() -> void:
	_finish(SLICE + FROSTLINE)
	SaveGame.set_flag("first_night_won")
	# every Frostline and valley lead has had its say: the tracker sends the player west
	var lead := Quests.lead()
	assert_str(lead.get("title", "")).is_equal("The Drover's Road")
	assert_str(lead.get("text", "")).contains("halt road west out of Crossroads")
	# an earlier lead still comes first
	SaveGame.data.quests.erase("a1_a_cup_by_the_stove")
	assert_str(Quests.lead().get("text", "")).contains("Tam is warming up")
	_finish(["a1_a_cup_by_the_stove"])
	# a shipped build has no moor and says nothing of it
	TestBuild.forced = false
	Zones.table.erase("brackens")
	assert_str(Quests.lead().get("text", "")).not_contains("drover")
	TestBuild.forced = true
	Zones.add_test_zones()
	# from the drover on, the strand's own quests are on the tracker
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).is_equal("The scattered flock: Free the drover's flock in the thicket by the gap")
	Quests.notify("camp:gap_flock")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).is_equal("The cut rope: Look at the drove well")
	# the rope done in Crossroads: back to the drover
	_finish([ROPE])
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).is_equal("The road west: Free the old ram on the Heather spur")

# --- the hearth and going down ---------------------------------------------------------------------
func test_the_shepherds_hearth_rests_for_nothing() -> void:
	_finish(SLICE)
	var zone := _moor("start")
	Quests.notify("talk:shepherd")           # the dog is out on the road, at home: no fight near the hearth
	var hearth := zone.get_node("Actors/ShepherdsHearth") as RestSpot
	assert_str(hearth.verb).is_equal("Rest")
	_player.global_position = hearth.global_position + Vector2(0, 20)
	_player.hp = 2
	SaveGame.data.glint = 40
	var quests: Dictionary = SaveGame.data.quests.duplicate(true)
	await _ticks(3)
	assert_bool(hearth.usable()).is_true()
	hearth.interact()
	await _ticks(2)
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_int(int(SaveGame.data.glint)).is_equal(40)
	assert_dict(SaveGame.data.quests).is_equal(quests)
	assert_bool(FileAccess.file_exists(SAVE)).is_true()

func test_going_down_on_the_moor_costs_a_little_glint_never_progress() -> void:
	_finish(SLICE + [FLOCK])
	SaveGame.data.quests[ROPE] = {"state": "active", "step": 1}
	SaveGame.set_flag("camp_cleared:gap_flock")
	SaveGame.data.glint = 100
	var zone := _moor("heather_spur")
	var left := GlintCache.drop("brackens", Vector2(420, 300))
	assert_int(left).is_greater(0)
	assert_int(int(SaveGame.data.glint)).is_equal(100 - left)
	# the player gets up at the zone's start (game.gd): by the hearth
	zone = _moor("start")
	await _ticks(2)
	var hearth := zone.get_node("Actors/ShepherdsHearth") as Node2D
	assert_float(_player.global_position.distance_to(hearth.global_position)).is_less(30.0 * PX)
	assert_str(_step(ROPE)).is_equal("barrow")
	assert_int(_creatures(zone.get_node("Actors/GapFlockCamp")).size()).is_equal(0)
