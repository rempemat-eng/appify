extends GdUnitTestSuite
## The diggers (docs/vision/regions/diggers.md; data/test_raids/diggers.json, core/raids.gd, world/raid_night.gd,
## world/raid_dig.gd): act 2's story siege, a raid of the test build only. No shipped build reads it or starts
## its quest; in the test build it waits behind the wolf moon and its own quest, which Hale starts once The
## fenced seam is done, and the bell by the library door is set out in the same visit; ringing it begins the
## night; six waves come down the halt road, and in two of them a pair of diggers comes up mid-lane behind the
## hurdles after the Rime Wyrm's line of cracks; the win sets camp_cleared:diggers and moves the quest to Hale,
## whose talk ends it with the quest's own rewards; a loss follows the first night's rule. The scene tests step
## the night by hand (no physics frames, no input): they hold the rules, not the feel.

const PATH := "user://test_diggers_save.json"
const SLICE := ["woodland_stones", "road_to_crossroads", "cold_forge", "under_the_stones", "home_again"]
const QUEST := "a2_the_diggers"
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

## The save as The fenced seam leaves it (routes/deep_seam.txt): every quest before this one done, the first
## night and the wolf moon won, the bell hung, four great shards home. The record is still the first night's,
## won, as the routes' saves have it.
func _after_the_seam() -> void:
	for q: String in Quests.defs:
		if q != QUEST and q != "a2_the_narrows_signal":                 # never offered, as the route's save has it
			SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	for f: String in ["shard_home:woodland", "shard_home:frostline", "shard_home:brackens", "shard_home:cogsworth",
			"hale_walked_home", "visited:crossroads", "visited:woodland", "first_night_announced", "first_night_won",
			"camp_cleared:wolf_moon", "wolf_moon_held", "foreman_engine_freed"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored = {"forge": 1, "fern_cottage": 1, "bell_tower": 1}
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

## In town with the quest at its step `ring`: Hale has asked.
func _ready_to_ring() -> RaidNight:
	_after_the_seam()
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

## Steps the night until its next wave has wholly come, the diggers that come up mid-lane too.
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

## Steps the night by `secs` in quarter seconds (exact in binary, so the tell's edges land on a step).
func _run(night: RaidNight, secs: float) -> void:
	for i in roundi(secs / 0.25):
		night._physics_process(0.25)

func _count(def: Dictionary, key: String) -> int:
	var n := 0
	for w: Dictionary in def.waves:
		n += (w.get(key, []) as Array).size()
	return n

# --- which builds have it -----------------------------------------------------------------------
func test_a_shipped_build_has_no_diggers_and_cannot_start_their_quest() -> void:
	TestBuild.forced = false
	Raids.reload()
	assert_bool(Raids.has_raid("diggers")).is_false()
	assert_bool(Quests.has_flag("raid_built:diggers")).is_false()
	# its file is the test build's own: nothing in data/raids/, which every build reads
	assert_bool(FileAccess.file_exists(Raids.DIR.path_join("diggers.json"))).is_false()
	assert_bool(TestBuild.raids().has("diggers")).is_true()
	assert_bool(String(TestBuild.raids().diggers).begins_with(Raids.DIR + "/")).is_false()
	_after_the_seam()
	assert_bool(Quests.notify("talk:hale")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	_into_town()
	assert_object(_rope()).is_null()
	assert_str(Raids.state()).is_equal("won")
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("won")

func test_a_test_builds_save_with_the_quest_under_way_is_shelved_where_the_raid_is_not_built() -> void:
	_after_the_seam()
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 1}
	SaveGame.data.tracked = QUEST
	SaveGame.data.raid = {"id": "diggers", "state": "lost", "postponed": 0, "wave": 3, "layout": {}, "repairs": true}
	SaveGame.set_flag("shard_lantern_dark")
	Quests.shelve_unbuilt()
	assert_str(Quests.state(QUEST)).is_equal("active")                 # the test build keeps it
	TestBuild.forced = false
	Raids.reload()
	Quests.shelve_unbuilt()
	Raids._on_loaded()
	assert_str(Quests.state(QUEST)).is_equal("none")
	assert_str(String(SaveGame.data.tracked)).is_equal("")
	# the lantern does not stay dark for a raid this build cannot play
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.running()).is_false()

