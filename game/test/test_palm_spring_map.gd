extends GdUnitTestSuite
## Walk the part of the road beyond the hurdle with its actual collision grid.
## The road suite covers the same zone before the seller's offer is accepted.

const WalkGrid := preload("res://tools/walk_grid.gd")
const ROAD := "a3_the_dry_road"
const POOL := "a3_the_dry_pool"
const BANK := "Actors/PalmSpring"
const SELLER := "Actors/If_water_seller_spring/WaterSellerSpring"
const PX := 3.0
const SAVE := "user://test_palm_spring_map.json"

var _added: PackedStringArray
var _player: Player
var _old_path: String

func before_test() -> void:
	_old_path = SaveGame.path
	SaveGame.path = SAVE
	SaveGame.reset()
	_added = Zones.add_test_zones()
	var holder: Node2D = auto_free(Node2D.new())
	add_child(holder)
	_player = auto_free(load("res://actors/player.tscn").instantiate())
	_player.input_enabled = false
	Zones.current = null
	Zones.attach(holder, _player)
	SaveGame.data.quests[ROAD] = {"state": "done", "step": Quests.defs[ROAD].steps.size()}
	for flag: String in ["road_open:sunstone", "camp_cleared:dust_runner", "camp_cleared:wagon_wreck"]:
		SaveGame.set_flag(flag)

func after_test() -> void:
	for id in _added:
		Zones.table.erase(id)
	Zones.current = null
	Zones.root = null
	Zones.player = null
	SaveGame.path = _old_path
	SaveGame.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func _settle() -> void:
	for i in 3:
		await get_tree().physics_frame

func _road() -> Zone:
	assert_bool(Zones.go_to("drovers_road", "spring")).is_true()
	await _settle()
	return Zones.current

func _accept() -> void:
	assert_bool(Quests.notify("accept:water_seller_spring")).is_true()
	assert_str(Quests.state(POOL)).is_equal("active")

func test_the_hurdle_opens_on_acceptance_and_the_bank_leads_back_to_the_road() -> void:
	var zone := await _road()
	assert_vector(zone.bounds.size).is_equal(Vector2(960, 384) * PX)
	var grid := WalkGrid.new(zone.get_world_2d(), zone.bounds)
	var arrival := zone.spawn_position("rift_crossing")
	var bend := Vector2(20, 128) * PX
	assert_bool(Quests.notify("talk:water_seller_spring")).is_false()
	assert_bool((zone.get_node("Actors/PalmGroveWay") as Interactable).usable()).is_true()
	assert_bool(zone.has_node(BANK)).is_false()
	assert_bool(grid.is_free(WalkGrid.cell_of(bend))).is_false()
	assert_bool(grid.reachable(arrival).has(WalkGrid.cell_of(Vector2(60, 244) * PX))).is_false()
	_accept()
	await _settle()
	for path: String in ["Props/GroveHurdleBody", "Actors/Pic_GroveHurdle", "Actors/PalmGroveWay"]:
		assert_bool(zone.has_node(path)).override_failure_message(path).is_false()
	grid.forget()
	var seen := grid.reachable(arrival)
	assert_bool(seen.has(WalkGrid.cell_of(bend))).is_true()
	var bank := zone.get_node(BANK)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/drovers_road.json"))
	for room: Dictionary in plan.palm_spring.rooms:
		var r: Array = room.rect
		for v: float in r:
			assert_float(fmod(v, 8.0)).override_failure_message(room.id).is_equal(0.0)
		var centre := Vector2(r[0] + r[2] / 2.0, r[1] + r[3] / 2.0) * PX
		assert_bool(seen.has(WalkGrid.cell_of(centre))).override_failure_message(room.id).is_true()
	var approaches := {"Mirra": Vector2(72, 235), "PoolOutlet": Vector2(140, 228), "LostBarrel": Vector2(226, 348)}
	for key: String in approaches:
		var spot := bank.get_node(key) as Interactable
		var at: Vector2 = approaches[key] * PX
		assert_bool(spot.usable()).is_true()
		assert_str(spot.verb).is_equal("Talk" if key == "Mirra" else "Look")
		assert_bool(seen.has(WalkGrid.cell_of(at))).override_failure_message(key).is_true()
		assert_float(at.distance_to(spot.global_position)).is_less(spot.reach())
		assert_bool(Dialogue.lines_for(spot.speaker_id).is_empty()).is_false()
	var seller := (zone.get_node(SELLER) as Interactable).global_position
	for c: SliceEnemy in bank.find_children("*", "SliceEnemy", true, false):
		assert_bool(seen.has(WalkGrid.cell_of(c.home))).override_failure_message(c.name).is_true()
		assert_float(c.home.distance_to(seller)).is_greater(SliceEnemy.LEASH)
		assert_float(c.home.distance_to(zone.spawn_position("spring"))).is_greater(SliceEnemy.NOTICE)
		assert_float(c.home.y - 192.0 * PX).is_greater(SliceEnemy.NOTICE)
	assert_bool(grid.path(approaches.LostBarrel * PX, arrival).is_empty()).is_false()

