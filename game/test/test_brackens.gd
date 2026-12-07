extends GdUnitTestSuite
## The Brackens moor (docs/vision/regions/brackens.md; game/data/plans/brackens.json, tools/gen_brackens.py):
## in the test build only; one door from Crossroads' halt road, open only while the moor is in the build,
## Home again is done and the first night is won, so no night can be announced or restarted by walking in
## from the moor; the scene is what its plan writes; every place on it can be walked to; the three camps
## stand where the page says (the flock out of notice of the road, the dog running it, the ram among the
## stones, out of leash of the spur's mouth), the dog's and the ram's only once their quests ask; the dog
## runs, darts in and goes back to its run (enemies/road_runner.gd); each camp moves its quest, in order
## and with the flock freed first; the barrow's door waits for the barrow and for the well, and its mouth
## says why; the leads, before, through and after the strand; Iona joins; the shepherd's hearth rests for
## nothing; going down in a fight costs a little Glint and no progress, through the game's own path.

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
const DT := 1.0 / 60.0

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
	# these tests ask what the moor does without the barrow, then with it (_build_the_barrow): each starts without
	Zones.table.erase("the_barrow")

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

## A build with the barrow in it: the test build's own (data/test_build.json).
func _build_the_barrow() -> void:
	Zones.table["the_barrow"] = String(TestBuild.zones().the_barrow)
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
func test_the_halt_road_door_waits_for_the_moor_home_again_and_the_first_night() -> void:
	_finish(SLICE)
	SaveGame.set_flag("first_night_won")
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var town := Zones.current
	var door := town.get_node("Doors/ToBrackens") as Door
	assert_str(door.target_zone).is_equal("brackens")
	assert_str(door.target_spawn).is_equal("crossroads")
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"flags": ["zone_built:brackens", "first_night_won"], "done": ["home_again"]})
	assert_bool(door.is_open()).is_true()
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
	assert_str(halt.only_if).is_equal("")
	assert_float(door.global_position.x).is_greater(halt.global_position.x)
	# before Home again the door is shut (the audit of #563, 2): no drover in the middle of the slice
	SaveGame.data.quests["home_again"] = {"state": "active", "step": 0}
	assert_bool(door.is_open()).is_false()
	SaveGame.data.quests.erase("home_again")
	assert_bool(door.is_open()).is_false()
	_finish(["home_again"])
	assert_bool(door.is_open()).is_true()
	# an open door is no unfinished art (Matt, 4 Dec: "Fix the rule"): Crossroads keeps the plain tag
	assert_bool(TestBuild.shows_piece(town)).is_false()
	assert_str(TestBuild.tag(town)).is_equal(TestBuild.TAG)
	# a shipped build: the moor is not built and the door stays shut
	TestBuild.forced = false
	Zones.table.erase("brackens")
	assert_bool(door.is_open()).is_false()
	assert_bool(TestBuild.shows_piece(town)).is_false()

## The door and its arrival stand on the first night's lane (the audit of #563, 3). It is shut in every
## state a raid not yet won can be in, so nobody walks in from the moor while a night can be announced,
## pending or running; and once the first night is won, walking in from the moor moves no raid.
func test_walking_in_from_the_moor_cannot_announce_or_restart_a_night() -> void:
	_finish(SLICE)
	SaveGame.set_flag("shard_home:woodland")
	var night: Dictionary = Raids.defs.first_night
	assert_bool(Raids.earned(night)).is_true()            # the first night is owed: the next walk into town announces it
	assert_bool(Zones.go_to("crossroads", "square")).is_true()
	var door := Zones.current.get_node("Doors/ToBrackens") as Door
	# the door's arrival is on the night's lane, inside a raider's notice of where the raiders appear: the reason
	var lane: Array = night.lane_points
	var arrival := Zones.current.spawn_position("brackens") / PX
	assert_float(absf(arrival.y - float(lane[0][1]))).is_less(8.0)
	assert_float(arrival.distance_to(Vector2(RaidNight.SPAWN_IN, float(lane[0][1])))).is_less(float(night.notice))
	for st: String in Raids.STATES:
		if st == "won":
			continue
		Raids.rec().state = st
		assert_bool(door.is_open()).override_failure_message("the door to the moor is open with the raid %s" % st).is_false()
	# a lost night leaves the lantern dark and is offered again: still shut
	Raids.rec().state = "lost"
	SaveGame.set_flag("shard_lantern_dark")
	assert_bool(door.is_open()).is_false()
	# the night held: the door opens, and the walk out to the moor and back in announces nothing
	Raids.rec().id = "first_night"
	Raids.rec().state = "running"
	assert_int(Raids.win()).is_greater(0)
	assert_bool(SaveGame.has_flag("first_night_won")).is_true()
	assert_bool(door.is_open()).is_true()
	var asked := [0]
	var count := func() -> void: asked[0] += 1
	Raids.prepare_requested.connect(count)
	SaveGame.set_flag("first_night_announced", false)
	assert_bool(Zones.go_to(door.target_zone, door.target_spawn)).is_true()
	var back := Zones.current.get_node("Doors/ToCrossroads") as Door
	assert_bool(Zones.go_to(back.target_zone, back.target_spawn)).is_true()
	await _ticks(3)
	assert_str(Raids.state()).is_equal("won")
	assert_int(asked[0]).is_equal(0)
	assert_bool(SaveGame.has_flag("first_night_announced")).is_false()
	assert_bool(Raids.arrive("crossroads", "brackens")).is_false()
	assert_bool(Raids.running()).is_false()
	Raids.prepare_requested.disconnect(count)