# --- the data -----------------------------------------------------------------------------------
func test_it_is_the_wolf_moon_a_step_up_with_two_pairs_that_dig() -> void:
	assert_bool(Raids.has_raid("diggers")).is_true()
	assert_bool(Quests.has_flag("raid_built:diggers")).is_true()
	var first: Dictionary = Raids.defs.first_night
	var moon: Dictionary = Raids.defs.wolf_moon
	var dig: Dictionary = Raids.defs.diggers
	assert_str(String(dig.title)).is_equal("The diggers")
	assert_str(String(dig.zone)).is_equal("crossroads")
	assert_str(String(dig.like)).is_equal("first_night")
	assert_str(String(dig.after)).is_equal("wolf_moon")
	# the lane, the pads, Hale's hurdles and the lantern with its stake are the first night's (`like`)
	for key: String in ["lane_points", "pads", "kinds", "prefill", "repairs", "batter", "march_speed", "notice"]:
		assert_that(dig[key]).override_failure_message("%s differs from the first night's" % key).is_equal(first[key])
	for key: String in first.lantern:
		if not key in ["hp", "hp_placeholder"]:
			assert_that(dig.lantern[key]).override_failure_message("the lantern's %s differs from the first night's" % key).is_equal(first.lantern[key])
	# four great shards: 40 health, twenty lights (32 at first, eased 10 Dec), more than the wolf moon's 24
	assert_int(int(dig.lantern.hp)).is_equal(40)
	assert_int(int(dig.lantern.hp)).is_greater(int(moon.lantern.hp))
	assert_int(RaidLantern.lights(40, 40).size()).is_equal(20)
	assert_str(Raids.dark_flag(dig)).is_equal("shard_lantern_dark")
	# called at the wolf moon's bell; no announcement, no purse, no restore offered
	assert_bool(Raids.called(dig)).is_true()
	assert_bool(dig.has("attention_if") or dig.has("announce_if")).is_false()
	assert_that(dig.call.at).is_equal(moon.call.at)
	assert_str(String(dig.call.speaker)).is_equal("bell_tower")
	assert_bool((dig.reward as Dictionary).has("offers")).is_false()
	assert_bool((GlintCache.balance().raids as Dictionary).has("diggers")).is_false()
	assert_array(dig.reward.flags).is_equal(["camp_cleared:diggers"])
	assert_array(dig.reward.notify).is_equal(["camp:diggers"])
	# 15 in six waves, 4 of them coming up mid-lane; only the four roles, every card the Company's diggers
	assert_int((dig.waves as Array).size()).is_equal(6)
	assert_int(_count(dig, "creatures")).is_equal(11)
	assert_int(_count(dig, "surfaces")).is_equal(4)
	assert_int(_count(dig, "creatures") + _count(dig, "surfaces")).is_equal(15)                           # eased from 24, then 16 (9 and 10 Dec)
	assert_int(_count(dig, "creatures") + _count(dig, "surfaces")).is_less(_count(moon, "creatures"))
	var said := ""
	for w: Dictionary in dig.waves:
		for role: String in (w.creatures as Array) + (w.get("surfaces", []) as Array):
			assert_bool(role in ["rusher", "shooter", "shield", "elite"]).override_failure_message("not one of the four roles: %s" % role).is_true()
			assert_bool(CreatureLook.LOOKS.has(role)).is_true()
		var roles: Array = w.creatures
		assert_bool(roles.has("shield") and roles.has("shooter")).override_failure_message("a shield bearer and a shooter together").is_false()
		assert_str(String(w.get("from", ""))).is_not_empty()
		said += String(w.from) + " "
	for w in 5:
		assert_str(String(dig.waves[w].from)).contains("diggers")
	# one elite, last in the last wave, second in its line (the wolf moon's why_elite_second)
	for w in 6:
		assert_array((dig.waves[w].creatures as Array).filter(func(r: String) -> bool: return r == "elite")).has_size(1 if w == 5 else 0)
	assert_array(dig.waves[5].creatures).is_equal(["rusher", "elite"])
	# exactly two waves bring a pair up mid-lane, never the first or the last
	var pairs := []
	for w in 6:
		if (dig.waves[w] as Dictionary).has("surfaces"):
			assert_int((dig.waves[w].surfaces as Array).size()).is_equal(2)
			pairs.append(w)
	assert_array(pairs).is_equal([1, 4])
	# the first night and the wolf moon have no such thing
	for other: Dictionary in [first, moon]:
		assert_bool(other.has("surfacing")).is_false()
		assert_int(_count(other, "surfaces")).is_equal(0)
	# the tell is the Rime Wyrm's, phase 1: its line runs as long as the Wyrm is under, its ring as long as its tell
	var s: Dictionary = dig.surfacing
	assert_float(float(s.run)).is_equal(RimeWyrm.UNDER[0])
	assert_float(float(s.tell)).is_equal(RimeWyrm.TELL[0])
	# every word the player reads: no em dash
	for text: String in [String(dig.win), String(dig.again), String(dig.signal.card), String(dig.signal.text), said]:
		assert_str(text).not_contains("—")
	# the quest's steps wait for exactly what the bell and the win give
	var q: Dictionary = Quests.defs[QUEST]
	assert_array(q.start["if"].flags).is_equal(["raid_built:diggers"])
	assert_array(q.start["if"].done).is_equal(["a2_the_fenced_seam"])
	assert_str(String(q.start.on)).is_equal("talk:hale")
	assert_str(String(dig.call.on)).is_equal(String(q.steps[0].on))
	assert_str(String(q.steps[1].on)).is_equal("camp:diggers")
	assert_array(q.steps[1].done_if.flags).is_equal(dig.reward.flags)
	assert_str(String(q.steps[2].on)).is_equal("talk:hale")
	assert_int(int(q.rewards.glint)).is_equal(60)
	assert_array(q.rewards.flags).is_equal(["diggers_held"])

