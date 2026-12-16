extends GdUnitTestSuite
## Dust Gulch in the running game. Distances, including the walk to shade, are
## measured on the actual physics floor with the same body as the play driver.

const WalkGrid := preload("res://tools/walk_grid.gd")
const PX := 3.0
const TOWN := "dust_gulch"
const ROAD := "drovers_road"
const MARSHAL := "a3_steam_for_the_marshal"
const ACCEPT := "accept:water_seller_spring"
const BANK := "Actors/PalmSpring/"
const ROW := "Actors/WindpumpRowCamp"
const WASH := "Actors/MuleWashCamp"
const SAVE := "user://test_dust_gulch_map.json"

var _old_path: String
var _old_build: Variant
var _added: PackedStringArray
var _player: Player
var _plan: Dictionary
var _rooms: Dictionary

func before_test() -> void:
	_old_path = SaveGame.path
	_old_build = TestBuild.forced
	SaveGame.path = SAVE
	TestBuild.forced = true
	_added = Zones.add_test_zones()
	Zones.current = null
	_plan = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/dust_gulch.json"))
	_rooms = {}
	for room: Dictionary in _plan.rooms:
		_rooms[room.id] = _rect(room.rect)
	# Advance the road's real exit through both Palm Spring jobs.
	assert_int(SaveGame.load_save("res://tools/routes/palm_spring.save.json")).is_equal(OK)
	for event: String in [ACCEPT, "camp:palm_grove", "talk:mirra", "talk:pool_outlet",
			"camp:rock_arch", "talk:lost_barrel", "talk:water_seller_spring"]:
		if event.begins_with("camp:"):
			SaveGame.set_flag("camp_cleared:" + event.trim_prefix("camp:"))
		assert_bool(Quests.notify(event)).override_failure_message(event).is_true()
	assert_str(Quests.state(MARSHAL)).is_equal("none")

func after_test() -> void:
	for id in _added:
		Zones.table.erase(id)
	Zones.current = null
	Zones.root = null
	Zones.player = null
	_player = null
	TestBuild.forced = _old_build
	SaveGame.path = _old_path
	SaveGame.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func _ticks(count := 3) -> void:
	for i in count:
		await get_tree().physics_frame

func _go(id: String, spawn: String) -> Zone:
	if _player == null:
		var holder: Node2D = auto_free(Node2D.new())
		add_child(holder)
		_player = auto_free(load("res://actors/player.tscn").instantiate())
		_player.input_enabled = false
		Zones.attach(holder, _player)
	assert_bool(Zones.go_to(id, spawn)).is_true()
	await _ticks()
	return Zones.current

func _town() -> Zone:
	assert_bool(Quests.notify(ACCEPT)).is_true()
	assert_str(Quests.state(MARSHAL)).is_equal("active")
	return await _go(TOWN, ROAD)

func _rect(r: Array) -> Rect2:
	return Rect2(r[0] * PX, r[1] * PX, r[2] * PX, r[3] * PX)

func _door_box(door: Door) -> Rect2:
	var shape := door.get_node("Shape") as CollisionShape2D
	var size := (shape.shape as RectangleShape2D).size
	return Rect2(shape.global_position - size / 2.0, size)

## Measure the visible polygons, including their parents' transforms.
func _drawn(zone: Zone, path: String) -> Rect2:
	var node := zone.get_node(path)
	var parts := node.find_children("*", "Polygon2D", true, false)
	if node is Polygon2D:
		parts.append(node)
	var vertices := PackedVector2Array()
	for part: Polygon2D in parts:
		if part.is_visible_in_tree():
			vertices.append_array(part.global_transform * part.polygon)
	assert_bool(vertices.is_empty()).override_failure_message(path).is_false()
	if vertices.is_empty():
		return Rect2()
	var box := Rect2(vertices[0], Vector2.ZERO)
	for point in vertices:
		box = box.expand(point)
	return box

func test_only_the_test_build_has_the_town_and_the_scenes_match_the_plans() -> void:
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(shipped.has(TOWN)).is_false()
	assert_str(TestBuild.zones().get(TOWN, "")).is_equal("res://zones/dust_gulch/dust_gulch.tscn")
	var zone := await _town()
	assert_str(zone.zone_id).is_equal(TOWN)
	assert_bool(zone.bounds == _rect([0, 0, 640, 384])).is_true()
	assert_bool(Zones.in_lab()).is_false()
	assert_str(TestBuild.tag(zone)).is_equal(TestBuild.TAG_UNFINISHED)
	for id: String in [TOWN, ROAD]:
		var output: Array = []
		var tool := ProjectSettings.globalize_path("res://tools/gen_%s.py" % id)
		assert_int(OS.execute("python3", [tool, "--check"], output, true)).override_failure_message("\n".join(output)).is_equal(0)

