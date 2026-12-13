extends GdUnitTestSuite
## The wolf moon (docs/vision/regions/wolf-moon.md; data/test_raids/wolf_moon.json, core/raids.gd,
## world/raid_night.gd): act 1's story siege, a raid of the test build only. No shipped build reads it or
## starts its quest; in the test build it is the first night's square with its own waves; it is never
## announced and has no prepare screen; the bell by the library door is set out while the bell is hung, and
## its prompt stands only while ringing does something, and ringing it with the quest ready begins the night; five waves come and are freed, the win sets
## camp_cleared:wolf_moon and moves the quest to Hale, whose talk ends it with the quest's own rewards and
## nothing more; a loss follows the first night's rule (the lantern dark, the repairs, nothing else taken)
## and is tried again by ringing the bell, in the same visit or after a walk out, a fall or a quit; the
## night's colour comes and goes, at once under reduced motion. The scene tests step the night by hand (no
## physics frames, no input): they hold the rules, not the feel.

const PATH := "user://test_wolf_moon_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const QUEST := "a1_the_wolf_moon"
const ROPE := "Actors/BellRope"

## Stands in for the HUD (group "hud"): keeps the cards the night shows, as [title, subtitle, text].
class HudStub extends Node:
	var cards: Array = []
	func show_card(title: String, subtitle: String, text: String, _secs := 9.0) -> void:
		cards.append([title, subtitle, text])

func _hud() -> HudStub:
	var hud: HudStub = auto_free(HudStub.new())
	hud.add_to_group("hud")
	add_child(hud)
	return hud

func before_test() -> void:
	TestBuild.forced = true
	SaveGame.reset()
	Raids.reload()
	Zones.add_test_zones()

func after_test() -> void:
	TestBuild.forced = null
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	Raids.reload()
	SaveGame.reset()
	Raids.offer_restores()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Zones.current = null
	Zones.root = null

## The save as it stands once the circle is awake: the slice done, the first night won, the bell hung (paid in
## the slice, as the routes' saves have it, unless `bell` is false), The circle wakes done.
func _after_the_circle(bell := true) -> void:
	for q: String in Quests.defs:
		if q != QUEST and q != "a1_the_landslip":                      # everything before it is done, so the lead is its own
			SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	for f: String in ["shard_home:woodland", "shard_home:frostline", "shard_home:brackens", "hale_walked_home",
			"visited:crossroads", "visited:woodland", "first_night_announced", "first_night_won"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored = {"forge": 1, "fern_cottage": 1}
	if bell:
		SaveGame.data.village.restored["bell_tower"] = 1
	SaveGame.data.raid = {"id": "first_night", "state": "won", "postponed": 2, "wave": 2, "layout": {}, "repairs": false}
	SaveGame.data.glint = 200
	Raids.offer_restores()

func _attach() -> Player:
	var root: Node2D = auto_free(Node2D.new())
	add_child(root)
	var player: Player = auto_free(load("res://actors/player.tscn").instantiate())
	player.input_enabled = false
	Zones.current = null
	Zones.attach(root, player)
	return player

## Crossroads, walked into from the woodland: the night's node, stepped by hand.
func _into_town() -> RaidNight:
	if Zones.root == null:
		_attach()
	assert_bool(Zones.go_to("woodland", "start")).is_true()
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	return _night()

func _night() -> RaidNight:
	var night := Zones.current.get_node_or_null("RaidNight") as RaidNight
	assert_object(night).is_not_null()
	night.set_physics_process(false)
	return night

## In town with the quest at its step `ring`: Hale has asked, and the bell already hangs.
func _ready_to_ring() -> RaidNight:
	_after_the_circle()
	var night := _into_town()
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(_step()).is_equal("ring")
	return night

func _step() -> String:
	return String(Quests.current_step(QUEST).get("id", ""))

func _rope() -> Interactable:
	var rope := Zones.current.get_node_or_null(ROPE) as Interactable
	return rope if rope != null and not rope.is_queued_for_deletion() else null

func _free_all(night: RaidNight) -> int:
	var n := 0
	for c: RaidCreature in night.creatures():
		c.set_physics_process(false)
		c.take_hit(99, Vector2.LEFT)
		n += 1
	return n

## Steps the night until its next wave has wholly come (the first waits for `first_wave.or_after` at most).
func _next_wave(night: RaidNight) -> Array:
	for i in 20:
		night._physics_process(1.0)
	return night.creatures()

func _hold(night: RaidNight) -> Array:
	var counts := []
	for w in (night.def.waves as Array).size():
		counts.append(_next_wave(night).size())
		_free_all(night)
		await get_tree().process_frame
	night._physics_process(0.1)
	return counts

func _defences() -> int:
	return get_tree().get_nodes_in_group("raid_defence").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and (n as CollisionObject2D).collision_layer != 0).size()