func test_the_spot_they_come_up_at_is_mid_lane_behind_both_hurdles() -> void:
	var night := _ready_to_ring()
	var dig := RaidDig.make(night, night.def.surfacing, ["rusher", "rusher"])
	auto_free(dig)
	var pads := Raids.pads(night.def)
	assert_int(pads.size()).is_equal(2)
	for pad: Dictionary in pads:
		assert_float(dig.at_s).is_greater(night.progress((pad.at as Vector2) * 3.0) + RaidNight.STOP)   # behind both hurdles
		assert_float(dig.from_s).is_less(night.progress((pad.at as Vector2) * 3.0))                     # the line starts short of them
	assert_float(dig.at_s).is_less(night.length() - 60.0)                                       # short of the lantern
	assert_float(night.lantern_distance(dig.spot())).is_greater(night.lantern_reach() * 4.0)
	assert_float(night.point_at(dig.at_s).distance_to(Vector2(284, 332) * 3.0)).is_less(6.0)    # on the lane
	# out of a raider's notice of the first night's station by the street's mouth (routes' `defend 640 930`)
	assert_float(dig.spot().distance_to(Vector2(640, 930))).is_greater(night.notice())
	# both come up on open setts: no wall within a creature's body (r 12) of either place
	await get_tree().physics_frame
	var space := Zones.current.get_world_2d().direct_space_state
	var body := CircleShape2D.new()
	body.radius = 12.0
	for at: Vector2 in dig.places():
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = body
		q.transform = Transform2D(0.0, Zones.current.to_global(at))
		q.collision_mask = 1
		assert_array(space.intersect_shape(q)).override_failure_message("something solid where a digger comes up, at %s" % at).is_empty()
	assert_int(dig.places().size()).is_equal(2)
	for at: Vector2 in dig.places():                                    # both behind the hurdles, out of the station's notice
		assert_float(night.progress(at)).is_greater(night.progress((pads[1].at as Vector2) * 3.0) + RaidNight.STOP)
		assert_float(at.distance_to(Vector2(640, 930))).is_greater(night.notice())
	assert_float(dig.places()[0].distance_to(dig.places()[1])).is_equal_approx(float(night.def.surfacing.spread), 0.01)

# --- the order ----------------------------------------------------------------------------------
func test_it_waits_behind_the_wolf_moon_and_its_own_quest() -> void:
	# with the wolf moon won and The fenced seam done, the record is the first night's, won, until Hale asks
	_after_the_seam()
	assert_str(String(Raids.current().id)).is_not_equal("diggers")
	assert_str(Raids.state()).is_equal("won")
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	# a fixture that marks every quest done, this one too, never finds the night waiting
	SaveGame.data.quests[QUEST] = {"state": "done", "step": 3}
	assert_str(String(Raids.current().id)).is_not_equal("diggers")
	assert_str(Raids.state()).is_equal("won")
	SaveGame.data.quests.erase(QUEST)
	# before The fenced seam is done Hale offers nothing
	SaveGame.data.quests["a2_the_fenced_seam"] = {"state": "active", "step": 6}
	assert_bool(Quests.notify("talk:hale")).is_false()
	assert_str(Quests.state(QUEST)).is_equal("none")
	SaveGame.data.quests["a2_the_fenced_seam"] = {"state": "done", "step": 7}
	# before the wolf moon is won the night is not the current one, its quest running or not
	SaveGame.set_flag("camp_cleared:wolf_moon", false)
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 0}
	assert_str(String(Raids.current().id)).is_equal("wolf_moon")
	SaveGame.set_flag("camp_cleared:wolf_moon")
	# asked: the current raid, not begun, never announced, no screen on any walk in
	assert_dict(Raids.current()).is_equal(Raids.defs.diggers)
	assert_str(Raids.state()).is_equal("none")
	assert_str(String(Raids.rec().id)).is_equal("first_night")         # the record is rewritten only by the bell
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.arrive("crossroads", "")).is_false()
	assert_bool(SaveGame.has_flag("diggers_announced")).is_false()
	assert_bool(Raids.ring()).is_false()
	assert_bool(Raids.postpone()).is_false()
	assert_str(Raids.tracker_text()).is_equal("")

