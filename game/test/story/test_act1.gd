extends GdUnitTestSuite
## Act 1 after the slice (docs/story/act1.md): the Frostline, the Brackens, Morel, Velvet, Cairn waking,
## the wolf moon and the Millrace landslip, as quest and dialogue data. Drives the chain with
## Quests.notify, checks who says what at the key beats, and checks the data against itself: every
## talk step has someone to talk to, every restore step has a mark's lines, and act 1's lines for the
## slice's people come before the slice's own (Dialogue's entry priority).

const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]

func before_test() -> void:
	SaveGame.reset()
	# Act 1's regions are not built yet. A quest that leaves the valley only starts once its region is
	# in the build (the flag zone_built:<zone>, core/quests.gd), so these tests stand a fixture in for it
	# (the Frostline for the loaf, the ice caves for Under the snout).
	Zones.table["frostline"] = "res://test/fixtures/zone_a.tscn"
	Zones.table["ice_caves"] = "res://test/fixtures/zone_a.tscn"
	Zones.table["circle_trial"] = "res://test/fixtures/zone_a.tscn"   # the circle's trial, for The circle wakes
	Raids.add_test_raids()                                            # the wolf moon's siege (a raid of the test build), for The wolf moon
	Zones.table["millrace_slip"] = "res://test/fixtures/zone_a.tscn"  # the halt and the cutting, for The Millrace landslip
	Zones.table["driftwood"] = "res://test/fixtures/zone_a.tscn"      # Driftwood's quay and lighthouse, for The dark lighthouse

func after_test() -> void:
	Zones.table.erase("frostline")
	Zones.table.erase("ice_caves")
	Zones.table.erase("circle_trial")
	Raids.reload()                                                    # the build's own raids again
	Zones.table.erase("millrace_slip")
	Zones.table.erase("driftwood")
	SaveGame.reset()

func _step(q: String) -> String:
	return Quests.current_step(q).get("id", "")

func _restore(id: String) -> void:
	# The restore marks for act 1 are Claude A's to place in crossroads.json; here the save stands in.
	SaveGame.data.village.restored[id] = 1
	Quests.notify("restore:" + id)

func _first_line(speaker: String) -> String:
	var lines := Dialogue.lines_for(speaker)
	return lines[0] if lines.size() > 0 else ""

func _finish_slice() -> void:
	for q in SLICE:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	SaveGame.set_flag("shard_home:woodland")

func _act1_ids() -> Array:
	return Quests.defs.keys().filter(func(id: String) -> bool: return id.begins_with("a1_"))

func test_act1_data_is_whole() -> void:
	var ids := _act1_ids()
	assert_int(ids.size()).is_equal(15)
	for id in ids:
		var def: Dictionary = Quests.defs[id]
		assert_str(def.get("title", "")).is_not_empty()
		for ev in [def.start.on] + def.steps.map(func(s: Dictionary) -> String: return s.on):
			var kind: String = ev.get_slice(":", 0)
			var what: String = ev.get_slice(":", 1)
			assert_array(["talk", "camp", "enter", "restore"]).contains([kind])
			if kind == "talk":
				assert_bool(Dialogue.speakers.has(what)).override_failure_message("%s: nobody to talk to: %s" % [id, what]).is_true()
			if kind == "restore":
				assert_bool(Dialogue.speakers.has("restore_" + what)).override_failure_message("%s: no lines for the mark %s" % [id, what]).is_true()
		for cond_q in def.get("start", {}).get("if", {}).get("done", []):
			assert_bool(Quests.defs.has(cond_q)).is_true()

func test_layers_put_act1_first_and_keep_the_slice() -> void:
	# Before the slice is done, Moss still speaks the slice's lines; after it, act 1's offer.
	assert_str(_first_line("moss")).is_equal("Bramble! You're alive. Have you seen Hale?")
	SaveGame.data.quests["road_to_crossroads"] = {"state": "done", "step": 2}
	assert_str(_first_line("moss")).is_equal("Stall's open. It's the only thing on the square that is.")
	_finish_slice()
	assert_str(_first_line("moss")).starts_with("Before the storm the hut warden came down")
	assert_str(Dialogue.speakers.moss.name).is_equal("Moss")
	# Hale's slice line still shows when act 1 has nothing for her yet
	assert_str(_first_line("hale")).is_equal("Two chimneys smoking on the square. It almost looks like a town again.")