# --- which builds have it -----------------------------------------------------------------------
func test_a_shipped_build_has_no_wolf_moon_and_cannot_start_its_quest() -> void:
	TestBuild.forced = false
	Raids.reload()
	assert_array(Raids.defs.keys()).is_equal(["first_night"])
	assert_bool(Raids.has_raid("wolf_moon")).is_false()
	assert_bool(Quests.has_flag("raid_built:wolf_moon")).is_false()
	# its file is the test build's own: nothing in data/raids/, which every build reads (and the town's art too)
	assert_bool(FileAccess.file_exists(Raids.DIR.path_join("wolf_moon.json"))).is_false()
	assert_array(Raids.add_test_raids()).is_equal(PackedStringArray(["diggers", "wolf_moon"]))   # only when asked to (the diggers: test/test_diggers.gd)
	Raids.reload()
	assert_bool(Raids.has_raid("wolf_moon")).is_false()
	_after_the_circle()
	assert_bool(Quests.notify("talk:hale")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	# (the zones of the test build stay in the table here, so the lead is the one a build with the circle shows)
	assert_str(Quests.tracked_text()).contains("The story goes on when the wolf moon rises")
	# no bell to ring in the square, though the bell hangs, and the first night stays the won one-off it was
	_into_town()
	assert_object(_rope()).is_null()
	assert_dict(Raids.current()).is_equal(Raids.defs.first_night)
	assert_str(Raids.state()).is_equal("won")
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("won")

func test_a_test_builds_save_with_the_quest_under_way_is_shelved_where_the_raid_is_not_built() -> void:
	_after_the_circle()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 2}
	SaveGame.data.tracked = QUEST
	SaveGame.data.raid = {"id": "wolf_moon", "state": "lost", "postponed": 0, "wave": 3, "layout": {}, "repairs": true}
	SaveGame.set_flag("shard_lantern_dark")
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("active")                 # the test build keeps it
	TestBuild.forced = false
	Raids.reload()
	Quests.shelve_unbuilt()
	Raids._on_loaded()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(SaveGame.data.tracked)).is_equal("")
	assert_int(int(SaveGame.data.village.restored.bell_tower)).is_equal(1)   # what was paid is kept
	# and the lantern does not stay dark for a raid this build cannot play: its only raid is won
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.running()).is_false()
	# a record left under way for the raid this build does not know starts afresh on load, so the tracker,
	# the gear sellers and the camera do not wait on a night that cannot come
	for st: String in ["running", "pending", "announced", "postponed"]:
		SaveGame.data.raid = {"id": "wolf_moon", "state": st, "postponed": 0, "wave": 3, "layout": {}, "repairs": true}
		assert_int(SaveGame.save(PATH)).is_equal(OK)
		SaveGame.reset()
		assert_int(SaveGame.load_save(PATH)).is_equal(OK)
		assert_dict(SaveGame.data.raid).override_failure_message("a %s record of an unknown raid was kept" % st).is_equal(SaveGame.fresh().raid)
		assert_str(Raids.state()).is_equal("none")
		assert_str(Raids.tracker_text()).is_equal("")
		assert_bool(Raids.state() in Gear.RAID_BUSY).is_false()
	# one that is over is left as it is
	SaveGame.data.raid = {"id": "wolf_moon", "state": "lost", "postponed": 0, "wave": 3, "layout": {}, "repairs": true}
	Raids._on_loaded()
	assert_str(String(SaveGame.data.raid.id)).is_equal("wolf_moon")
	assert_str(Raids.tracker_text()).is_equal("")

