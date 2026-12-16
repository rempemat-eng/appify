extends GdUnitTestSuite
## The road's played exit, Palm Spring's two hand-ins and the jobs up the fan.

const SAVE := "user://test_dust_gulch_quests.json"
const GULCH := "dust_gulch"
const BUILT := "zone_built:dust_gulch"
const POOL := "a3_the_dry_pool"
const BARREL := "a3_the_last_barrel"
const MARSHAL := "a3_steam_for_the_marshal"
const MULE := "a3_the_lost_mule"
const SELLER := "water_seller_spring"
const ACCEPT := "accept:" + SELLER
const CART := "The cart can go round again tomorrow. A cartful won't last a grove long."
const OLD_LEAD := "Palm Spring: Mirra saw the water run north under the Lode. The pool is still dry"
const FAN_LEAD := OLD_LEAD + ". Ask at the cart about the track up the fan to Dust Gulch"
const GATE_LEAD := "Dust Gulch: Dust Gulch's tank is filling and the marshal is awake. The Company's gate on the Lode track is next. The way beyond is not built yet"
const RoadTests := preload("res://test/test_drovers_road.gd")

# Step, event, text on the tracker. Only the camp steps can be passed over.
const TANK := [
	["enter", "enter:dust_gulch", "Take the track north from Palm Spring up the fan to Dust Gulch"],
	["pendle", "talk:pendle", "Look at the marshal on Dust Gulch's platform"],
	["saloon_keeper", "talk:saloon_keeper", "Ask the saloon keeper about the marshal"],
	["water_wagon", "talk:water_wagon", "Look at the Company's water wagon"],
	["windpump_row", "camp:windpump_row", "Free the windpump row north of the tank"],
	["pump_hand", "talk:pump_hand", "Ask the pump hand to fill the tank"],
	["steam", "talk:pendle", "Tell the marshal the tank is filling"]]
const WASH := [
	["mule_wash", "camp:mule_wash", "Free the wash below the Lode track"],
	["lost_mule", "talk:lost_mule", "Find the mule in the wash"],
	["mule_driver", "talk:mule_driver", "Tell the mule driver where she is"]]

var _before := {}

func before_test() -> void:
	_before = {"data": SaveGame.data, "path": SaveGame.path, "resume": SaveGame.resume,
		"unsaved": SaveGame.resume_unsaved, "forced": TestBuild.forced, "table": Zones.table.duplicate(),
		"sites": Village.sites.duplicate(), "busy": Dialogue.busy, "choice": Dialogue.choice, "picked": Dialogue.picked}
	TestBuild.forced = true
	Zones.add_test_zones()
	SaveGame.path = SAVE
	SaveGame.reset()
	assert_int(SaveGame.load_save("res://tools/routes/palm_spring.save.json")).is_equal(OK)
	SaveGame.data.settings.reduced_motion = true

func after_test() -> void:
	SaveGame.data = _before.data
	SaveGame.path = _before.path
	SaveGame.resume = _before.resume
	SaveGame.resume_unsaved = _before.unsaved
	TestBuild.forced = _before.forced
	Zones.table = _before.table
	Village.sites = _before.sites
	Dialogue.busy = _before.busy
	Dialogue.choice = _before.choice
	Dialogue.picked = _before.picked
	for file: String in [SAVE, SAVE + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func _reload() -> void:
	assert_int(SaveGame.save()).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)

func _said(speaker: String) -> String:
	return " ".join(Dialogue.lines_for(speaker))

func _event(event: String) -> bool:
	if event.begins_with("camp:"):
		SaveGame.set_flag("camp_cleared:" + event.trim_prefix("camp:"))
	return Quests.notify(event)

func _pool_done(leave_barrel := false) -> void:
	assert_bool(Quests.notify(ACCEPT)).is_true()
	assert_str(Quests.state(MARSHAL)).is_equal("none")
	for event: String in ["camp:palm_grove", "talk:mirra", "talk:pool_outlet"]:
		assert_bool(_event(event)).is_true()
	if not leave_barrel:
		assert_bool(_event("camp:rock_arch")).is_true()
		assert_bool(Quests.notify("talk:lost_barrel")).is_true()
	assert_bool(Quests.notify("talk:" + SELLER)).is_true()
	assert_str(Quests.state(POOL)).is_equal("done")
	assert_str(Quests.state(MARSHAL)).is_equal("none")

