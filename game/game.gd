extends Node2D
## The running game inside the 960 x 540 art grid: loads the save, makes the one player, hands both to
## the zone loader, drives the Phantom Camera (aim look-ahead, zone limits, hit shake, the framing of tall
## landmarks: world/camera_framing.gd), autosaves when
## quests move, a building is restored, zones change or the window closes, and shows the story's title
## cards (the opening, the closing beat). It never reads the save file: core/save_game.gd does, once.
##
## Command-line options (after `--`): --fresh (ignore the save), --zone=<id>, --spawn=<name>,
## --shot=<png path> (wait, save a 1:1 picture of the window, quit), --demo (a scripted walk in four
## directions with a bow shot after each, for screenshots and videos; --quit ends the run after it),
## --bossfight (the Thornback fought by a simple pilot: bosses/fight_demo.gd; --telegraph_shot=<png>),
## --lineup (the whole cast in a row), --cycle (the player becomes each cast member in turn) and
## --character=<id> (start as that cast member), --stage=<id> (a zone plan's named state),
## --at=x,y (stand at a world point), --camp[=dx,dy] (set the woodland enemy camp north of the player,
## to see and fight the creatures; it is not placed in any zone yet). --camp --quit ends after
## camp setup and the following frame unless another selected mode owns completion.
## --debug-controls turns on the character keys (1 to 0, Shift+1 to 4) and shows their label. Without
## it the number keys do nothing in any build: every cast member but Bramble has no bow to shoot yet.
## --play=<route file> hands the keys and the mouse to the play driver (tools/play_driver.gd), with
## --play-out=<dir> and --play-follow. See docs/godot.md.

const DENSITY := 3.0
const LOOK_MAX := 48.0 * DENSITY   ## 11.2: look-ahead up to 48 world px ...
const LOOK_DEAD := 16.0 * DENSITY  ## ... past a 16 px dead zone

var player: Player
var args := {}
var _shake := 0.0
var _look := Vector2.ZERO
var _cast_label: Label
var test_tag: Label        ## the test build's corner tag (core/test_build.gd); null in every other build
var test_tag_panel: PanelContainer
var _told_about_the_save := false
var framing := CameraFraming.new()   ## tall landmarks framed whole near them (world/camera_framing.gd)

@onready var zone_root: Node2D = $ZoneRoot
@onready var pcam: PhantomCamera2D = $PCam
@onready var hud: Control = $UI/HUD