func test_both_doors_between_the_town_and_the_moor_carry_the_player() -> void:
	_finish(SLICE)
	SaveGame.set_flag("first_night_won")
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

func test_the_stand_in_solids_are_what_the_art_pass_may_inherit() -> void:
	var zone := _moor()
	await _ticks(2)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/brackens.json"))
	# the drove well stops a shot, as every well does (docs/physics.md, never low); the fold's walls are low
	assert_bool(Arrow.is_low(zone.get_node("Props/WellBody"))).is_false()
	for wall in ["FoldWallNBody", "FoldWallWBody", "FoldWallSBody", "MarkerStoneBody"]:
		assert_bool(Arrow.is_low(zone.get_node("Props/" + wall))).override_failure_message(wall).is_true()
	# gorse is tall gorse: over the height that makes a solid low (64 texels), so it is right that it stops arrows
	assert_int(int(plan.gorse_height)).is_greater_equal(64)
	for g: Dictionary in plan.gorse:
		var body := zone.get_node("Props/%sBody" % String(g.id).to_pascal_case())
		assert_bool(Arrow.is_low(body)).is_false()
		assert_int(int(body.get_meta("impact_face"))).is_equal(int(plan.gorse_height))
	# the hut's door is wide enough for the folk who use it (an adult is 25 px tall, 16 px across the shoulders)
	var hut: Dictionary = plan.stones.filter(func(st: Dictionary) -> bool: return st.id == "hut")[0]
	assert_int(int(hut.door[0])).is_greater_equal(16)
	assert_int(int(hut.door[1])).is_greater_equal(25)
	# no gap between two of the fold's walls is a slit: each pair either meets or leaves a body room to pass twice over
	var walls: Array = plan.low.filter(func(l: Dictionary) -> bool: return String(l.id).begins_with("fold_wall"))
	for i in walls.size():
		for j in range(i + 1, walls.size()):
			var a := Rect2(walls[i].rect[0], walls[i].rect[1], walls[i].rect[2], walls[i].rect[3])
			var b := Rect2(walls[j].rect[0], walls[j].rect[1], walls[j].rect[2], walls[j].rect[3])
			var gap := maxf(maxf(b.position.x - a.end.x, a.position.x - b.end.x), maxf(b.position.y - a.end.y, a.position.y - b.end.y))
			assert_bool(gap <= 0.0 or gap >= 12.0).override_failure_message("%s and %s leave a %s px slit" % [walls[i].id, walls[j].id, gap]).is_true()
	# the paw prints lie on open ground: none on a wall, a stone or the bank
	var space := zone.get_world_2d().direct_space_state
	var prints: Dictionary = plan.pictures.filter(func(pic: Dictionary) -> bool: return pic.id == "paw_prints")[0]
	for at: Array in prints.points:
		assert_bool(_fits(space, Vector2(at[0], at[1]) * PX, 6.0)).override_failure_message("a paw print at %s is on something solid" % str(at)).is_true()

