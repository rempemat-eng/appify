extends GdUnitTestSuite
## Palm Spring's two jobs share the seller and one offer. A report can finish either job or both.

const SAVE := "user://test_palm_spring_quests.json"
const ZONE := "drovers_road"
const ROAD := "a3_the_dry_road"
const POOL := "a3_the_dry_pool"
const BARREL := "a3_the_last_barrel"
const SELLER := "water_seller_spring"
const ACCEPT := "accept:" + SELLER
const RoadTests := preload("res://test/test_drovers_road.gd")

var _old_zone: Variant
var _old_path: String

func before_test() -> void:
	_old_zone = Zones.table.get(ZONE)
	Zones.table[ZONE] = TestBuild.zones()[ZONE]
	_old_path = SaveGame.path
	SaveGame.path = SAVE
	SaveGame.reset()
	Quests.start_quest(ROAD)
	for event: String in ["enter:drovers_road", "talk:wind_pump", "camp:dust_runner", "camp:wagon_wreck"]:
		assert_bool(Quests.notify(event)).is_true()
	assert_str(Quests.current_step(ROAD).id).is_equal(SELLER)

func after_test() -> void:
	if _old_zone == null:
		Zones.table.erase(ZONE)
	else:
		Zones.table[ZONE] = _old_zone
	SaveGame.path = _old_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	SaveGame.reset()

func _reload() -> void:
	assert_int(SaveGame.save()).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save()).is_equal(OK)

func _said(id: String) -> String:
	return " ".join(Dialogue.lines_for(id))

func _start_jobs() -> void:
	assert_bool(Quests.notify("talk:" + SELLER)).is_true()
	assert_bool(Quests.notify(ACCEPT)).is_true()
	assert_str(Quests.state(POOL)).is_equal("active")
	assert_str(Quests.state(BARREL)).is_equal("active")
	assert_int(SaveGame.data.glint).is_equal(30)

func _pool_report() -> void:
	SaveGame.set_flag("camp_cleared:palm_grove")
	assert_bool(Quests.notify("camp:palm_grove")).is_true()
	assert_str(Quests.current_step(POOL).id).is_equal("mirra")
	assert_bool(Quests.notify("talk:pool_outlet")).is_false()
	assert_str(_said("mirra")).contains("north, under the Lode")
	assert_bool(Quests.notify("talk:mirra")).is_true()
	assert_str(_said("pool_outlet")).contains("Under the crust the mud is still wet")
	assert_bool(Quests.notify("talk:pool_outlet")).is_true()
	assert_str(Quests.current_step(POOL).id).is_equal(SELLER)
	assert_bool(SaveGame.has_flag("met_mirra")).is_false()

func _barrel_report() -> void:
	SaveGame.set_flag("camp_cleared:rock_arch")
	assert_bool(Quests.notify("camp:rock_arch")).is_true()
	assert_str(Quests.current_step(BARREL).id).is_equal("lost_barrel")
	assert_str(_said("lost_barrel")).contains("The bung's still in")
	assert_bool(Quests.notify("talk:lost_barrel")).is_true()
	assert_str(Quests.current_step(BARREL).id).is_equal(SELLER)