func _ready() -> void:
	args = parse_args(OS.get_cmdline_user_args())
	add_to_group("game")
	# The save was read when the process started (core/save_game.gd); this scene plays what is in memory.
	player = preload("res://actors/player.tscn").instantiate()
	player.add_child(PlayerSounds.new())      # its cues, read from its signals and its clip (actors/player_sounds.gd)
	Gear.apply(player)                        # the gear bought with Glint: hearts, rolls, the bow (core/gear.gd)
	# The player sets full health when it first enters the tree, and the first zone change autosaves:
	# put the saved hearts back between the two, or loading a save would heal (and then save the heal).
	var saved_hp := int(SaveGame.data.player.hp)
	player.ready.connect(func() -> void: player.hp = saved_hp if saved_hp >= 1 and saved_hp <= player.max_hp else player.max_hp,
		CONNECT_ONE_SHOT)
	hud.player = player
	# pictures and scripted demos show the world as it is: no lead in the tracker, no title card
	hud.guidance = not (args.has("shot") or args.has("demo") or args.has("lineup") or args.has("cycle")
		or args.has("bossfight") or args.has("telegraph_shot"))
	Zones.attach(zone_root, player)
	Zones.zone_changed.connect(_on_zone)
	player.hit_landed.connect(func(_t: Node, heavy: bool) -> void: _shake = 0.16 if heavy else 0.1)
	player.hurt.connect(func(_a: int) -> void: _shake = 0.12)
	player.downed.connect(Raids.player_downed)   # a night under way is lost (before the zone reloads)
	player.downed.connect(_on_downed)
	Quests.started.connect(func(_id: String) -> void: autosave())
	Quests.advanced.connect(func(_id: String, _s: int) -> void: autosave())
	Quests.completed.connect(func(_id: String) -> void: autosave())
	Quests.completed.connect(func(_id: String) -> void: _show_due_card.call_deferred())
	Village.changed.connect(func(_id: String) -> void: autosave())
	_setup_raid_screen()
	pcam.follow_target = player
	add_to_group("camera_nudge")
	if args.has("bossfight"):
		BossFightDemo.prepare()
		args.zone = "undercroft"
		args.spawn = "arena"
	if args.has("stage"):
		apply_stage(String(args.get("zone", SaveGame.data.zone)), String(args.stage))
	var zone: String = args.get("zone", SaveGame.data.zone)
	if not Zones.go_to(zone, args.get("spawn", SaveGame.data.spawn)):
		Zones.go_to("woodland", "start")
	if args.has("shot"):
		_shot.call_deferred(args.shot)
	if args.has("demo"):
		_demo.call_deferred()
	if args.has("bossfight"):
		var pilot := BossFightDemo.new()
		pilot.player = player
		pilot.game = self
		pilot.shot_path = String(args.get("telegraph_shot", ""))
		pilot.quit_after = args.has("quit")
		add_child(pilot)
	if args.has("lineup"):
		_lineup.call_deferred()
	if args.has("at"):                           # --at=x,y: stand at a world point (screenshots)
		var xy := String(args.at).split(",")
		player.global_position = Vector2(float(xy[0]), float(xy[1])) * DENSITY
	if args.has("character"):
		select_character.call_deferred(String(args.character))
	if args.has("camp"):
		_camp.call_deferred()
	if args.has("cycle"):
		_cycle.call_deferred()
	_setup_cast_label()
	_setup_test_tag()
	if args.has("play") and OS.is_debug_build():
		# the play driver is a development tool: an exported release build ignores --play
		_start_play_driver()

## --play=<route file>: the real-input play driver (tools/play_driver.gd, docs/godot.md).
func _start_play_driver() -> void:
	var script := load("res://tools/play_driver.gd") as GDScript
	if script == null or not script.can_instantiate():
		push_error("--play: tools/play_driver.gd did not load")
		get_tree().quit(2)
		return
	var driver: Node = script.new()
	driver.name = "PlayDriver"
	driver.route_path = String(args.play)
	if args.has("play-out"):
		driver.out_dir = String(args["play-out"])
	driver.follow = args.has("play-follow")
	add_child(driver)

## The raid's prepare screen (ui/raid_screen.gd), opened when core/raids.gd asks: on walking into town
## with a raid announced, postponed or due. Raids' changes are saved as they happen.
var raid_screen: RaidScreen

func _setup_raid_screen() -> void:
	raid_screen = RaidScreen.new()
	raid_screen.name = "RaidScreen"
	raid_screen.player = player
	$UI.add_child(raid_screen)
	Raids.prepare_requested.connect(func() -> void:
		if hud.guidance and not Zones.in_lab():
			raid_screen.open())
	Raids.changed.connect(func(_st: String) -> void: autosave())
	Raids.finished.connect(_after_raid)

## A night won can be the last thing this build's story waits for (data/leads.json: the closing card asks
## for first_night_won). The night's own card comes first ("The lantern held", world/raid_night.gd); the
## closing card follows once that one has gone.
func _after_raid(won: bool) -> void:
	if not won:
		return
	await get_tree().create_timer(0.5).timeout
	while is_inside_tree() and str(hud.shown_text().get("banner", "")) != "":
		await get_tree().create_timer(0.5).timeout
	if is_inside_tree():
		_show_due_card()

## True when the game was started with --debug-controls: the character keys act and their label shows.
func debug_controls() -> bool:
	return args.has("debug-controls")

func _setup_cast_label() -> void:
	_cast_label = Label.new()
	_cast_label.visible = debug_controls()
	_cast_label.position = Vector2(8, 520)
	_cast_label.add_theme_font_size_override("font_size", 8)
	$UI.add_child(_cast_label)
	_cast_label.text = "1-0, Shift+1-4: character"