func test_the_frostline() -> void:
	_finish_slice()
	Quests.notify("talk:moss")
	assert_str(_step("a1_bread_for_the_bothy")).is_equal("col")
	Quests.notify("enter:frostline")
	assert_str(_step("a1_bread_for_the_bothy")).is_equal("col")
	Quests.notify("camp:col_crows")
	assert_bool(SaveGame.has_flag("way_open:W2")).is_true()
	Quests.notify("enter:frostline")
	assert_str(_first_line("hut_warden")).starts_with("Bread!")
	Quests.notify("talk:hut_warden")
	assert_str(Quests.state("a1_bread_for_the_bothy")).is_equal("done")
	assert_str(_step("a1_the_ring_is_shut")).is_equal("fells")
	assert_str(Quests.state("a1_the_training_yard")).is_equal("none")  # not before the ring is open
	Quests.notify("camp:fells_ibex")
	assert_str("\n".join(Dialogue.lines_for("hut_warden"))).contains("a ring of its own")
	Quests.notify("talk:hut_warden")
	assert_str(Quests.state("a1_the_ring_is_shut")).is_equal("done")
	# The warden asks for the town's ring at the talk that opens hers (Matt, 1 Dec: "Yes, offer it after
	# the ring"); it no longer waits for Tam's cup, and Tam still joins later.
	assert_str(_step("a1_the_training_yard")).is_equal("yard")
	assert_str(_step("a1_under_the_snout")).is_equal("cutter")
	# the yard's own lines never hide the way to the ice caves
	assert_str(_first_line("hut_warden")).starts_with("The ice-cutter's by the tarn")
	Quests.notify("talk:ice_cutter")
	Quests.notify("enter:ice_caves")
	Quests.notify("camp:ice_caves_rooms")
	Quests.notify("talk:tam")  # Tam waits until the wyrm is freed
	assert_str(_step("a1_under_the_snout")).is_equal("wyrm")
	Quests.notify("camp:rime_wyrm")
	assert_str(_first_line("tam")).starts_with("You came in.")
	Quests.notify("talk:tam")
	Quests.notify("talk:frost_shard")
	assert_bool(SaveGame.has_flag("shard_taken:frostline")).is_true()
	Quests.notify("talk:shard_lantern")
	assert_bool(SaveGame.has_flag("shard_home:frostline")).is_true()
	assert_str(Quests.state("a1_under_the_snout")).is_equal("done")
	# Tam joins at the bothy; the ring on the green has waited for the player meanwhile
	assert_str(_first_line("hut_warden")).starts_with("Tam's sitting by my stove")
	Quests.notify("talk:hut_warden")
	assert_str(_step("a1_a_cup_by_the_stove")).is_equal("tam")
	Quests.notify("talk:tam")
	assert_bool(SaveGame.has_flag("folk:tam")).is_true()
	assert_str(_step("a1_the_training_yard")).is_equal("yard")
	assert_str(_first_line("hut_warden")).starts_with("The old ring's on your green")
	_restore("training_yard")
	assert_str(_first_line("hut_warden")).starts_with("Built? Then go and show Hale")
	Quests.notify("talk:hale")
	assert_bool(SaveGame.has_flag("training_yard_open")).is_true()
	assert_str(_first_line("hut_warden")).starts_with("Training yard on the green")

func test_the_brackens() -> void:
	_finish_slice()
	Quests.notify("talk:drover")
	assert_str(_step("a1_the_scattered_flock")).is_equal("flock")
	Quests.notify("camp:gap_flock")
	Quests.notify("talk:drover")
	assert_str(_step("a1_the_cut_rope")).is_equal("well")
	Quests.notify("talk:drove_well")
	Quests.notify("enter:the_barrow")
	Quests.notify("camp:barrow_rooms")
	Quests.notify("camp:old_fang")
	Quests.notify("talk:barrow_shard")
	Quests.notify("talk:shard_lantern")
	assert_bool(SaveGame.has_flag("shard_home:brackens")).is_true()
	Quests.notify("talk:drover")
	Quests.notify("camp:spur_tor")
	assert_str(_first_line("iona")).starts_with("The ram's down?")
	Quests.notify("talk:iona")
	assert_bool(SaveGame.has_flag("folk:iona")).is_true()
	# the shepherd's side quest stands on its own, and clearing the dog first still counts
	SaveGame.set_flag("camp_cleared:stray_dog")
	Quests.notify("talk:shepherd")
	assert_str(_step("a1_the_shepherds_dog")).is_equal("home")