# --- the data -----------------------------------------------------------------------------------
func test_it_is_the_first_nights_square_with_more_waves_from_the_three_regions() -> void:
	assert_array(Raids.defs.keys()).contains_exactly_in_any_order(["first_night", "wolf_moon", "diggers"])   # the diggers: test/test_diggers.gd
	var first: Dictionary = Raids.defs.first_night
	var moon: Dictionary = Raids.defs.wolf_moon
	assert_str(String(moon.title)).is_equal("The wolf moon")
	assert_str(String(moon.zone)).is_equal("crossroads")
	# the lane, the pads, the hurdles and the lantern with its stake are the first night's (`like`)
	for key: String in ["lane_points", "pads", "kinds", "prefill", "repairs", "batter", "march_speed", "notice"]:
		assert_that(moon[key]).override_failure_message("%s differs from the first night's" % key).is_equal(first[key])
	# the lantern too, but for its health: three great shards are in it now
	for key: String in first.lantern:
		if not key in ["hp", "hp_placeholder"]:
			assert_that(moon.lantern[key]).override_failure_message("the lantern's %s differs from the first night's" % key).is_equal(first.lantern[key])
	assert_int(int(first.lantern.hp)).is_equal(12)
	assert_int(int(moon.lantern.hp)).is_equal(24)
	assert_int(RaidLantern.lights(24, 24).size()).is_equal(12)        # twelve lights over its roof for the first night's six
	assert_array(Array(Raids.lane(moon))).is_equal(Array(Raids.lane(first)))
	assert_str(Raids.dark_flag(moon)).is_equal("shard_lantern_dark")
	# the other raid's own story is not taken: no announcement, no purse, no restore offered
	assert_bool(moon.has("attention_if") or moon.has("announce_if")).is_false()
	assert_bool(Raids.called(moon)).is_true()
	assert_bool(Raids.called(first)).is_false()
	assert_bool((moon.reward as Dictionary).has("offers")).is_false()
	assert_bool((GlintCache.balance().raids as Dictionary).has("wolf_moon")).is_false()
	assert_array(moon.reward.flags).is_equal(["camp_cleared:wolf_moon"])
	assert_array(moon.reward.notify).is_equal(["camp:wolf_moon"])
	# a clear step up: more waves, more creatures, the elite last; only roles the player has met
	var count := func(def: Dictionary) -> int:
		var n := 0
		for w: Dictionary in def.waves:
			n += (w.creatures as Array).size()
		return n
	assert_int((moon.waves as Array).size()).is_equal(5)
	assert_int((moon.waves as Array).size()).is_greater((first.waves as Array).size())
	assert_int(count.call(moon)).is_equal(16)
	assert_int(count.call(moon)).is_greater_equal(2 * count.call(first))
	var said := ""
	for w: Dictionary in moon.waves:
		for role: String in w.creatures:
			assert_bool(CreatureLook.LOOKS.has(role)).override_failure_message("no creature of the role %s" % role).is_true()
		assert_str(String(w.get("from", ""))).is_not_empty()
		said += String(w.from) + " "
	for region: String in ["woodland", "Frostline", "Brackens"]:
		assert_str(said).contains(region)
	for w in 5:                                                        # one elite, in the last wave, as the first night ended
		assert_array((moon.waves[w].creatures as Array).filter(func(r: String) -> bool: return r == "elite")).has_size(1 if w == 4 else 0)
	# it walks second in its line, between two boarlets: the place the driver's pilot draws a raider off from (the data's why_elite_second)
	assert_array(moon.waves[4].creatures).is_equal(["rusher", "elite", "rusher"])
	# every word the player reads: no em dash
	for text: String in [String(moon.win), String(moon.again), String(moon.signal.card), String(moon.signal.text), said]:
		assert_str(text).not_contains("\u2014")
	# the quest's step waits for exactly what the raid's win gives
	var siege: Dictionary = Quests.defs[QUEST].steps[2]
	assert_str(String(siege.on)).is_equal("camp:wolf_moon")
	assert_array(siege.done_if.flags).is_equal(moon.reward.flags)
	assert_array(Quests.defs[QUEST].start["if"].flags).is_equal(["raid_built:wolf_moon"])
	assert_str(String(moon.call.on)).is_equal(String(Quests.defs[QUEST].steps[1].on))