# --- Hale and the bell --------------------------------------------------------------------------
func test_hale_asks_on_the_square_and_the_bell_is_set_out_in_the_same_visit() -> void:
	_after_the_seam()
	var night := _into_town()
	assert_str(String(night.def.id)).is_not_equal("diggers")
	assert_object(_rope()).is_null()                                   # nobody has asked: the bell rings nothing
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("Their diggers are out on the halt road")
	# the lead sends the player to her (the audit of #587, F1), not to a siege "not built yet"
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: Cogsworth's great shard is home in the lantern, half of it cut away by the Company and sent west. The tinkerer on Workshop Street has news of Clack. The Company's diggers are on the halt road, and Hale wants a word on the square")
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(_step()).is_equal("ring")
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("Ring when you're ready")
	# the night's node in the square plays the diggers from now on, and sets out the bell at once
	assert_str(String(night.def.id)).is_equal("diggers")
	await get_tree().process_frame
	assert_object(_rope()).is_not_null()
	assert_bool(_rope().wants_talk()).is_true()
	assert_str(_rope().verb).is_equal("Ring")
	assert_str(" ".join(Dialogue.lines_for("bell_tower"))).contains("You ring the bell")
	var glint := int(SaveGame.data.glint)
	_rope().interact()
	assert_str(_step()).is_equal("siege")
	assert_str(Raids.state()).is_equal("running")
	assert_str(String(Raids.rec().id)).is_equal("diggers")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)
	assert_bool(SaveGame.has_flag("diggers_announced")).is_false()
	assert_int(night.barricades.size()).is_equal(2)                    # Hale's hurdles, on both pads
	assert_int(night.lantern.hp).is_equal(40)
	assert_object(night.dusk).is_null()                                # no colour of its own: the square as it is
	assert_str(Raids.tracker_text()).contains("The diggers: Hold the shard lantern (the shardstruck are coming)")
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("watch the setts behind my hurdles")
	assert_str(" ".join(Dialogue.lines_for("hale"))).not_contains("Here they come")   # true with no night running too (N2)
	await get_tree().process_frame
	assert_object(_rope()).is_null()                                   # while it runs there is no prompt
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()
	assert_bool(night.first_wave_due(3.9, Vector2(248, 214) * 3.0)).is_false()
	assert_bool(night.first_wave_due(4.0, Vector2(248, 214) * 3.0)).is_true()