func _check_hurdle(road: Zone, open: bool) -> void:
	var door := road.get_node("Doors/ToDustGulch") as Door
	assert_str(door.target_zone).is_equal(TOWN)
	assert_str(door.target_spawn).is_equal(ROAD)
	assert_dict(JSON.parse_string(door.only_if)).is_equal({"started": [MARSHAL], "flags": ["zone_built:dust_gulch"]})
	assert_bool(door.is_open()).is_equal(open)
	for part: String in ["FanWay", "Pic_FanHurdle", "FanHurdleBody"]:
		var parent := "Actors/SpringBank/" if part == "Pic_FanHurdle" else BANK
		var node := road.get_node(parent + part) as Node2D
		assert_bool(node.is_visible_in_tree()).override_failure_message(part).is_equal(not open)
		assert_bool(node.can_process()).override_failure_message(part).is_equal(not open)
	var grid := WalkGrid.new(road.get_world_2d(), road.bounds)
	var bend := Vector2(20, 128) * PX
	assert_bool(grid.path(bend, door.global_position).is_empty()).is_equal(not open)
	if not open:
		var look := road.get_node(BANK + "FanWay") as Interactable
		assert_bool(look.usable()).is_true()
		assert_str(look.verb).is_equal("Look")
		assert_str(look.speaker_id).is_equal("fan_way")
		assert_bool(grid.path(bend, look.global_position).is_empty()).is_false()

func _check_fan_arrival(road: Zone) -> void:
	var at := Vector2(32, 112) * PX
	assert_vector(road.spawn_position(TOWN)).is_equal(at)
	var grid := WalkGrid.new(road.get_world_2d(), road.bounds)
	assert_bool(grid.path(road.spawn_position("spring"), at, 6.0).is_empty()).is_false()

func test_the_fan_arrival_joins_the_road_when_the_bank_opens() -> void:
	assert_int(SaveGame.load_save("res://tools/routes/palm_spring.save.json")).is_equal(OK)
	var road := await _go(ROAD, "spring")
	assert_bool(road.has_node("Spawns/dust_gulch")).is_false()
	# Before the grove opens, a visible hurdle spans the track, which
	# continues north beyond the door. No unreachable Look in the bank.
	var track := _drawn(road, "Actors/SpringBank/Ground/Floor_fan_track")
	var north := _drawn(road, "Actors/SpringBank/Ground/FanRoadNorth")
	var hurdle := _drawn(road, "Actors/SpringBank/Pic_FanHurdle")
	assert_bool(north.encloses(Rect2(track.position.x, 0, track.size.x, track.position.y))).is_true()
	assert_bool(track.encloses(_door_box(road.get_node("Doors/ToDustGulch")))).is_true()
	assert_bool(hurdle.encloses(_rect([8, 80, 24, 4]))).is_true()
	assert_bool(road.has_node(BANK + "FanWay")).is_false()
	assert_bool(Quests.notify(ACCEPT)).is_true()
	await _ticks()
	assert_bool(_drawn(road, "Actors/SpringBank/Pic_FanHurdle") == hurdle).is_true()
	_check_fan_arrival(road)
	# Reload with the bank already open, before the player takes the marshal's job.
	road = await _go(ROAD, "spring")
	_check_fan_arrival(road)

func test_the_fan_opens_on_yes_both_doors_meet_and_the_return_has_no_prompt() -> void:
	var road := await _go(ROAD, "spring")
	_check_hurdle(road, false)
	_player.global_position = Vector2(20, 128) * PX
	await _ticks()
	assert_object(_player.focus).is_same(road.get_node(BANK + "OrchardWay"))
	assert_bool(Quests.notify(ACCEPT)).is_true()
	await _ticks()
	_check_hurdle(road, true)
	var out := road.get_node("Doors/ToDustGulch") as Door
	var here := await _go(out.target_zone, out.target_spawn)
	assert_vector(_player.global_position).is_equal(here.spawn_position(ROAD))
	assert_str(Quests.current_step(MARSHAL).id).is_equal("pendle")
	var back := here.get_node("Doors/ToDroversRoad") as Door
	assert_str(back.target_zone).is_equal(ROAD)
	assert_str(back.target_spawn).is_equal(TOWN)
	assert_str(back.only_if).is_empty()
	road = await _go(back.target_zone, back.target_spawn)
	_check_hurdle(road, true)
	assert_vector(_player.global_position).is_equal(road.spawn_position(TOWN))
	assert_object(_player.focus).is_null()
	for door: Door in road.get_node("Doors").get_children():
		assert_bool(_door_box(door).grow(20 * PX).has_point(_player.global_position)).is_false()
	Zones.table.erase(TOWN)
	road = await _go(ROAD, "spring")
	_check_hurdle(road, false)
	assert_str(" ".join(Dialogue.lines_for("fan_way"))).contains("not built yet")
	Zones.table[TOWN] = TestBuild.zones()[TOWN]