func _answer(box: PanelContainer, answer: int, pages := 3) -> void:
	Dialogue.talk(SELLER)
	await get_tree().process_frame
	for page in pages:
		box.advance()
		await get_tree().process_frame
	assert_array(Array(box.shown_choices())).is_equal(["Yes", "Not now"])
	assert_str(String(get_viewport().gui_get_focus_owner().name)).is_equal("Choice1")
	(box.find_child("Choice%d" % answer, true, false) as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	assert_bool(Dialogue.busy).is_false()
	assert_dict(Dialogue.choice).is_empty()

func test_the_hand_in_is_separate_and_the_next_talk_waits_for_yes() -> void:
	var seller: Interactable = auto_free(Interactable.new())
	seller.speaker_id = SELLER
	assert_bool(Quests.notify(ACCEPT)).is_false()
	assert_str(_said(SELLER)).contains("this is for the road")
	await Dialogue.talk(SELLER)
	assert_str(Quests.state(ROAD)).is_equal("done")
	assert_str(Quests.state(POOL)).is_equal("none")
	assert_str(Quests.state(BARREL)).is_equal("none")
	assert_str(_said(SELLER)).contains("The grove and the orchard are past the hurdle")
	await Dialogue.talk(SELLER)  # no box, so no answer
	assert_str(Quests.state(POOL)).is_equal("none")
	assert_str(Quests.state(BARREL)).is_equal("none")
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	await _answer(box, 1)
	assert_str(Quests.state(POOL)).is_equal("none")
	assert_str(Quests.state(BARREL)).is_equal("none")
	assert_bool(seller.wants_talk()).is_true()
	await _answer(box, 0)
	assert_bool(seller.wants_talk()).is_false()
	assert_str(Quests.current_step(POOL).id).is_equal("palm_grove")
	assert_str(Quests.current_step(BARREL).id).is_equal("rock_arch")
	assert_int(SaveGame.data.glint).is_equal(30)
	assert_bool(Quests.notify(ACCEPT)).is_false()
	var tracked := Quests.tracked_text()
	print("Palm Spring after Yes: ", tracked)
	_reload()
	assert_str(Quests.tracked_text()).is_equal(tracked)
	assert_bool(seller.wants_talk()).is_false()

func test_the_grove_can_finish_without_visiting_the_arch() -> void:
	_start_jobs()
	for talk: String in ["mirra", "pool_outlet", "lost_barrel", SELLER]:
		assert_bool(Quests.notify("talk:" + talk)).is_false()
	_pool_report()
	_reload()
	assert_str(Quests.tracked_id()).is_equal(POOL)
	assert_str(_said(SELLER)).contains("North, you say?").not_contains("Still sealed?")
	await Dialogue.talk(SELLER)
	assert_int(SaveGame.data.glint).is_equal(30 + 40)
	assert_str(Quests.state(POOL)).is_equal("done")
	assert_bool(SaveGame.has_flag("met_mirra")).is_true()
	assert_str(Quests.current_step(BARREL).id).is_equal("rock_arch")
	assert_str(Quests.tracked_id()).is_equal(BARREL)
	for flag: String in ["folk:mirra", "spring_flows", "camp_cleared:rock_arch"]:
		assert_bool(SaveGame.has_flag(flag)).is_false()
	_reload()
	await Dialogue.talk(SELLER)
	assert_int(SaveGame.data.glint).is_equal(30 + 40)
	_barrel_report()
	await Dialogue.talk(SELLER)
	assert_int(SaveGame.data.glint).is_equal(30 + 40 + 15)

func test_the_barrel_can_come_first() -> void:
	_start_jobs()
	_barrel_report()
	assert_str(_said(SELLER)).contains("Still sealed?").not_contains("North, you say?")
	await Dialogue.talk(SELLER)
	assert_str(Quests.state(BARREL)).is_equal("done")
	assert_int(SaveGame.data.glint).is_equal(30 + 15)
	assert_str(Quests.current_step(POOL).id).is_equal("palm_grove")
	_pool_report()
	await Dialogue.talk(SELLER)
	assert_bool(SaveGame.has_flag("met_mirra")).is_true()
	assert_int(SaveGame.data.glint).is_equal(30 + 15 + 40)

func test_both_reports_in_one_talk_have_both_replies_and_pay_once() -> void:
	_start_jobs()
	_pool_report()
	_barrel_report()
	_reload()
	assert_str(_said(SELLER)).contains("North, you say?").contains("Still sealed?")
	assert_dict(Gear.offer(SELLER)).is_empty()
	await Dialogue.talk(SELLER)
	assert_str(Quests.state(POOL)).is_equal("done")
	assert_str(Quests.state(BARREL)).is_equal("done")
	assert_int(SaveGame.data.glint).is_equal(30 + 40 + 15)
	_reload()
	await Dialogue.talk(SELLER)
	assert_int(SaveGame.data.glint).is_equal(30 + 40 + 15)
	assert_bool(Quests.notify(ACCEPT)).is_false()
	assert_bool(SaveGame.has_flag("folk:mirra")).is_false()
	assert_bool(SaveGame.has_flag("spring_flows")).is_false()

func test_a_build_without_the_road_shelves_both_jobs_and_camp_clears_survive() -> void:
	_start_jobs()
	_pool_report()
	_barrel_report()
	Zones.table.erase(ZONE)
	_reload()
	assert_str(Quests.state(POOL)).is_equal("none")
	assert_str(Quests.state(BARREL)).is_equal("none")
	assert_bool(Quests.notify(ACCEPT)).is_false()
	Zones.table[ZONE] = TestBuild.zones()[ZONE]
	assert_bool(Quests.notify(ACCEPT)).is_true()
	assert_str(Quests.current_step(POOL).id).is_equal("mirra")
	assert_str(Quests.current_step(BARREL).id).is_equal("lost_barrel")

func _shelve_and_return() -> void:
	Zones.table.erase(ZONE)
	_reload()
	Zones.table[ZONE] = TestBuild.zones()[ZONE]
	SaveGame.data.settings.reduced_motion = true
	var box: PanelContainer = auto_free(preload("res://ui/dialogue_box.gd").new())
	add_child(box)
	await _answer(box, 0, 1)

func test_if_only_the_pool_was_shelved_the_barrel_stays_done() -> void:
	_start_jobs()
	_barrel_report()
	await Dialogue.talk(SELLER)
	await _shelve_and_return()
	assert_str(Quests.state(BARREL)).is_equal("done")
	assert_str(Quests.current_step(POOL).id).is_equal("palm_grove")
	assert_int(SaveGame.data.glint).is_equal(30 + 15)

func test_if_only_the_barrel_was_shelved_the_pool_stays_done() -> void:
	_start_jobs()
	_pool_report()
	await Dialogue.talk(SELLER)
	await _shelve_and_return()
	assert_str(Quests.state(POOL)).is_equal("done")
	assert_str(Quests.current_step(BARREL).id).is_equal("rock_arch")
	assert_int(SaveGame.data.glint).is_equal(30 + 40)

func test_the_words_added_have_no_dash_and_claim_no_sound() -> void:
	var text: Array = []
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/palm_spring.json"))
	for speaker: Dictionary in file.values():
		text.append(speaker.name)
		for entry: Dictionary in speaker.entries:
			text.append_array(entry.lines)
	for id: String in [POOL, BARREL]:
		text.append_array([Quests.defs[id].title, Quests.defs[id].summary])
		for step: Dictionary in Quests.defs[id].steps:
			text.append(step.text)
	var words := RegEx.create_from_string("[a-z]+")
	for line: String in text:
		assert_str(line).is_not_empty()
		assert_str(line).not_contains("—").not_contains("–").not_contains(" - ")
		for m: RegExMatch in words.search_all(line.to_lower()):
			assert_bool(RoadTests.SOUNDS.has(m.get_string())).override_failure_message(line).is_false()