func test_the_camps_stand_where_the_page_says() -> void:
	var zone := _moor()
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/brackens.json"))
	# the flock: four rushers, each out of notice (100 px) of anyone on the road, measured at the road's south
	# edge along its whole run on the valley side, and of the drover, Iona and the arrival, with 20 px to spare;
	# and each within earshot (100 px) of another, so they wake together
	var flock := _creatures(zone.get_node("Actors/GapFlockCamp"))
	assert_array(flock.map(func(e: SliceEnemy) -> String: return e.role)).is_equal(["rusher", "rusher", "rusher", "rusher"])
	var road_south := float(plan.road.points[0][1]) + float(plan.road.width) / 2.0
	assert_float(road_south).is_equal(310.0)
	var quiet: Array[Vector2] = [zone.spawn_position("crossroads"),
		(zone.get_node("Actors/Drover") as Node2D).global_position + Vector2(0, 14 * PX),
		(zone.get_node("Actors/Iona") as Node2D).global_position + Vector2(0, 14 * PX)]
	for x in range(696, 868, 4):
		quiet.append(Vector2(x, road_south) * PX)
	for e: SliceEnemy in flock:
		for at in quiet:
			assert_float(e.global_position.distance_to(at)).override_failure_message(
				"%s is within 120 px of someone at %s" % [e.name, (at / PX).round()]).is_greater_equal(SliceEnemy.NOTICE + 20.0 * PX)
		assert_bool(flock.any(func(o: SliceEnemy) -> bool:
			return o != e and o.global_position.distance_to(e.global_position) <= SliceEnemy.ALERT)).is_true()
		assert_int(e.max_hp).is_equal(4)             # a rusher's strength is as it was
	# the gorse stops an arrow from the road at a rusher behind it, and lets one through a gap
	assert_bool(Arrow.walled_off(space, Vector2(720, 300) * PX, Vector2(720, 430) * PX)).is_true()
	assert_bool(Arrow.walled_off(space, Vector2(744, 300) * PX, Vector2(744, 400) * PX)).is_false()
	# the dog: one road runner. Nothing solid stands on its road (a creature's body and more fits all along
	# it), on the open moor (east of the west reach) nothing solid is within 24 px of it, and every point of it
	# is out of the hearth's fight range, so the dog on its run never forbids the rest
	var dogs := _creatures(zone.get_node("Actors/If_stray_dog/StrayDogCamp"))
	assert_int(dogs.size()).is_equal(1)
	var dog := dogs[0] as RoadRunner
	assert_object(dog).is_not_null()
	assert_str(dog.role).is_equal("rusher")
	var hearth := zone.get_node("Actors/ShepherdsHearth") as RestSpot
	var s := 0.0
	while s <= dog._length:
		var at := dog.point_at(s)
		assert_bool(_fits(space, at, 12.0 * PX)).override_failure_message("something solid on the dog's road at %s" % (at / PX).round()).is_true()
		if at.x >= 240.0 * PX:
			assert_bool(_fits(space, at, 24.0 * PX)).override_failure_message("something solid within 24 px of the dog's road at %s" % (at / PX).round()).is_true()
		assert_float(at.distance_to(hearth.global_position)).is_greater(RestSpot.FIGHT_RANGE)
		s += 8.0 * PX
	assert_float(dog._length / PX).is_between(240.0, 280.0)
	# the ram: one elite under the tor. The spur's mouth is out of his leash, so he is woken and fought on the
	# spur; all three standing stones are inside his leash, between his home and the mouth; each breaks the
	# line to a point straight behind it, and the open spur beside it does not
	var rams := _creatures(zone.get_node("Actors/If_spur_tor/SpurTorCamp"))
	assert_array(rams.map(func(e: SliceEnemy) -> String: return e.role)).is_equal(["elite"])
	var ram := rams[0] as SliceEnemy
	var spur: Dictionary = plan.ground.filter(func(g: Dictionary) -> bool: return g.id == "heather_spur")[0]
	assert_int(int(spur.rect[2])).is_less_equal(96)
	var mouth := Vector2(spur.rect[0] + spur.rect[2] / 2.0, spur.rect[1] + spur.rect[3]) * PX
	assert_float(ram.global_position.distance_to(mouth)).is_greater(SliceEnemy.LEASH + 12.0 * PX)
	for corner in [Vector2(spur.rect[0], spur.rect[1] + spur.rect[3]), Vector2(spur.rect[0] + spur.rect[2], spur.rect[1] + spur.rect[3])]:
		assert_float(ram.global_position.distance_to(corner * PX)).is_greater(SliceEnemy.LEASH)
	var stones: Array = plan.stones.filter(func(st: Dictionary) -> bool: return String(st.id).begins_with("stone_"))
	assert_int(stones.size()).is_equal(3)
	for st: Dictionary in stones:
		var mid := Vector2(st.rect[0] + st.rect[2] / 2.0, st.rect[1] + st.rect[3] / 2.0) * PX
		assert_float(ram.global_position.distance_to(mid)).is_less(SliceEnemy.NOTICE)
		assert_float(mid.y).is_between(ram.global_position.y, mouth.y)
		var probe: Node2D = auto_free(Node2D.new())
		zone.add_child(probe)
		probe.global_position = mid + Vector2(0, -14 * PX)
		assert_bool(EnemySteer.line_clear(probe, mid + Vector2(0, 14 * PX))).override_failure_message(String(st.id)).is_false()
		probe.global_position = mid + Vector2(-14 * PX, -14 * PX)
		assert_bool(EnemySteer.line_clear(probe, mid + Vector2(-14 * PX, 14 * PX))).override_failure_message(String(st.id)).is_true()
	# the hearth is out of fight range of every camp's home, so a camp at home never forbids the rest
	for e: SliceEnemy in flock + rams:
		assert_float(e.global_position.distance_to(hearth.global_position)).is_greater(RestSpot.FIGHT_RANGE)

# --- the dog ----------------------------------------------------------------------------------------
## The dog out on its road, stepped by hand (its own `step`, then its velocity carried out: the road is open
## ground), the player standing far off unless a test moves them.
func _dog_out(zone: Zone) -> RoadRunner:
	Quests.notify("talk:shepherd")
	await _ticks(3)
	var dog := _creatures(zone.get_node("Actors/If_stray_dog/StrayDogCamp"))[0] as RoadRunner
	dog.set_physics_process(false)
	dog.target = _player
	_player.global_position = Vector2(560, 60) * PX          # the moor's far corner: off the dog's ground
	return dog