func test_it_waits_behind_the_first_night_and_is_never_announced() -> void:
	# before the first night is won the record and the walk into town are the first night's
	for q: String in SLICE:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	SaveGame.set_flag("shard_home:woodland")
	assert_dict(Raids.current()).is_equal(Raids.defs.first_night)
	assert_bool(Raids.arrive("crossroads", "woodland")).is_true()
	assert_str(String(Raids.rec().id)).is_equal("first_night")
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	assert_str(Raids.state()).is_equal("announced")
	# won, the wolf moon is the current raid, not begun: no screen on any walk in, whatever the quest's state
	_after_the_circle()
	assert_dict(Raids.current()).is_equal(Raids.defs.wolf_moon)
	assert_str(Raids.state()).is_equal("none")
	assert_str(String(Raids.rec().id)).is_equal("first_night")         # the record is rewritten only by the bell
	assert_bool(Raids.won("first_night")).is_true()
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.arrive("crossroads", "")).is_false()
	assert_str(Raids.state()).is_equal("none")
	assert_bool(SaveGame.has_flag("wolf_moon_announced")).is_false()
	assert_bool(Raids.ring()).is_false()                               # no anvil, no screen
	assert_bool(Raids.postpone()).is_false()
	assert_str(Raids.tracker_text()).is_equal("")