func test_the_street_and_both_camps_are_separate_and_quiet_at_every_arrival() -> void:
	var zone := await _town()
	assert_bool(Quests.notify("talk:mule_driver")).is_true()
	await _ticks()
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var cells := grid.reachable(_player.global_position)
	var space := zone.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	query.collision_mask = WalkGrid.WALLS
	var expected := {ROW: ["elite", "rusher", "shooter", "shooter"], WASH: ["rusher", "rusher"]}
	assert_int(zone.find_children("*", "Camp", true, false).size()).is_equal(2)
	for path: String in expected:
		var camp := zone.get_node(path) as Camp
		assert_str(camp.camp_id).is_equal("windpump_row" if path == ROW else "mule_wash")
		var roles: Array[String] = []
		for enemy: SliceEnemy in camp.find_children("*", "SliceEnemy", false, false):
			roles.append(enemy.role)
			var home := enemy.home
			var room: Rect2 = _rooms.windpump_row if path == ROW else _rooms.wash
			assert_bool(room.has_point(home)).is_true()
			assert_bool(cells.has(WalkGrid.cell_of(home))).override_failure_message(str(home / PX)).is_true()
			var body := enemy.find_children("*", "CollisionShape2D", false, false)[0] as CollisionShape2D
			var circle := CircleShape2D.new()
			circle.radius = (body.shape as CircleShape2D).radius + 1.0
			query.shape = circle
			query.transform = Transform2D(0.0, home)
			assert_array(space.intersect_shape(query, 1)).override_failure_message(str(home / PX)).is_empty()
			# The nearest point of the whole rectangle bounds every street cell,
			# even across a wall. Also keep one camp asleep throughout the other.
			var quiet := ["street", "porch", "platform", "lode_track"]
			quiet.append_array(["wash", "wash_mouth"] if path == ROW else ["windpump_row"])
			for id: String in quiet:
				var box: Rect2 = _rooms[id]
				var d := home.distance_to(home.clamp(box.position, box.end))
				assert_float(d).override_failure_message("%s notices %s" % [home / PX, id]).is_greater(SliceEnemy.NOTICE)
			for area: Interactable in zone.find_children("*", "Interactable", true, false):
				if area.usable():
					assert_float(home.distance_to(area.global_position)).override_failure_message(
						"%s reaches %s" % [home / PX, area.name]).is_greater(SliceEnemy.LEASH)
			for spawn: Marker2D in zone.get_node("Spawns").get_children():
				assert_float(home.distance_to(spawn.global_position)).is_greater(SliceEnemy.LEASH)
			for door: Door in zone.get_node("Doors").get_children():
				var box := _door_box(door)
				assert_float(home.distance_to(home.clamp(box.position, box.end))).is_greater(SliceEnemy.LEASH)
		roles.sort()
		assert_array(roles).is_equal(expected[path])