func _run_dog(dog: RoadRunner, seconds: float, until := "") -> float:
	var t := 0.0
	while t < seconds:
		dog.step(DT)
		dog.global_position += dog.velocity * DT
		t += DT
		if until != "" and dog.state == until:
			break
	return t

## No creature of the flock can hold a spot that cannot be shot (the final chain, 4 Dec: a rusher wedged in an
## 8 px slot between two clumps, every arrow stopping on a corner, 193 shots in 180 s). On the real scene:
## wherever in the thicket a creature's body fits (every 2 px, the pockets they stand in among them), an
## archer's body fits 20 or 36 px off on three neighbouring sixteenths of the compass (an arc of 45 degrees,
## not one exact line), inside the leash of a creature that can be there, each with a clear line for an
## arrow's whole width. And by the plan: two clumps, or a clump and the bank, either meet
## or leave 16 px, twice a creature's body.
func test_nowhere_in_the_thicket_can_a_creature_stand_that_an_arrow_cannot_reach() -> void:
	var zone := _moor()
	await _ticks(2)
	var space := zone.get_world_2d().direct_space_state
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/brackens.json"))
	var side: Dictionary = plan.ground.filter(func(g: Dictionary) -> bool: return g.id == "valley_side")[0]
	var ground := Rect2(side.rect[0], side.rect[1], side.rect[2], side.rect[3])
	var clumps: Array = plan.gorse
	for i in clumps.size():
		var a := Rect2(clumps[i].rect[0], clumps[i].rect[1], clumps[i].rect[2], clumps[i].rect[3])
		assert_bool(ground.encloses(a)).override_failure_message("%s is not on the valley side" % clumps[i].id).is_true()
		# the gap's own opening in the west bank (y 256 to 336) is north of every clump, so each side is bank
		for edge: float in [a.position.x - ground.position.x, ground.end.x - a.end.x, ground.end.y - a.end.y]:
			assert_bool(edge <= 0.0 or edge >= 16.0).override_failure_message("%s leaves a %s px slit at the bank" % [clumps[i].id, edge]).is_true()
		for j in range(i + 1, clumps.size()):
			var b := Rect2(clumps[j].rect[0], clumps[j].rect[1], clumps[j].rect[2], clumps[j].rect[3])
			var gap := maxf(maxf(b.position.x - a.end.x, a.position.x - b.end.x), maxf(b.position.y - a.end.y, a.position.y - b.end.y))
			assert_bool(gap <= 0.0 or gap >= 16.0).override_failure_message("%s and %s leave a %s px slit" % [clumps[i].id, clumps[j].id, gap]).is_true()
	var homes: Array = _creatures(zone.get_node("Actors/GapFlockCamp")).map(func(e: SliceEnemy) -> Vector2: return e.home)
	assert_int(homes.size()).is_equal(4)
	var body := 11.5               # a creature's body is 12 texels; a hair under, so a slot of exactly its width counts as a place it can be
	var spots := 0
	var pockets := 0
	var bad: Array = []
	var places: Array[Vector2] = []
	for home: Vector2 in homes:
		places.append(home)
	for y in range(int(ground.position.y) + 112, int(ground.end.y), 2):
		for x in range(int(ground.position.x), int(ground.end.x), 2):
			places.append(Vector2(x, y) * PX)
	for n in places.size():
		var at := places[n]
		if not _fits(space, at, body):
			continue
		spots += 1
		if n < homes.size():
			pockets += 1
		# the sixteen ways round it: which are open, at either distance
		var ways: Array[bool] = []
		for k in 16:
			var way := false
			for far: float in [20.0, 36.0]:
				var from := at + Vector2.RIGHT.rotated(TAU * k / 16.0) * far * PX
				if not ground.grow(-PLAYER_R / PX).has_point(from / PX) or not _fits(space, from, PLAYER_R):
					continue
				if Arrow.walled_off(space, from, at):
					continue
				if homes.any(func(h: Vector2) -> bool: return h.distance_to(at) <= SliceEnemy.LEASH and h.distance_to(from) <= SliceEnemy.LEASH):
					way = true
					break
			ways.append(way)
		# three ways side by side: an arc of 45 degrees to shoot from, so the archer need not find one exact line
		var open := false
		for k in 16:
			if ways[k] and ways[(k + 1) % 16] and ways[(k + 2) % 16]:
				open = true
				break
		if not open and bad.size() < 6:
			bad.append((at / PX).round())
	assert_int(pockets).override_failure_message("a pocket of the flock is on something solid").is_equal(4)
	assert_int(spots).is_greater(2000)
	assert_array(bad).override_failure_message("a creature fits where no arrow reaches it: %s" % str(bad)).is_empty()