## The test build (core/test_build.gd) says so in the picture's lower right corner, in the HUD's own panel and
## letters, and wherever art that is not approved shows says that too: "test build: unfinished art" (in the
## Frostline, and in the woodland once its north door and stand-in crows are up). No other build makes it.
func _setup_test_tag() -> void:
	if not TestBuild.on():
		return
	test_tag_panel = PanelContainer.new()
	test_tag_panel.name = "TestBuildTagPanel"
	test_tag_panel.add_theme_stylebox_override("panel", UiStyle.panel(2))
	test_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	test_tag = UiStyle.label("", UiStyle.TEXT)
	test_tag.name = "TestBuildTag"
	test_tag.add_to_group("test_build_tag")
	test_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	test_tag_panel.add_child(test_tag)
	$UI.add_child(test_tag_panel)
	# a quest that moves can show or hide a test-build piece where the player stands (the crows, the door)
	Quests.started.connect(func(_id: String) -> void: _update_test_tag())
	Quests.advanced.connect(func(_id: String, _s: int) -> void: _update_test_tag())
	Quests.completed.connect(func(_id: String) -> void: _update_test_tag())
	_update_test_tag()

func _update_test_tag() -> void:
	if test_tag == null or Zones.current == null or not is_instance_valid(Zones.current):
		return
	test_tag.text = TestBuild.tag(Zones.current)
	test_tag_panel.reset_size()
	# bottom left: the bottom right corner is the interact prompt's (ui/hud.gd), and the tag lay over "E Look",
	# "E Light" and the rest in every test-build zone (the audit of #564); the hearts, the tracker, the Glint count
	# and the pause button are along the top, the dialogue box is in the middle of the bottom edge
	test_tag_panel.position = Vector2(6.0, UiStyle.GRID.y - test_tag_panel.get_combined_minimum_size().y - 6.0)

static func parse_args(list: PackedStringArray) -> Dictionary:
	var out := {}
	for a in list:
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out

func autosave() -> void:
	# The picture and demo modes (--shot, --demo, --lineup, --cycle ...) look at a save and never write one.
	if not hud.guidance:
		return
	# a lab zone is a test bed: nothing that happens there is kept, except, once, the move of a save
	# that still named the lab back to where the game resumes (Zones.go_to)
	if Zones.in_lab():
		if SaveGame.resume_unsaved:
			SaveGame.save()
		return
	# a downed player gets up with full health, so that is what a save made on the ground holds
	SaveGame.data.player.hp = player.hp if player.hp > 0 else player.max_hp
	SaveGame.save()

## Closing the window saves first, like Quit in the pause menu: the hearts, and anything that moved
## since the last quest step (a camp cleared with no quest waiting on it).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and player != null and is_inside_tree():
		autosave()

func _on_zone(zone: Zone) -> void:
	var b := zone.bounds
	pcam.limit_left = int(b.position.x)
	pcam.limit_top = int(b.position.y)
	pcam.limit_right = int(b.end.x)
	pcam.limit_bottom = int(b.end.y)
	# The player leaves the tree while zones swap, and the phantom camera stops following a target that
	# exits the tree. Hand it the player again, or the camera stays where the last zone left it.
	pcam.follow_target = null
	pcam.follow_target = player
	framing.attach(zone)     # a door drops any framing at once: the new zone starts on the plain follow
	pcam.teleport_position()
	snap_camera()
	_set_out_caches(zone)
	_watch_camps(zone)
	_update_test_tag()
	_show_due_card()
	autosave()

## The caches of Glint lying in this zone, where the player went down (core/glint_cache.gd).
func _set_out_caches(zone: Zone) -> void:
	for cache: Dictionary in GlintCache.in_zone(zone.zone_id):
		var pickup := GlintCachePickup.new()
		pickup.cache = cache
		pickup.position = Vector2(float(cache.x), float(cache.y))
		pickup.collected.connect(func(_glint: int) -> void: autosave())
		zone.actors.add_child(pickup)