func test_one_hit_from_the_first_pump_shadow_wakes_the_whole_row() -> void:
	var zone := await _town()
	var west := zone.get_node("Shades/PumpShadowWest") as ShadePool
	var glare := zone.get_node("Glare") as Glare
	var box := west.box()
	assert_bool(west.is_rect() and box == _rect([224, 104, 24, 80])).is_true()
	var stand := Vector2(230, 176) * PX
	assert_bool(west.shades(stand)).is_true()
	_player.global_position = stand
	# Let arrival grace expire so it cannot mask a wake by proximity.
	await _ticks(ceili(SliceEnemy.ARRIVAL_GRACE * Engine.physics_ticks_per_second) + 1)
	var row := zone.get_node(ROW).find_children("*", "SliceEnemy", false, false)
	assert_int(row.size()).is_equal(4)
	var first: SliceEnemy
	for enemy: SliceEnemy in row:
		assert_bool(glare.shaded(enemy.home)).override_failure_message(enemy.name).is_false()
		# The farthest point of the rectangle is one of its four corners.
		for x: float in [box.position.x, box.end.x]:
			for y: float in [box.position.y, box.end.y]:
				var corner := Vector2(x, y)
				assert_float(enemy.home.distance_to(corner)).override_failure_message(
					"%s at %s cannot reach %s" % [enemy.name, enemy.home / PX, corner / PX]).is_less_equal(SliceEnemy.LEASH)
		assert_str(enemy.state).override_failure_message(enemy.name).is_equal("idle")
		if enemy.role == "shooter" and (first == null or stand.distance_to(enemy.home) < stand.distance_to(first.home)):
			first = enemy
	assert_object(first).is_not_null()
	assert_object(first.target).is_same(_player)
	assert_bool(first.can_come_for(stand)).is_true()
	assert_bool(Arrow.walled_off(zone.get_world_2d().direct_space_state, stand, first.home)).is_false()
	assert_bool(first.take_hit(_player.arrow_damage, stand.direction_to(first.home))).is_true()
	for enemy: SliceEnemy in row:
		assert_str(enemy.state).override_failure_message(enemy.name).is_equal("approach")
	await _ticks()
	for enemy: SliceEnemy in row:
		assert_float(enemy.global_position.distance_to(stand)).override_failure_message(enemy.name).is_less(enemy.home.distance_to(stand))

func test_the_town_is_closed_and_every_floor_joins_the_street() -> void:
	var zone := await _town()
	# Probe beyond the box so a gap in the edge is visible to the test.
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds.grow(WalkGrid.CELL), 0.0)
	var cells := grid.reachable(zone.spawn_position("start"))
	var floors := _rooms.values()
	var outside: Array[Vector2] = []
	for cell: Vector2i in cells:
		var p := WalkGrid.point_of(cell)
		if not zone.bounds.has_point(p) or not floors.any(func(r: Rect2) -> bool: return r.has_point(p)):
			outside.append(p / PX)
	assert_array(outside).is_empty()
	for room: Dictionary in _plan.rooms:
		for n: float in room.rect:
			assert_float(fmod(n, 8.0)).override_failure_message(room.id).is_equal(0.0)
		# Pendle holds the platform centre. The crane stands to his east
		# and swings its spout over him when the pump hand fills the tank.
		var floor_rect := _rect(room.rect)
		var stand := grid.nearest_free(floor_rect.get_center(), Interactable.REACH)
		assert_bool(floor_rect.has_point(WalkGrid.point_of(stand))).override_failure_message(room.id).is_true()
		assert_bool(cells.has(stand)).override_failure_message(room.id).is_true()
	for block: Dictionary in _plan.blocks:
		assert_bool(grid.is_free(WalkGrid.cell_of(_rect(block.rect).get_center()))).override_failure_message(block.id).is_false()
	for wall: StaticBody2D in zone.get_node("Walls").get_children():
		assert_int(wall.collision_layer).override_failure_message(wall.name).is_equal(WalkGrid.WALLS)

func test_the_east_road_ends_at_a_visible_barrier_with_a_reachable_look() -> void:
	var zone := await _town()
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var street: Rect2 = _rooms.street
	var beam := _drawn(zone, "Ground/EastBarrier/Beam")
	assert_float(beam.position.x).is_equal(street.end.x)
	assert_float(beam.position.y).is_less_equal(street.position.y)
	assert_float(beam.end.y).is_greater_equal(street.end.y)
	assert_bool(grid.is_free(WalkGrid.cell_of(beam.get_center()))).is_false()
	var look := zone.get_node("Actors/EastRoad") as Interactable
	assert_str(look.speaker_id).is_equal("east_road")
	assert_str(look.verb).is_equal("Look")
	assert_str(" ".join(Dialogue.lines_for(look.speaker_id))).contains("not built")
	assert_bool(grid.path(_player.global_position, look.global_position).is_empty()).is_false()
	_player.global_position = look.global_position
	await _ticks()
	assert_object(_player.focus).is_same(look)