func test_six_waves_and_two_pairs_come_up_behind_the_hurdles_and_the_quest_ends_with_its_rewards() -> void:
	var night := _ready_to_ring()
	var hud := _hud()
	Dialogue.talk("bell_tower")
	assert_array(hud.cards).is_equal([["The diggers", "The bell rings out over the square", "The Company's diggers are on the halt road. Hold the shard lantern."]])
	var glint := int(SaveGame.data.glint)
	var behind: float = night.barricades[1].lane_s
	var counts := []
	for w in 6:
		var wave := _next_wave(night)
		counts.append(wave.size())
		assert_int(int(Raids.rec().wave)).is_equal(w)
		assert_str(Raids.tracker_text()).contains("wave %d of 6" % (w + 1))
		var dug := wave.filter(func(c: RaidCreature) -> bool: return night.progress(c.global_position) > behind)
		assert_int(dug.size()).override_failure_message("wave %d: %d came up behind the hurdles" % [w + 1, dug.size()]).is_equal(2 if w in [1, 4] else 0)
		for c: RaidCreature in dug:
			assert_str(c.role).is_equal("rusher")
			assert_float(night.lantern_distance(c.global_position)).is_greater(night.lantern_reach())
		if w == 2:
			night.lantern.batter(3)                                    # they reach its light, and it holds
		_free_all(night)
		await get_tree().process_frame
	assert_array(counts).is_equal([2, 4, 1, 2, 4, 2])
	var wave_cards := hud.cards.slice(1)
	assert_int(wave_cards.size()).is_equal(6)
	for w in 6:
		assert_str(String(wave_cards[w][1])).starts_with("Wave %d of 6, " % (w + 1))
	night._physics_process(0.1)
	assert_str(Raids.state()).is_equal("won")
	assert_bool(Raids.won("diggers")).is_true()
	assert_bool(SaveGame.has_flag("camp_cleared:diggers")).is_true()
	assert_str(_step()).is_equal("hale")
	assert_int(int(SaveGame.data.glint)).is_equal(glint)               # no purse, and the creatures pay nothing
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_object(night.lantern).is_null()
	assert_int(night.barricades.size()).is_equal(0)
	assert_array(night.digs).is_empty()
	assert_array(hud.cards[hud.cards.size() - 1]).is_equal(["The diggers", "The shard lantern held", "The lantern held. The Company's diggers have gone back down their holes. Find Hale on the square."])
	await get_tree().process_frame
	assert_object(_rope()).is_null()                                   # held: nothing to ring for
	assert_bool(Raids.state() in Gear.RAID_BUSY).is_false()
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("the lantern's still burning")
	# Hale ends it: the quest's 60 Glint and its flag, and nothing else
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(Quests.state(QUEST)).is_equal("done")
	assert_int(int(SaveGame.data.glint)).is_equal(glint + 60)
	assert_bool(SaveGame.has_flag("diggers_held")).is_true()
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("not one of them the Company's")
	assert_str(Quests.tracked_text()).is_equal("Cogsworth: The diggers are held, and the lantern burns with four lights. The tinkerer on Workshop Street has news of Clack")
	# it does not come again, through a save and a load
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("won")
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	assert_str(Raids.state()).is_equal("won")
	assert_dict(Raids.current()).is_equal(Raids.defs.diggers)
	assert_bool(Raids.arrive("crossroads", "woodland")).is_false()
	assert_bool(Raids.call_raid("talk:bell_tower")).is_false()

# --- the tell -----------------------------------------------------------------------------------
func test_the_line_of_cracks_runs_and_the_ring_fills_before_they_come_up() -> void:
	var night := _ready_to_ring()
	var player := get_tree().get_first_node_in_group("player") as Player
	Dialogue.talk("bell_tower")
	assert_int(_next_wave(night).size()).is_equal(2)
	assert_array(night.digs).is_empty()                                # wave 1 digs nothing
	_free_all(night)
	await get_tree().process_frame
	# step to wave 2's card
	for i in 40:
		night._physics_process(0.25)
		if int(Raids.rec().wave) == 1:
			break
	assert_int(int(Raids.rec().wave)).is_equal(1)
	assert_int(night.digs.size()).is_equal(1)
	var dig: RaidDig = night.digs[0]
	assert_object(dig.get_parent()).is_same(night.actors())
	assert_str(dig.state).is_equal("waiting")
	assert_bool(dig.telling()).is_false()
	# the player stands where they will come up: nothing is hurt there
	player.global_position = Zones.current.to_global(dig.spot())
	var hp := player.hp
	var s: Dictionary = night.def.surfacing
	# `after` seconds of nothing, then the line runs for `run`, then the ring fills for `tell`; then they come up
	_run(night, float(s.after) - 0.25)
	assert_bool(dig.telling()).is_false()
	_run(night, 0.25)
	assert_str(dig.state).is_equal("running")
	assert_float(dig.head_s(false)).is_less(dig.at_s)                  # it runs from short of the hurdles
	assert_float(dig.head_s(false)).is_greater_equal(dig.from_s)
	_run(night, 1.5)
	assert_str(dig.state).is_equal("running")
	_run(night, 0.5)
	assert_str(dig.state).is_equal("tell")
	assert_float(dig.head_s(false)).is_equal(dig.at_s)
	# held open: the two on the road freed, the wave still waits for the two under it
	_free_all(night)
	await get_tree().process_frame
	_run(night, 0.75)
	assert_str(dig.state).is_equal("tell")
	assert_int(night.creatures().size()).is_equal(0)
	assert_int(int(Raids.rec().wave)).is_equal(1)
	# after + run + tell after the card (8 s), they come up at the spot, behind the hurdles
	assert_float(dig.due()).is_equal_approx(float(s.after) + 3.0, 0.001)
	assert_float(dig.due() - dig.after).is_greater_equal(RimeWyrm.UNDER[0] + RimeWyrm.TELL[0] - 0.001)   # the whole of the Wyrm's tell
	_run(night, 0.5)
	var up := night.creatures()
	assert_int(up.size()).is_equal(2)
	assert_array(night.digs).is_empty()
	for c: RaidCreature in up:
		assert_float(night.progress(c.global_position)).is_greater(night.barricades[1].lane_s)
		assert_float(c.global_position.distance_to(Zones.current.to_global(dig.spot()))).is_less_equal(float(s.spread) + 0.5)
	assert_int(player.hp).is_equal(hp)
	assert_int(int(Raids.rec().wave)).is_equal(1)                      # the wave is not over until they are freed
	_free_all(night)
	await get_tree().process_frame
	_run(night, float(night.def.wave_gap) + 0.25)
	assert_int(int(Raids.rec().wave)).is_equal(2)