func test_the_valley_and_the_end_of_act1() -> void:
	_finish_slice()
	# Morel and Velvet, the other two starters
	Quests.notify("talk:morel")
	_restore("apothecary")
	assert_str(_first_line("morel")).starts_with("A roof!")
	Quests.notify("talk:morel")
	assert_bool(SaveGame.has_flag("folk:morel")).is_true()
	Quests.notify("talk:velvet")
	Quests.notify("enter:driftwood")
	Quests.notify("camp:driftwood_quay")
	Quests.notify("talk:lighthouse_lamp")
	Quests.notify("talk:velvet")
	assert_bool(SaveGame.has_flag("folk:velvet")).is_true()
	# the circle wakes only once all three great shards are home
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("none")
	SaveGame.set_flag("shard_home:frostline")
	SaveGame.set_flag("shard_home:brackens")
	# ... and once its trial is in the build: without it the lantern does not offer a quest that could only wait
	Zones.table.erase("circle_trial")
	Quests.notify("talk:shard_lantern")
	assert_str(Quests.state("a1_the_circle_wakes")).is_equal("none")
	Zones.table["circle_trial"] = "res://test/fixtures/zone_a.tscn"
	Quests.notify("talk:shard_lantern")
	assert_str(_step("a1_the_circle_wakes")).is_equal("stones")
	Quests.notify("talk:circle_stones")
	Quests.notify("camp:circle_trial")
	Quests.notify("talk:cairn")
	assert_bool(SaveGame.has_flag("folk:cairn")).is_true()
	# the wolf moon, then the landslip opens the line to Cogsworth
	Quests.notify("talk:hale")
	Quests.notify("talk:bell_tower")  # no bell to ring before the cupola is rebuilt
	assert_str(_step("a1_the_wolf_moon")).is_equal("bell")
	_restore("bell_tower")
	Quests.notify("talk:bell_tower")
	Quests.notify("camp:wolf_moon")
	Quests.notify("talk:hale")
	assert_str(Quests.state("a1_the_wolf_moon")).is_equal("done")
	Quests.notify("talk:moss")
	_restore("halt")
	Quests.notify("camp:millrace_slip")
	assert_bool(SaveGame.has_flag("way_open:W3")).is_true()
	Quests.notify("talk:moss")
	assert_bool(SaveGame.has_flag("act1_done")).is_true()
	for f in ["folk:morel", "folk:velvet", "folk:cairn"]:
		assert_bool(SaveGame.has_flag(f)).is_true()

## The wolf moon's siege is a raid of the test build (7 Dec; docs/vision/regions/wolf-moon.md): the quest's start
## waits for raid_built:wolf_moon, as The circle wakes waits for its trial. In a build without the raid (every
## shipped build) Hale's talk after the circle starts nothing, so no quest waits at a siege nobody can hold; and
## a save that holds the quest active, made by a test build, is put back to not started when it loads there
## (core/quests.gd shelve_unbuilt), with what was paid for the bell kept.
func test_the_wolf_moon_does_not_start_while_its_siege_is_not_built() -> void:
	for q: String in SLICE + ["a1_the_circle_wakes"]:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	Raids.reload()                                    # the build as it ships: no test build, so no wolf moon
	assert_bool(TestBuild.on()).is_false()
	assert_bool(Raids.has_raid("wolf_moon")).is_false()
	assert_bool(Quests.has_flag("raid_built:wolf_moon")).is_false()
	assert_bool(Quests.notify("talk:hale")).is_false()
	assert_str(Quests.state("a1_the_wolf_moon")).is_equal("none")
	# Hale still says what the moor has noticed; her talk offers nothing (the leads either side of the gate are
	# held by test/test_wolf_moon.gd, from a save with the rest of act 1 behind it)
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("the moor's noticed")
	# the raid ships in no build: its file is the test build's own, outside data/raids/, and no zone has its name
	assert_bool(FileAccess.file_exists(Raids.DIR.path_join("wolf_moon.json"))).is_false()
	assert_bool(TestBuild.raids().has("wolf_moon")).is_true()
	assert_bool(String(TestBuild.raids().wolf_moon).begins_with(Raids.DIR + "/")).is_false()
	var shipped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zones.TABLE))
	assert_bool(shipped.has("wolf_moon")).is_false()
	assert_bool(TestBuild.zones().has("wolf_moon")).is_false()
	assert_array(Quests.defs.a1_the_wolf_moon.start["if"].flags).is_equal(["raid_built:wolf_moon"])
	# a save from a test build, with the quest under way and the cupola paid for
	_restore("bell_tower")
	SaveGame.data.quests["a1_the_wolf_moon"] = {"state": "active", "step": 2}
	SaveGame.data.tracked = "a1_the_wolf_moon"
	Quests.shelve_unbuilt()
	assert_str(Quests.state("a1_the_wolf_moon")).is_equal("none")
	assert_str(String(SaveGame.data.tracked)).is_equal("")
	assert_int(int(SaveGame.data.village.restored.get("bell_tower", 0))).is_equal(1)
	# in the test build Hale offers it again, and the cupola already paid for still counts
	assert_array(Array(Raids.add_test_raids())).is_equal(["diggers", "wolf_moon"])   # act 2's diggers too (test/test_diggers.gd)
	assert_bool(Quests.has_flag("raid_built:wolf_moon")).is_true()
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(_step("a1_the_wolf_moon")).is_equal("ring")
	Quests.shelve_unbuilt()                           # and nothing shelves it where its raid is built
	assert_str(_step("a1_the_wolf_moon")).is_equal("ring")