func test_the_doors_clear_bramble_and_both_walls_beside_the_porch_are_drawn() -> void:
	var zone := await _town()
	for name_on_street: String in ["Saloon", "FrontA", "FrontB"]:
		var face := "Ground/" + name_on_street
		var door := _drawn(zone, face + "/Door")
		assert_float(door.size.y / PX).override_failure_message(face).is_between(30.0, 36.0)
		# The saloon backs on to the row, with 48 px between its two floors.
		var height := door.end.y - _drawn(zone, face).position.y
		assert_float(height / PX).override_failure_message(face).is_greater_equal(48.0 if name_on_street == "Saloon" else 56.0)
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var porch: Rect2 = _rooms.porch
	for side: String in ["West", "East"]:
		var x := porch.position.x - 8 * PX if side == "West" else porch.end.x
		var wall := Rect2(x, porch.position.y, 8 * PX, porch.size.y)
		assert_bool(_drawn(zone, "Ground/Saloon/Wing" + side).encloses(wall)).is_true()
		assert_bool(grid.is_free(WalkGrid.cell_of(wall.get_center()))).is_false()

func _clear(camp: Camp) -> void:
	for enemy: SliceEnemy in camp.find_children("*", "SliceEnemy", false, false):
		enemy.target = _player
		_player.global_position = enemy.home - Vector2(36, 0)
		assert_bool(enemy.take_hit(enemy.hp, Vector2.RIGHT)).is_true()
	assert_bool(camp.is_cleared()).is_true()

## Check actual prompts, including the change of verb on the same Pendle.
## The mule is drawn before the fight, with no Look in a live camp.
func _check_town(zone: Zone, steam: bool, found: bool, returned: bool) -> void:
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var cells := grid.reachable(zone.spawn_position("start"))
	var expected := {
		"pendle": "Talk" if steam else "Look", "pump_hand": "Talk", "saloon_keeper": "Talk",
		"mule_driver": "Talk", "water_wagon": "Look", "lode_gate": "Look",
		"east_road": "Look", "dust_gulch_waystone": "Touch"}
	if found and not returned:
		expected.lost_mule = "Look"
	for spot: Interactable in zone.find_children("*", "Interactable", true, false):
		if not spot.is_visible_in_tree():
			assert_bool(spot.usable()).is_false()
			continue
		var id := spot.speaker_id
		assert_bool(spot.usable()).override_failure_message(id).is_true()
		assert_str(spot.verb).override_failure_message(id).is_equal(expected.get(id, "unexpected or repeated"))
		expected.erase(id)
		assert_bool(cells.has(grid.nearest_free(spot.global_position, spot.reach() * 0.6))).override_failure_message(id).is_true()
		assert_bool(Dialogue.lines_for(id).is_empty()).override_failure_message(id).is_false()
	assert_dict(expected).is_empty()
	var body := zone.get_node("Actors/Pendle/Body") as Villager
	assert_str(body.character).is_equal("pendle")
	assert_bool(body.manifest.is_empty()).is_false()
	assert_bool(body.is_processing()).is_equal(steam)
	assert_bool(_rooms.platform.has_point((body.get_parent() as Interactable).global_position)).is_true()
	for path: String in ["Ground/WaterMark", "Actors/Steam", "Actors/Pic_WaterCrane/SwungArm"]:
		assert_bool((zone.get_node(path) as Node2D).is_visible_in_tree()).override_failure_message(path).is_equal(steam)
	assert_bool((zone.get_node("Ground/WashMule") as Node2D).is_visible_in_tree()).is_equal(not returned)
	assert_bool((zone.get_node("Ground/CartMule") as Node2D).is_visible_in_tree()).is_equal(returned)
	var feet: Array = _plan.mule.cart if returned else _plan.mule.wash
	var contact := zone.get_node("Shades/MuleContact") as ShadePool
	assert_bool(contact.box() == _rect([feet[0] - 5, feet[1], 14, 4])).is_true()
	assert_bool(contact.shades(Vector2(feet[0], feet[1]) * PX)).is_true()
	var door := zone.get_node("Doors/ToDroversRoad") as Door
	assert_int(zone.get_node("Doors").get_child_count()).is_equal(1)
	assert_bool(door.is_open()).is_true()
	assert_bool(cells.has(WalkGrid.cell_of(door.global_position))).is_true()
	for spawn: Marker2D in zone.get_node("Spawns").get_children():
		assert_bool(cells.has(WalkGrid.cell_of(spawn.global_position))).override_failure_message(spawn.name).is_true()
		assert_bool(_door_box(door).grow(20 * PX).has_point(spawn.global_position)).is_false()