# --- the bell -----------------------------------------------------------------------------------
func test_the_bell_is_set_out_by_the_library_door_once_it_hangs() -> void:
	_after_the_circle(false)
	_into_town()
	assert_object(_rope()).is_null()                                   # the cupola is empty: its restore mark stands there
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(_step()).is_equal("bell")
	Dialogue.talk("bell_tower")                                        # no bell to ring yet
	assert_str(_step()).is_equal("bell")
	assert_bool(Raids.running()).is_false()
	SaveGame.data.glint = 50
	assert_bool(Village.restore("bell_tower")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(0)
	assert_str(_step()).is_equal("ring")
	await get_tree().process_frame
	var rope := _rope()
	assert_object(rope).is_not_null()
	assert_str(rope.speaker_id).is_equal("bell_tower")
	assert_str(rope.verb).is_equal("Ring")
	assert_vector(rope.position).is_equal(Vector2(248, 214) * 3.0)
	# a player standing at the library's door (the plan's door spot) is inside its reach, and the notice board
	# beside the door is further from that spot than the bell is, so the nearer prompt there is the bell's
	var door := Vector2(248, 200) * 3.0
	assert_float(door.distance_to(rope.position)).is_less(rope.reach())
	var board := Zones.current.get_node_or_null("Actors/NoticeBoard") as Node2D
	assert_object(board).is_not_null()
	assert_float(door.distance_to(rope.global_position)).is_less(door.distance_to(board.global_position))
	assert_bool(rope.wants_talk()).is_true()                           # the "!" while the quest waits on it
	assert_bool(Raids.running()).is_false()                            # hanging the bell rings nothing
	# its spot is the restore mark's, which is gone once the bell hangs
	var mark := Zones.current.get_node("Actors/If_bell_tower_site") as Conditional
	assert_bool(mark.is_visible_in_tree()).is_false()
	assert_vector((Zones.current.get_node("Actors/If_bell_tower_site/BellTowerSite") as Node2D).position).is_equal(rope.position)

func test_ringing_the_bell_with_the_quest_ready_begins_the_night() -> void:
	_after_the_circle()
	var night := _into_town()
	# before Hale has asked the bell hangs and has no prompt: ringing would do nothing
	assert_object(_rope()).is_null()
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	assert_bool(Raids.running()).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(Quests.tracked_text()).contains("Hale wants a word on the square")   # the lead, with the siege built
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(_step()).is_equal("ring")                               # the bell paid in the slice counts
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("Ring when you're ready")
	await get_tree().process_frame
	assert_object(_rope()).is_not_null()                               # asked: now the prompt stands
	assert_bool(_rope().wants_talk()).is_true()
	assert_int(_defences()).is_equal(0)
	assert_object(night.dusk).is_null()
	assert_str(" ".join(Dialogue.lines_for("bell_tower"))).contains("You ring the bell")
	var glint := int(SaveGame.data.glint)
	_rope().interact()
	assert_str(_step()).is_equal("siege")
	assert_str(Raids.state()).is_equal("running")
	assert_str(String(Raids.rec().id)).is_equal("wolf_moon")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	# no screen was asked for; the hurdles stand on both pads, the lantern has its health, the night its colour
	assert_bool(SaveGame.has_flag("wolf_moon_announced")).is_false()
	assert_int(night.barricades.size()).is_equal(2)
	assert_int(_defences()).is_equal(2)                                # Hale's hurdles, on both pads
	assert_object(get_tree().get_first_node_in_group("raid_lantern")).is_same(night.lantern)
	assert_int(night.lantern.hp).is_equal(24)
	assert_object(night.dusk).is_not_null()
	assert_str(Raids.tracker_text()).contains("The wolf moon: Hold the shard lantern (the shardstruck are coming)")
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("Here they come, down the halt road")
	# while it runs there is no prompt, and the event itself begins nothing new
	await get_tree().process_frame
	assert_object(_rope()).is_null()
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("")          # and the town speaks of nothing else
	assert_int(night.barricades.size()).is_equal(2)
	# wave 1 gives the walk from the library door its time: not at once, though the bell is in the square
	night._physics_process(1.0)
	assert_int(night.creatures().size()).is_equal(0)
	assert_bool(night.first_wave_due(3.9, Vector2(248, 214) * 3.0)).is_false()
	assert_bool(night.first_wave_due(4.0, Vector2(248, 214) * 3.0)).is_true()

func test_five_waves_are_freed_and_the_quest_ends_with_its_own_rewards() -> void:
	var night := _ready_to_ring()
	var hud := _hud()
	Dialogue.talk("bell_tower")
	assert_array(hud.cards).is_equal([["The wolf moon", "The bell rings out over the square", "The moor has heard it. Hold the shard lantern."]])
	var glint := int(SaveGame.data.glint)
	var counts := []
	for w in 5:
		var wave := _next_wave(night)
		counts.append(wave.size())
		assert_int(int(Raids.rec().wave)).is_equal(w)
		assert_str(Raids.tracker_text()).contains("wave %d of 5" % (w + 1))
		for c: RaidCreature in wave:
			assert_float(night.progress(c.global_position)).is_less(night.barricades[0].lane_s)
		assert_str(Raids.state()).is_equal("running")
		if w == 2:
			night.lantern.batter(3)                                    # they reach its light, and it holds
		_free_all(night)
		await get_tree().process_frame
	assert_array(counts).is_equal([3, 3, 4, 3, 3])
	assert_bool(SaveGame.has_flag("camp_cleared:wolf_moon")).is_false()
	# every wave's card says the road they do come down
	var wave_cards := hud.cards.slice(1)
	assert_int(wave_cards.size()).is_equal(5)
	for w in 5:
		assert_str(String(wave_cards[w][1])).starts_with("Wave %d of 5, " % (w + 1))
		if w < 4:
			assert_str(String(wave_cards[w][1])).contains("down the halt road")
	night._physics_process(0.1)
	assert_str(Raids.state()).is_equal("won")
	assert_bool(night.is_over()).is_true()
	assert_bool(Raids.won("wolf_moon")).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:wolf_moon")).is_true()
	assert_str(_step()).is_equal("hale")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)               # no purse, and the creatures pay nothing
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_bool(Village.sites.has("bell_tower")).is_true()             # the first night's offer is not undone
	assert_object(night.dusk).is_null()                                # day again
	assert_object(night.lantern).is_null()
	assert_int(night.barricades.size()).is_equal(0)
	# the card of the night held, as shown: true of a night in which the lantern was struck too
	assert_array(hud.cards[hud.cards.size() - 1]).is_equal(["The wolf moon", "The shard lantern held", "The lantern held through the wolf moon. Find Hale on the square."])
	assert_str(String(hud.cards[hud.cards.size() - 1][2])).not_contains("Not one")
	await get_tree().process_frame
	assert_object(_rope()).is_null()                                   # held: nothing to ring for
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")      # and the sellers sell again
	assert_bool(Raids.state() in Gear.RAID_BUSY).is_false()
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("the lantern is still burning")   # true on every win, a battered lantern too
	# Hale ends it: the quest's 60 Glint and its flag, and nothing else
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(glint + 60)
	assert_bool(SaveGame.has_flag("wolf_moon_held")).is_true()
	# the lead where the landslip is not built (its zone taken out of the table for this, and put back):
	# where the story stands, sending the player to nobody
	var slip: Variant = Zones.table.get("millrace_slip")
	Zones.table.erase("millrace_slip")
	assert_bool(Quests.has_flag("zone_built:millrace_slip")).is_false()
	assert_str(Quests.tracked_text()).contains("The square held through the wolf moon. Valley Halt and the Millrace cutting are still down")
	assert_str(Quests.tracked_text()).not_contains("Moss")
	if slip != null:
		Zones.table["millrace_slip"] = slip
	# it does not come again, on this visit and the next, through a save and a load: no prompt, and the
	# event begins nothing
	assert_object(_rope()).is_null()
	assert_str(Gear.line_on_offer("hale")).is_equal("bow")
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("won")
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	assert_str(Raids.state()).is_equal("won")
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	assert_int(int(SaveGame.data.glint)).is_equal(glint + 60)