## A camp cleared in play gets its beat, when data/leads.json has one for it ("beats", "camp:<id>"): a
## short card and a brief settle effect where the camp stood (world/camp_settle.gd). Only the moment
## itself: a camp already cleared when the zone loads says nothing.
func _watch_camps(zone: Zone) -> void:
	for camp in zone.actors.get_children():
		if not camp is Camp or (camp as Camp).is_cleared() or Quests.beat("camp:" + (camp as Camp).camp_id).is_empty():
			continue
		var middle := Vector2.ZERO
		var n := 0
		for c in camp.get_children():
			if c is Node2D and c.has_signal("died"):
				middle += (c as Node2D).global_position
				n += 1
		if n > 0:
			(camp as Camp).cleared.connect(_on_camp_cleared.bind(camp, middle / float(n)), CONNECT_ONE_SHOT)

func _on_camp_cleared(camp: Camp, middle: Vector2) -> void:
	var beat := Quests.beat("camp:" + camp.camp_id)
	if beat.is_empty() or not hud.guidance or Zones.in_lab() or not is_instance_valid(camp) or not camp.is_inside_tree():
		return
	hud.show_card(str(beat.get("title", "")), str(beat.get("subtitle", "")), str(beat.get("text", "")), float(beat.get("seconds", 4.0)))
	var settle := CampSettle.new()
	settle.name = "CampSettle"
	camp.get_parent().add_child(settle)
	settle.global_position = middle

## The story's title cards (data/leads.json): the opening on a new game, the closing beat when the last
## quest of this build is done and the first night is won. Each shows once a save; a card waits for an open dialogue to close.
func _show_due_card() -> void:
	if not hud.guidance or Zones.in_lab():
		return
	while Dialogue.busy:
		await Dialogue.closed
		await get_tree().create_timer(0.3).timeout
	if not _told_about_the_save and SaveGame._legacy_import_error != OK:
		_told_about_the_save = true
		hud.show_card("A new game", "The old napattack save could not be imported",
			"Your old progress is still in the napattack folder. This game starts afresh, and this session cannot save.", 14.0)
		return
	if not _told_about_the_save and (SaveGame.boot_error == ERR_PARSE_ERROR or SaveGame.boot_error == ERR_INVALID_DATA
			or SaveGame.boot_error == ERR_UNAVAILABLE):
		# the save on disk was not loaded: say so once, before anything else, instead of starting over silently
		_told_about_the_save = true
		if SaveGame.boot_error == ERR_UNAVAILABLE:
			hud.show_card("A new game", "The save is from a newer version of the game",
				"It was left as it is. This game starts afresh, and it will not be saved over the newer one.", 14.0)
		else:
			hud.show_card("A new game", "The save could not be read",
				"It is kept beside the new one, as %s.broken. This game starts afresh." % SaveGame.path.get_file(), 14.0)
		return
	var card := Quests.due_card()
	if card.is_empty():
		return
	SaveGame.set_flag("seen:" + str(card.id))
	hud.show_card(str(card.get("title", "")), str(card.get("subtitle", "")), str(card.get("text", "")), float(card.get("seconds", 9.0)))
	Sound.card(str(card.id))
	autosave()

## Puts the Camera2D on the phantom camera at once, so the first frame drawn in a new zone already shows the
## player (the host only moves the camera on its next physics step; a slow first frame showed the world's
## origin at the centre of the screen for that frame).
func snap_camera() -> void:
	var cam := $Camera2D as Camera2D
	cam.global_position = (player.global_position + pcam.follow_offset).round()
	cam.limit_left = pcam.limit_left
	cam.limit_top = pcam.limit_top
	cam.limit_right = pcam.limit_right
	cam.limit_bottom = pcam.limit_bottom
	cam.reset_smoothing()
	cam.force_update_scroll()

func _on_downed() -> void:
	# no naps at 0 HP (4): the player gets up at the zone's start with full health; a share of the carried
	# Glint stays where they fell (core/glint_cache.gd), set out again by _on_zone. Not while a raid's night
	# runs (Matt, 13 Nov: a lost night costs no Glint): Raids.player_downed, connected before this, has lost
	# the night, and that is the whole cost
	if not Raids.downed_in_a_night():
		GlintCache.drop(SaveGame.data.zone, player.global_position)
	player.heal_full()
	Zones.go_to.call_deferred(SaveGame.data.zone, "start")