func test_priority_orders_entries_across_files() -> void:
	var d: Node = Dialogue
	var before: Dictionary = d.speakers.duplicate(true)
	d.add_doc({"probe": {"name": "First", "entries": [{"lines": ["base"]}]}})
	d.add_doc({"probe": {"name": "Second", "entries": [{"priority": 5, "lines": ["over"]}, {"lines": ["tail"]}]}})
	assert_str(d.speakers.probe.name).is_equal("First")
	var got: Array = d.speakers.probe.entries.map(func(e: Dictionary) -> String: return e.lines[0])
	assert_array(got).is_equal(["over", "base", "tail"])
	d.speakers = before

## Until the Frostline is in the build the loaf waits: Moss says why, and neither the bread nor the well
## behind it can start and then wait on things that do not exist (10 Nov: the bread started in play).
func test_bread_waits_for_the_frostline_to_be_built() -> void:
	Zones.table.erase("frostline")
	_finish_slice()
	assert_str("\n".join(Dialogue.lines_for("moss"))).contains("The Col Path is still buried")
	Quests.notify("talk:moss")
	assert_str(Quests.state("a1_bread_for_the_bothy")).is_equal("none")
	assert_str(Quests.state("a1_the_choked_well")).is_equal("none")

func test_the_lantern_clears_the_well_without_a_restore_payment() -> void:
	_finish_slice()
	SaveGame.data.quests["a1_bread_for_the_bothy"] = {"state": "done", "step": 3}
	SaveGame.data.glint = 0
	# Moss's words follow the cut restore (Matt, 22 Nov): the lantern cleared it, no mark to pay at.
	var offer := "\n".join(Dialogue.lines_for("moss"))
	assert_str(offer).contains("The lantern's light got down into it")
	assert_str(offer).not_contains("mark")
	assert_bool(Dialogue.speakers.has("restore_well")).is_false()
	Quests.notify("talk:moss")
	# The shard was brought home before Moss asked: the existing flag settles the step.
	assert_str(_step("a1_the_choked_well")).is_equal("moss")
	assert_bool(Village.sites.has("well")).is_false()
	assert_bool(Village.is_restored("well")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(0)
	Quests.notify("talk:moss")
	assert_str(Quests.state("a1_the_choked_well")).is_equal("done")
	assert_bool(SaveGame.has_flag("well_clear")).is_true()
	# Keep the authored quest reward; clearing the water itself charges nothing.
	assert_int(int(SaveGame.data.glint)).is_equal(15)

## Once the ring is open and nothing is active, the tracker points at Moss's well before it says the
## story waits on the sealed ice caves (the act 1 playthrough, 1 Dec: the well had no lead at all).
func test_the_well_has_a_lead_before_the_sealed_ice_caves() -> void:
	Zones.table.erase("ice_caves")
	_finish_slice()
	for q: String in ["a1_the_torn_roof", "a1_bread_for_the_bothy", "a1_the_ring_is_shut"]:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	assert_str(Quests.tracked_id()).is_equal("")
	assert_str(Quests.lead().get("text", "")).contains("Moss has news of the well")
	Quests.notify("talk:moss")
	Quests.notify("talk:moss")
	assert_str(Quests.state("a1_the_choked_well")).is_equal("done")
	# a save that closed the ring before the warden asked for the yard there is pointed back to her
	assert_str(Quests.lead().get("text", "")).contains("ring of its own. Ask her at the Col hut")
	SaveGame.data.quests["a1_the_training_yard"] = {"state": "done", "step": 2}
	assert_str(Quests.lead().get("text", "")).contains("ice caves under the glacier's snout are sealed")

## In the test build (no ice caves) the warden offers the yard as the ring opens, the HUD tracks it, and
## once Hale has seen it the lead goes back to Moss's well, then to the sealed caves. A save that closed
## the ring before the yard moved there gets a lead to the warden and her offer on the next talk.
func test_the_warden_offers_the_yard_after_the_ring_without_the_ice_caves() -> void:
	Zones.table.erase("ice_caves")
	_finish_slice()
	for q: String in ["a1_the_torn_roof", "a1_bread_for_the_bothy"]:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	SaveGame.data.quests["a1_the_ring_is_shut"] = {"state": "active", "step": 1}
	var report := "\n".join(Dialogue.lines_for("hut_warden"))
	assert_str(report).contains("before the new ice closed the snout")
	assert_str(report).contains("a ring of its own")
	Quests.notify("talk:hut_warden")
	assert_str(Quests.state("a1_the_ring_is_shut")).is_equal("done")
	assert_str(Quests.state("a1_under_the_snout")).is_equal("none")
	assert_str(Quests.tracked_id()).is_equal("a1_the_training_yard")
	assert_str(Quests.tracked_text()).contains("Restore the ring on the green")
	assert_bool(Village.can_restore("training_yard")).is_true()
	_restore("training_yard")
	Quests.notify("talk:hale")
	assert_str(Quests.state("a1_the_training_yard")).is_equal("done")
	assert_str(Quests.tracked_id()).is_equal("")
	assert_str(Quests.lead().get("text", "")).contains("Moss has news of the well")
	assert_str(_first_line("hut_warden")).starts_with("The ring's open, and the kettle's on")
	# an older save: the ring done, the yard never offered
	SaveGame.data.quests.erase("a1_the_training_yard")
	SaveGame.data.village.restored.erase("training_yard")
	SaveGame.data.quests["a1_the_choked_well"] = {"state": "done", "step": 2}
	assert_str(Quests.lead().get("text", "")).contains("ring of its own. Ask her at the Col hut")
	assert_str(_first_line("hut_warden")).starts_with("You'll want a ring in Crossroads too")
	Quests.notify("talk:hut_warden")
	assert_str(_step("a1_the_training_yard")).is_equal("yard")

func test_training_yard_uses_its_authored_price_after_the_warden_asks() -> void:
	SaveGame.data.glint = 40
	assert_int(Village.cost("training_yard")).is_equal(40)
	assert_bool(Village.can_restore("training_yard")).is_false()
	SaveGame.data.quests["a1_the_training_yard"] = {"state": "active", "step": 0}
	assert_bool(Village.can_restore("training_yard")).is_true()
	assert_bool(Village.restore("training_yard")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(0)
	assert_str(_step("a1_the_training_yard")).is_equal("hale")
	assert_bool(Village.restore("training_yard")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(0)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plans/crossroads.json"))
	var marks: Array = plan.restore_sites.filter(func(site: Dictionary) -> bool: return site.restore == "training_yard")
	assert_int(marks.size()).is_equal(1)
	assert_array(marks[0].at).is_equal([320.0, 488.0])

func test_closing_card_names_the_lantern_but_does_not_require_the_optional_bell() -> void:
	Zones.table.erase("frostline")
	_finish_slice()
	SaveGame.data.quests["a1_the_torn_roof"] = {"state": "done", "step": 2}
	SaveGame.set_flag("first_night_won")
	for restored: bool in [false, true]:
		if restored:
			SaveGame.data.village.restored["bell_tower"] = 1
		else:
			SaveGame.data.village.restored.erase("bell_tower")
		assert_str(Quests.due_card().get("id", "")).is_equal("closing")
		assert_str(Quests.lead().get("title", "")).is_equal("The valley holds")
		assert_str(Quests.due_card().get("text", "")).contains("lantern has cleared the well")