# --- a loss -------------------------------------------------------------------------------------
func test_a_lost_night_follows_the_first_nights_rule_and_the_bell_calls_it_again() -> void:
	SaveGame.data.settings.reduced_motion = true
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	assert_int(_next_wave(night).size()).is_equal(3)
	var glint := int(SaveGame.data.glint)
	var first_camp := night.camp
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(night.is_over()).is_true()
	assert_int(night.creatures().size()).is_equal(0)                   # they go back down the road
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()     # the stake, as the first night's
	assert_bool(bool(Raids.rec().repairs)).is_true()
	assert_int(night.repairs.size()).is_equal(2)
	assert_object(night.dimmed).is_not_null()
	assert_object(night.dusk).is_null()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)               # nothing else is taken
	assert_str(_step()).is_equal("siege")
	assert_bool(SaveGame.has_flag("camp_cleared:wolf_moon")).is_false()
	# the cards say how it comes back: by the bell, not by a walk into town
	for how: String in ["lantern", "down"]:
		for was_dark: bool in [false, true]:
			var card := night.told_loss(how, was_dark)
			assert_str(card[1]).contains("ring the bell to call them again.")
			assert_str(card[1]).not_contains("walk into town")
			assert_str(card[1]).not_contains("\u2014")
	assert_str(RaidNight.loss_card("lantern", false)[1]).contains("walk into town")   # the first night's is as it was
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("ring the bell again")
	assert_str(" ".join(Dialogue.lines_for("bell_tower"))).contains("You ring the bell again")
	# a walk out and in offers nothing; the lantern stays dark and the repairs stay
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	await get_tree().process_frame
	assert_str(Raids.state()).is_equal("lost")
	night = _night()
	assert_int(night.repairs.size()).is_equal(2)
	assert_object(night.dimmed).is_not_null()
	assert_object(_rope()).is_not_null()
	assert_bool(is_instance_valid(first_camp)).is_false()
	# the bell again: a new night from wave 1, the lantern dark through it
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	assert_int(int(Raids.rec().wave)).is_equal(0)
	assert_int(night.barricades.size()).is_equal(2)
	assert_bool(night.lantern.dark).is_true()
	# lost a second time, and rung again in the same visit: no reload between, and still a whole new night
	_next_wave(night)
	var second_camp := night.camp
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(Raids.lost_while_dark).is_true()
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	assert_bool(night.is_over()).is_false()
	assert_object(night.camp).is_not_same(second_camp)
	assert_bool(second_camp.is_queued_for_deletion()).is_true()
	assert_int(night.barricades.size()).is_equal(2)
	assert_int(night.lantern.hp).is_equal(night.lantern.max_hp)
	assert_int(night.creatures().size()).is_equal(0)
	await get_tree().process_frame
	assert_object(Zones.current.get_node_or_null("Actors/RaidCamp")).is_same(night.camp)
	# held: the lantern is lit again and the square mended, at once
	var counts: Array = await _hold(night)
	assert_array(counts).is_equal([3, 3, 4, 3, 3])
	assert_str(Raids.state()).is_equal("won")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_bool(bool(Raids.rec().repairs)).is_false()
	assert_str(_step()).is_equal("hale")
	await get_tree().process_frame
	assert_object(night.dimmed).is_null()
	assert_int(get_tree().get_nodes_in_group("raid_repair").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()).is_equal(0)