func test_steam_reaches_the_platform_after_the_pump_hand_even_on_reload() -> void:
	var zone := await _town()
	_check_town(zone, false, false, false)
	var pendle := zone.get_node("Actors/Pendle")
	assert_bool(zone.has_node(WASH)).is_false()
	for event: String in ["talk:pendle", "talk:saloon_keeper", "talk:water_wagon"]:
		assert_bool(Quests.notify(event)).is_true()
	_clear(zone.get_node(ROW))
	await _ticks()
	_check_town(zone, false, false, false)
	assert_bool(Quests.notify("talk:pump_hand")).is_true()
	await _ticks()
	assert_object(zone.get_node("Actors/Pendle")).is_same(pendle)
	assert_bool(SaveGame.has_flag("tank_full")).is_false()
	_check_town(zone, true, false, false)
	var at := (pendle as Interactable).global_position
	var spout := _drawn(zone, "Actors/Pic_WaterCrane/SwungArm/Spout")
	var base := _drawn(zone, "Actors/Pic_WaterCrane/Base")
	var solid := zone.get_node("Props/WaterCraneBody/Shape") as CollisionShape2D
	assert_vector(at).is_equal(_rooms.platform.get_center())
	assert_float(at.x).is_between(spout.position.x, spout.end.x)
	var body := pendle.get_node("Body") as Villager
	assert_float(spout.end.y).is_less(at.y - float(body.manifest.body_height_target))
	assert_bool(base.has_point(solid.global_position)).is_true()
	zone = await _go(TOWN, ROAD)
	_check_town(zone, true, false, false)
	assert_array(zone.find_children("*", "SliceEnemy", true, false)).is_empty()
	assert_bool(Quests.notify("talk:pendle")).is_true()
	assert_bool(SaveGame.has_flag("tank_full")).is_true()
	_check_town(zone, true, false, false)
	_check_town(await _go(TOWN, ROAD), true, false, false)
	_check_hurdle(await _go(ROAD, TOWN), true)

func test_the_wash_belongs_to_the_mule_job_and_clears_independently_of_the_row() -> void:
	var zone := await _town()
	assert_bool(zone.has_node(WASH)).is_false()
	assert_bool(Quests.notify("talk:mule_driver")).is_true()
	await _ticks()
	assert_int(zone.get_node(WASH).find_children("*", "SliceEnemy", false, false).size()).is_equal(2)
	_check_town(zone, false, false, false)
	var news: Array[String] = []
	var heard := func(id: String) -> void: news.append(id)
	Village.changed.connect(heard)
	_clear(zone.get_node(WASH))
	Village.changed.disconnect(heard)
	assert_array(news).is_equal(["camp_cleared:mule_wash"])
	await _ticks()
	_check_town(zone, false, true, false)
	var bank := zone.get_node("Shades/WashBankShadow") as ShadePool
	assert_bool(bank.box() == _rect([552, 106, 20, 120])).is_true()
	assert_bool(bank.box().encloses(_drawn(zone, "Ground/WashMule"))).is_true()
	var look := zone.get_node("Actors/If_lost_mule/LostMule") as Interactable
	assert_vector(look.global_position).is_equal((zone.get_node("Ground/WashMule/Mule") as Node2D).global_position)
	zone = await _go(TOWN, ROAD)
	assert_int(zone.get_node(ROW).find_children("*", "SliceEnemy", false, false).size()).is_equal(4)
	assert_array(zone.get_node(WASH).get_children()).is_empty()
	_check_town(zone, false, true, false)
	assert_bool(Quests.notify("talk:lost_mule")).is_true()
	_check_town(zone, false, true, false)
	assert_bool(Quests.notify("talk:mule_driver")).is_true()
	_check_town(zone, false, true, true)
	var front := _drawn(zone, "Ground/FrontB")
	var cart := _drawn(zone, "Ground/MuleCart")
	var mule := _drawn(zone, "Ground/CartMule")
	var driver := zone.get_node("Actors/MuleDriver") as Interactable
	assert_float(cart.position.x).is_greater_equal(front.end.x)
	assert_float(mule.position.x).is_greater_equal(front.end.x)
	assert_bool(cart.grow(driver.reach()).has_point(driver.global_position)).is_true()
	assert_bool(cart.grow(PX).intersects(mule)).is_true()
	_check_town(await _go(TOWN, ROAD), false, true, true)

func test_both_zones_keep_the_sun_and_rays_clear_of_an_attacker_to_the_north() -> void:
	var zone := await _town()
	for id: String in [TOWN, ROAD]:
		if id == ROAD:
			zone = await _go(ROAD, "rift_crossing")
		var glare := zone.get_node("Glare") as Glare
		var dial := glare.get_node("Dial") as Node2D
		var rays := glare.get_node("Hot") as Node2D
		for reduced: bool in [false, true]:
			SaveGame.data.settings.reduced_motion = reduced
			glare.count = glare.limit
			await _ticks()
			assert_bool(dial.is_visible_in_tree() and rays.is_visible_in_tree()).is_true()
			assert_vector(dial.global_position).is_equal(_player.global_position + Vector2(72, -72))
			assert_vector(rays.global_position).is_equal(dial.global_position)
			assert_float(rays.global_position.x - 27.0 - _player.global_position.x).is_greater_equal(45.0)