func test_the_marks_are_finite_and_still_under_reduced_motion() -> void:
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	_free_all(night)
	await get_tree().process_frame
	_run(night, float(night.def.wave_gap) + float(night.def.surfacing.after) + 0.25)
	var dig: RaidDig = night.digs[0]
	assert_str(dig.state).is_equal("running")
	assert_float(dig.head_s(false)).is_less(dig.at_s)                  # it grows
	assert_float(dig.head_s(true)).is_equal(dig.at_s)                  # under reduced motion the line is whole at once
	assert_int(dig.kinks(dig.at_s).size()).is_greater(4)
	# with motion its marks fade after they come up, and go
	_run(night, 3.0)
	assert_bool(is_instance_valid(dig)).is_true()
	assert_str(dig.state).is_equal("up")
	await get_tree().create_timer(RaidDig.FADE + 0.2).timeout
	assert_bool(is_instance_valid(dig)).is_false()
	# under reduced motion they go at once (wave 5's pair)
	SaveGame.data.settings.reduced_motion = true
	for w in 3:
		_free_all(night)
		await get_tree().process_frame
		if w < 2:
			_next_wave(night)
	_run(night, float(night.def.wave_gap) + float(night.def.surfacing.after) + 2.0 + 0.25)
	assert_int(int(Raids.rec().wave)).is_equal(4)
	assert_int(night.digs.size()).is_equal(1)
	dig = night.digs[0]
	assert_str(dig.state).is_equal("tell")
	_run(night, 1.25)
	assert_str(dig.state).is_equal("up")
	assert_bool(dig.is_queued_for_deletion()).is_true()

func test_a_night_lost_mid_tell_brings_nothing_up_and_takes_the_marks_away() -> void:
	SaveGame.data.settings.reduced_motion = true
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	_free_all(night)
	await get_tree().process_frame
	_run(night, float(night.def.wave_gap) + float(night.def.surfacing.after) + 0.5)
	var dig: RaidDig = night.digs[0]
	assert_bool(dig.telling()).is_true()
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	assert_array(night.digs).is_empty()
	assert_bool(dig.is_queued_for_deletion()).is_true()
	night._physics_process(5.0)
	assert_int(night.creatures().size()).is_equal(0)

# --- a loss -------------------------------------------------------------------------------------
func test_a_lost_night_follows_the_first_nights_rule_and_the_bell_calls_it_again() -> void:
	SaveGame.data.settings.reduced_motion = true
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	assert_int(_next_wave(night).size()).is_equal(2)
	var glint := int(SaveGame.data.glint)
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_true()     # the stake, as the first night's
	assert_bool(bool(Raids.rec().repairs)).is_true()
	assert_int(night.repairs.size()).is_equal(2)
	assert_object(night.dimmed).is_not_null()
	assert_int(int(SaveGame.data.glint)).is_equal(glint)               # nothing else is taken
	assert_str(_step()).is_equal("siege")
	for how: String in ["lantern", "down"]:
		for was_dark: bool in [false, true]:
			assert_str(night.told_loss(how, was_dark)[1]).contains("ring the bell to call them again.")
	assert_str(" ".join(Dialogue.lines_for("hale"))).contains("ring the bell again")
	assert_str(" ".join(Dialogue.lines_for("bell_tower"))).contains("You ring the bell again")
	# a walk out and in offers nothing; the lantern stays dark, the bell calls it again from wave 1
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	await get_tree().process_frame
	assert_str(Raids.state()).is_equal("lost")
	night = _night()
	assert_str(String(night.def.id)).is_equal("diggers")
	assert_object(night.dimmed).is_not_null()
	assert_object(_rope()).is_not_null()
	assert_str(Raids.tracker_text()).is_empty()
	assert_str(Quests.tracked_text()).contains("Ring the library bell again")
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	assert_str(Raids.tracker_text()).contains("Hold the shard lantern")
	assert_int(int(Raids.rec().wave)).is_equal(0)
	assert_bool(night.lantern.dark).is_true()
	# held: the lantern is lit again and the square mended
	var counts: Array = await _hold(night)
	assert_array(counts).is_equal([2, 4, 1, 2, 4, 2])
	assert_str(Raids.state()).is_equal("won")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_bool(bool(Raids.rec().repairs)).is_false()
	assert_str(_step()).is_equal("hale")