func test_the_dog_runs_the_road_to_and_fro() -> void:
	_finish(SLICE)
	var zone := _moor("moor")
	var dog: RoadRunner = await _dog_out(zone)
	assert_int(dog.max_hp).is_equal(RoadRunner.STRENGTH)
	assert_int(dog.hp).is_equal(8)
	assert_float(RoadRunner.RUN).is_equal(34.0 * PX * SliceEnemy.RUN_IN)       # the existing approach speed at the run-in pace
	var from := dog.global_position
	_run_dog(dog, 2.0)
	assert_str(dog.state).is_equal("leash")                                     # its run: the state the look walks in
	assert_float(dog.along).is_between(1.8 * RoadRunner.RUN, 2.05 * RoadRunner.RUN)
	assert_float(dog.distance_to_road(dog.global_position)).is_less(3.0)
	assert_float(dog.global_position.x).is_less(from.x)                         # westwards first, from the hut's end
	# to the far end and back: it turns at each end and stays on the road throughout
	var turned_west := false
	var turned_east := false
	var t := 0.0
	while t < 2.2 * dog._length / RoadRunner.RUN:
		_run_dog(dog, 0.1)
		t += 0.1
		assert_float(dog.distance_to_road(dog.global_position)).is_less(4.0 * PX)      # it rounds the road's one bend
		if dog.way < 0.0:
			turned_west = true
		elif turned_west:
			turned_east = true
	assert_bool(turned_west and turned_east).is_true()
	# nobody near: it never left its run
	assert_str(dog.state).is_equal("leash")

func test_the_dog_darts_in_with_a_tell_strikes_once_and_goes_back_to_its_run() -> void:
	_finish(SLICE)
	var zone := _moor("moor")
	var dog: RoadRunner = await _dog_out(zone)
	_run_dog(dog, SliceEnemy.ARRIVAL_GRACE + 0.2)
	# someone comes within its notice, on open ground: it turns off the road at the run-in pace
	_player.global_position = dog.global_position + Vector2(-40, 70) * PX
	var left_road_at := dog.global_position
	_run_dog(dog, 0.1)
	assert_str(dog.state).is_equal("approach")
	assert_bool(dog._run_in).is_true()
	assert_float(dog.velocity.length()).is_equal_approx(RoadRunner.RUN, 1.0)
	# its tell is the role's own, the whole of it, standing still
	var t := _run_dog(dog, 4.0, "windup")
	assert_str(dog.state).is_equal("windup")
	assert_float(t).is_less(2.0)
	assert_float(dog.windup_time()).is_equal(0.95)
	var told := _run_dog(dog, 2.0, "attack")
	assert_float(told).is_between(0.9, 1.0)
	# one strike: a heart, no more
	var hearts := _player.hp
	_run_dog(dog, 1.0, "recover")
	assert_int(_player.hp).is_equal(hearts - 1)
	# after the recovery it goes back to its run and keeps to it, however near the player stands
	var rest := _run_dog(dog, 2.0, "leash")
	assert_float(rest).is_between(RoadRunner.RECOVERY - 0.05, RoadRunner.RECOVERY + 0.05)
	assert_float(dog.keep).is_equal_approx(RoadRunner.RUN_ON, 0.05)
	_player.global_position = dog.global_position + Vector2(0, 30) * PX
	_run_dog(dog, RoadRunner.RUN_ON - 0.2)
	assert_str(dog.state).is_equal("leash")
	assert_float(dog.distance_to_road(left_road_at)).is_less(3.0)
	# then nearness turns it again: the next pass
	_player.global_position = dog.global_position + Vector2(0, 60) * PX
	_run_dog(dog, 0.5, "approach")
	assert_str(dog.state).is_equal("approach")

func test_the_dog_lives_to_arrive_can_always_be_hurt_and_is_whole_again_when_left() -> void:
	_finish(SLICE)
	var zone := _moor("moor")
	var dog: RoadRunner = await _dog_out(zone)
	_run_dog(dog, SliceEnemy.ARRIVAL_GRACE + 0.2)
	# one approach, from its notice to the strike, at the run-in pace and through its tell
	var approach := (SliceEnemy.NOTICE - dog.reach()) / RoadRunner.RUN + dog.windup_time()
	var shot := _player.sprite.duration("primary")
	assert_float(shot).is_between(0.5, 0.9)
	var bow: Dictionary = Gear.line("bow")
	var quick := float(bow.tiers[0].effect.draw_speed)
	var bodkin := int(bow.tiers[1].effect.arrow_damage)
	# with the bow as it comes, and with the waxed string, the arrows of one approach leave it standing
	assert_int(int(approach / shot) * 1).is_less(RoadRunner.STRENGTH)
	assert_int(int(approach / (shot / quick)) * 1).is_less(RoadRunner.STRENGTH)
	# with bodkin heads no more than every arrow of one approach landing frees it: never before its strike is due
	assert_int(int(approach / (shot / quick)) * bodkin).is_less_equal(RoadRunner.STRENGTH)
	# an arrow from as far as an arrow flies counts (no glance), and turns it at once, even inside its run-on
	_player.global_position = dog.global_position + Vector2(0, 120) * PX
	dog.keep = RoadRunner.RUN_ON
	assert_bool(dog.take_hit(1, Vector2.UP, 0.0)).is_true()
	assert_int(dog.hp).is_equal(RoadRunner.STRENGTH - 1)
	assert_str(dog.state).is_equal("approach")
	# the player leaves its ground (further than its leash from every point of the road): back to its run, and
	# three seconds later it is whole again. Standing off the road but on its ground, it does not heal
	_player.global_position = Vector2(560, 60) * PX
	assert_float(dog.distance_to_road(_player.global_position)).is_greater(SliceEnemy.LEASH)
	_run_dog(dog, Enemy.PROVOKED_TIME + 0.5)
	assert_str(dog.state).is_equal("leash")
	assert_int(dog.hp).is_equal(RoadRunner.STRENGTH - 1)
	_run_dog(dog, SliceEnemy.HOME_HEAL_TIME + 0.2)
	assert_int(dog.hp).is_equal(RoadRunner.STRENGTH)
	dog.hp = 3
	_player.global_position = dog.point_at(dog._length / 2.0) + Vector2(0, 120) * PX
	_run_dog(dog, RoadRunner.RUN_ON + SliceEnemy.HOME_HEAL_TIME + 1.0)
	assert_int(dog.hp).is_less(RoadRunner.STRENGTH)