func test_a_fall_in_the_sun_ends_safely_in_porch_shade() -> void:
	var game: Node2D = auto_free(load("res://game.tscn").instantiate())
	add_child(game)
	await _ticks()
	_player = game.player
	var zone := await _town()
	var glare := zone.get_node("Glare") as Glare
	assert_bool(glare.in_shade).is_false()
	assert_bool(_player.take_damage(_player.hp)).is_true()
	for i in 600:
		if Zones.current != zone:
			break
		await get_tree().physics_frame
	assert_object(Zones.current).is_not_same(zone)
	await _ticks()
	assert_str(Zones.current.zone_id).is_equal(TOWN)
	assert_vector(_player.global_position).is_equal(Zones.current.spawn_position("start"))
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_bool((Zones.current.get_node("Glare") as Glare).in_shade).is_true()
	assert_bool(_player.roll_recharge_paused).is_false()

func test_each_shadow_meets_its_caster_and_the_dial_follows_both_edges_of_each_pump() -> void:
	var zone := await _town()
	assert_int(zone.find_children("*", "Glare", true, false).size()).is_equal(1)
	var glare := zone.get_node("Glare") as Glare
	assert_float(glare.limit).is_equal(8.0)
	assert_float(glare.clear).is_equal(1.0)
	assert_float(glare.lee).is_equal(0.0)
	var casters := {
		"tank": _plan.tank.foot, "saloon": _plan.saloon.rect, "wagon": _plan.wagon.foot,
		"wash_bank": _plan.wash_bank}
	for pump: Dictionary in _plan.pumps:
		casters[pump.id] = pump.foot
	for front: Dictionary in _plan.fronts:
		casters[front.id] = front.rect
	assert_int(casters.size()).is_equal(9)
	assert_int(zone.find_children("*", "ShadePool", true, false).size()).is_equal(15)
	var heights := {"tank": _plan.tank.height, "wagon": _plan.wagon.height}
	for pump: Dictionary in _plan.pumps:
		heights[pump.id] = pump.height
	_clear(zone.get_node(ROW))
	_player.global_position = zone.spawn_position("start")
	await _ticks(65)
	var dial := glare.get_node("Dial") as Node2D
	for item: Dictionary in _plan.shade:
		var id := String(item.caster)
		var foot := _rect(casters[id])
		casters.erase(id)
		var art := zone.get_node("Ground/" + id.to_pascal_case())
		var meets_art := false
		for patch: Polygon2D in art.find_children("*", "Polygon2D", true, false):
			for p: Vector2 in patch.polygon:
				if patch.is_visible_in_tree() and foot.grow(1.0).has_point(patch.to_global(p)):
					meets_art = true
					break
		assert_bool(meets_art).override_failure_message(id).is_true()
		for floor_rect: Rect2 in _rooms.values():
			assert_bool(foot.intersects(floor_rect)).override_failure_message(id).is_false()
		var pool := zone.get_node("Shades/" + String(item.id).to_pascal_case()) as ShadePool
		assert_bool(pool.is_visible_in_tree() and pool.is_rect()).is_true()
		assert_int(pool.z_index).is_between(-9, -6)
		var box := pool.box()
		assert_bool(box == _rect(item.rect)).override_failure_message(item.id).is_true()
		assert_bool(foot.grow(1.0).intersects(box)).override_failure_message(id).is_true()
		assert_float(box.get_center().x).is_greater(foot.get_center().x)
		assert_float(box.get_center().y).is_greater(foot.get_center().y)
		if id != "wash_bank":
			var height := float(heights.get(id, foot.size.y / PX))
			assert_vector(box.position).is_equal(Vector2(foot.position.x + roundf(height / 9.0) * PX, foot.end.y))
			assert_vector(box.size).is_equal(Vector2(foot.size.x, roundf(height * 10.0 / 9.0) * PX))
		if id.begins_with("pump_"):
			for edge: float in [box.position.x, box.end.x]:
				var outward := -PX if edge == box.position.x else PX
				for offset: float in [outward, -outward]:
					_player.global_position = Vector2(edge + offset, box.get_center().y)
					await _ticks()
					assert_bool(glare.in_shade).override_failure_message(id).is_equal(offset != outward)
					assert_bool(dial.is_visible_in_tree()).override_failure_message(id).is_equal(offset == outward)
	assert_dict(casters).is_empty()

