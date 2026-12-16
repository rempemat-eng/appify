extends GdUnitTestSuite
## Palm Spring's coat. Buy the earlier tiers too so every load checks real receipts.

const PATH := "user://test_caravan_cloth.json"
const SELLER := "water_seller_spring"
const POOL := "a3_the_dry_pool"
const BARREL := "a3_the_last_barrel"

var _before := {}

func before_test() -> void:
	_before = {"data": SaveGame.data, "path": SaveGame.path, "resume": SaveGame.resume,
		"unsaved": SaveGame.resume_unsaved, "forced": TestBuild.forced,
		"table": Zones.table.duplicate(), "zone": Zones.current,
		"busy": Dialogue.busy, "choice": Dialogue.choice, "picked": Dialogue.picked}
	TestBuild.forced = true
	Zones.current = null
	Zones.add_test_zones()
	SaveGame.reset()
	SaveGame.path = PATH
	for id: String in ["a1_the_ring_is_shut", "a2_the_last_stop", "a3_the_dry_road"]:
		_done(id)
	SaveGame.data.glint = 50 + 80 + 110 + 150

func after_test() -> void:
	SaveGame.data = _before.data
	SaveGame.path = _before.path
	SaveGame.resume = _before.resume
	SaveGame.resume_unsaved = _before.unsaved
	TestBuild.forced = _before.forced
	Zones.table = _before.table
	Zones.current = _before.zone
	Dialogue.busy = _before.busy
	Dialogue.choice = _before.choice
	Dialogue.picked = _before.picked
	for file: String in [PATH, PATH + ".tmp", PATH + ".broken"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func _done(id: String) -> void:
	SaveGame.data.quests[id] = {"state": "done", "step": Quests.defs[id].steps.size()}

func _buy_leather() -> void:
	for i in 3:
		assert_dict(Gear.offer(SELLER)).is_empty()
		assert_bool(Gear.buy("coat").applied).is_true()
	assert_int(Gear.tier("coat")).is_equal(3)
	assert_int(SaveGame.data.glint).is_equal(150)

func test_the_seller_cannot_skip_a_tier_and_the_shipped_coat_still_ends_at_three() -> void:
	_done(POOL)
	_buy_leather()
	assert_int(Gear.offer(SELLER).tier).is_equal(4)
	TestBuild.forced = false
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_int(Gear.tier("coat")).is_equal(3)
	assert_int(Gear.max_tier("coat")).is_equal(3)
	assert_int(SaveGame.data.gear.receipts.size()).is_equal(3)
	assert_int(int(Gear.effects().max_hp)).is_equal(8)
	assert_dict(Gear.offer(SELLER)).is_empty()
	assert_str(Gear.buy("coat").code).is_equal("complete")
	TestBuild.forced = true
	assert_int(Gear.offer(SELLER).tier).is_equal(4)

func test_the_pool_must_be_done_and_a_report_takes_precedence_over_the_offer() -> void:
	_buy_leather()
	assert_str(Gear.summary()).is_equal("Coat 3/3")
	assert_dict(Gear.offer(SELLER)).is_empty()
	assert_str(Gear.buy("coat").code).is_equal("not_offered")
	_done(POOL)
	SaveGame.data.quests[BARREL] = {"state": "active", "step": Quests.defs[BARREL].steps.size() - 1}
	assert_dict(Gear.offer(SELLER)).is_empty()
	_done(BARREL)
	SaveGame.add_glint(-1)
	var offer := Gear.offer(SELLER)
	assert_str(offer.line).is_equal("coat")
	assert_int(offer.price).is_equal(150)
	assert_array(offer.enabled).is_equal([false, true])
	assert_str(Gear.buy("coat").code).is_equal("insufficient_funds")
	assert_int(SaveGame.data.glint).is_equal(149)
	assert_int(SaveGame.data.gear.receipts.size()).is_equal(3)
	assert_str(Gear.summary()).is_equal("Coat 3/4")
	Zones.table.erase("drovers_road")
	assert_dict(Gear.offer(SELLER)).is_empty()
	assert_str(Gear.buy("coat").code).is_equal("not_offered")

func test_buying_caravan_cloth_at_the_cart_adds_one_filled_heart_and_survives_load() -> void:
	_buy_leather()
	_done(POOL)
	SaveGame.set_flag("met_mirra")
	SaveGame.data.quests[BARREL] = {"state": "active", "step": 0}
	# The seller offers the trip up the fan before she offers the cloth.
	assert_bool(Quests.notify("accept:" + SELLER)).is_true()
	assert_str(Quests.state("a3_steam_for_the_marshal")).is_equal("active")
	SaveGame.data.settings.reduced_motion = true
	var player: Player = auto_free(preload("res://actors/player.tscn").instantiate())
	player.input_enabled = false
	Gear.apply(player)
	add_child(player)
	assert_int(player.hp).is_equal(8)
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	Dialogue.talk(SELLER)
	for i in 10:
		await get_tree().process_frame
		if not box.shown_choices().is_empty():
			break
		box.advance()
	assert_str(box.shown_line()).starts_with("Caravan cloth, for your coat.")
	assert_array(Array(box.shown_choices())).is_equal(["Buy, 150 Glint", "Not now"])
	assert_object(get_viewport().gui_get_focus_owner()).is_same(box.find_child("Choice1", true, false))
	(box.find_child("Choice0", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert_int(player.hp).is_equal(9)
	assert_int(player.max_hp).is_equal(9)
	assert_int(SaveGame.data.glint).is_equal(0)
	assert_str(Gear.summary()).is_equal("Coat 4/4")
	# The save boots before Zones loads its table. Its fourth receipt must still be valid.
	Zones.table.erase("drovers_road")
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)
	Zones.add_test_zones()
	assert_int(Gear.tier("coat")).is_equal(4)
	assert_int(SaveGame.data.player.hp).is_equal(9)
	assert_int(SaveGame.data.player.max_hp).is_equal(9)
	assert_int(int(Gear.effects().max_hp)).is_equal(9)
	assert_int(SaveGame.data.gear.receipts.size()).is_equal(4)
	assert_dict(SaveGame.data.gear.receipts.back()).is_equal({"id": "gear:coat:t4", "kind": "spend",
		"amount": 150, "source": "gear:coat", "category": "shop", "item": "coat", "eligible": true, "tier": 4})
	assert_dict(Gear.offer(SELLER)).is_empty()
	assert_str(Gear.buy("coat").code).is_equal("complete")
	assert_int(SaveGame.data.glint).is_equal(0)
	assert_int(SaveGame.data.gear.receipts.size()).is_equal(4)

func _cart() -> PanelContainer:
	_buy_leather()
	_done(POOL)
	SaveGame.set_flag("met_mirra")
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	return box

func _answer(box: PanelContainer, first: String, pick := 1) -> void:
	Dialogue.talk(SELLER)
	if first.begins_with("Buy"):
		assert_str(box.shown_line()).is_not_empty()
		assert_str(box.shown_line()).is_equal(Gear.offer(SELLER).text)
		assert_str(box.shown_line()).ends_with(Gear.next_tier("coat").says)
	for i in 10:
		await get_tree().process_frame
		if not box.shown_choices().is_empty():
			break
		box.advance()
	assert_array(Array(box.shown_choices())).is_equal([first, "Not now"])
	assert_object(get_viewport().gui_get_focus_owner()).is_same(box.find_child("Choice1", true, false))
	if first.begins_with("Buy"):
		assert_str(box.shown_line()).starts_with("Caravan cloth, for your coat.")
		assert_bool((box.find_child("Choice0", true, false) as Button).disabled).is_equal(SaveGame.data.glint < 150)
	(box.find_child("Choice%d" % pick, true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout

func test_not_now_leaves_one_turn_to_buy_without_accepting_the_job() -> void:
	var box := _cart()
	await _answer(box, "Yes")
	await _answer(box, "Buy, 150 Glint")
	await _answer(box, "Yes")
	await _answer(box, "Buy, 150 Glint", 0)
	assert_int(Gear.tier("coat")).is_equal(4)
	assert_int(SaveGame.data.glint).is_equal(0)
	assert_str(Quests.state(BARREL)).is_equal("none")
	await _answer(box, "Yes")
	await _answer(box, "Yes", 0)
	assert_str(Quests.state(BARREL)).is_equal("active")

func test_reloading_restores_the_job_first_and_short_funds_still_disable_buy() -> void:
	var box := _cart()
	SaveGame.add_glint(-1)
	await _answer(box, "Yes")
	assert_int(SaveGame.save()).is_equal(OK)
	assert_int(SaveGame.load_save()).is_equal(OK)
	await _answer(box, "Yes")
	await _answer(box, "Buy, 150 Glint (you have 149)")
	assert_int(Gear.tier("coat")).is_equal(3)
	assert_str(Quests.state(BARREL)).is_equal("none")