# --- the quests -------------------------------------------------------------------------------------
func test_the_flock_plays_from_the_drover_to_the_drover() -> void:
	_finish(SLICE)
	var zone := _moor()
	assert_str(Quests.state(FLOCK)).is_equal("none")
	assert_bool((zone.get_node("Actors/Drover") as Interactable).wants_talk()).is_true()
	assert_str(_lines("drover")).contains("Free them for me?")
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

## Out of order (the audit of #563, 1): the thicket is beside the arrival, so it can be fought before the
## drover is spoken to. With no quest waiting on the camp nothing used to tell the zone, and the freed sheep
## did not stand at the fire the beat card names until the next talk; and the drover asked for a flock
## already freed. The camp's news (world/camp_news.gd) shows them at once, the drover says what he sees, and
## the quest's `done_if` carries the step.
func test_the_flock_freed_before_the_drover_is_asked() -> void:
	_finish(SLICE)
	var zone := _moor()
	await _ticks(2)
	assert_object(zone.get_node("CampNews") as CampNews).is_not_null()
	var calm := zone.get_node("Props/If_flock_calm") as Conditional
	assert_bool(calm.visible).is_false()
	var told := []
	var hear := func(id: String) -> void: told.append(id)
	Village.changed.connect(hear)
	_free_all(zone.get_node("Actors/GapFlockCamp"))
	Village.changed.disconnect(hear)
	assert_array(told).is_equal(["camp_cleared:gap_flock"])
	assert_str(Quests.state(FLOCK)).is_equal("none")          # no quest moved: nothing else told the zone
	assert_bool(calm.visible).override_failure_message("the freed flock is not at the drover's fire").is_true()
	await get_tree().create_timer(0.3).timeout
	# the drover sees them: he does not ask for what is done
	var drover := zone.get_node("Actors/Drover") as Interactable
	assert_bool(drover.wants_talk()).is_true()
	assert_str(_lines("drover")).contains("here they come out of the gorse")
	assert_str(_lines("drover")).not_contains("Free them for me?")
	Quests.notify("talk:drover")
	# the quest starts and its first step is already done (done_if): he counts them next
	assert_str(_step(FLOCK)).is_equal("drover")
	assert_str(_lines("drover")).contains("Forty-two")
	var glint := int(SaveGame.data.glint)
	Quests.notify("talk:drover")
	assert_str(Quests.state(FLOCK)).is_equal("done")
	assert_int(int(SaveGame.data.glint) - glint).is_equal(30)          # paid once, as in order
	assert_str(_step(ROPE)).is_equal("well")
	await _ticks(1)