func test_the_cart_buffer_and_street_props_cast_small_contact_shadows() -> void:
	var zone := await _town()
	var feet := {"cart": _plan.cart, "buffer": _plan.rails.buffer}
	for block: Dictionary in _plan.blocks:
		feet[block.id] = block.rect
	assert_int(feet.size()).is_equal(5)
	for id: String in feet:
		var foot := _rect(feet[id])
		var contact := zone.get_node("Shades/" + id.to_pascal_case() + "Contact") as ShadePool
		assert_bool(contact.is_visible_in_tree() and contact.is_rect()).is_true()
		var box := contact.box()
		assert_vector(box.position).is_equal(Vector2(foot.position.x + 2 * PX, foot.end.y))
		assert_vector(box.size).is_equal(Vector2(foot.size.x, 5 * PX))
		assert_bool(contact.shades(box.get_center())).is_true()

## As at Palm Spring, take diagonal steps only where the body fits on
## both sides of the corner. The walk to shade and the shooter's search
## use exactly the same edges.
func _neighbours(cell: Vector2i, cells: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in WalkGrid._NEIGHBOURS:
		if not cells.has(cell + d):
			continue
		if d.x and d.y and (not cells.has(cell + Vector2i(d.x, 0)) or not cells.has(cell + Vector2i(0, d.y))):
			continue
		out.append(cell + d)
	return out

## Multi-source shortest walks in world px. Revisit a cell when a shorter
## path reaches it since straight and diagonal steps have different lengths.
func _shade_distances(cells: Dictionary, pools: Array) -> Dictionary:
	var distances := {}
	var queue: Array[Vector2i] = []
	for cell: Vector2i in cells:
		var at := WalkGrid.point_of(cell)
		for pool: ShadePool in pools:
			if pool.shades(at):
				distances[cell] = 0.0
				queue.append(cell)
				break
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for next in _neighbours(cell, cells):
			var walk: float = distances[cell] + Vector2(next - cell).length() * WalkGrid.CELL / PX
			if walk < distances.get(next, INF):
				distances[next] = walk
				queue.append(next)
	return distances

func _stands(home: Vector2, cells: Dictionary) -> Dictionary:
	var first := WalkGrid.cell_of(home)
	assert_bool(cells.has(first)).is_true()
	var seen := {first: true}
	var todo: Array[Vector2i] = [first]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for next in _neighbours(cell, cells):
			if not seen.has(next) and WalkGrid.point_of(next).distance_to(home) <= SliceEnemy.LEASH:
				seen[next] = true
				todo.append(next)
	return seen

func _check_walk(label: String, cells: Dictionary, distances: Dictionary, limit: float) -> void:
	assert_bool(cells.is_empty()).is_false()
	var longest := -1.0
	var stood := Vector2.ZERO
	for cell: Vector2i in cells:
		if distances.get(cell, INF) > longest:
			longest = distances.get(cell, INF)
			stood = WalkGrid.point_of(cell) / PX
	var result := "%s: %d stands, longest walk to shade %.2f px at %s" % [label, cells.size(), longest, stood]
	print(result)
	assert_float(longest).override_failure_message(result).is_less_equal(limit)

func test_the_walk_to_shade_from_each_shooters_leash_the_row_and_the_whole_zone() -> void:
	var zone := await _town()
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var cells := grid.reachable(zone.spawn_position(ROAD))
	var distances := _shade_distances(cells, zone.get_node("Shades").get_children())
	assert_int(distances.size()).is_equal(cells.size())
	var shooters := 0
	for enemy: SliceEnemy in zone.get_node(ROW).find_children("*", "SliceEnemy", false, false):
		if enemy.role == "shooter":
			shooters += 1
			_check_walk("Shooter %s" % (enemy.home / PX), _stands(enemy.home, cells), distances, 40.0)
	assert_int(shooters).is_equal(2)
	var row := {}
	for cell: Vector2i in cells:
		if _rooms.windpump_row.has_point(WalkGrid.point_of(cell)):
			row[cell] = true
	_check_walk("Windpump row", row, distances, 40.0)
	var glare := zone.get_node("Glare") as Glare
	_check_walk("Dust Gulch", cells, distances, glare.limit * _player.walk_speed / PX)