func test_going_down_walking_out_or_quitting_mid_night_waits_for_the_bell() -> void:
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("")
	# walking out: the night is over and not begun (never `pending`: nothing but the bell would move it on),
	# the sellers sell again, and the walk back in shows no screen and begins nothing
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_str(Raids.state()).is_equal("none")
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")
	assert_str(Gear.line_on_offer("hale")).is_equal("bow")
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	assert_str(Raids.state()).is_equal("none")
	assert_bool(SaveGame.has_flag("wolf_moon_announced")).is_false()
	night = _night()
	assert_int(night.creatures().size()).is_equal(0)
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()    # walking out is not a loss
	assert_object(_rope()).is_not_null()
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	# a quit mid-night: the save holds the record running; loaded, the game starts in town and the night
	# waits for the bell from wave 1
	Raids.wave_started(3)
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	assert_str(String(SaveGame.data.raid.state)).is_equal("running")
	Zones.current.queue_free()
	Zones.current = null                                               # a new run: no zone before this one
	assert_bool(Zones.go_to("crossroads", "start")).is_true()
	assert_str(Raids.state()).is_equal("none")
	assert_int(int(Raids.rec().wave)).is_equal(0)
	assert_str(_step()).is_equal("siege")
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")
	night = _night()
	assert_int(night.creatures().size()).is_equal(0)
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	# going down: the night is lost by the first night's rule (no Glint cache), and getting up offers the bell
	var glint := int(SaveGame.data.glint)
	Raids.player_downed()
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(Raids.downed_in_a_night()).is_true()
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	assert_bool(Zones.go_to("crossroads", "start")).is_true()
	assert_str(Raids.state()).is_equal("lost")
	assert_str(Raids.loss_untold).is_equal("")                         # told on getting up
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")      # a lost night does not shut the shops
	night = _night()
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	assert_bool(night.lantern.dark).is_true()
	# walking out of a night begun again after a loss: lost still (the lantern dark, the repairs up), not none
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()
	assert_bool(bool(Raids.rec().repairs)).is_true()
	assert_str(Gear.line_on_offer("hut_warden")).is_equal("coat")