func test_walking_out_or_quitting_mid_night_waits_for_the_bell() -> void:
	var night := _ready_to_ring()
	Dialogue.talk("bell_tower")
	_next_wave(night)
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_str(Raids.state()).is_equal("none")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()    # walking out is not a loss
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	night = _night()
	assert_int(night.creatures().size()).is_equal(0)
	assert_array(night.digs).is_empty()
	assert_object(_rope()).is_not_null()
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	Raids.wave_started(3)
	assert_int(SaveGame.save(PATH)).is_equal(OK)
	SaveGame.reset()
	assert_int(SaveGame.load_save(PATH)).is_equal(OK)
	Zones.current.queue_free()
	Zones.current = null
	assert_bool(Zones.go_to("crossroads", "start")).is_true()
	assert_str(Raids.state()).is_equal("none")
	assert_str(_step()).is_equal("siege")
	night = _night()
	assert_str(String(night.def.id)).is_equal("diggers")
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")

# --- the record real play leaves, and the cards of a night won ----------------------------------------
## The record as real play leaves it after the wolf moon: its own, won (call_raid rewrote it at the bell), not
## the first night's the routes' saves keep (the audit of #587, N4).
func test_from_the_wolf_moons_own_record_won_hale_asks_and_the_night_is_held() -> void:
	_after_the_seam()
	SaveGame.data.raid = {"id": "wolf_moon", "state": "won", "postponed": 0, "wave": 4, "layout": {}, "repairs": false}
	Raids._on_loaded()
	assert_str(Raids.state()).is_equal("won")
	assert_str(Quests.tracked_text()).contains("Hale wants a word on the square")
	var night := _into_town()
	assert_str(String(night.def.id)).is_equal("wolf_moon")
	assert_bool(Quests.notify("talk:hale")).is_true()
	assert_str(String(night.def.id)).is_equal("diggers")
	assert_str(Raids.state()).is_equal("none")
	await get_tree().process_frame
	assert_object(_rope()).is_not_null()
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	assert_str(String(Raids.rec().id)).is_equal("diggers")
	# lost mid-tell in wave 2, rung again in the same visit: one dig at a time, and it is held
	_next_wave(night)
	_free_all(night)
	await get_tree().process_frame
	_run(night, float(night.def.wave_gap) + float(night.def.surfacing.after) + 0.5)
	assert_int(night.digs.size()).is_equal(1)
	night.lantern.batter(night.lantern.max_hp)
	assert_str(Raids.state()).is_equal("lost")
	assert_array(night.digs).is_empty()
	await get_tree().process_frame
	Dialogue.talk("bell_tower")
	assert_str(Raids.state()).is_equal("running")
	var most := 0
	for w in 6:
		for i in 20:
			night._physics_process(1.0)
			most = maxi(most, night.digs.size())
		_free_all(night)
		await get_tree().process_frame
	night._physics_process(0.1)
	assert_int(most).is_equal(1)
	assert_str(Raids.state()).is_equal("won")
	assert_bool(SaveGame.has_flag("shard_lantern_dark")).is_false()
	assert_str(_step()).is_equal("hale")
	# the marks of both nights fade and go: nothing is left in the zone
	await get_tree().create_timer(RaidDig.FADE + 0.2).timeout
	assert_array(Zones.current.find_children("*", "RaidDig", true, false)).is_empty()