func _box() -> PanelContainer:
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	return box

# Follow each page in the actual box, including whether there is a last row to answer.
func _talk(box: PanelContainer, speaker: String, options: Array = [], answer := 1) -> void:
	Dialogue.talk(speaker)
	await get_tree().process_frame
	for line: String in Dialogue.lines_for(speaker):
		assert_str(box.shown_line()).is_equal(line)
		box.advance()
		await get_tree().process_frame
	assert_array(Array(box.shown_choices())).is_equal(options)
	if not box.shown_choices().is_empty():
		assert_object(get_viewport().gui_get_focus_owner()).is_same(box.find_child("Choice1", true, false))
		(box.find_child("Choice%d" % answer, true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.25).timeout
	assert_bool(Dialogue.busy).is_false()
	assert_dict(Dialogue.choice).is_empty()

func test_the_two_jobs_match_the_outline() -> void:
	var steam: Dictionary = Quests.defs[MARSHAL]
	assert_str(steam.title).is_equal("Steam for the marshal")
	assert_str(steam.kind).is_equal("resident")
	assert_str(steam.chapter[0]).is_equal("sunstone")
	assert_int(int(steam.chapter[1])).is_equal(2)
	assert_str(steam.start.on).is_equal(ACCEPT)
	assert_dict(steam.start["if"]).is_equal({"done": [POOL], "flags": [BUILT]})
	assert_array(steam.rewards.flags).is_equal(["tank_full", "met_pendle"])
	assert_int(int(steam.rewards.glint)).is_equal(40)
	var mule: Dictionary = Quests.defs[MULE]
	assert_str(mule.title).is_equal("The lost mule")
	assert_str(mule.kind).is_equal("side")
	assert_str(mule.start.on).is_equal("talk:mule_driver")
	assert_dict(mule.start["if"]).is_equal({"flags": [BUILT]})
	assert_int(int(mule.rewards.glint)).is_equal(20)
	assert_int(mule.rewards.size()).is_equal(1)
	for id: String in [MARSHAL, MULE]:
		var def: Dictionary = Quests.defs[id]
		var steps := TANK if id == MARSHAL else WASH
		assert_str(def.region).is_equal("sunstone")
		assert_int(def.steps.size()).is_equal(steps.size())
		for i in steps.size():
			var step: Dictionary = def.steps[i]
			assert_array([step.id, step.on, step.text]).is_equal(steps[i])
			assert_bool(step.has("set_flags") or step.has("if")).is_false()
			if String(step.on).begins_with("camp:"):
				assert_dict(step.done_if).is_equal({"flags": ["camp_cleared:" + step.id]})
			else:
				assert_bool(step.has("done_if")).is_false()

func test_the_offer_waits_for_the_pool_and_takes_precedence_over_cloth() -> void:
	_pool_done(true)
	assert_str(Quests.tracked_id()).is_equal(BARREL)
	for i in 3:
		assert_bool(Gear.buy("coat").applied).is_true()
	assert_int(Gear.offer(SELLER).tier).is_equal(4)
	var seller: Interactable = auto_free(Interactable.new())
	seller.speaker_id = SELLER
	var purse := int(SaveGame.data.glint)
	var box := _box()
	assert_str(Dialogue.lines_for(SELLER)[0]).is_equal(CART)
	assert_str(_said(SELLER)).contains("Dust Gulch").not_contains("still missing")
	await _talk(box, SELLER, ["Yes", "Not now"])
	assert_str(Quests.state(MARSHAL)).is_equal("none")
	assert_bool(seller.wants_talk()).is_true()
	# Declining the job leaves one turn for the coat before the job returns.
	Dialogue.talk(SELLER)
	await get_tree().process_frame
	assert_str(box.shown_line()).is_not_empty()
	assert_str(box.shown_line()).is_equal(Gear.offer(SELLER).text)
	box.advance()
	await get_tree().process_frame
	assert_array(Array(box.shown_choices())).is_equal(["Buy, 150 Glint", "Not now"])
	var decline := box.find_child("Choice1", true, false) as Button
	assert_object(get_viewport().gui_get_focus_owner()).is_same(decline)
	decline.pressed.emit()
	await get_tree().create_timer(0.25).timeout
	assert_bool(Dialogue.busy).is_false()
	assert_dict(Dialogue.choice).is_empty()
	assert_str(Quests.state(MARSHAL)).is_equal("none")
	assert_int(SaveGame.data.glint).is_equal(purse)
	await _talk(box, SELLER, ["Yes", "Not now"], 0)
	assert_bool(seller.wants_talk()).is_false()
	assert_str(Quests.current_step(MARSHAL).id).is_equal("enter")
	assert_str(Quests.current_step(BARREL).id).is_equal("rock_arch")
	assert_int(SaveGame.data.glint).is_equal(purse)
	assert_int(Gear.tier("coat")).is_equal(3)

func test_a_barrel_report_gets_its_reply_before_the_marshal_offer() -> void:
	_pool_done(true)
	assert_bool(_event("camp:rock_arch")).is_true()
	assert_bool(Quests.notify("talk:lost_barrel")).is_true()
	var purse := int(SaveGame.data.glint)
	assert_str(_said(SELLER)).contains("Still sealed?").not_contains("Dust Gulch")
	var box := _box()
	await _talk(box, SELLER)
	assert_str(Quests.state(BARREL)).is_equal("done")
	assert_str(Quests.state(MARSHAL)).is_equal("none")
	assert_int(SaveGame.data.glint).is_equal(purse + 15)
	assert_str(Quests.tracked_text()).is_equal(FAN_LEAD)
	assert_str(Dialogue.lines_for(SELLER)[0]).is_equal(CART)
	await _talk(box, SELLER, ["Yes", "Not now"], 0)
	assert_str(Quests.current_step(MARSHAL).id).is_equal("enter")

func test_one_offer_for_both_jobs_after_the_barrel_was_shelved() -> void:
	_pool_done(true)
	Zones.table.erase("drovers_road")
	Zones.table.erase(GULCH)
	_reload()
	Zones.add_test_zones()
	assert_str(Quests.state(BARREL)).is_equal("none")
	assert_str(Dialogue.lines_for(SELLER)[0]).is_equal(CART)
	assert_str(_said(SELLER)).contains("One barrel's still missing").contains("marshal")
	var box := _box()
	await _talk(box, SELLER, ["Yes", "Not now"])
	for id: String in [BARREL, MARSHAL]:
		assert_str(Quests.state(id)).is_equal("none")
	_reload()
	await _talk(box, SELLER, ["Yes", "Not now"], 0)
	_reload()
	assert_str(Quests.current_step(MARSHAL).id).is_equal("enter")
	assert_str(Quests.current_step(BARREL).id).is_equal("rock_arch")
	assert_bool(Quests.notify(ACCEPT)).is_false()
	assert_bool(_event("camp:rock_arch")).is_true()
	assert_bool(Quests.notify("talk:lost_barrel")).is_true()
	assert_str(_said(SELLER)).contains("Still sealed?")
	await _talk(box, SELLER)
	assert_str(Quests.state(BARREL)).is_equal("done")
	assert_str(Quests.current_step(MARSHAL).id).is_equal("enter")

func _walk_steps(id: String, steps: Array) -> void:
	var purse := int(SaveGame.data.glint)
	for step: Array in steps:
		var tracker := "%s: %s" % [Quests.defs[id].title, step[2]]
		assert_str(Quests.tracked_text()).is_equal(tracker)
		_reload()
		assert_str(Quests.tracked_text()).is_equal(tracker)
		assert_str(Quests.current_step(id).id).is_equal(step[0])
		assert_int(SaveGame.data.glint).is_equal(purse)
		for other: Array in steps:
			if other[1] != step[1]:
				assert_bool(Quests.notify(other[1])).override_failure_message("%s moved %s" % [other[1], step[0]]).is_false()
		if id == MARSHAL:
			assert_bool(SaveGame.has_flag("tank_full")).is_false()
			assert_bool(SaveGame.has_flag("met_pendle")).is_false()
			assert_bool(Quests.is_past(id, "pump_hand")).is_equal(step[0] == "steam")
			if step[0] == "steam":
				assert_str(_said("pendle")).contains("Pressure").contains("I came west with the last train")
			else:
				assert_str(_said("pendle")).contains("His gauge reads empty")
		assert_bool(_event(step[1])).is_true()
	_reload()
	assert_str(Quests.state(id)).is_equal("done")
	for step: Array in steps:
		assert_bool(Quests.notify(step[1])).is_false()

func test_only_the_current_event_advances_each_job_and_each_pays_once() -> void:
	_pool_done()
	assert_str(Quests.tracked_text()).is_equal(FAN_LEAD)
	var purse := int(SaveGame.data.glint)
	assert_bool(Quests.notify(ACCEPT)).is_true()
	_walk_steps(MARSHAL, TANK)
	assert_bool(SaveGame.has_flag("tank_full")).is_true()
	assert_bool(SaveGame.has_flag("met_pendle")).is_true()
	assert_bool(SaveGame.has_flag("folk:pendle")).is_false()
	assert_bool(SaveGame.has_flag("mover:pump_hand")).is_false()
	assert_str(_said("pendle")).contains("I'll keep the platform")
	assert_str(_said("pump_hand")).contains("Enough for one boiler")
	assert_str(_said("saloon_keeper")).contains("He's talking again")
	assert_int(SaveGame.data.glint).is_equal(purse + 40)
	assert_str(Quests.tracked_text()).is_equal(GATE_LEAD)
	assert_bool(Quests.notify("talk:lost_mule")).is_false()
	assert_str(_said("mule_driver")).contains("My mule")
	await _talk(_box(), "mule_driver")
	_walk_steps(MULE, WASH)
	assert_str(_said("mule_driver")).contains("back in her traces")
	assert_str(Quests.tracked_text()).is_equal(GATE_LEAD)
	assert_int(SaveGame.data.glint).is_equal(purse + 40 + 20)

func _orders(events: Array) -> Array:
	if events.is_empty():
		return [[]]
	var orders := []
	for event: String in events:
		var rest := events.duplicate()
		rest.erase(event)
		for tail: Array in _orders(rest):
			orders.append([event] + tail)
	return orders

func test_every_order_of_the_three_visits_and_the_row_fight() -> void:
	_pool_done()
	assert_bool(Quests.notify(ACCEPT)).is_true()
	assert_bool(Quests.notify("enter:dust_gulch")).is_true()
	var entrance := SaveGame.data.duplicate(true)
	var orders := _orders(["talk:pendle", "talk:saloon_keeper", "talk:water_wagon", "camp:windpump_row"])
	assert_int(orders.size()).is_equal(24)
	for order: Array in orders:
		SaveGame.data = entrance.duplicate(true)
		var next := 1
		for event: String in order:
			var expected: bool = event == TANK[next][1]
			assert_bool(_event(event)).override_failure_message(str(order)).is_equal(expected)
			if expected:
				next += 1
			if next == 4 and SaveGame.has_flag("camp_cleared:windpump_row"):
				next += 1
			assert_str(Quests.current_step(MARSHAL).id).override_failure_message(str(order)).is_equal(TANK[next][0])
			if next < 5:
				assert_str(_said("pump_hand")).not_contains("The tank's filling")
				if SaveGame.has_flag("camp_cleared:windpump_row"):
					assert_str(_said("pump_hand")).contains("I can get to the pumps again")
				assert_bool(Quests.notify("talk:pump_hand")).is_false()
		# Revisit anyone seen too soon. The fight always counts, even if it was first.
		for i in range(next, 4):
			assert_bool(Quests.notify(TANK[i][1])).is_true()
		assert_str(Quests.current_step(MARSHAL).id).is_equal("pump_hand")
		assert_str(_said("pump_hand")).contains("The tank's filling")
		assert_bool(Quests.notify("talk:pump_hand")).is_true()
		assert_str(Quests.current_step(MARSHAL).id).is_equal("steam")
		assert_int(SaveGame.data.glint).is_equal(entrance.glint)
		assert_bool(Quests.notify("talk:pendle")).is_true()
		assert_int(SaveGame.data.glint).is_equal(entrance.glint + 40)

func test_shelving_both_jobs_keeps_the_camps_free_and_the_offers_return() -> void:
	_pool_done()
	assert_bool(Quests.notify(ACCEPT)).is_true()
	for event: String in ["enter:dust_gulch", "talk:pendle", "talk:saloon_keeper", "talk:water_wagon",
			"camp:windpump_row", "talk:mule_driver", "camp:mule_wash"]:
		assert_bool(_event(event)).is_true()
	var purse := int(SaveGame.data.glint)
	Zones.table.erase(GULCH)
	_reload()
	assert_str(Quests.state(MARSHAL)).is_equal("none")
	assert_str(Quests.state(MULE)).is_equal("none")
	assert_bool(Quests.notify(ACCEPT)).is_false()
	assert_bool(Quests.notify("talk:mule_driver")).is_false()
	assert_str(_said(SELLER)).is_equal(CART)
	assert_str(_said("fan_way")).contains("not built yet")
	assert_str(Quests.tracked_text()).is_equal(OLD_LEAD)
	Zones.add_test_zones()
	_reload()
	assert_str(Quests.tracked_text()).is_equal(FAN_LEAD)
	assert_str(_said("fan_way")).not_contains("not built yet")
	assert_str(_said(SELLER)).contains("Dust Gulch")
	for event: String in [ACCEPT, "enter:dust_gulch", "talk:pendle", "talk:saloon_keeper", "talk:water_wagon", "talk:mule_driver"]:
		assert_bool(Quests.notify(event)).is_true()
	assert_str(Quests.current_step(MARSHAL).id).is_equal("pump_hand")
	assert_str(Quests.current_step(MULE).id).is_equal("lost_mule")
	assert_int(SaveGame.data.glint).is_equal(purse)
	assert_bool(Quests.notify("talk:pump_hand")).is_true()
	assert_bool(Quests.notify("talk:pendle")).is_true()
	assert_str(Quests.tracked_id()).is_equal(MULE)
	assert_bool(Quests.notify("talk:lost_mule")).is_true()
	assert_bool(Quests.notify("talk:mule_driver")).is_true()
	_reload()
	assert_int(SaveGame.data.glint).is_equal(purse + 60)
	assert_str(Quests.tracked_text()).is_equal(GATE_LEAD)

func test_looking_at_the_wagon_gate_and_waystone_never_offers_or_charges() -> void:
	_pool_done()
	for event: String in [ACCEPT, "enter:dust_gulch", "talk:pendle", "talk:saloon_keeper"]:
		assert_bool(Quests.notify(event)).is_true()
	var box := _box()
	var purse := int(SaveGame.data.glint)
	var flags: Dictionary = SaveGame.data.flags.duplicate()
	assert_str(_said("water_wagon")).contains("WATER BY THE BARREL")
	assert_str(_said("lode_gate")).contains("That part of the Lode is not built yet")
	assert_str(_said("east_road")).contains("The road east of Dust Gulch is not built yet")
	assert_str(_said("dust_gulch_waystone")).contains("cold and dark")
	for speaker: String in ["water_wagon", "lode_gate", "east_road", "dust_gulch_waystone", "water_wagon"]:
		await _talk(box, speaker)
		assert_dict(SaveGame.data.flags).is_equal(flags)
		assert_int(SaveGame.data.glint).is_equal(purse)
		assert_str(Quests.current_step(MARSHAL).id).is_equal("windpump_row")

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	# The exact title uses steam as a noun. Check it separately from the road's sound verbs.
	assert_str(Quests.defs[MARSHAL].title).is_equal("Steam for the marshal")
	var texts: Array = [Quests.defs[MULE].title]
	for id: String in [MARSHAL, MULE]:
		texts.append(Quests.defs[id].summary)
		for step: Dictionary in Quests.defs[id].steps:
			texts.append(step.text)
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/dust_gulch.json"))
	for speaker: Dictionary in file.values():
		texts.append(speaker.name)
		for entry: Dictionary in speaker.entries:
			texts.append_array(entry.lines)
	for entry: Dictionary in Dialogue.speakers[SELLER].entries:
		if JSON.stringify(entry.get("if")).contains(BUILT):
			texts.append_array(entry.lines)
	for entry: Dictionary in Quests.leads + Quests.cards:
		var cond := JSON.stringify(entry.get("if"))
		if cond.contains(BUILT) or cond.contains("tank_full"):
			texts.append_array([entry.title, entry.text])
			if entry.has("subtitle"):
				texts.append(entry.subtitle)
	var words := RegEx.create_from_string("[a-z]+")
	for line: String in texts:
		assert_str(line).is_not_empty()
		assert_str(line).not_contains("—").not_contains("–").not_contains(" - ")
		for m: RegExMatch in words.search_all(line.to_lower()):
			assert_bool(RoadTests.SOUNDS.has(m.get_string())).override_failure_message(line).is_false()