func _process(delta: float) -> void:
	if player == null or not player.is_inside_tree():
		return
	var want := Vector2.ZERO
	if player.use_mouse_aim:
		var lead := (get_global_mouse_position() - player.global_position) * 0.35
		want = lead.normalized() * clampf(lead.length() - LOOK_DEAD * 0.35, 0.0, LOOK_MAX)
	else:
		want = player.aim * LOOK_MAX * 0.66
	if Dialogue.busy:
		want = Vector2.ZERO
	_look = _look.lerp(want, 1.0 - exp(-4.0 * delta))
	var shake := Vector2.ZERO
	_shake = maxf(_shake - delta, 0.0)
	if _shake > 0.0 and not SaveGame.setting("reduced_motion", false):
		shake = Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() * DENSITY  # 1 world px
	var base := (_look + Vector2(0, -8.0 * DENSITY)).round()
	var frame := framing.step(delta, player.global_position, player.global_position + base, camera_screen(),
		camera_limits(), bool(SaveGame.setting("reduced_motion", false)), CameraFraming.game_block_reason(player),
		hud.top_panels())
	pcam.follow_offset = (base + frame.offset).round() + shake
	if frame.cut:
		# reduced motion: a framing that comes or goes at once cuts instead of easing (the follow's own damping
		# skipped once); walking across the area's feather moves it with the feet and is no cut
		pcam.teleport_position()
		snap_camera()

## The camera's frame in texels: the phantom camera manager's screen size, pinned to the 960 x 540 picture
## (main/pixel_screen.gd).
func camera_screen() -> Vector2:
	var manager := get_tree().root.get_node_or_null(^"PhantomCameraManager")
	return Vector2(manager.get(&"screen_size")) if manager != null else Vector2(960, 540)

## The zone's camera limits as the phantom camera holds them (set in _on_zone from Zone.bounds).
func camera_limits() -> Rect2:
	return Rect2(pcam.limit_left, pcam.limit_top, pcam.limit_right - pcam.limit_left, pcam.limit_bottom - pcam.limit_top)

func _unhandled_input(event: InputEvent) -> void:
	# debug character select, only with --debug-controls: 1 to 0 pick the first ten of Player.CAST,
	# Shift+1 to 4 the rest
	# (not while paused: this node keeps running under the pause menu, the keys must not act through it)
	if debug_controls() and event is InputEventKey and event.pressed and not event.echo and not get_tree().paused:
		var k: int = event.keycode
		if k >= KEY_0 and k <= KEY_9:
			var i := (k - KEY_1) if k != KEY_0 else 9
			if event.shift_pressed:
				i += 10
			if i < Player.CAST.size():
				select_character(Player.CAST[i])
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("menu"):
		# the pause menu (ui/pause_menu.gd) shows itself while the tree is paused; no second label here
		get_tree().paused = not get_tree().paused
		get_viewport().set_input_as_handled()

## --stage=<id>: put the save in one of a zone plan's named stages (its restores and flags), to see
## or test that state directly (e.g. --zone=crossroads --stage=homecoming).
static func apply_stage(zone: String, stage: String) -> void:
	var f := FileAccess.open("res://data/plans/%s.json" % zone, FileAccess.READ)
	if f == null:
		return
	var plan: Dictionary = JSON.parse_string(f.get_as_text())
	var stages: Array = plan.get("stages", [])
	for i in stages.size():
		var st: Dictionary = stages[i]
		if st.id != stage:
			continue
		if i > 0:
			# Every stage after the first is a town Hale has come home to. The flag is not in the stages'
			# own conditions (Village.stage() reads those), so it is set here: her nodes in Crossroads ask for it.
			SaveGame.set_flag("hale_walked_home")
		var cond: Dictionary = st.get("if", {})
		for r in cond.get("restored", []):
			SaveGame.data.village.restored[r] = 1
		for fl in cond.get("flags", []):
			SaveGame.set_flag(fl)

## A short nudge of the camera (a boss committing to a charge); off under reduced motion like every shake.
func nudge(_dir: Vector2) -> void:
	_shake = maxf(_shake, 0.1)

func select_character(id: String) -> void:
	if player.set_character(id):
		_cast_label.text = "%s  (1-0, Shift+1-4: character)" % id.capitalize()