func test_the_dog_is_on_the_road_once_the_shepherd_asks_and_comes_home() -> void:
	_finish(SLICE)
	var zone := _moor("moor")
	await _ticks(3)
	var camp := zone.get_node("Actors/If_stray_dog/StrayDogCamp") as Camp
	var dog := _creatures(camp)[0] as SliceEnemy
	assert_bool(_active(dog)).override_failure_message("the dog is live before the shepherd asks").is_false()
	assert_bool(zone.get_node("Props/If_dog_home").visible).is_false()
	assert_str(_lines("shepherd")).contains("running and running")
	Quests.notify("talk:shepherd")
	assert_str(_step(DOG)).is_equal("dog")
	await _ticks(3)
	assert_bool(_active(dog)).is_true()
	# he runs the road, as she says: a second later he is somewhere else on it
	var from := dog.global_position
	_player.global_position = Vector2(560, 60) * PX
	await get_tree().create_timer(1.0).timeout
	assert_float(dog.global_position.distance_to(from)).is_greater(30.0 * PX)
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
	# he sleeps in front of the hut, by her fire: where the hearth's line has him shift over
	var home := zone.get_node("Props/If_dog_home") as Conditional
	assert_bool(home.visible).is_true()
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/brackens.json"))
	var lies: Dictionary = plan.pictures.filter(func(pic: Dictionary) -> bool: return pic.id == "dog_home")[0]
	var hearth := zone.get_node("Actors/ShepherdsHearth") as Node2D
	assert_float((Vector2(lies.at[0], lies.at[1]) * PX).distance_to(hearth.global_position)).is_less(20.0 * PX)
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
	SaveGame.set_flag("camp_cleared:gap_flock")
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
	# she stays at the gap for now, and says she will follow: nothing on screen is promised that is not there
	assert_str(_lines("iona")).contains("next storm")
	assert_str(_lines("iona")).contains("follow you down to Crossroads")
	assert_bool((zone.get_node("Actors/Iona") as Interactable).is_visible_in_tree()).is_true()
	assert_str(_lines("tor_stones")).contains("gone down to the flock")
	# the waymark speaks of a flock still at the fire, as it is
	assert_bool(zone.get_node("Props/If_flock_calm").visible).is_true()
	assert_str(_lines("drove_marker")).contains("means to take his flock past it")
	assert_str(_lines("drove_marker")).not_contains("hoof marks")

# --- the leads --------------------------------------------------------------------------------------
func test_the_leads_point_at_the_moor_and_back_to_the_drover() -> void:
	_finish(SLICE + FROSTLINE)
	# the first night not won: the door is shut, and the tracker says so instead of sending the player to it
	var lead := Quests.lead()
	assert_str(lead.get("title", "")).is_equal("The Drover's Road")
	assert_str(lead.get("text", "")).contains("opens once Crossroads has held a night")
	assert_str(lead.get("text", "")).not_contains("Take the halt road")
	SaveGame.set_flag("first_night_won")
	# every Frostline and valley lead has had its say: the tracker sends the player west
	lead = Quests.lead()
	assert_str(lead.get("title", "")).is_equal("The Drover's Road")
	assert_str(lead.get("text", "")).contains("halt road west out of Crossroads")
	# the lead and the door open on the same conditions
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/crossroads.json"))
	var door: Dictionary = plan.doors.filter(func(d: Dictionary) -> bool: return d.id == "to_brackens")[0]
	assert_array(lead["if"].flags).contains_exactly_in_any_order(door["if"].flags)
	assert_array(lead["if"].done).is_equal(door["if"].done)
	# an earlier lead still comes first
	SaveGame.data.quests.erase("a1_a_cup_by_the_stove")
	assert_str(Quests.lead().get("text", "")).contains("Tam is warming up")
	_finish(["a1_a_cup_by_the_stove"])
	# a shipped build has no moor and says nothing of it
	TestBuild.forced = false
	Zones.table.erase("brackens")
	assert_str(Quests.lead().get("text", "")).not_contains("drover")
	assert_str(Quests.lead().get("text", "")).not_contains("Brackens")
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
	SaveGame.set_flag("shard_home:brackens")
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	Quests.notify("talk:drover")
	assert_str(Quests.tracked_text()).is_equal("The road west: Free the old ram on the Heather spur")

## After the strand the tracker is never blank (the audit of #563, 10).
func test_the_leads_after_iona_joins() -> void:
	_finish(SLICE + FROSTLINE + [FLOCK, ROPE, WEST])
	SaveGame.set_flag("first_night_won")
	SaveGame.set_flag("shard_home:woodland")
	SaveGame.set_flag("shard_home:frostline")
	# a save where Iona has joined and the moor's shard is not in the lantern: the lantern is next
	var lead := Quests.lead()
	assert_str(lead.get("title", "")).is_equal("Crossroads")
	assert_str(lead.get("text", "")).contains("Set the Brackens' shard in the lantern")
	# three shards home and the circle not yet woken, in a build without the circle's trial: the story waits for it,
	# said as the sealed caves were
	var trial := String(Zones.table.get("circle_trial", ""))
	Zones.table.erase("circle_trial")
	SaveGame.set_flag("shard_home:brackens")
	lead = Quests.lead()
	assert_str(lead.get("title", "")).is_equal("The stone circle")
	assert_str(lead.get("text", "")).contains("The stone circle is still asleep. The story goes on when it wakes")
	var caves: Array = Quests.leads.filter(func(l: Dictionary) -> bool: return String(l.get("text", "")).contains("ice caves"))
	assert_str(String(caves[0].text)).contains("The story goes on when they open")
	# with a shard missing the circle's lead says nothing, and it never hides the way back to the drover
	SaveGame.set_flag("shard_home:frostline", false)
	assert_str(Quests.lead().get("text", "")).not_contains("stone circle")
	SaveGame.set_flag("shard_home:frostline")
	SaveGame.data.quests.erase(WEST)
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	# the lantern does not start the circle's quest while its trial is not built (it could only wait at its first
	# step), so the lead stays true
	_finish([WEST])
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("none")
	assert_str(Quests.lead().get("text", "")).contains("The stone circle is still asleep")
	# with the trial in the build, as the test build has it since 6 Dec (docs/vision/regions/circle-trial.md), the
	# lead sends the player to the lantern, the quest starts there, is tracked, and the lead is gone
	assert_str(trial).is_equal("res://zones/circle_trial/circle_trial.tscn")
	Zones.table["circle_trial"] = trial
	assert_str(Quests.lead().get("title", "")).is_equal("The stone circle")
	assert_str(Quests.lead().get("text", "")).contains("Look at the lantern on the square")
	# ... and still never before Iona is found
	SaveGame.data.quests.erase(WEST)
	assert_str(Quests.lead().get("text", "")).contains("Tell the drover at the gap")
	_finish([WEST])
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("active")
	assert_str(Quests.tracked_text()).contains("The circle wakes")

