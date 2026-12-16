extends GdUnitTestSuite
## Gear upgrades (core/gear.gd, data/gear.json, docs/vision/gear-upgrades.md): the prices as drafted, buying
## through the real SaveGame transaction, persistence across a save and a load, the effects on a real player,
## nothing bought without the Glint, the offer at the end of a seller's talk, and the ice caves' gallery
## still asking for its icicle while cleats cannot be bought. Act 2's third tiers (Matt, 9 Dec: "Yes, as
## listed"; docs/story/act2.md): their prices, sellers, conditions and effects.
## Files are disposable user://test_* paths, never a player's save.

const PATH := "user://test_gear.json"

var _before := {}
var _errors: Array[String] = []

func before_test() -> void:
	_before = {"data": SaveGame.data.duplicate(true), "path": SaveGame.path,
		"resume": SaveGame.resume.duplicate(true), "resume_unsaved": SaveGame.resume_unsaved,
		"error_sink": SaveGame.error_sink, "zone": Zones.current}
	_errors.clear()
	SaveGame.error_sink = func(message: String) -> void: _errors.append(message)
	Zones.current = null
	SaveGame.data = SaveGame.fresh()
	SaveGame.path = PATH
	SaveGame.resume = {}
	SaveGame.resume_unsaved = false

func after_test() -> void:
	SaveGame.data = _before.data
	SaveGame.path = _before.path
	SaveGame.resume = _before.resume
	SaveGame.resume_unsaved = _before.resume_unsaved
	SaveGame.error_sink = _before.error_sink
	Zones.current = _before.zone
	Dialogue.choice = {}
	Dialogue.picked = -1
	for target: String in [PATH, PATH + ".tmp", PATH + ".broken"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	assert_array(_errors).is_empty()

func _done(ids: Array) -> void:
	for id: String in ids:
		SaveGame.data.quests[id] = {"state": "done", "step": 0}

## Every seller's condition holds.
func _all_open() -> void:
	_done(["road_to_crossroads", "cold_forge", "under_the_stones", "home_again", "a1_bread_for_the_bothy",
		"a1_the_ring_is_shut", "a1_the_training_yard", "a1_under_the_snout", "a1_a_cup_by_the_stove"])

## Act 2's sellers' conditions hold too: the last stop, and the cold foundry (a2_the_cold_foundry, built on
## another branch; its save record is set here whether or not its quest file exists yet).
func _act2_open() -> void:
	_all_open()
	_done(["a2_the_last_stop", "a2_the_stopped_clock", "a2_the_buried_bell", "a2_the_cold_foundry"])

func _player() -> Player:
	var p: Player = auto_free(preload("res://actors/player.tscn").instantiate())
	return p

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

# --- the draft ---------------------------------------------------------------------------------------------

func test_the_draft_prices_sellers_and_effects() -> void:
	var want := {"bow": ["hale", "forge", [40, 90]], "coat": ["hut_warden", "shop", [50, 80]],
		"boots": ["ice_cutter", "shop", [40, 70]]}
	assert_int(Gear.lines().size()).is_equal(3)
	var total := 0
	for l: Dictionary in Gear.lines():
		assert_array(want.keys()).contains([l.id])
		assert_str(l.seller).is_equal(want[l.id][0])
		assert_str(l.category).is_equal(want[l.id][1])
		assert_array(GlintEconomy.CATEGORIES).contains([l.category])
		assert_int(l.tiers.size()).is_equal(3)
		for i in 2:
			assert_int(int(l.tiers[i].price)).is_equal(want[l.id][2][i])
			assert_bool(l.tiers[i].effect.is_empty()).is_false()
			total += int(l.tiers[i].price)
		# a seller is someone in act 1's cast who has lines to end with an offer
		assert_bool(Dialogue.speakers.has(l.seller)).is_true()
	# a full act 1 run ends with about 258 Glint (138 at the bothy stove): it buys most tiers, never all
	assert_int(total).is_equal(370)
	assert_int(total).is_greater(258)
	var cheapest_four := [40, 40, 50, 70]
	assert_int(cheapest_four.reduce(func(a: int, b: int) -> int: return a + b, 0)).is_less_equal(258)
	assert_bool(Gear.doc().status.contains("Keep as drafted")).is_true()

func test_act_2s_third_tiers_as_listed() -> void:
	var want := {"bow": ["Geared draw", 120, "tinkerer", "a2_the_cold_foundry", {"draw_speed": 1.6}],
		"coat": ["Burner's leather", 110, "charcoal_burner", "a2_the_last_stop", {"max_hp": 8}],
		"boots": ["Hobnails", 100, "woodcutter", "a2_the_last_stop", {"roll_recharge": 0.6}]}
	var total := 0
	for l: Dictionary in Gear.lines():
		var t: Dictionary = l.tiers[2]
		assert_str(t.name).is_equal(want[l.id][0])
		assert_int(int(t.price)).is_equal(want[l.id][1])
		assert_str(t.seller).is_equal(want[l.id][2])
		assert_dict(t["if"]).is_equal({"done": [want[l.id][3]]})
		var effect: Dictionary = want[l.id][4]
		assert_array(t.effect.keys()).is_equal(effect.keys())
		assert_float(float(t.effect.values()[0])).is_equal(float(effect.values()[0]))
		assert_bool(Dialogue.speakers.has(t.seller)).is_true()
		# act 1's tiers keep the line's seller and condition
		for i in 2:
			assert_bool(l.tiers[i].has("seller") or l.tiers[i].has("if")).is_false()
		total += int(t.price)
	assert_int(total).is_equal(330)
	assert_bool(Gear.doc().status.contains("Yes, as listed")).is_true()

func test_effects_are_the_players_own_values_retuned_and_cumulative() -> void:
	var p := _player()
	assert_dict(Gear.effects()).is_equal(Gear.BASE)
	assert_int(int(Gear.BASE.max_hp)).is_equal(p.max_hp)
	assert_int(int(Gear.BASE.roll_charges)).is_equal(Player.ROLL_CHARGES)
	assert_float(float(Gear.BASE.roll_recharge)).is_equal(Player.ROLL_RECHARGE)
	SaveGame.data.gear.tiers = {"bow": 2, "coat": 1, "boots": 2}
	var fx := Gear.effects()
	assert_float(float(fx.draw_speed)).is_equal(1.3)      # tier 1 kept under tier 2
	assert_int(int(fx.arrow_damage)).is_equal(2)
	assert_int(int(fx.max_hp)).is_equal(6)
	assert_int(int(fx.roll_charges)).is_equal(3)
	assert_float(float(fx.roll_recharge)).is_equal(0.8)
	# the third tiers keep everything below them
	SaveGame.data.gear.tiers = {"bow": 3, "coat": 3, "boots": 3}
	fx = Gear.effects()
	assert_float(float(fx.draw_speed)).is_equal(1.6)
	assert_int(int(fx.arrow_damage)).is_equal(2)          # the bodkin heads stay on
	assert_int(int(fx.max_hp)).is_equal(8)
	assert_int(int(fx.roll_charges)).is_equal(3)          # and the cleats
	assert_float(float(fx.roll_recharge)).is_equal(0.6)

# --- buying ------------------------------------------------------------------------------------------------

func test_buying_pays_records_saves_and_survives_a_load() -> void:
	_all_open()
	SaveGame.data.glint = 100
	var result := Gear.buy("bow")
	assert_bool(result.ok and result.applied).is_true()
	assert_int(SaveGame.data.glint).is_equal(60)
	assert_int(Gear.tier("bow")).is_equal(1)
	assert_dict(result.receipt).is_equal({"id": "gear:bow:t1", "kind": "spend", "amount": 40, "source": "gear:bow",
		"category": "forge", "item": "bow", "eligible": true, "tier": 1})
	# one transaction: the file already holds the purchase
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert_int(int(on_disk.glint)).is_equal(60)
	assert_int(int(on_disk.gear.tiers.bow)).is_equal(1)
	assert_int(on_disk.gear.receipts.size()).is_equal(1)
	# a new session: everything comes back, receipts validated
	SaveGame.data = SaveGame.fresh()
	assert_int(Gear.tier("bow")).is_equal(0)
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_int(Gear.tier("bow")).is_equal(1)
	assert_int(SaveGame.data.glint).is_equal(60)
	assert_dict(SaveGame.data.gear.receipts[0]).is_equal(result.receipt)
	assert_float(float(Gear.effects().draw_speed)).is_equal(1.3)
	# the next tier is the dearer one
	assert_int(Gear.price("bow")).is_equal(90)

func test_a_failed_coat_purchase_keeps_everything_and_one_retry_survives_a_cold_load() -> void:
	_all_open()
	SaveGame.data.glint = 100
	SaveGame.data.player.hp = 2
	var p := _player()
	add_child(p)
	await _frames(1)
	p.hp = 3                                            # the live heart count, not the older saved count
	assert_int(p.max_hp).is_equal(5)
	assert_int(SaveGame.save()).is_equal(OK)
	var before := SaveGame.data.duplicate(true)
	var disk_before := FileAccess.get_file_as_bytes(PATH)
	# A directory where the atomic write needs a file causes a real disk failure, not a mocked purchase.
	var obstruction := ProjectSettings.globalize_path(PATH + ".tmp")
	assert_int(DirAccess.make_dir_absolute(obstruction)).is_equal(OK)
	var failed := Gear.buy("coat", get_tree())
	assert_bool(failed.ok).is_false()
	assert_bool(failed.applied).is_false()
	assert_str(failed.code).is_equal("save_failed")
	assert_bool(failed.has("receipt")).is_false()
	assert_dict(SaveGame.data).is_equal(before)
	assert_int(SaveGame.data.glint).is_equal(100)
	assert_int(Gear.tier("coat")).is_equal(0)
	assert_array(SaveGame.data.gear.receipts).is_empty()
	assert_int(int(SaveGame.data.player.hp)).is_equal(2)
	assert_int(int(SaveGame.data.player.max_hp)).is_equal(5)
	assert_int(p.hp).is_equal(3)
	assert_int(p.max_hp).is_equal(5)
	assert_bool(FileAccess.get_file_as_bytes(PATH) == disk_before).is_true()
	assert_bool(DirAccess.dir_exists_absolute(obstruction)).is_true()
	assert_int(_errors.size()).is_equal(1)
	for message: String in _errors.duplicate():
		if message.begins_with("SaveGame: transaction save failed ("):
			_errors.erase(message)                       # consume only the expected transaction failure
	assert_array(_errors).is_empty()
	# Removing the obstruction is the only repair: retry the same ordinary purchase.
	assert_int(DirAccess.remove_absolute(obstruction)).is_equal(OK)
	var bought := Gear.buy("coat", get_tree())
	assert_bool(bought.ok and bought.applied).is_true()
	assert_str(bought.code).is_equal("applied")
	var receipt := {"id": "gear:coat:t1", "kind": "spend", "amount": 50, "source": "gear:coat",
		"category": "shop", "item": "coat", "eligible": true, "tier": 1}
	assert_dict(bought.receipt).is_equal(receipt)
	assert_int(SaveGame.data.glint).is_equal(50)
	assert_int(Gear.tier("coat")).is_equal(1)
	assert_array(SaveGame.data.gear.receipts).is_equal([receipt])
	assert_int(int(SaveGame.data.player.hp)).is_equal(4)
	assert_int(int(SaveGame.data.player.max_hp)).is_equal(6)
	assert_int(p.hp).is_equal(4)
	assert_int(p.max_hp).is_equal(6)
	p.queue_free()
	await _frames(1)
	# Discard the session, then read the purchase from disk without another save or buy.
	SaveGame.data = SaveGame.fresh()
	assert_int(Gear.tier("coat")).is_equal(0)
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_int(SaveGame.data.glint).is_equal(50)
	assert_int(Gear.tier("coat")).is_equal(1)
	assert_array(SaveGame.data.gear.receipts).is_equal([receipt])
	assert_int(int(SaveGame.data.player.hp)).is_equal(4)
	assert_int(int(SaveGame.data.player.max_hp)).is_equal(6)
	assert_int(int(Gear.effects().max_hp)).is_equal(6)
	assert_bool(FileAccess.file_exists(PATH + ".tmp")).is_false()
	assert_bool(DirAccess.dir_exists_absolute(obstruction)).is_false()

func test_nothing_is_bought_without_the_glint() -> void:
	_all_open()
	for id: String in ["bow", "coat", "boots"]:
		SaveGame.data.glint = Gear.price(id) - 1
		var result := Gear.buy(id)
		assert_bool(result.applied).is_false()
		assert_str(result.code).is_equal("insufficient_funds")
		assert_int(Gear.tier(id)).is_equal(0)
		assert_int(SaveGame.data.glint).is_equal(Gear.price(id) - 1)
	assert_array(SaveGame.data.gear.receipts).is_empty()
	assert_bool(FileAccess.file_exists(PATH)).is_false()
	# the offer says so and greys Buy out
	SaveGame.data.glint = 12
	var offer := Gear.offer("hale")
	assert_array(offer.enabled).is_equal([false, true])
	assert_str(offer.options[0]).is_equal("Buy, 40 Glint (you have 12)")

func test_nothing_is_sold_before_the_sellers_condition_and_nothing_past_the_last_tier() -> void:
	SaveGame.data.glint = 1000
	for id: String in ["bow", "coat", "boots"]:
		assert_str(Gear.buy(id).code).is_equal("not_offered")
	assert_dict(Gear.offer("hale")).is_empty()
	assert_dict(Gear.offer("ice_cutter")).is_empty()
	_all_open()
	for i in 2:
		assert_bool(Gear.buy("coat").applied).is_true()
	# act 1 ends the warden's line at two; the third waits for act 2's burner
	assert_dict(Gear.offer("hut_warden")).is_empty()
	assert_str(Gear.buy("coat").code).is_equal("not_offered")
	assert_int(SaveGame.data.glint).is_equal(1000 - 50 - 80)
	_act2_open()
	assert_bool(Gear.buy("coat").applied).is_true()
	var again := Gear.buy("coat")
	assert_bool(again.ok and not again.applied).is_true()
	assert_str(again.code).is_equal("complete")
	assert_int(SaveGame.data.glint).is_equal(1000 - 50 - 80 - 110)
	assert_dict(Gear.offer("hut_warden")).is_empty()
	assert_dict(Gear.offer("charcoal_burner")).is_empty()
	assert_int(int(SaveGame.data.player.max_hp)).is_equal(8)
	assert_array(SaveGame.data.gear.receipts.map(func(r: Dictionary) -> String: return r.id)) \
		.is_equal(["gear:coat:t1", "gear:coat:t2", "gear:coat:t3"])

func test_no_offer_while_the_story_waits_on_the_talk_or_a_raid_is_on() -> void:
	_done(["a1_the_ring_is_shut"])
	SaveGame.data.glint = 100
	# A ring of our own starts on talking to the warden once the ring is shut: that talk is the story's
	assert_bool(Gear.story_waits("hut_warden")).is_true()
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("")
	_done(["a1_the_training_yard", "a1_under_the_snout", "a1_a_cup_by_the_stove"])
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")
	SaveGame.data.raid.state = "announced"
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("")
	SaveGame.data.raid.state = "won"
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")

func test_a_lab_buys_in_memory_only() -> void:
	_all_open()
	SaveGame.data.glint = 50
	var zone: Zone = auto_free(Zone.new())
	zone.zone_id = "test_gear_lab"
	var ground := LabGround.new()
	ground.name = "Ground"
	zone.add_child(ground)
	Zones.current = zone
	assert_bool(Zones.in_lab()).is_true()
	assert_bool(Gear.buy("boots").applied).is_true()
	assert_int(Gear.tier("boots")).is_equal(1)
	assert_bool(FileAccess.file_exists(PATH)).is_false()

class LabGround:
	extends Node
	var lab := true

# --- act 2's sellers ---------------------------------------------------------------------------------------

func test_act_2s_sellers_offer_the_third_tier_once_their_strand_is_done_and_the_second_is_owned() -> void:
	_all_open()
	SaveGame.data.glint = 1000
	# nothing from act 2's cast before the last stop, whatever is owned
	SaveGame.data.gear.tiers = {"bow": 2, "coat": 2, "boots": 2}
	for speaker: String in ["tinkerer", "charcoal_burner", "woodcutter"]:
		assert_str(Gear.line_on_offer(speaker)).is_equal("")
	SaveGame.data.gear.tiers = {}
	_done(["a2_the_last_stop", "a2_the_stopped_clock", "a2_the_buried_bell"])
	# tiers are bought in order: with no second tier owned, act 2's sellers have nothing yet, act 1's do
	for speaker: String in ["tinkerer", "charcoal_burner", "woodcutter"]:
		assert_str(Gear.line_on_offer(speaker)).is_equal("")
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")
	SaveGame.data.gear.tiers = {"bow": 2, "coat": 2, "boots": 2}
	assert_str(Gear.line_on_offer("charcoal_burner")).is_equal("coat")
	assert_str(Gear.line_on_offer("woodcutter")).is_equal("boots")
	# and act 1's sellers have sold their last
	for speaker: String in ["hale", "hut_warden", "ice_cutter"]:
		assert_str(Gear.line_on_offer(speaker)).is_equal("")
	var offer := Gear.offer("woodcutter")
	assert_int(offer.tier).is_equal(3)
	assert_int(offer.price).is_equal(100)
	assert_str(offer.text).starts_with("Hobnails, for your boots. Hobnails, like mine.")
	assert_str(Gear.offer("charcoal_burner").text).starts_with("Burner's leather, for your coat. Leather like my apron")
	# no raid talk, no story talk: the same rules as act 1's sellers
	SaveGame.data.raid.state = "announced"
	assert_str(Gear.line_on_offer("woodcutter")).is_equal("")
	SaveGame.data.raid.state = "won"
	assert_str(Gear.line_on_offer("woodcutter")).is_equal("boots")

## The geared draw waits for The cold foundry (a2_the_cold_foundry), built on another branch. Until that quest
## is done (and while its file does not exist, its record never is) the tinkerer sells nothing.
func test_the_geared_draw_waits_for_the_cold_foundry() -> void:
	_all_open()
	_done(["a2_the_last_stop", "a2_the_stopped_clock", "a2_the_buried_bell"])
	SaveGame.data.glint = 1000
	SaveGame.data.gear.tiers = {"bow": 2}
	SaveGame.data.gear.receipts = [
		{"id": "gear:bow:t1", "kind": "spend", "amount": 40, "source": "gear:bow", "category": "forge", "item": "bow", "eligible": true, "tier": 1},
		{"id": "gear:bow:t2", "kind": "spend", "amount": 90, "source": "gear:bow", "category": "forge", "item": "bow", "eligible": true, "tier": 2}]
	assert_str(Quests.state("a2_the_cold_foundry")).is_not_equal("done")
	assert_str(Gear.line_on_offer("tinkerer")).is_equal("")
	assert_str(Gear.buy("bow").code).is_equal("not_offered")
	assert_int(Gear.tier("bow")).is_equal(2)
	assert_str(Gear.summary()).is_equal("Bow 2/2")
	_done(["a2_the_cold_foundry"])
	assert_str(Gear.summary()).is_equal("Bow 2/3")
	assert_str(Gear.line_on_offer("tinkerer")).is_equal("bow")
	assert_str(Gear.offer("tinkerer").text).starts_with("Geared draw, for your bow. Brass gearing at the grip")
	var result := Gear.buy("bow")
	assert_bool(result.applied).is_true()
	assert_dict(result.receipt).is_equal({"id": "gear:bow:t3", "kind": "spend", "amount": 120, "source": "gear:bow",
		"category": "forge", "item": "bow", "eligible": true, "tier": 3})
	assert_int(SaveGame.data.glint).is_equal(880)
	assert_str(Gear.summary()).is_equal("Bow 3/3")
	# the third tier's receipt passes the save check and survives a load
	assert_int(SaveGame._gear_error(SaveGame.data.gear)).is_equal(OK)
	SaveGame.data = SaveGame.fresh()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_int(Gear.tier("bow")).is_equal(3)
	assert_float(float(Gear.effects().draw_speed)).is_equal(1.6)

func test_the_hud_counts_act_2s_tier_only_once_it_is_heard_of() -> void:
	SaveGame.data.gear.tiers = {"coat": 1, "boots": 2}
	assert_str(Gear.summary()).is_equal("Coat 1/2, Boots 2/2")      # act 1 reads as it always has
	_done(["a2_the_last_stop"])
	assert_str(Gear.summary()).is_equal("Coat 1/3, Boots 2/3")
	assert_int(Gear.max_tier("bow")).is_equal(3)

func test_the_woodcutter_offers_hobnails_at_the_end_of_his_talk() -> void:
	_act2_open()
	SaveGame.data.glint = 150
	SaveGame.data.gear.tiers = {"boots": 2}
	SaveGame.data.gear.receipts = [
		{"id": "gear:boots:t1", "kind": "spend", "amount": 40, "source": "gear:boots", "category": "shop", "item": "boots", "eligible": true, "tier": 1},
		{"id": "gear:boots:t2", "kind": "spend", "amount": 70, "source": "gear:boots", "category": "shop", "item": "boots", "eligible": true, "tier": 2}]
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	await _to_the_offer(box, "woodcutter")
	assert_str(box.shown_line()).starts_with("Hobnails, for your boots.")
	assert_array(Array(box.shown_choices())).is_equal(["Buy, 100 Glint", "Not now"])
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Choice1")
	(box.find_child("Choice0", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert_int(Gear.tier("boots")).is_equal(3)
	assert_int(SaveGame.data.glint).is_equal(50)

# --- the save ----------------------------------------------------------------------------------------------

func test_an_old_save_loads_with_no_gear_and_a_damaged_record_is_set_aside() -> void:
	var old := SaveGame.fresh()
	old.erase("gear")
	old.glint = 77
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_dict(SaveGame.data.gear).is_equal({"tiers": {}, "receipts": []})
	assert_int(SaveGame.data.glint).is_equal(77)
	var damaged := SaveGame.fresh()
	damaged.glint = 31
	damaged.gear = {"tiers": {"bow": "lots"}, "receipts": []}
	f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(damaged))
	f.close()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_dict(SaveGame.data.gear).is_equal({"tiers": {}, "receipts": []})
	assert_dict(SaveGame.data.gear_quarantine).is_equal({"tiers": {"bow": "lots"}, "receipts": []})
	assert_int(SaveGame.data.glint).is_equal(31)

func test_a_gear_receipt_is_a_forge_or_shop_spend_with_a_tier() -> void:
	var good := {"id": "gear:bow:t1", "kind": "spend", "amount": 40, "source": "gear:bow", "category": "forge",
		"item": "bow", "eligible": true, "tier": 1}
	assert_bool(GlintEconomy.validate_gear_receipt(good).ok).is_true()
	for broken: Dictionary in [{"tier": 0}, {"category": "restoration"}, {"eligible": false}, {"kind": "earn"}]:
		var bad := good.duplicate(true)
		bad.merge(broken, true)
		assert_bool(GlintEconomy.validate_gear_receipt(bad).ok).is_false()
	# a restore receipt is not a gear receipt, nor the other way round
	var restore := good.duplicate(true)
	restore.category = "restoration"
	assert_bool(GlintEconomy.validate_restore_receipt(restore).ok).is_true()
	assert_bool(GlintEconomy.validate_restore_receipt(good).ok).is_false()

# --- the effects on the player ----------------------------------------------------------------------------

func test_owned_gear_goes_on_the_player_before_it_enters_the_tree() -> void:
	SaveGame.data.gear.tiers = {"bow": 2, "coat": 2, "boots": 2}
	var p := _player()
	Gear.apply(p)
	add_child(p)
	await _frames(1)
	assert_int(p.max_hp).is_equal(7)
	assert_int(p.hp).is_equal(7)
	assert_int(p.max_rolls).is_equal(3)
	assert_int(p.roll_charges).is_equal(3)
	assert_float(p.roll_recharge).is_equal(0.8)
	assert_float(p.draw_speed).is_equal(1.3)
	assert_int(p.arrow_damage).is_equal(2)

func test_cleats_give_a_third_roll_and_soles_bring_it_back_sooner() -> void:
	var p := _player()
	add_child(p)
	await _frames(1)
	assert_bool(p.start_roll(Vector2.RIGHT)).is_true()
	p._roll_t = 0.0
	assert_bool(p.start_roll(Vector2.RIGHT)).is_true()
	p._roll_t = 0.0
	assert_bool(p.start_roll(Vector2.RIGHT)).is_false()      # two charges without gear
	SaveGame.data.gear.tiers = {"boots": 1}
	Gear.apply(p)
	p._recharge_t = 0.0
	p._physics_process(0.0)                                  # the new charge comes through the recharge
	assert_bool(p.start_roll(Vector2.RIGHT)).is_true()
	assert_int(p.roll_charges).is_equal(0)
	# with the soles, one charge is back after 0.8 s, not 1.2
	SaveGame.data.gear.tiers = {"boots": 2}
	Gear.apply(p)
	p._roll_t = 0.0
	p._recharge_t = p.roll_recharge
	for i in 9:
		p._physics_process(0.1)
	assert_int(p.roll_charges).is_equal(1)
	p.queue_free()

func test_hobnails_bring_a_roll_back_after_0_6_s() -> void:
	var p := _player()
	SaveGame.data.gear.tiers = {"boots": 3}
	Gear.apply(p)
	add_child(p)
	await _frames(1)
	assert_int(p.max_rolls).is_equal(3)                    # the cleats stay on
	assert_float(p.roll_recharge).is_equal(0.6)
	assert_bool(p.start_roll(Vector2.RIGHT)).is_true()
	p._roll_t = 0.0
	assert_int(p.roll_charges).is_equal(2)
	for i in 5:
		p._physics_process(0.1)
	assert_int(p.roll_charges).is_equal(2)                 # not back after 0.5 s
	for i in 2:
		p._physics_process(0.1)
	assert_int(p.roll_charges).is_equal(3)                 # back by 0.7 s (the soles needed 0.9)
	p.queue_free()

func test_the_geared_draw_plays_1_6_times_as_fast() -> void:
	var times := []
	for tiers: Dictionary in [{}, {"bow": 3}]:
		SaveGame.data.gear.tiers = tiers
		var p := _player()
		Gear.apply(p)
		add_child(p)
		await _frames(1)
		assert_bool(p.start_shot()).is_true()
		var t := 0.0
		while p.is_shooting() and t < 3.0:
			p._physics_process(1.0 / 60.0)
			t += 1.0 / 60.0
		times.append(t)
		p.queue_free()
	# 1 / 1.6 = 0.625 of the bare bow's time (the waxed string's 1 / 1.3 is 0.77)
	assert_float(times[1]).is_less(times[0] * 0.67)
	assert_float(times[1]).is_greater(times[0] * 0.58)

func test_the_burners_leather_brings_an_eighth_heart_filled() -> void:
	_act2_open()
	SaveGame.data.glint = 110
	SaveGame.data.gear.tiers = {"coat": 2}
	SaveGame.data.gear.receipts = [
		{"id": "gear:coat:t1", "kind": "spend", "amount": 50, "source": "gear:coat", "category": "shop", "item": "coat", "eligible": true, "tier": 1},
		{"id": "gear:coat:t2", "kind": "spend", "amount": 80, "source": "gear:coat", "category": "shop", "item": "coat", "eligible": true, "tier": 2}]
	var p := _player()
	Gear.apply(p)
	add_child(p)
	await _frames(1)
	assert_int(p.max_hp).is_equal(7)
	p.hp = 4
	assert_bool(Gear.buy("coat", get_tree()).applied).is_true()
	assert_int(p.max_hp).is_equal(8)
	assert_int(p.hp).is_equal(5)
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert_int(int(on_disk.player.max_hp)).is_equal(8)
	assert_int(int(on_disk.player.hp)).is_equal(5)
	p.queue_free()

func test_the_waxed_string_draws_a_third_faster() -> void:
	var times := []
	for speed: float in [1.0, 1.3]:
		var p := _player()
		p.draw_speed = speed
		add_child(p)
		await _frames(1)
		assert_bool(p.start_shot()).is_true()
		var t := 0.0
		while p.is_shooting() and t < 3.0:
			p._physics_process(1.0 / 60.0)
			t += 1.0 / 60.0
		times.append(t)
		p.queue_free()
	assert_float(times[1]).is_less(times[0] * 0.8)
	assert_float(times[1]).is_greater(times[0] * 0.7)

func test_bodkin_heads_strike_twice_as_hard() -> void:
	var p := _player()
	p.arrow_damage = 2
	add_child(p)
	var arrows: Array = []
	p.shot_released.connect(func(arrow: Node, _f: int) -> void: arrows.append(arrow))
	await _frames(1)
	assert_bool(p.start_shot()).is_true()
	var t := 0.0
	while arrows.is_empty() and t < 3.0:
		p._physics_process(1.0 / 60.0)
		t += 1.0 / 60.0
	assert_int(arrows.size()).is_equal(1)
	assert_int((arrows[0] as Arrow).damage).is_equal(2)
	p.queue_free()

func test_a_new_heart_arrives_filled() -> void:
	_all_open()
	SaveGame.data.glint = 50
	var p := _player()
	add_child(p)
	await _frames(1)
	p.hp = 3
	assert_bool(Gear.buy("coat", get_tree()).applied).is_true()
	assert_int(p.max_hp).is_equal(6)
	assert_int(p.hp).is_equal(4)
	p.queue_free()

# --- the offer in the dialogue box -------------------------------------------------------------------------

func test_the_seller_offers_at_the_end_of_the_talk_and_buy_pays() -> void:
	_all_open()
	SaveGame.data.glint = 45
	SaveGame.data.settings.reduced_motion = true      # whole lines at once: one press is one page
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	Dialogue.talk("ice_cutter")
	await _frames(2)
	var pages := 0
	while box.shown_choices().is_empty() and pages < 10:
		box.advance()
		pages += 1
		await _frames(1)
	assert_str(box.shown_line()).starts_with("Ice cleats, for your boots. Cleats like mine.")
	assert_array(Array(box.shown_choices())).is_equal(["Buy, 40 Glint", "Not now"])
	# the focus starts on Not now: paging on with E would never buy
	var focus := get_viewport().gui_get_focus_owner()
	assert_str(String(focus.name)).is_equal("Choice1")
	box.advance()                                       # a tap on the box is not an answer
	assert_bool(box.shown_choices().is_empty()).is_false()
	(box.find_child("Choice0", true, false) as Button).pressed.emit()
	assert_str(box.shown_line()).is_equal("")
	await get_tree().create_timer(0.3).timeout
	assert_int(Gear.tier("boots")).is_equal(1)
	assert_int(SaveGame.data.glint).is_equal(5)
	assert_bool(Dialogue.busy).is_false()

func test_not_now_buys_nothing() -> void:
	_all_open()
	SaveGame.data.glint = 100
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	Dialogue.talk("hale")
	await _frames(2)
	var pages := 0
	while box.shown_choices().is_empty() and pages < 10:
		box.advance()
		pages += 1
		await _frames(1)
	assert_str(box.shown_line()).starts_with("Waxed string, for your bow.")
	(box.find_child("Choice1", true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert_int(Gear.tier("bow")).is_equal(0)
	assert_int(SaveGame.data.glint).is_equal(100)

func test_with_no_box_nothing_is_offered_or_bought() -> void:
	_all_open()
	SaveGame.data.glint = 100
	await Dialogue.talk("hale")
	assert_int(Gear.tier("bow")).is_equal(0)
	assert_int(SaveGame.data.glint).is_equal(100)

# --- the ice caves keep their question ---------------------------------------------------------------------

## The draught gallery asks for its icicle because a calm and its tell cannot carry a roller past the gap
## (test_ice_caves.gd, with two charges back every 1.2 s). Cleats and soles would answer it without the
## icicle, so the ice-cutter sells them only once the snout is done.
func test_cleats_are_not_sold_before_the_ice_caves_are_done() -> void:
	_done(["a1_the_ring_is_shut", "a1_the_training_yard"])
	SaveGame.data.quests["a1_under_the_snout"] = {"state": "active", "step": 2}
	SaveGame.data.glint = 1000
	assert_str(Gear.line_on_offer("ice_cutter")).is_equal("")
	assert_str(Gear.buy("boots").code).is_equal("not_offered")
	assert_dict(Gear.line("boots")["if"]).is_equal({"done": ["a1_under_the_snout"]})

## The narrow flume fits inside one roll. Try the full set of charges at
## each tier, then roll across the same strip after winding the wheel.
func test_no_gear_tier_can_roll_across_running_water() -> void:
	var lab: Node2D = auto_free(preload("res://test/fixtures/sluice_lab.tscn").instantiate())
	add_child(lab)
	var s := lab.get_node("Narrow") as Sluice
	var lane := s.current.lane_rect()
	var rollers: Array[Player] = []
	var forced: Variant = TestBuild.forced
	TestBuild.forced = true
	var highest := 0
	for line: Dictionary in Gear.lines():
		highest = maxi(highest, Gear.max_tier(line.id))
	for tier in range(highest + 1):
		for line: Dictionary in Gear.lines():
			SaveGame.data.gear.tiers[line.id] = mini(tier, Gear.max_tier(line.id))
		var p := _player()
		p.input_enabled = false
		p.position = lane.position + Vector2(36 + 60 * tier, -24)
		Gear.apply(p)
		lab.add_child(p)
		rollers.append(p)
	TestBuild.forced = forced
	await get_tree().physics_frame
	assert_int(rollers.front().max_rolls).is_equal(2)
	assert_int(rollers.back().max_rolls).is_equal(3)
	var ticks := ceili(Player.ROLL_TIME * Engine.physics_ticks_per_second) + 1
	for attempt in rollers.back().max_rolls:
		for p in rollers:
			if attempt < p.max_rolls:
				assert_bool(p.start_roll(Vector2.DOWN)).is_true()
		for i in ticks:
			await get_tree().physics_frame
		for p in rollers:
			assert_float(p.position.y).is_greater(lane.position.y - 24.0)
			assert_float(p.position.y).is_less(lane.position.y)
	# Give every tier the same run-up and time for a charge to come back.
	s.wheel.interact()
	for i in ceili(s.wind_time * Engine.physics_ticks_per_second) + 2:
		await get_tree().physics_frame
	assert_bool(s.dry()).is_true()
	for p in rollers:
		p.position.y = lane.position.y - 24.0
		assert_bool(p.start_roll(Vector2.DOWN)).is_true()
	for i in ticks:
		await get_tree().physics_frame
	for p in rollers:
		assert_float(p.position.y).is_greater(lane.end.y + 15.0)

# --- the audit's fixes (3 Dec) -----------------------------------------------------------------------------

func _press_advance() -> void:
	Input.action_press("ui_advance")
	await _frames(2)
	Input.action_release("ui_advance")
	await _frames(2)

func _to_the_offer(box: PanelContainer, speaker: String) -> void:
	Dialogue.talk(speaker)
	await _frames(2)
	var pages := 0
	while box.shown_choices().is_empty() and pages < 10:
		box.advance()
		pages += 1
		await _frames(1)

func test_the_mouse_over_buy_does_not_move_the_focus_and_e_buys_nothing() -> void:
	_all_open()
	SaveGame.data.glint = 100
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	await _to_the_offer(box, "hale")
	var buy := box.find_child("Choice0", true, false) as Button
	buy.mouse_entered.emit()                          # the cursor drifts over Buy
	buy.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _frames(2)
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Choice1")
	await _press_advance()                            # the habitual E: Not now
	await get_tree().create_timer(0.3).timeout
	assert_int(Gear.tier("bow")).is_equal(0)
	assert_int(SaveGame.data.glint).is_equal(100)
	assert_str(box.shown_line()).is_equal("")

func test_a_key_with_the_focus_lost_puts_it_back_on_not_now() -> void:
	_all_open()
	SaveGame.data.glint = 100
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	await _to_the_offer(box, "hale")
	get_viewport().gui_release_focus()
	await _press_advance()                            # finds the focus gone: Not now gets it, nothing pressed
	assert_array(Array(box.shown_choices())).is_equal(["Buy, 40 Glint", "Not now"])
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Choice1")
	await _press_advance()                            # now it declines
	await get_tree().create_timer(0.3).timeout
	assert_str(box.shown_line()).is_equal("")
	assert_int(Gear.tier("bow")).is_equal(0)

func test_the_bought_heart_is_saved_filled_with_the_purchase() -> void:
	_all_open()
	SaveGame.data.glint = 50
	SaveGame.data.player.hp = 2
	var p := _player()
	add_child(p)
	await _frames(1)
	p.hp = 5
	assert_bool(Gear.buy("coat", get_tree()).applied).is_true()
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	assert_int(int(on_disk.player.hp)).is_equal(6)
	assert_int(int(on_disk.player.max_hp)).is_equal(6)
	assert_int(p.hp).is_equal(6)
	p.queue_free()

func test_tiers_that_disagree_with_their_receipts_are_set_aside() -> void:
	_all_open()
	SaveGame.data.glint = 200
	assert_bool(Gear.buy("bow").applied).is_true()
	var good: Dictionary = SaveGame.data.gear.duplicate(true)
	assert_int(SaveGame._gear_error(good)).is_equal(OK)
	var cases: Array = []
	var past := good.duplicate(true)
	past.tiers.bow = 5                                  # past the line's last tier, receipts or not
	cases.append(past)
	var no_receipt := good.duplicate(true)
	no_receipt.tiers.coat = 1                           # a tier nobody paid for
	cases.append(no_receipt)
	var lost := good.duplicate(true)
	lost.tiers.erase("bow")                             # a receipt with no tier
	cases.append(lost)
	var skipped := good.duplicate(true)
	skipped.receipts[0].tier = 2                        # tier 2 bought before tier 1
	skipped.receipts[0].id = "gear:bow:t2"
	skipped.tiers.bow = 1
	cases.append(skipped)
	for gear: Dictionary in cases:
		assert_int(SaveGame._gear_error(gear)).is_equal(ERR_INVALID_DATA)
	var doc := SaveGame.fresh()
	doc.gear = past
	doc.glint = 160
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	assert_int(SaveGame.load_save()).is_equal(OK)
	assert_dict(SaveGame.data.gear).is_equal({"tiers": {}, "receipts": []})
	assert_int(SaveGame.data.glint).is_equal(160)       # the Glint already spent stays spent, as with the ledger