## "Shard dims until held": a load never lights a lantern a lost wolf moon put out, whatever the record's
## state when the game was saved (a night begun again and still running, or a record written `pending` by
## an earlier build), though the first night, whose flag it shares, is won.
func test_a_load_never_lights_the_lantern_a_lost_wolf_moon_put_out() -> void:
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	Dialogue.talk("bell_tower")                                        # rung again: running, the lantern dark
	assert_str(Raids.state()).is_equal("running")
	for st: String in ["running", "pending", "lost"]:
		SaveGame.data.raid.state = st
		SaveGame.set_flag("shard_lantern_dark")
		SaveGame.data.raid.repairs = true
		assert_int(SaveGame.save(PATH)).is_equal(OK)
		SaveGame.reset()
		assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
		assert_int(SaveGame.load_save(PATH)).is_equal(OK)
		assert_str(String(SaveGame.data.raid.state)).is_equal(st)
		assert_bool(SaveGame.has_flag("shard_lantern_dark")).override_failure_message("a load with the record %s lit the lantern" % st).is_true()
		assert_bool(Raids.lantern_dark()).is_true()
		assert_bool(bool(Raids.rec().repairs)).is_true()
	# the game starts in town on the `running` save: cut short, it is lost, dark, with the repairs
	SaveGame.data.raid.state = "running"
	assert_bool(Raids.arrive("crossroads", "")).is_false()
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()
	# only a night held lights it; a save and a load after that keep it lit
	assert_bool(Zones.go_to("crossroads", "start")).is_true()
	night = _night()
	Dialogue.talk("bell_tower")
	await _hold(night)
	assert_str(Raids.state()).is_equal("won")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()

func test_a_lost_wolf_moon_round_trips_through_the_save_dark() -> void:
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	night.lantern.batter(night.lantern.max_hp)
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	assert_str(String(Raids.rec().id)).is_equal("wolf_moon")
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(Raids.won("first_night")).is_true()
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()     # the first night being won does not light it
	assert_bool(bool(Raids.rec().repairs)).is_true()
	assert_str(_step()).is_equal("siege")
	assert_str(Raids.tracker_text()).is_empty()
	assert_str(Quests.tracked_text()).contains("Ring the library bell again")

# --- the night's colour ---------------------------------------------------------------------------
func test_the_nights_colour_comes_and_goes_and_at_once_under_reduced_motion() -> void:
	var night := _ready_to_ring()
	assert_int(Zones.current.find_children("*", "CanvasModulate", true, false).size()).is_equal(0)
	Dialogue.talk("bell_tower")
	var dusk := night.dusk
	assert_object(dusk).is_not_null()
	assert_that(dusk.color).is_equal(Color.WHITE)                      # it fades in from day
	assert_float(RaidNight.DUSK).is_less_equal(1.0)                    # finite and short
	var to := Color(String(night.def.night))
	assert_float(to.get_luminance()).is_between(0.45, 0.8)             # dim, never black: every tell still reads
	await get_tree().create_timer(RaidNight.DUSK + 0.2).timeout
	assert_bool(dusk.color.is_equal_approx(to)).is_true()
	night.lantern.batter(night.lantern.max_hp)
	assert_object(night.dusk).is_null()
	await get_tree().create_timer(RaidNight.DUSK + 0.2).timeout
	assert_bool(is_instance_valid(dusk)).is_false()                    # gone with the night
	# under reduced motion: set at once, gone at once
	SaveGame.data.settings.reduced_motion = true
	Dialogue.talk("bell_tower")
	assert_object(night.dusk).is_not_null()
	assert_that(night.dusk.color).is_equal(to)
	dusk = night.dusk
	night.lantern.batter(night.lantern.max_hp)
	assert_bool(dusk.is_queued_for_deletion()).is_true()
	# the first night has no such colour
	assert_bool(Raids.defs.first_night.has("night")).is_false()