# --- the hearth and going down ---------------------------------------------------------------------
func test_the_shepherds_hearth_rests_for_nothing() -> void:
	_finish(SLICE)
	var zone := _moor("start")
	Quests.notify("talk:shepherd")           # the dog is out on its road: nowhere on it is a fight near the hearth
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

## Going down for real, in the game scene and through its own path (game.gd `_on_downed`): a rusher of the
## flock strikes the player's last heart away, the fall plays, and the player gets up by the shepherd's
## hearth with full hearts, a fifth of the carried Glint lying where they fell, the quest where it was, and
## the whole flock back in the thicket (a camp not yet cleared comes back whole), the one freed before paying
## nothing a second time.
func test_going_down_in_the_thicket_the_player_gets_up_at_the_hearth() -> void:
	Zones.current = null
	Zones.root = null
	_finish(SLICE)
	SaveGame.set_flag("first_night_won")
	SaveGame.data.quests[FLOCK] = {"state": "active", "step": 0}
	SaveGame.data.zone = "brackens"
	SaveGame.data.spawn = "crossroads"
	SaveGame.data.glint = 100
	var g: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(g)
	await _ticks(3)
	var player: Player = g.player
	var zone := Zones.current
	assert_str(zone.zone_id).is_equal("brackens")
	var flock := _creatures(zone.get_node("Actors/GapFlockCamp"))
	assert_int(flock.size()).is_equal(4)
	# one of the four is freed first
	var first := flock[0] as SliceEnemy
	var first_name := String(first.name)
	player.global_position = first.global_position + Vector2(48, 0)
	first.target = player
	first.take_hit(first.hp, Vector2.RIGHT, 0.0)
	assert_int(int(SaveGame.data.glint)).is_equal(100 + GlintCache.fight_glint("creature"))
	# then a rusher's own strike takes the last heart: the player stands in its reach until it lands
	var rusher := flock[1] as SliceEnemy
	var fell := rusher.global_position + Vector2(0, -40)
	player.global_position = fell
	player.reset_motion()
	player.hp = 1
	var down := [false]
	player.downed.connect(func() -> void: down[0] = true)
	var waited := 0.0
	while not down[0] and waited < 12.0:
		if not player.is_defeated():
			player.global_position = fell                      # held where they stand: no input, no knockback away
		await get_tree().physics_frame
		waited += DT
	assert_bool(down[0]).override_failure_message("no rusher struck the player down in 12 s").is_true()
	await _ticks(6)
	# up by the hearth, whole, a little poorer, nothing else lost
	zone = Zones.current
	assert_str(zone.zone_id).is_equal("brackens")
	assert_vector(player.global_position).is_equal(zone.spawn_position("start"))
	var hearth := zone.get_node("Actors/ShepherdsHearth") as Node2D
	assert_float(player.global_position.distance_to(hearth.global_position)).is_less(30.0 * PX)
	assert_int(player.hp).is_equal(player.max_hp)
	var carried := 100 + GlintCache.fight_glint("creature")
	var left := carried - int(SaveGame.data.glint)
	assert_int(left).is_equal(GlintCache.amount_for(carried, GlintCache.floor_glint()))
	assert_int(left).is_greater(0)
	var pickups := zone.actors.get_children().filter(func(n: Node) -> bool: return n is GlintCachePickup)
	assert_int(pickups.size()).is_equal(1)
	assert_float((pickups[0] as Node2D).global_position.distance_to(fell)).is_less(60.0 * PX)
	assert_str(_step(FLOCK)).is_equal("flock")
	assert_bool(SaveGame.has_flag("camp_cleared:gap_flock")).is_false()
	# the whole flock is back, and the one freed before is not paid again
	flock = _creatures(zone.get_node("Actors/GapFlockCamp"))
	assert_int(flock.size()).is_equal(4)
	for e: SliceEnemy in flock:
		assert_int(e.hp).is_equal(e.max_hp)
	assert_int(GlintCache.pay_once("gap_flock/%s" % first_name, "creature")).is_equal(0)