## In the test build a won night makes the next raid the current one as its reward flag is told: the card is
## still the night's own (the audit of #587, B1), and the square's node takes the next raid only after it.
func test_a_night_won_in_the_test_build_shows_its_own_card() -> void:
	# the first night: its title and the village's purse, though the wolf moon is current the moment it is won
	for q: String in SLICE:
		SaveGame.data.quests[q] = {"state": "done", "step": Quests.defs[q].steps.size()}
	for f: String in ["shard_home:woodland", "hale_walked_home", "visited:crossroads", "visited:woodland"]:
		SaveGame.set_flag(f)
	SaveGame.data.village.restored = {"forge": 1, "fern_cottage": 1}
	SaveGame.data.glint = 116
	var hud := _hud()
	var night := _into_town()
	assert_str(Raids.state()).is_equal("announced")
	assert_str(String(night.def.id)).is_equal("first_night")
	assert_bool(Raids.ring()).is_true()
	for w in 3:                                                         # its wave 1 may wait 25 s
		for i in 30:
			night._physics_process(1.0)
		_free_all(night)
		await get_tree().process_frame
	night._physics_process(0.1)
	assert_bool(Raids.won("first_night")).is_true()                      # (the state reads the wolf moon's now: "none")
	var purse := int(GlintCache.balance().raids.first_night)
	assert_array(hud.cards[hud.cards.size() - 1]).is_equal(["The first night", "The shard lantern held",
		"The village's purse: %d Glint. Hale has a word for you at her forge." % purse])
	assert_str(String(night.def.id)).is_equal("wolf_moon")                # after the card, the next raid
	# the wolf moon, won while the diggers' quest runs (so the diggers are current the moment it is won): its own card
	SaveGame.reset()
	_after_the_seam()
	SaveGame.set_flag("camp_cleared:wolf_moon", false)
	SaveGame.set_flag("wolf_moon_held", false)
	SaveGame.data.quests["a1_the_wolf_moon"] = {"state": "active", "step": 2}
	SaveGame.data.quests[QUEST] = {"state": "active", "step": 0}
	assert_bool(Zones.go_to("woodland", "crossroads")).is_true()
	assert_bool(Zones.go_to("crossroads", "woodland")).is_true()
	night = _night()
	assert_str(String(night.def.id)).is_equal("wolf_moon")
	assert_bool(Raids.call_raid("talk:bell_tower")).is_true()
	await _hold(night)
	assert_str(Raids.state()).is_not_equal("running")
	assert_bool(Raids.won("wolf_moon")).is_true()
	assert_array(hud.cards[hud.cards.size() - 1]).is_equal(["The wolf moon", "The shard lantern held", "The lantern held through the wolf moon. Find Hale on the square."])
	assert_str(String(night.def.id)).is_equal("diggers")

# --- the tracker after The fenced seam, in either order ------------------------------------------------
## With the Towpath and the diggers both in the build, the tracker names the next real step after The fenced seam
## in either order of play: both strands, then the one left, then the workshop (not built yet). Never a lead that
## says a built strand is not built.
func test_the_tracker_names_the_next_step_in_either_order() -> void:
	const NARROWS := "a2_the_narrows_signal"
	var diggers := func() -> void:
		assert_bool(Quests.notify("talk:hale")).is_true()
		assert_str(Quests.state(QUEST)).is_equal("active")
		for e: String in ["talk:bell_tower", "camp:diggers", "talk:hale"]:
			if e == "camp:diggers":
				SaveGame.set_flag("camp_cleared:diggers")
			Quests.notify(e)
		assert_str(Quests.state(QUEST)).is_equal("done")
	var narrows := func() -> void:
		assert_bool(Quests.notify("talk:tinkerer")).is_true()
		assert_str(Quests.state(NARROWS)).is_equal("active")
		SaveGame.set_flag("camp_cleared:gorge_head")
		for e: String in ["camp:gorge_head", "talk:signal_post", "talk:clack"]:
			Quests.notify(e)
		assert_str(Quests.state(NARROWS)).is_equal("done")
	for order: int in 2:
		SaveGame.reset()
		_after_the_seam()
		SaveGame.data.quests.erase(NARROWS)
		assert_bool(Quests.has_flag("zone_built:towpath")).is_true()
		assert_bool(Quests.has_flag("raid_built:diggers")).is_true()
		var both := Quests.tracked_text()
		assert_str(both).contains("The tinkerer on Workshop Street has news of Clack")
		assert_str(both).contains("Hale wants a word on the square")
		assert_str(both).not_contains("not built")
		if order == 0:                                                    # the diggers, then the Narrows
			diggers.call()
			assert_str(Quests.tracked_text()).is_equal("Cogsworth: The diggers are held, and the lantern burns with four lights. The tinkerer on Workshop Street has news of Clack")
			narrows.call()
		else:                                                             # the Narrows, then the diggers
			narrows.call()
			assert_str(Quests.tracked_text()).is_equal("Crossroads: Clack has joined, and the tinkerer's journeyman is packing for Crossroads. The Company's diggers are on the halt road, and Hale wants a word on the square")
			diggers.call()
		assert_str(Quests.tracked_text()).is_equal("Cogsworth: Clack has joined and the diggers are held, and the tinkerer's journeyman is packing for Crossroads. The workshop is next, and it is not built yet")