func test_the_grove_is_shaded_and_the_arch_is_first_seen_from_beyond_the_hurdle() -> void:
	_accept()
	var zone := await _road()
	var bank := zone.get_node(BANK)
	var glare := zone.get_node("Glare") as Glare
	var shade := bank.get_node("Shades/ArchShadow") as ShadePool
	var arch := bank.get_node("Ground/Arch") as Polygon2D
	var silhouette := Rect2(arch.to_global(arch.polygon[0]), Vector2.ZERO)
	for vertex in arch.polygon:
		silhouette = silhouette.expand(arch.to_global(vertex))
	# The cart approach is y=136. Even the road's southern edge with the full
	# downward look cannot show the arch. At the bank the neutral view can.
	var bottom := (152.0 - 8.0 + 48.0 + 90.0) * PX
	assert_float(silhouette.position.y).is_greater(bottom)
	assert_float(shade.box().position.y).is_greater(bottom)
	assert_bool(Rect2(Vector2(0, 142) * PX, Vector2(320, 180) * PX).encloses(silhouette)).is_true()
	var covered := 0
	var total := 0
	for x in range(44, 200, 8):
		for y in range(212, 320, 8):
			total += 1
			if glare.shaded(Vector2(x, y) * PX):
				covered += 1
	assert_float(float(covered) / total).is_greater(0.8)
	for x in range(212, 304, 8):
		for y in range(324, 368, 8):
			var at := Vector2(x, y) * PX
			assert_bool(glare.shaded(at)).is_equal(shade.shades(at))
	for point: Vector2 in [Vector2(144, 240), Vector2(266, 324), Vector2(226, 348)]:
		_player.global_position = point * PX
		await _settle()
		assert_bool(glare.in_shade).is_equal(point != Vector2(226, 348))
	assert_bool(bank.has_node("Ground/SandDrift") and bank.has_node("Ground/OrchardSluice")).is_true()
	assert_bool(SaveGame.has_flag("spring_flows")).is_false()

func _free_camp(camp: Camp, roles: Array) -> void:
	var enemies := camp.find_children("*", "SliceEnemy", false, false)
	assert_array(enemies.map(func(c: SliceEnemy) -> String: return c.role)).is_equal(roles)
	for enemy: SliceEnemy in enemies:
		enemy.target = _player
		_player.global_position = enemy.home - Vector2(36, 0)
		assert_bool(enemy.take_hit(enemy.hp * 2, Vector2.RIGHT)).is_true()
	assert_bool(camp.is_cleared()).is_true()

func test_live_and_reloaded_camps_clear_independently_and_stay_clear() -> void:
	var zone := await _road()
	_accept()
	await _settle()
	var news: Array[String] = []
	var heard := func(id: String) -> void: news.append(id)
	Village.changed.connect(heard)
	_free_camp(zone.get_node(BANK + "/PalmGroveCamp"), ["rusher", "shooter", "shield", "rusher"])
	assert_str(Quests.current_step(POOL).id).is_equal("mirra")
	assert_bool(SaveGame.has_flag("camp_cleared:rock_arch")).is_false()
	zone = await _road()
	assert_array(zone.get_node(BANK + "/PalmGroveCamp").get_children()).is_empty()
	_free_camp(zone.get_node(BANK + "/RockArchCamp"), ["shooter", "rusher"])
	Village.changed.disconnect(heard)
	assert_array(news).is_equal(["camp_cleared:palm_grove", "camp_cleared:rock_arch"])
	for event: String in ["talk:mirra", "talk:pool_outlet", "talk:water_seller_spring"]:
		assert_bool(Quests.notify(event)).is_true()
	assert_str(Quests.state(POOL)).is_equal("done")
	zone = await _road()
	assert_bool(zone.has_node("Actors/PalmGroveWay")).is_false()
	assert_array(zone.find_children("*", "SliceEnemy", true, false)).is_empty()
	assert_bool((zone.get_node(BANK + "/Mirra") as Interactable).usable()).is_true()
	assert_bool((zone.get_node(BANK + "/LostBarrel") as Interactable).usable()).is_true()
	assert_bool(SaveGame.has_flag("folk:mirra")).is_false()