## --camp[=dx,dy]: the woodland camp (enemies/woodland_camp.tscn) set 70 world px north of the
## player, or dx,dy world px from it.
func _camp() -> void:
	await get_tree().process_frame
	var camp: Node2D = (load("res://enemies/woodland_camp.tscn") as PackedScene).instantiate()
	var off := Vector2(0, -70.0)
	var xy := str(args.camp).split(",")
	if xy.size() == 2:
		off = Vector2(float(xy[0]), float(xy[1]))
	camp.position = player.position + off * DENSITY
	player.get_parent().add_child(camp)
	# Other selected modes retain their existing completion/quit owner.
	if args.has("quit") and not (args.has("shot") or args.has("demo") or args.has("cycle")
			or args.has("bossfight") or args.has("lineup")):
		await get_tree().process_frame
		_quit_after_camp()

func _quit_after_camp() -> void:
	get_tree().quit()

## --lineup: the whole cast standing in a row facing the camera, centred under the player.
func _lineup() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var host := player.get_parent()
	var n := Player.CAST.size()
	var centre := get_viewport().get_camera_2d().get_screen_center_position()
	for i in n:
		var s := CastSprite.new()
		host.add_child(s)
		s.load_character(Player.CAST[i])
		s.global_position = Vector2(centre.x + 80.0 + (i - (n - 1) / 2.0) * 54.0, player.global_position.y + 34.0)
	player.visible = false

## --cycle: the player becomes each cast member in turn, walks a step, shoots and rolls.
func _cycle() -> void:
	player.use_mouse_aim = false
	await get_tree().create_timer(0.6).timeout
	for id in Player.CAST:
		select_character(id)
		player.aim = Vector2.RIGHT
		Input.action_press("move_right")
		await get_tree().create_timer(0.7).timeout
		Input.action_release("move_right")
		player.start_shot()
		await get_tree().create_timer(float(player.sprite.duration("primary")) + 0.15).timeout
		Input.action_press("move_left")
		await get_tree().create_timer(0.7).timeout
		Input.action_release("move_left")
		await get_tree().create_timer(0.2).timeout
	if args.has("quit"):
		get_tree().quit()

func _demo() -> void:
	player.use_mouse_aim = false
	await get_tree().create_timer(0.8).timeout
	for step in [["move_right", Vector2.RIGHT], ["move_down", Vector2.DOWN], ["move_left", Vector2.LEFT], ["move_up", Vector2.UP]]:
		Input.action_press(step[0])
		await get_tree().create_timer(1.3).timeout
		Input.action_release(step[0])
		await get_tree().create_timer(0.3).timeout
		player.aim = step[1]
		player.start_shot()
		await get_tree().create_timer(1.0).timeout
	if args.has("quit"):
		get_tree().quit()

func _shot(path: String) -> void:
	# wait in frames as well as seconds: a slow first frame (a big zone loading) can use up the whole wait,
	# and the picture would be the frame drawn before the camera ever moved
	await get_tree().create_timer(float(args.get("wait", "2.0")), true, false, true).timeout
	while Engine.get_process_frames() < SHOT_MIN_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	var ok := frame_covered(img)
	var err := img.save_png(path)
	print("SHOT %s %s %s%s" % [path, img.get_size(), error_string(err), "" if ok else " FAILED: the world does not cover the frame"])
	if not ok:
		push_error("shot %s: a quarter of the frame is black (the world does not cover it)" % path)
	get_tree().quit(0 if err == OK and ok else 1)

const SHOT_MIN_FRAMES := 30

## True when the world picture covers the whole frame: no quarter of it is almost all black. A camera
## left at the world's origin (the frame drawn before it followed anyone) leaves three quarters black.
static func frame_covered(img: Image, max_black := 0.9) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	for q in 4:
		var x0 := (q % 2) * w / 2
		var y0 := (q / 2) * h / 2
		var black := 0
		var n := 0
		for y in range(y0, y0 + h / 2, 8):
			for x in range(x0, x0 + w / 2, 8):
				var c := img.get_pixel(x, y)
				n += 1
				if c.r + c.g + c.b < 0.06:
					black += 1
		if float(black) / float(maxi(n, 1)) > max_black:
			return false
	return true
