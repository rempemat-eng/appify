extends Node
## The play driver: plays the game through real input events (key presses to move, interact and roll,
## mouse motion and clicks to aim and shoot) from a route file, checks what it expects after each step
## and logs what it sees. game.gd adds it when the game is started with `-- --play=<route file>`:
##
##   --play=<file>       the route: one command a line (below), `#` starts a comment
##   --play-out=<dir>    where log.txt, result.txt, resume.txt and the pictures go (default user://playtest)
##   --play-follow       keep reading lines appended to the file instead of ending at its last line
##                       (steer a session by hand from a second terminal)
##
## It needs a display (Xvfb will do): headless Godot has no window to send the mouse to.
## tools/playtest.sh runs a route from a fresh save and restarts the game where the route says so.
##
## Commands (positions are global positions in texels, as the zone scenes have them):
##   step <text>             names what follows; a failure reports it
##   goto x y [tol]          walk there round the walls (fails when it does not arrive)
##   door x y <zone>         walk at a door until the zone changes to <zone>
##   talk [Node]             press E at the thing in reach and through its lines (fails with nothing
##                           in reach, or when the focus is not the named node); an offer at the end is
##                           declined (E presses the focused Not now)
##   buy [Node]              the same, then click Buy on the offer at the end of the talk (core/gear.gd;
##                           fails when no offer comes or Buy is greyed out)
##   fight [secs]            aim with the mouse, shoot, dodge and light braziers with E, until no enemy
##                           that can be walked to is left in the zone
##   down [secs]             stand a few steps from the nearest enemy until downed, then get up
##   hurt [secs]             the same, but only until the first hit lands (hearts missing, not downed)
##   button <name or text>   move the mouse onto a visible on-screen button (its node name, or the start of
##                           its text) and click it, as a player would (the raid's prepare screen)
##   tap <name or text>      the same with a finger: a screen touch on the button, pressed and lifted
##   pad <button>            press and let go a gamepad button: A, B, X, Y, Start, Back, Up, Down, Left, Right
##                           (the last four are the d-pad)
##   defend [secs] [x y [x2 y2]]  defend a raid's night from a station (default: here; the second once both
##                           hurdles are down) until it is over: shoots the raider nearest the lantern over the
##                           hurdles, walks out only for one it cannot hit
##   waitfor <secs> <what>   wait, standing, until `expect <what>` holds (fails after <secs>)
##   key <Name>              tap a key (Escape, E, Space, Enter, Down, ...)
##   hold <left|right|up|down|upleft|...> <secs>
##   aim x y, click, roll    hold the mouse at a world point through camera drift, a left click, Space
##   wait <secs>
##   shot <name>             save <out>/<name>.png (the window, 960 x 540)
##   winshot <name>          save <out>/<name>.png at the window's own size (bars and all)
##   window <w> <h>          make the window windowed at w x h pixels, as a player dragging its corner
##   fullscreen <on|off>     the window's fullscreen mode (as the OS's fullscreen button)
##   st, en, info            log the state, the enemies, everything in the zone
##   expect <what> ...       fail unless it holds:
##       zone <id> | quest <id> <none|active|done> [step id] | flag <f> | noflag <f> | focus <Node|none>
##       prompt <verb|none> | hp <n> | hurt (hearts missing) | glint <n> | restored <id> | notrestored <id> | enemies <n>
##       at x y <tol> | hud <text|none> | said <text> | banner <text|none> | paused <yes|no>
##       gear <line> <tier> (the tier of a gear line the save owns: `expect gear bow 1`, core/gear.gd)
##       hudgear <text|none> (the owned gear under the HUD's Glint count: `expect hudgear Bow 1/2, Coat 1/2`)
##       rolls <n> (the player's roll charges when rested: the boots' tiers) | maxhp <n> (hearts in all)
##       choices <text|none> (the answers on the dialogue box now, joined by " | ")
##       line <text|none> (the line on the dialogue box now) | tag <text|none> (the test build's corner tag)
##       uifocus <Node|none> (the node name of the control with the keyboard focus: Quit is the pause menu's
##       row, QuitConfirm the Quit under "Quit the game?")
##       setting <key> <value> (a setting in the save: reduced_motion true, pixel_scale whole, ambience false)
##       raid <state> (core/raids.gd: none, announced, postponed, pending, running, won, lost) | raidscreen <yes|no>
##       defences <n> (hurdles standing) | repairs <yes|no> (the brief repairs after a lost night)
##       battering (a raider is battering a hurdle) | wave <n> (the night's wave under way, from 1)
##       dimmed <yes|no> (the shard lantern's glass stands dark in the zone: a night lost, none held since)
##       anvilcall (the sparks of Hale's three blows are at her anvil now)
##       inview <margin> (the player's feet are at least <margin> texels inside the 960 x 540 picture)
##       aimat x y <deg> (the player's aim points at the world point x y, within <deg> degrees, from where
##       the player aims from)
##       fitted (the picture is centred in the window at the pixel screen's scale, wholly inside it)
##       shown <path> <yes|no> (a node of the zone scene by its path, drawn now or hidden: Props/If_cupola_hung/CupolaHung)
##       lit <yes|no> (Dark.lit at the player's feet) | burning <path> <yes|no> (a Brazier of this zone)
##       framed <path> <yes|no> [margin] (a picture of the zone scene by its path, drawn now, wholly inside the
##       960 x 540 picture, at least <margin> texels from its edges, default 0, and under none of the HUD's top
##       pieces, ui/hud.gd top_panels: world/camera_framing.gd)
##       marker <path> <yes|no> (an interactable of the zone by its path: its "!" drawn now or not)
##       calm <path> <secs> (a draught of the zone by its path, world/draught.gd: at least <secs> before its
##       next gust; `waitfor 12 calm Draughts/GalleryDraught 2` waits for the start of a calm)
##   restart                 close the window as a player would; the runner starts the game again from the
##                           save and the route carries on at the next line
##   end                     pass (the end of the file passes too)
## A line starting with `?` is tried and logged but never fails the run.

const WalkGrid := preload("res://tools/walk_grid.gd")
const STUCK_AFTER := 9
const MAX_DOWNS := 4
const DOOR_MARGIN := 36.0   # texels the fight pilot keeps between the player and an open door's trigger
const DODGE_REACH := 140.0  # how far a dodge may carry the player: a roll (about 100 texels) and the steps after it
## The gamepad buttons `pad` knows, by name.
const PAD := {"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y, "start": JOY_BUTTON_START,
	"back": JOY_BUTTON_BACK, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
	"right": JOY_BUTTON_DPAD_RIGHT}

var route_path := ""
var out_dir := "user://playtest"
var follow := false

var _lines: PackedStringArray = []
var _next := 0
var _busy := false
var _done := false
var _step := ""
var _held := {}
var _f0 := 0
var _hurt := 0
var _downs := 0
var _landed_t := 0.0            # game time of the player's last arrow that counted (hit_landed)
var _hooked: Node = null
var _said: PackedStringArray = []
var _grid: WalkGrid
var _grid_zone: Node = null
var _avoid_lanes: Array[Rect2] = []   # during a fight: draught lanes (world/draught.gd) with neither the player nor an enemy in them
var _boss_attacks := 0          # the Thornback pilot (`_boss_turn`): wind-ups seen, the one last rolled for
var _boss_rolled_for := -1
var _boss_last := ""
var _doors: Array = []          # the current zone's Door nodes (`_door_rects`), found once per zone
var _doors_zone: Node = null
var _fighting := false         # while `fight` runs, `_process` keeps the nearest the player came to a door
var _route_aim := Vector2.INF   # only an explicit route `aim`, never a combat or UI target
var _route_aim_player := 0
var _route_aim_zone := 0
var _fight_gap := 1e9
var _door_turns := 0           # how often the pilot was turned from a door: `_door_safe` turns plus `fight`'s step-out ticks (the FIGHT line logs it)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_f0 = Engine.get_physics_frames()
	Dialogue.opened.connect(func(speaker: String, lines: PackedStringArray) -> void:
		_said.append("%s: %s" % [speaker, " / ".join(lines)]))
	_read_route()
	var resume := out_dir.path_join("resume.txt")
	if FileAccess.file_exists(resume):
		var parts := FileAccess.get_file_as_string(resume).strip_edges().split("\t")
		_next = int(parts[0])
		_step = parts[1] if parts.size() > 1 else ""
		DirAccess.remove_absolute(resume)
		out("DRIVER resumed at line %d (%s)" % [_next + 1, _step])
	else:
		out("DRIVER ready: %s" % route_path)

func _read_route() -> void:
	if FileAccess.file_exists(route_path):
		_lines = FileAccess.get_file_as_string(route_path).split("\n")
	else:
		_finish(false, "no route file at '%s'" % route_path)

## Seconds of game time since the driver started, counted in physics steps and not on the wall clock:
## on a loaded machine the game runs slow, and a walk's limit must not run out because of that.
func now() -> float:
	return float(Engine.get_physics_frames() - _f0) / float(Engine.physics_ticks_per_second)

func out(s: String) -> void:
	var path := out_dir.path_join("log.txt")
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%7.1f] %s" % [now(), s])
	f.close()
	print("[play %7.1f] %s" % [now(), s])

func player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player

func _sleep(secs: float, physics := false) -> void:
	# Aimed shots, dodges and lighting a bowl share the physics clock. Each input edge
	# lasts at least its requested duration even when several ticks are drawn together.
	if physics or _route_aim != Vector2.INF:
		for i in ceili(secs * Engine.physics_ticks_per_second):
			await get_tree().physics_frame
		return
	await get_tree().create_timer(secs, true).timeout

func _process(_d: float) -> void:
	if _done:
		return
	var p := player()
	if p != null and p != _hooked:
		_hooked = p
		p.hurt.connect(func(a: int) -> void:
			_hurt += a
			out("  HURT %d hp=%d" % [a, p.hp]))
		p.downed.connect(func() -> void:
			_downs += 1
			out("  DOWNED"))
		p.hit_landed.connect(func(_t: Node, _heavy: bool) -> void: _landed_t = now())
	if _fighting and p != null and p.is_inside_tree():
		_fight_gap = minf(_fight_gap, _door_gap(p.global_position))
	_refresh_route_aim()
	if _busy or p == null:
		return
	if follow:
		_read_route()
	while _next < _lines.size():
		var line := _lines[_next].strip_edges()
		_next += 1
		if line == "" or line.begins_with("#"):
			continue
		_busy = true
		await _run_line(line)
		# An aimed sequence can cross several line boundaries in one slow render.
		# Keep the dispatcher busy until the next tick so _process cannot race it.
		if _route_aim != Vector2.INF and not _done and not follow and _next < _lines.size():
			await get_tree().physics_frame
			_refresh_route_aim()
			_busy = false
			continue
		_busy = false
		return
	if not follow:
		_finish(true, "route finished")

func _run_line(line: String) -> void:
	var soft := line.begins_with("?")
	if soft:
		line = line.substr(1).strip_edges()
	var problem: String = await run(line)
	if problem == "":
		return
	if soft:
		out("  WARN (not fatal) line %d `%s`: %s" % [_next, line, problem])
		return
	await shot("fail")
	_finish(false, "line %d `%s`%s: %s\n    %s" % [_next, line, (" in step \"%s\"" % _step) if _step != "" else "", problem, status()])

func _finish(ok: bool, why: String) -> void:
	if _done:
		return
	_done = true
	hold(Vector2.ZERO)
	out(("PASS " if ok else "FAIL ") + why)
	_write("result.txt", ("PASS " if ok else "FAIL ") + why + "\n")
	get_tree().quit(0 if ok else 1)

func _write(name: String, text: String) -> void:
	var f := FileAccess.open(out_dir.path_join(name), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()

# --- input ------------------------------------------------------------------------------------
func key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code as Key
	e.physical_keycode = code as Key
	e.pressed = down
	Input.parse_input_event(e)
	# A slow render can batch the entire Space tap with the next aim.
	# Deliver both edges on their scheduled ticks so the roll keeps its direction.
	if code == KEY_SPACE and _route_aim != Vector2.INF:
		Input.flush_buffered_events()

func tap(code: int, physics := false) -> void:
	key(code, true)
	await _sleep(0.08, physics)
	key(code, false)

## Holds the movement keys for a direction (zero lets go). Far away the direction is cut into eight;
## within a few texels the keys follow whichever axis is still off, so the walk can end on a point.
static func _key_direction(dir: Vector2, exact := false) -> Vector2:
	var x := dir.x
	var y := dir.y
	var cut := 2.0
	if not exact and dir.length() > 0.001:
		var n := dir.normalized()
		x = n.x
		y = n.y
		cut = 0.38
	return Vector2(int(x > cut) - int(x < -cut), int(y > cut) - int(y < -cut)).normalized()

func hold(dir: Vector2, exact := false) -> void:
	var move := _key_direction(dir, exact)
	var want := {KEY_A: move.x < 0.0, KEY_D: move.x > 0.0, KEY_W: move.y < 0.0, KEY_S: move.y > 0.0}
	for k: int in want:
		if want[k] != _held.get(k, false):
			key(k, want[k])
			_held[k] = want[k]

func aim_at(world: Vector2) -> void:
	var p := player()
	var sv: Vector2 = p.get_viewport().get_canvas_transform() * world
	var main := get_tree().current_scene
	var screen: Vector2 = sv
	if main != null and main.get("screen") != null:
		screen = main.screen.position + sv * main.scale_k
	_move_mouse(screen)

func _move_mouse(screen: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = screen
	e.global_position = screen
	Input.parse_input_event(e)
	Input.warp_mouse(screen)

func _clear_route_aim() -> void:
	_route_aim = Vector2.INF
	_route_aim_player = 0
	_route_aim_zone = 0

## A stationary screen pointer drifts off the route's world point as the camera looks ahead.
## Refresh even while a route command waits, but relinquish the pointer to other input modes.
func _refresh_route_aim() -> void:
	if _route_aim == Vector2.INF:
		return
	var p := player()
	var zone_id := Zones.current.get_instance_id() if is_instance_valid(Zones.current) else 0
	if p == null or p.get_instance_id() != _route_aim_player or zone_id != _route_aim_zone \
			or _fighting or get_tree().paused or Dialogue.busy or p.is_defeated():
		_clear_route_aim()
		return
	aim_at(_route_aim)

## Combat keeps the same aim ray, but does not click a HUD control under the cursor.
## Both the ray and the HUD rectangles are on the player's viewport, before the window's pixel scale.
func _aim_for_fight(world: Vector2) -> bool:
	_clear_route_aim()
	var p := player()
	var origin := p.global_position + Vector2(0, -8 * Player.DENSITY)   # Player._update_aim's origin
	var ray := world - origin
	var canvas := p.get_viewport().get_canvas_transform()
	var h := get_tree().get_first_node_in_group("hud")
	var rects: Array[Rect2] = []
	var pending: Array[Node] = []
	if h != null:
		pending.append(h)
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		if node is Control:
			var control := node as Control
			if control.is_visible_in_tree() and control.mouse_filter != Control.MOUSE_FILTER_IGNORE \
					and control.get_viewport() == p.get_viewport():
				var rect: Rect2 = control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
				if rect.has_area():
					rects.append(rect.grow(1.0))
	var steps := maxi(1, ceili(((canvas * world) - (canvas * origin)).length()))
	for i in steps:
		var point := origin + ray * (1.0 - float(i) / float(steps))
		if i > 0 and point.distance_squared_to(origin) <= 16.0:   # Player ignores mouse aim this close
			break
		var at: Vector2 = canvas * point
		var blocked := false
		for rect: Rect2 in rects:
			if rect.has_point(at):
				blocked = true
				break
		if not blocked:
			aim_at(point)
			return true
	return false

func click() -> void:
	var at := get_viewport().get_mouse_position()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await _sleep(0.06)

# --- what it sees -----------------------------------------------------------------------------
## The enemies a player can meet now: alive, in the tree and drawn. One a Conditional hides (the col crows
## before Moss's loaf, world/conditional.gd) is switched off with it: it is not counted and not fought.
func enemies() -> Array:
	var a := []
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not e.get("dead") and e.is_inside_tree() and str(e.get("state")) != "freed" \
				and (not e is CanvasItem or (e as CanvasItem).is_visible_in_tree()):
			a.append(e)
	return a

func hud() -> Dictionary:
	var h := get_tree().get_first_node_in_group("hud")
	return h.shown_text() if h != null and h.has_method("shown_text") else {}

func focus_name() -> String:
	var p := player()
	return str(p.focus.name) if p != null and p.focus != null and is_instance_valid(p.focus) else "none"

func status() -> String:
	var p := player()
	var q := []
	for id: String in Quests.defs:
		var st: String = Quests.state(id)
		if st != "none":
			q.append("%s=%s%s" % [id, st, (":" + str(Quests.current_step(id).get("id", ""))) if st == "active" else ""])
	return "zone=%s pos=%s hp=%d glint=%s focus=%s enemies=%d quests=[%s] hud=%s" % [
		SaveGame.data.zone, p.global_position.round(), p.hp, SaveGame.data.get("glint", "?"),
		focus_name(), enemies().size(), ", ".join(q), JSON.stringify(hud())]

func _walk_tree(node: Node, depth: int, lines: Array) -> void:
	var p := player()
	if node is Area2D or node.is_in_group("enemy") or node is Marker2D:
		var kind := ""
		if node is Door:
			kind = "DOOR->%s/%s open=%s" % [node.target_zone, node.target_spawn, node.is_open()]
		elif node is RestoreSite:
			kind = "RESTORE %s cost=%d wants=%s" % [node.restore_id, Village.cost(node.restore_id), node.wants_talk()]
		elif node is Interactable:
			kind = "TALK %s verb=%s wants=%s" % [node.speaker_id, node.verb, node.wants_talk()]
		elif node.is_in_group("enemy"):
			kind = "ENEMY hp=%s role=%s" % [node.get("hp"), node.get("role")]
		elif node is Marker2D:
			kind = "MARK"
		elif node.get_script() != null:
			kind = "AREA " + String(node.get_script().resource_path).get_file()
		if kind != "":
			var g: Vector2 = node.global_position
			var hidden := "" if (node as CanvasItem).is_visible_in_tree() else " (hidden)"
			lines.append("%-28s %-48s at %s d=%d%s" % [node.name, kind, g.round(), int(g.distance_to(p.global_position)), hidden])
	for c in node.get_children():
		if depth < 7:
			_walk_tree(c, depth + 1, lines)

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	if img.get_width() > 960:
		img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	img.save_png(out_dir.path_join(name + ".png"))

func grid() -> WalkGrid:
	if _grid == null or _grid_zone != Zones.current:
		_grid_zone = Zones.current
		_grid = WalkGrid.new(player().get_world_2d(), Zones.current.bounds)
	return _grid

# --- commands ---------------------------------------------------------------------------------
## Runs one command; returns "" or what went wrong.
func run(c: String) -> String:
	var a := c.split(" ", false)
	if a.is_empty():
		return "empty command"
	if a[0] not in ["aim", "click", "wait", "waitfor", "expect", "shot", "winshot", "st", "en", "info", "step", "hold", "roll", "window", "fullscreen"]:
		_clear_route_aim()
	var p := player()
	match a[0]:
		"step":
			_step = c.substr(5).strip_edges()
			out("STEP " + _step)
		"info":
			var lines := []
			_walk_tree(Zones.current, 0, lines)
			out("INFO " + status() + " bounds=%s\n    %s" % [Zones.current.bounds, "\n    ".join(lines)])
		"st":
			out("ST " + status())
		"en":
			var l := []
			for e: Node2D in enemies():
				l.append("%s hp=%s state=%s at %s d=%d" % [e.name, e.get("hp"), e.get("state"), e.global_position.round(), int(e.global_position.distance_to(p.global_position))])
			out("EN " + " | ".join(l))
		"wait":
			await _sleep(float(a[1]))
		"key":
			var code := OS.find_keycode_from_string(a[1])
			if code == KEY_NONE:
				return "no key named '%s'" % a[1]
			await tap(code)
			await _sleep(0.15)
			out("KEY %s" % a[1])
		"hold":
			var dirs := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN,
				"upleft": Vector2(-1, -1), "upright": Vector2(1, -1), "downleft": Vector2(-1, 1), "downright": Vector2(1, 1)}
			if not dirs.has(a[1]):
				return "no direction '%s'" % a[1]
			var from := p.global_position
			hold(dirs[a[1]])
			await _sleep(float(a[2]))
			hold(Vector2.ZERO)
			out("HOLD %s %ss moved %s  %s" % [a[1], a[2], (p.global_position - from).round(), status()])
		"roll":
			await tap(KEY_SPACE)
			out("ROLL rolling=%s charges=%d" % [p.is_rolling(), p.roll_charges])
		"shot":
			await shot(a[1])
			out("SHOT %s  %s" % [a[1], status()])
		"winshot":
			await RenderingServer.frame_post_draw
			get_tree().root.get_texture().get_image().save_png(out_dir.path_join(a[1] + ".png"))
			out("WINSHOT %s %s  %s" % [a[1], get_window().size, status()])
		"window", "fullscreen":
			if a[0] == "window":
				get_window().mode = Window.MODE_WINDOWED
				get_window().size = Vector2i(int(a[1]), int(a[2]))
			else:
				get_window().mode = Window.MODE_FULLSCREEN if a[1] == "on" else Window.MODE_WINDOWED
			for i in 6:
				await get_tree().process_frame
			await _sleep(0.3)
			var main := get_tree().current_scene
			var cam := p.get_viewport().get_camera_2d()
			out("WINDOW %s mode=%d scale=%s picture at %s camera=%s pcam_screen=%s  %s" % [get_window().size,
				get_window().mode, main.get("scale_k"), main.screen.position if main.get("screen") != null else "-",
				cam.get_screen_center_position().round() if cam != null else "-",
				get_tree().root.get_node("PhantomCameraManager").get("screen_size"), status()])
		"goto":
			return await goto(Vector2(float(a[1]), float(a[2])), float(a[3]) if a.size() > 3 else 12.0)
		"door":
			return await goto(Vector2(float(a[1]), float(a[2])), 12.0, a[3])
		"talk":
			return await talk(a[1] if a.size() > 1 else "")
		"buy":
			return await buy(a[1] if a.size() > 1 else "")
		"aim":
			if a.size() != 3 or not a[1].is_valid_float() or not a[2].is_valid_float() or p == null:
				_clear_route_aim()
				return "aim needs x y and a player"
			_route_aim = Vector2(float(a[1]), float(a[2]))
			_route_aim_player = p.get_instance_id()
			_route_aim_zone = Zones.current.get_instance_id() if is_instance_valid(Zones.current) else 0
			if get_tree().paused:
				aim_at(_route_aim)   # an explicit world click still moves once; paused tracking is relinquished below
			_refresh_route_aim()
			await _sleep(0.15)
			out("AIM -> player.aim=%s" % p.aim)
		"click":
			_refresh_route_aim()
			if _route_aim != Vector2.INF:
				await get_tree().physics_frame
			else:
				await get_tree().process_frame
			await click()
			await _sleep(0.1)
			out("CLICK state=%s" % p.state)
		"fight":
			return await fight(float(a[1]) if a.size() > 1 else 90.0)
		"down":
			return await down(float(a[1]) if a.size() > 1 else 40.0)
		"caches":
			# walks over every cache of Glint lying in this zone (where the player went down: core/glint_cache.gd)
			for i in 8:
				var lying := GlintCache.in_zone(SaveGame.data.zone)
				if lying.is_empty():
					break
				var problem := await goto(Vector2(float(lying[0].x), float(lying[0].y)), 10.0)
				await get_tree().create_timer(0.3, true).timeout
				if problem != "" and not GlintCache.in_zone(SaveGame.data.zone).is_empty():
					return "the cache at (%d, %d): %s" % [int(lying[0].x), int(lying[0].y), problem]
			if not GlintCache.in_zone(SaveGame.data.zone).is_empty():
				return "a cache is still lying here"
			out("CACHES picked up; Glint %d" % int(SaveGame.data.glint))
		"hurt":
			return await down(float(a[1]) if a.size() > 1 else 40.0, true)
		"button":
			return await press_button(c.substr(7).strip_edges())
		"tap":
			return await press_button(c.substr(4).strip_edges(), true)
		"pad":
			if a.size() < 2 or not PAD.has(a[1].to_lower()):
				return "no pad button '%s'" % (a[1] if a.size() > 1 else "")
			for down: bool in [true, false]:
				var e := InputEventJoypadButton.new()
				e.button_index = PAD[a[1].to_lower()]
				e.pressed = down
				e.pressure = 1.0 if down else 0.0
				Input.parse_input_event(e)
				await _sleep(0.08)
			await _sleep(0.15)
			out("PAD %s  paused=%s" % [a[1], get_tree().paused])
		"waitfor":
			var t0 := now()
			var want := PackedStringArray(["expect"]) + a.slice(2)
			while expect(want) != "":
				if now() - t0 > float(a[1]):
					return "after %ss: %s" % [a[1], expect(want)]
				await _sleep(0.1)
			out("WAITFOR %s held after %.1fs  %s" % [" ".join(a.slice(2)), now() - t0, status()])
		"defend":
			var at := Vector2(float(a[2]), float(a[3])) if a.size() > 3 else Vector2.INF
			var back := Vector2(float(a[4]), float(a[5])) if a.size() > 5 else Vector2.INF
			return await defend(float(a[1]) if a.size() > 1 else 300.0, at, back)
		"expect":
			var problem := expect(a)
			out(("  ok   %s" % c) if problem == "" else ("  MISS %s: %s" % [c, problem]))
			return problem
		"restart":
			_done = true
			hold(Vector2.ZERO)
			_write("resume.txt", "%d\t%s" % [_next, _step])
			out("RESTART (closing the window; the route carries on at line %d)" % (_next + 1))
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			get_tree().quit(0)
		"end":
			_finish(true, "route finished")
		_:
			return "unknown command"
	return ""

func expect(a: PackedStringArray) -> String:
	if a.size() < 2:
		return "expect needs an assertion"
	var p := player()
	var rest := " ".join(a.slice(2))
	match a[1]:
		"lit":
			if a.size() != 3 or a[2] not in ["yes", "no"]:
				return "expect lit needs yes or no"
			if p == null:
				return "no player for expect lit"
			var lit := Dark.lit(get_tree(), p.global_position)
			return "" if lit == (a[2] == "yes") else "player lit is %s" % lit
		"burning":
			if a.size() != 4 or a[3] not in ["yes", "no"]:
				return "expect burning needs a path and yes or no"
			var path := NodePath(a[2])
			if path.is_absolute() or path.get_subname_count() > 0 or not is_instance_valid(Zones.current):
				return "expect burning needs a Brazier path in the current zone"
			var brazier := Zones.current.get_node_or_null(path) as Brazier
			if brazier == null or not Zones.current.is_ancestor_of(brazier):
				return "no Brazier at '%s'" % a[2]
			return "" if brazier.burning() == (a[3] == "yes") else "Brazier '%s' burning is %s" % [a[2], brazier.burning()]
		"zone":
			return "" if SaveGame.data.zone == a[2] and Zones.current != null and Zones.current.zone_id == a[2] else "the zone is %s" % SaveGame.data.zone
		"quest":
			var st: String = Quests.state(a[2])
			if st != a[3]:
				return "%s is %s" % [a[2], st]
			if a.size() > 4 and Quests.current_step(a[2]).get("id", "") != a[4]:
				return "%s is at step '%s'" % [a[2], Quests.current_step(a[2]).get("id", "")]
		"flag":
			return "" if SaveGame.has_flag(a[2]) else "the flag is not set"
		"noflag":
			return "the flag is set" if SaveGame.has_flag(a[2]) else ""
		"focus":
			return "" if focus_name() == a[2] else "the focus is %s" % focus_name()
		"prompt":
			var shown := str(hud().get("prompt", ""))
			return "" if (shown == "" and a[2] == "none") or shown == rest else "the HUD prompt shows '%s'" % shown
		"hp":
			return "" if p.hp == int(a[2]) else "hp is %d" % p.hp
		"hurt":
			return "" if p.hp > 0 and p.hp < p.max_hp else "hp is %d of %d" % [p.hp, p.max_hp]
		"glint":
			return "" if int(SaveGame.data.glint) == int(a[2]) else "Glint is %d" % int(SaveGame.data.glint)
		"gear":
			return "" if Gear.tier(a[2]) == int(a[3]) else "the %s is at tier %d" % [a[2], Gear.tier(a[2])]
		"hudgear":
			var owned := str(hud().get("gear", ""))
			return "" if owned == rest or (rest == "none" and owned == "") else "the HUD shows gear '%s'" % owned
		"rolls":
			return "" if p.max_rolls == int(a[2]) else "%d roll charges" % p.max_rolls
		"maxhp":
			return "" if p.max_hp == int(a[2]) else "%d hearts in all" % p.max_hp
		"choices":
			var box := get_tree().get_first_node_in_group("dialogue_box")
			var shown: String = " | ".join(box.shown_choices()) if box != null else ""
			if rest == "none":
				return "" if shown == "" else "the dialogue box offers '%s'" % shown
			return "" if shown.to_lower().contains(rest.to_lower()) else "the dialogue box offers '%s'" % shown
		"cached":
			# the Glint lying in caches, everywhere (`expect cached 5`)
			var lying := 0
			for cache: Dictionary in SaveGame.data.caches:
				lying += int(cache.glint)
			return "" if lying == int(a[2]) else "%d Glint lies in %d caches" % [lying, (SaveGame.data.caches as Array).size()]
		"restored":
			return "" if Village.is_restored(a[2]) else "it is not restored"
		"notrestored":
			return "it is restored" if Village.is_restored(a[2]) else ""
		"enemies":
			return "" if enemies().size() == int(a[2]) else "%d enemies are up" % enemies().size()
		"at":
			var d := p.global_position.distance_to(Vector2(float(a[2]), float(a[3])))
			return "" if d <= float(a[4]) else "the player is %d texels from there, at %s" % [int(d), p.global_position.round()]
		"hud":
			var text := "%s: %s" % [hud().get("quest_title", ""), hud().get("quest_step", "")]
			if rest == "none":
				return "" if str(hud().get("quest_title", "")) == "" else "the HUD tracks '%s'" % text
			return "" if text.to_lower().contains(rest.to_lower()) else "the HUD tracks '%s'" % text
		"tag":
			# the test build's corner tag (core/test_build.gd, game.gd): its text, or none when there is no tag
			var tag := get_tree().get_first_node_in_group("test_build_tag") as Label
			var shown_tag := tag.text if tag != null and tag.is_visible_in_tree() else ""
			if rest == "none":
				return "" if shown_tag == "" else "the corner tag says '%s'" % shown_tag
			return "" if shown_tag == rest else "the corner tag says '%s'" % shown_tag
		"banner":
			var banner := str(hud().get("banner", ""))
			if rest == "none":
				return "" if banner == "" else "the banner shows '%s'" % banner
			return "" if banner.to_lower().contains(rest.to_lower()) else "the banner shows '%s'" % banner
		"said":
			var all := "\n".join(_said).to_lower()
			return "" if all.contains(rest.to_lower()) else "the last lines were: %s" % (" | ".join(_said) if _said.size() > 0 else "(nothing)")
		"inview":
			var feet := p.get_global_transform_with_canvas().origin
			var room := Rect2(Vector2.ZERO, Vector2(p.get_viewport().size)).grow(-float(a[2]))
			return "" if room.has_point(feet) else "the player is at %s on the %s picture" % [feet.round(), p.get_viewport().size]
		"aimat":
			# from where the player aims from: 8 world px above the feet (actors/player.gd, _update_aim)
			var to := Vector2(float(a[2]), float(a[3])) - (p.global_position + Vector2(0, -8 * Player.DENSITY))
			var off := absf(rad_to_deg(p.aim.angle_to(to)))
			return "" if off <= float(a[4]) else "the aim %s is %.0f degrees off %s" % [p.aim, off, to.normalized()]
		"fitted":
			var main := get_tree().current_scene
			var win := Vector2(get_window().size)
			var k: float = main.scale_k
			var art: Vector2 = main.screen.size
			var picture := Rect2(main.screen.position, art * k)
			var centred := ((win - art * k) / 2.0).floor()
			if picture.position != centred or not Rect2(Vector2.ZERO, win).encloses(picture):
				return "the picture is %s in a %s window (centred would be %s)" % [picture, win, centred]
		"paused":
			return "" if get_tree().paused == (a[2] == "yes") else "paused is %s" % get_tree().paused
		"setting":
			var value := str(SaveGame.setting(a[2], "(not set)"))
			return "" if a.size() > 3 and value.to_lower() == a[3].to_lower() else "the setting %s is %s" % [a[2], value]
		"raid":
			return "" if Raids.state() == a[2] else "the raid is %s" % Raids.state()
		"raidscreen":
			var screen := get_tree().get_first_node_in_group("raid_screen") as Control
			var up := screen != null and screen.is_visible_in_tree()
			return "" if up == (a[2] == "yes") else "the prepare screen is %s" % ("up" if up else "not up")
		"defences":
			var standing := 0
			for b in get_tree().get_nodes_in_group("raid_defence"):
				if b.has_method("standing") and b.standing():
					standing += 1
			return "" if standing == int(a[2]) else "%d hurdles stand" % standing
		"lantern":
			# the shard lantern during a raid: "unhurt" (and showing no lights), "hurt" (its lights up) or "gone"
			var lamp := get_tree().get_first_node_in_group("raid_lantern") as RaidLantern
			var is_now := "gone" if lamp == null else ("hurt" if lamp.hurt() else "unhurt")
			return "" if is_now == a[2] else "the lantern is %s" % is_now
		"dimmed":
			# what the zone shows, not the flag: the dark pane over the lit lantern's picture (world/raid_night.gd)
			var night := Zones.current.get_node_or_null("RaidNight") as RaidNight
			var dark := night != null and is_instance_valid(night.dimmed) and night.dimmed.is_visible_in_tree()
			return "" if dark == (a[2] == "yes") else "the lantern's glass is %s" % ("dark" if dark else "not dark")
		"anvilcall":
			var night2 := Zones.current.get_node_or_null("RaidNight") as RaidNight
			var struck := night2 != null and is_instance_valid(night2.anvil_call) and night2.anvil_call.is_visible_in_tree()
			return "" if struck else "no spark is at the anvil"
		"battering":
			for c2 in get_tree().get_nodes_in_group("enemy"):
				if c2 is RaidCreature and not c2.dead and c2.blocker is RaidBarricade:
					return ""
			return "no raider is battering a hurdle"
		"wave":
			return "" if Raids.running() and int(Raids.rec().wave) + 1 == int(a[2]) else "the raid is %s at wave %d" % [Raids.state(), int(Raids.rec().wave) + 1]
		"shown":
			# a node of the zone scene by its path (Props/If_cupola_hung/CupolaHung): drawn on screen now or not,
			# as the player sees it (a Conditional hides what its condition does not hold)
			var node := Zones.current.get_node_or_null(NodePath(a[2])) as CanvasItem if Zones.current != null else null
			if node == null:
				return "the zone has no %s" % a[2]
			var vis := node.is_visible_in_tree()
			return "" if vis == (a[3] == "yes") else "%s is %s" % [a[2], "shown" if vis else "hidden"]
		"framed":
			# a picture of the zone by its path (Props/If_cupola_empty/CupolaEmpty): drawn now and wholly on the
			# picture, as the player sees it (its rect through the canvas transform, the camera's position included)
			var pic := Zones.current.get_node_or_null(NodePath(a[2])) as Sprite2D if Zones.current != null else null
			if pic == null:
				return "the zone has no picture %s" % a[2]
			var on: Rect2 = pic.get_global_transform_with_canvas() * pic.get_rect()
			var room := Rect2(Vector2.ZERO, Vector2(pic.get_viewport().size)).grow(-float(a[4]) if a.size() > 4 else 0.0)
			var under := ""
			var h := get_tree().get_first_node_in_group("hud")
			if h != null and h.has_method(&"top_panels"):
				for r: Rect2 in h.top_panels():
					if r.intersects(on):
						under = " under the HUD at %s" % r
			var whole := pic.is_visible_in_tree() and room.encloses(on) and under == ""
			return "" if whole == (a[3] == "yes") else "%s is at %s on the %s picture (%s)%s" % [a[2], on, pic.get_viewport().size,
				"drawn" if pic.is_visible_in_tree() else "hidden", under]
		"marker":
			# an interactable by its path: its "!" drawn now (shown, and Interactable._draw's own test) or not
			var it := Zones.current.get_node_or_null(NodePath(a[2])) as Interactable if Zones.current != null else null
			if it == null:
				return "the zone has no interactable %s" % a[2]
			var drawn := it.is_visible_in_tree() and not it.leaving and it.wants_talk()
			return "" if drawn == (a[3] == "yes") else "%s's marker is %s" % [a[2], "drawn" if drawn else "not drawn"]
		"calm":
			var dr := Zones.current.get_node_or_null(NodePath(a[2])) as Draught if Zones.current != null else null
			if dr == null:
				return "the zone has no draught %s" % a[2]
			var left := dr.until_gust()
			return "" if left >= float(a[3]) else "%.1fs to the next gust (%s)" % [left, dr.state()]
		"repairs":
			var shown := not get_tree().get_nodes_in_group("raid_repair").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty()
			return "" if shown == (a[2] == "yes") else "the repairs are %s" % ("shown" if shown else "not shown")
		"uifocus":
			var owner := get_viewport().gui_get_focus_owner()
			var named := "none" if owner == null else String(owner.name)
			return "" if named == rest else "the focus is on '%s'" % named
		"line":
			var box := get_tree().get_first_node_in_group("dialogue_box")
			var line: String = box.shown_line() if box != null else ""
			if rest == "none":
				return "" if line == "" else "the dialogue box shows '%s'" % line
			return "" if line.to_lower().contains(rest.to_lower()) else "the dialogue box shows '%s'" % line
		_:
			return "unknown expectation '%s'" % a[1]
	return ""

## Walks to `target` round the walls: plans on the walk grid, steers at the furthest point of the plan
## it can see, and plans again as it goes. With `until_zone` it walks until a door takes it there.
func goto(target: Vector2, tol: float, until_zone := "", stop_when := Callable()) -> String:
	var p := player()
	var start := now()
	var zone: String = SaveGame.data.zone
	var from := p.global_position
	var limit := 25.0 + from.distance_to(target) / 30.0
	var g := grid()
	g.forget()
	var plan := PackedVector2Array()
	var plan_t := -99.0
	var last := from
	var last_t := now()
	var stuck := 0
	var no_path := false
	var slack := 0.0
	var interrupted := false
	while now() - start < limit:
		if stop_when.is_valid() and stop_when.call():
			interrupted = true
			break
		if SaveGame.data.zone != zone:
			break
		if not p.is_inside_tree() or Dialogue.busy or get_tree().paused:
			hold(Vector2.ZERO)
			if await _walk_wait(0.1, stop_when):
				interrupted = true
				break
			continue
		var pos := p.global_position
		if until_zone == "" and pos.distance_to(target) <= tol:
			break
		# Rounding a bench can put the archer in a padded grid cell. No sight line
		# starts there, so following the old plan sends it back the way it came.
		var padded_corner := not g.is_free(WalkGrid.cell_of(pos))
		if now() - plan_t > 0.5 or (stop_when.is_valid() and padded_corner):
			plan = g.path(pos, target, maxf(tol - 5.0, 5.0))
			plan_t = now()
			if plan.is_empty():
				no_path = true
				break
		var want := target
		if not plan.is_empty():
			want = plan[0]
			# On a station return, the nearest free centre may be just behind
			# us. Take the first edge around the corner so a rounded key press
			# cannot send us back into the same padded cell beside the lantern.
			if padded_corner and stop_when.is_valid() and plan.size() > 1 and pos.distance_to(want) <= WalkGrid.CELL:
				want = plan[1]
			for i in range(mini(plan.size(), 90) - 1, -1, -1):
				if g.clear_line(pos, plan[i]):
					want = plan[i]
					break
			# Route walks steer to the requested point. A fight returning to
			# its anchor after a down still accepts the last grid centre first.
			var at_end := until_zone == "" and want == plan[plan.size() - 1] and pos.distance_to(want) < 3.0
			if want == plan[plan.size() - 1] and not (_fighting and at_end) and g.clear_line(pos, target):
				want = target
			elif at_end:
				slack = WalkGrid.CELL   # as near as the walk grid gets: a cell's width of grace
				break
		var to := want - pos
		hold(to, to.length() < 9.0)
		# Leaving a padded corner can take less than one cell. A full slow
		# frame overshoots the next free cell and sends us straight back.
		if padded_corner and not _fighting and not stop_when.is_valid():
			await _sleep(0.05, true)
		elif await _walk_wait(0.05, stop_when):
			interrupted = true
			break
		if now() - last_t > 1.0:
			if p.global_position.distance_to(last) < 5.0 and not Dialogue.busy and not p.is_defeated():
				stuck += 1
				if stuck > STUCK_AFTER:
					break
				var side := Vector2(-to.y, to.x).normalized() * (1.0 if stuck % 2 == 1 else -1.0)
				hold(side)
				if await _walk_wait(0.2 + 0.1 * stuck, stop_when):
					interrupted = true
					break
			last = p.global_position
			last_t = now()
	hold(Vector2.ZERO)
	if interrupted:
		out("GOTO %s INTERRUPTED in %.1fs  %s" % [target, now() - start, status()])
		return "walk interrupted"
	var changed: bool = SaveGame.data.zone != zone
	var dist := p.global_position.distance_to(target)
	var ok: bool = (changed and SaveGame.data.zone == until_zone) if until_zone != "" else (not changed and dist <= tol + slack)
	var how := "ok" if ok else ("ZONE-CHANGED" if changed else ("NO-PATH" if no_path else "FAILED"))
	out("%s %s %s in %.1fs walked=%d sidesteps=%d  %s" % ["DOOR" if until_zone != "" else "GOTO", target, how, now() - start, int(from.distance_to(p.global_position)), stuck, status()])
	if ok:
		if changed:
			await _sleep(0.6)   # the new zone's first frames; its doors arm after 0.4 s
		return ""
	if until_zone != "":
		return "walked at the door for %.0fs and the zone is still %s" % [now() - start, SaveGame.data.zone] if not changed else "the door led to %s" % SaveGame.data.zone
	if changed:
		return "a door took the player to %s on the way" % SaveGame.data.zone
	return "%s: stopped %d texels short at %s" % ["the walk grid has no way there" if no_path else "did not arrive", int(dist), p.global_position.round()]

## Ordinary route walks retain their waits; only a guarded defender walk polls during a long sidestep.
func _walk_wait(secs: float, stop_when: Callable) -> bool:
	if not stop_when.is_valid():
		await _sleep(secs)
		return false
	var until := now() + secs
	while now() < until:
		if stop_when.call():
			return true
		await _sleep(minf(0.05, until - now()))
	return stop_when.call()

## The visible button named `what` (its node name, or the start of its text, either case), or null.
func _find_button(node: Node, what: String) -> BaseButton:
	if node is BaseButton and (node as CanvasItem).is_visible_in_tree():
		var b := node as BaseButton
		var text := String(b.get("text")) if b.get("text") != null else ""
		if String(b.name) == what or (text != "" and text.to_lower().begins_with(what.to_lower())):
			return b
	for c in node.get_children():
		var found := _find_button(c, what)
		if found != null:
			return found
	return null

## Moves the mouse onto a button and clicks it with real mouse events, through the pixel screen's scale.
## With `touch`, a finger instead: a screen touch pressed and lifted there, and no mouse at all (the
## engine makes the mouse press of it, as on a phone).
func press_button(what: String, touch := false) -> String:
	_clear_route_aim()
	var b := _find_button(get_tree().root, what)
	if b == null:
		return "no visible button '%s'" % what
	var centre := b.get_global_rect().get_center()      # in the game's 960 x 540 art grid
	var main := get_tree().current_scene
	var screen := centre
	if main != null and main.get("screen") != null:
		screen = main.screen.position + centre * main.scale_k
	if touch:
		for down: bool in [true, false]:
			var t := InputEventScreenTouch.new()
			t.index = 0
			t.pressed = down
			t.position = screen
			Input.parse_input_event(t)
			await _sleep(0.08)
		await _sleep(0.2)
		out("TAP %s  paused=%s" % [what, get_tree().paused])
		return ""
	var move := InputEventMouseMotion.new()
	move.position = screen
	move.global_position = screen
	Input.parse_input_event(move)
	Input.warp_mouse(screen)
	await _sleep(0.1)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = screen
		e.global_position = screen
		Input.parse_input_event(e)
		await _sleep(0.08)
	await _sleep(0.2)
	out("BUTTON %s  raid=%s  %s" % [what, Raids.state(), status()])
	return ""

## Defends a raid's night until it is over (won or lost) or `limit` seconds pass, as a player at the lantern
## would: it holds `station` (default where it stands) and shoots the raider nearest the lantern whenever an
## arrow can reach it (Arrow.walled_off: arrows fly over the hurdles, which are low solids), so it hits them
## where they batter a hurdle it cannot walk through. It walks out only for a raider it cannot hit from where
## it stands, and steps or rolls out of the lane of a telegraphed attack as `fight` does.
## The line of fire is tested feet to feet, where the arrow flies and hits (actors/arrow.gd: the arrow's node
## runs on the ground under the drawn shaft, parallel to the aim from the archer's chest to the target's), so
## a raider backed against a wall is shot like any other.
## With `fallback` given, it holds `station` while a hurdle stands and `fallback` once both are down (a player
## falls back to what they defend). It never chases off after the nearest raider, as `fight` does: the lantern
## falls in seconds once raiders reach it. Point blank it shoots only the toad, which spits from where it stands.
## First cover the lantern against a battering raider, then the archer against a pursuer within COMING,
## nearest first. Otherwise aim at the raider nearest the lantern.
## It never gives ground (backing off, bounded or not, let the raiders take the lantern). Its dodges and walks
## keep clear of open doors (`_door_safe`, as `fight`'s). Each hurt is logged with the raiders near it.
## It fails, saying so, when raiders are up and no arrow has counted for STALL seconds.
const STALL := 30.0
const BESIDE := 60.0
const COMING := 200.0               ## a pursuer this near takes priority over a marcher

## Only a running raid redirects a blow to a hurdle or the lantern. The
## raider's blocker is the actual recipient, even on a dark-lantern retry.
func _raid_blocker(e: Node2D) -> Node2D:
	if e is RaidCreature and e.blocker != null and Raids.running():
		return e.blocker
	return null

func _defend_target(p: Player, es: Array, guard: Vector2) -> Node2D:
	var target: Node2D = null
	for e: Node2D in es:
		var blocker := _raid_blocker(e)
		if blocker != null:
			if blocker is RaidLantern:
				return e
			continue
		if str(e.get("state")) in ["approach", "windup", "attack"] and e.global_position.distance_to(p.global_position) < COMING \
				and (target == null or e.global_position.distance_to(p.global_position) < target.global_position.distance_to(p.global_position)):
			target = e
	if target == null and not es.is_empty():
		target = es[0]
		for e: Node2D in es:
			if e.global_position.distance_to(guard) < target.global_position.distance_to(guard):
				target = e
	return target

## A station walk yields to the same target/threat decisions as the defender, not just any distant foe.
func _defend_walk_stop(p: Player, seen: Dictionary, guard: Vector2, station: Vector2, deadline: float) -> bool:
	if not Raids.running() or now() >= deadline or not is_instance_valid(p) or not p.is_inside_tree() or p.is_defeated():
		return true
	var es := enemies()
	if es.size() != seen.size():
		return true
	for e: Node2D in es:
		if not seen.has(e.get_instance_id()):
			return true
	if not p.is_rolling() and _threat(p) != null:
		return true
	var target := _defend_target(p, es, guard)
	if target == null:
		return false
	# Don't trade the station for the first shot at a marching or battering raider.
	# The station covers it too, and keeps the lane's last turn in sight.
	var space := p.get_world_2d().direct_space_state
	if (target.get("state") == "leash" or (target is RaidCreature and target.blocker != null)) \
			and station.distance_to(target.global_position) <= 320.0 and not Arrow.walled_off(space, station, target.global_position):
		return false
	var d := p.global_position.distance_to(target.global_position)
	return (d <= BESIDE and str(target.get("role")) == "shooter") \
		or (d <= 320.0 and not Arrow.walled_off(space, p.global_position, target.global_position))

func _defend_walk(p: Player, station: Vector2, tol: float, deadline: float, guard: Vector2) -> void:
	var seen := {}
	for e: Node2D in enemies():
		seen[e.get_instance_id()] = true
	await goto(station, tol, "", func() -> bool: return _defend_walk_stop(p, seen, guard, station, deadline))

func defend(limit: float, station := Vector2.INF, fallback := Vector2.INF) -> String:
	_clear_route_aim()
	var p := player()
	var start := now()
	if station == Vector2.INF:
		station = p.global_position
	var shots := 0
	var rolls := 0
	var hurt0 := _hurt
	var g := grid()
	var held := station
	var hurt_seen := _hurt
	_landed_t = now()
	while now() - start < limit and Raids.running():
		if get_tree().paused:
			hold(Vector2.ZERO)
			return "game paused during fight"
		if not p.is_inside_tree() or p.is_defeated():
			hold(Vector2.ZERO)
			await _sleep(0.2)
			continue
		var es := enemies()
		var lantern := get_tree().get_first_node_in_group("raid_lantern") as Node2D
		var guard := lantern.global_position if lantern != null else station
		if es.is_empty():
			_landed_t = now()                          # between waves nothing is there to hit
			if p.global_position.distance_to(station) > 30.0:
				await _defend_walk(p, station, 20.0, start + limit, guard)
			else:
				hold(Vector2.ZERO)
				await _sleep(0.2)
			continue
		# Keep aiming at the lantern's attacker even while dodging a pursuer.
		var target := _defend_target(p, es, guard)
		var threat := _threat(p)
		if threat != null and not p.is_rolling():
			var dir := _attack_dir(threat, p)
			var rel := p.global_position - threat.global_position
			var side := rel - dir * rel.dot(dir)
			side = side.normalized() if side.length() > 2.0 else dir.orthogonal()
			# Return towards the last station to avoid drifting to the forge.
			# While the lantern takes blows, dodge towards it instead. From
			# the far side of the station the bow can be too slow to save it.
			var at_fallback := lantern != null and station == fallback
			var covering := at_fallback and _raid_blocker(target) is RaidLantern
			var back := (guard if covering else station) - p.global_position
			if at_fallback and _key_direction(side).dot(back) < 0.0:
				side = -side
			if not g.is_free(WalkGrid.cell_of(p.global_position + side * 60.0)):
				# A bench can block the diagonal. Try the adjacent keys on
				# this side of the strike before reversing away from the lamp.
				var around := _key_direction(side).rotated(signf(side.cross(back)) * PI / 4.0)
				if covering and g.is_free(WalkGrid.cell_of(p.global_position + around * 60.0)):
					side = around
				else:
					side = -side
			side = _door_safe(p.global_position, side, DODGE_REACH)   # never dodge towards a door (as fight)
			hold(side)
			if p.roll_charges > 0:
				await _sleep(0.03)
				await tap(KEY_SPACE)
				rolls += 1
				await _sleep(0.28)
			else:
				await _sleep(0.12)
			continue
		# the station: by the street's mouth while a hurdle stands; once both are down, beside the lantern, where
		# the lane's last leg and the strike spot are in sight
		var night := Zones.current.get_node_or_null("RaidNight") as RaidNight
		var standing := false
		if night != null:
			for b: RaidBarricade in night.barricades:
				if is_instance_valid(b) and b.standing():
					standing = true
		station = held if standing or fallback == Vector2.INF else fallback
		# hurt: say by whom, so a lost night can be read from the log
		if _hurt != hurt_seen:
			hurt_seen = _hurt
			var near := []
			for e: Node2D in es:
				if e.global_position.distance_to(p.global_position) < 200.0:
					near.append("%s %s %d" % [e.name, e.get("state"), int(e.global_position.distance_to(p.global_position))])
			out("  defend: hurt at %s by one of [%s]" % [p.global_position.round(), ", ".join(near)])
		if now() - _landed_t > STALL:
			hold(Vector2.ZERO)
			return "no arrow has counted for %.0fs with %d raiders up: %s %s at %s, the archer at %s" % [
				STALL, es.size(), target.name, target.get("state"), target.global_position.round(), p.global_position.round()]
		var space := p.get_world_2d().direct_space_state
		var aim := target.global_position + Vector2(0, -24)
		var d := p.global_position.distance_to(target.global_position)
		var point_blank := d <= BESIDE and str(target.get("role")) == "shooter"
		if point_blank or (d <= 320.0 and not Arrow.walled_off(space, p.global_position, target.global_position)):
			hold(Vector2.ZERO)
			if not _aim_for_fight(aim):
				hold(Vector2.ZERO)
				return "no HUD-clear fight aim"
			if not p.is_shooting() and not p.is_rolling():
				await click()
				shots += 1
			await _sleep(0.05)
			continue
		# out of reach from here: to whichever station it can be hit from (this one first), else after it
		# Once both hurdles are down the street's mouth is no station any more: a raider still marching up the
		# street (state "leash") is waited for at the lantern's station, where the lane's end is in reach, and
		# not walked back to (the walk there and back gave the lantern away)
		var goal := target.global_position
		var stations: Array[Vector2] = [station]
		if standing:
			stations.append_array([held, fallback])
		for st: Vector2 in stations:
			if st != Vector2.INF and st.distance_to(target.global_position) <= 320.0 \
					and not Arrow.walled_off(space, st, target.global_position):
				goal = st
				break
		if goal == target.global_position and not standing and fallback != Vector2.INF and str(target.get("state")) == "leash":
			if p.global_position.distance_to(fallback) > 30.0:
				await _defend_walk(p, fallback, 24.0, start + limit, guard)
			else:
				hold(Vector2.ZERO)
				await _sleep(0.1)
			continue
		if goal != target.global_position and p.global_position.distance_to(goal) > 30.0:
			# to that station with the routes' own walker (plans round the well, sidesteps when stuck)
			await _defend_walk(p, goal, 24.0, start + limit, guard)
			continue
		var plan := g.path(p.global_position, goal, 30.0)
		var want := goal
		for i in range(mini(plan.size(), 60) - 1, -1, -1):
			if g.clear_line(p.global_position, plan[i]):
				want = plan[i]
				break
		hold(_door_safe(p.global_position, want - p.global_position, 40.0))
		await _sleep(0.15)
	hold(Vector2.ZERO)
	out("DEFEND %.1fs raid=%s shots=%d rolls=%d hurt=%d  %s" % [now() - start, Raids.state(), shots, rolls, _hurt - hurt0, status()])
	if Raids.running():
		return "the night was still on after %.0fs" % limit
	return ""

## Presses E at the focus and on through every line. Fails when nothing is in reach.
func talk(expected: String) -> String:
	_clear_route_aim()
	var p := player()
	if p.focus == null or not is_instance_valid(p.focus):
		out("TALK no focus  " + status())
		return "nothing is in reach (no prompt)"
	var who := focus_name()
	if expected != "" and who != expected:
		return "the thing in reach is %s" % who
	var presses := 0
	var start := now()
	_said.clear()
	await tap(KEY_E)
	presses += 1
	await _sleep(0.4)
	while Dialogue.busy and presses < 80:
		await tap(KEY_E)
		presses += 1
		await _sleep(0.3)
	await _sleep(0.25)
	out("TALK %s presses=%d %.1fs\n    %s\n    -> %s" % [who, presses, now() - start, "\n    ".join(_said), status()])
	if Dialogue.busy:
		return "the dialogue did not close after %d presses" % presses
	return ""

## `talk`, but at the offer at the talk's end (its answers on the box) it clicks Buy as a player would.
func buy(expected: String) -> String:
	_clear_route_aim()
	var p := player()
	if p.focus == null or not is_instance_valid(p.focus):
		return "nothing is in reach (no prompt)"
	var who := focus_name()
	if expected != "" and who != expected:
		return "the thing in reach is %s" % who
	var box := get_tree().get_first_node_in_group("dialogue_box")
	var glint0 := int(SaveGame.data.glint)
	_said.clear()
	await tap(KEY_E)
	await _sleep(0.4)
	var presses := 1
	while Dialogue.busy and box.shown_choices().is_empty() and presses < 80:
		await tap(KEY_E)
		presses += 1
		await _sleep(0.3)
	var offered := " | ".join(box.shown_choices())
	if offered == "":
		return "no offer at the end of the talk (%s)" % "\n    ".join(_said)
	shot("buy_" + who.to_lower())
	var problem := await press_button("Buy")
	await _sleep(0.6)
	out("BUY %s presses=%d offered '%s'  Glint %d -> %d\n    %s\n    -> %s" % [who, presses, offered, glint0,
		int(SaveGame.data.glint), "\n    ".join(_said), status()])
	if problem != "":
		return problem
	if Dialogue.busy and not box.shown_choices().is_empty():
		return "Buy did not take (greyed out?): '%s'" % offered
	return "" if int(SaveGame.data.glint) < glint0 else "nothing was paid ('%s')" % offered

## The direction an enemy's telegraphed attack will go: mosslings lock `attack_dir` when they wind up,
## the Undercroft's creatures lock `facing`; anything else is taken to come straight at the player.
func _attack_dir(e: Node2D, p: Node2D) -> Vector2:
	for prop: String in ["attack_dir", "facing"]:
		var v: Variant = e.get(prop)
		if v is Vector2 and (v as Vector2).length() > 0.1:
			return (v as Vector2).normalized()
	return e.global_position.direction_to(p.global_position)

## The enemy about to hit the player, if any: winding up or striking, with the player in its lane.
func _threat(p: Node2D) -> Node2D:
	var worst: Node2D = null
	var worst_d := 1e9
	for e: Node2D in enemies():
		if _raid_blocker(e) != null:
			continue
		var st := str(e.get("state"))
		if st != "windup" and st != "lunge" and st != "attack" and st != "act":
			continue
		var boss := e.get("arena") != null
		var rel := p.global_position - e.global_position
		var dir := _attack_dir(e, p)
		var along := rel.dot(dir)
		var across := absf(rel.cross(dir))
		var d := rel.length()
		var in_lane := along > -24.0 and along < (460.0 if boss else (360.0 if str(e.get("role")) == "shooter" else 150.0)) \
			and across < (70.0 if boss else 44.0)
		if (in_lane or (boss and d < 150.0)) and d < worst_d:
			worst = e
			worst_d = d
	return worst

## The triggers of the zone's open doors, made global and grown by DOOR_MARGIN. A door takes whoever enters
## it (world/door.gd), mid-fight too, as it should: a player may leave a fight that way. The fight pilot must
## not do it by accident, and its dodges did: the meadow camp is some 200 texels from the door to Crossroads,
## and a roll and the steps after it carry the player about 140 (12 Nov).
func _door_rects() -> Array[Rect2]:
	if _doors_zone != Zones.current:
		_doors_zone = Zones.current
		_doors = []
		var todo: Array[Node] = []
		if Zones.current != null:
			todo.append(Zones.current)
		while not todo.is_empty():
			var n: Node = todo.pop_back()
			if n is Door:
				_doors.append(n)
			todo.append_array(n.get_children())
	var rects: Array[Rect2] = []
	for d in _doors:
		if not is_instance_valid(d) or not (d as Door).is_open():
			continue
		for s in (d as Node).get_children():
			var cs := s as CollisionShape2D
			if cs != null and cs.shape != null and not cs.disabled:
				rects.append((cs.global_transform * cs.shape.get_rect()).grow(DOOR_MARGIN))
	if _fighting:
		rects.append_array(_avoid_lanes)      # a draught's lane the fight is not in counts as a door (fight)
	return rects

## Whether going `reach` texels from `from` along `dir` comes near a door. A door the player already stands
## near only counts when `dir` leads closer to it.
func _door_on_way(from: Vector2, dir: Vector2, reach: float, rects: Array[Rect2]) -> bool:
	if dir.length() < 0.001:
		return false
	var n := dir.normalized()
	for r: Rect2 in rects:
		if r.has_point(from):
			if n.dot(from - r.get_center()) <= 0.0:
				return true
			continue
		var t := 0.0
		while t <= reach:
			if r.has_point(from + n * t):
				return true
			t += 6.0
	return false

## `dir` when going that way for `reach` texels keeps clear of the doors; otherwise the nearest turn of it
## that does and is open ground; otherwise straight away from the nearest door.
func _door_safe(from: Vector2, dir: Vector2, reach: float, keyboard := true) -> Vector2:
	var rects := _door_rects()
	# Defenders and dark fights check the keys they will send. Ordinary fights
	# check the original ray and its turns before hold() chooses any keys.
	if rects.is_empty() or not _door_on_way(from, _key_direction(dir) if keyboard else dir, reach, rects):
		return dir
	_door_turns += 1
	var g := grid()
	for turn: float in [PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, 3.0 * PI / 4.0, -3.0 * PI / 4.0, PI]:
		var d := dir.normalized().rotated(turn)
		if keyboard:
			d = _key_direction(d)
		if not _door_on_way(from, d, reach, rects) and g.is_free(WalkGrid.cell_of(from + d * minf(reach, 60.0))):
			return d
	return _away_from_doors(from, rects)

## Texels from `at` to the nearest open door's trigger (its own rect, without the margin); 1e9 with none.
func _door_gap(at: Vector2) -> float:
	var gap := 1e9
	for r: Rect2 in _door_rects():
		var raw := r.grow(-DOOR_MARGIN)
		gap = minf(gap, at.distance_to(at.clamp(raw.position, raw.end)))
	return gap

func _away_from_doors(from: Vector2, rects: Array) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1e9
	for r: Rect2 in rects:
		var d := from.distance_to(r.get_center())
		if d < best_d:
			best_d = d
			best = r.get_center().direction_to(from)
	return best

## A moving wall (a coal tub) changes the grid's cached probes AND the flood taken at the start of
## the fight. Refresh the cheap probes for targeting and steering. Only flood again if the fight
## would otherwise end with live enemies left: a free cell behind a closed gate still does not count.
static func _fight_targets(g: WalkGrid, ground: Dictionary, at: Vector2, live: Array, moving_walls: bool) -> Array:
	if moving_walls:
		g.forget()
	var reachable := func(e: Node2D) -> bool: return ground.has(g.nearest_free(e.global_position, 40.0))
	var targets := live.filter(reachable)
	if moving_walls and targets.is_empty() and not live.is_empty():
		ground.clear()
		ground.merge(g.reachable(at))
		targets = live.filter(reachable)
	return targets

## The Foreman rolls horizontally. Step clear of the whole boiler on the lane it locked at the
## tell, even if it would now pick a different one. Leave a little room at both the coal and the wheels.
static func _engine_step(at: Vector2, engine: ForemanEngine) -> Vector2:
	if engine.state != "tell" and engine.state != "roll":
		return Vector2.ZERO
	var body := engine.body_box(engine.lane_end(engine.lane, engine.side))
	var margin := ForemanEngine.PLAYER_R + 12.0
	var above := body.position.y + ForemanEngine.PLAYER_UP - margin
	var below := body.end.y + ForemanEngine.PLAYER_UP + margin
	if at.y <= above or at.y >= below:
		return Vector2.ZERO
	var arena := engine.arena_global().grow(-margin)
	if above < arena.position.y:
		return Vector2.DOWN
	if below > arena.end.y or at.y - above < below - at.y:
		return Vector2.UP
	return Vector2.DOWN

## The chamber and the circle's dark round share the same fight (test_the_barrow_played.gd).
## Stay with a flame from spark to low warning, then walk to the next bowl. The passage behind
## us is outside the creatures' leash, and a nearer bowl beyond a sealed gate is no use either.
static func _fight_brazier(at: Vector2, foe: DarkCreature, g: WalkGrid, ground: Dictionary) -> Brazier:
	var best: Brazier = null
	var rank := 3
	for source in Dark.sources(foe.get_tree()):
		var b := source as Brazier
		if b == null or not b.is_visible_in_tree() or b.global_position.distance_to(foe.home) > SliceEnemy.LEASH:
			continue
		if not b.usable() and not b.burning() and b.state != "kindling":
			continue
		var priority := 2 if b.low() else (1 if b.can_light() else 0)
		if priority > rank or (priority == rank and at.distance_to(b.global_position) >= at.distance_to(best.global_position)):
			continue
		if ground.has(g.nearest_free(b.global_position, 30.0)):
			best = b
			rank = priority
	return best

## Arrows fly over a low bowl, feet do not. Step round it on the way to a prompt or a stand.
static func _around_bowls(at: Vector2, goal: Vector2, tree: SceneTree) -> Vector2:
	var to := goal - at
	if to.length() < WalkGrid.CELL:
		return Vector2.ZERO
	var dir := to.normalized()
	for b in tree.get_nodes_in_group("brazier"):
		var rel: Vector2 = b.global_position + Vector2(0, -9) - at
		var along := rel.dot(dir)
		if along > 0.0 and along < minf(to.length(), Interactable.REACH):
			var side := dir * along - rel
			if side.length() < 30.0:
				return dir * 0.5 + (side.normalized() if side.length() > 0.5 else dir.orthogonal())
	return dir

## A clear endpoint can hide a bowl in front of it. Check both keyboard paths
## to the first obstacle, keeping the current sidestep if they tie.
static func _dark_dodge(at: Vector2, side: Vector2, g: WalkGrid) -> Vector2:
	var stride := _key_direction(side) * WalkGrid.CELL
	for i in range(1, 1 + ceili(60.0 / WalkGrid.CELL)):
		var ahead := g.is_free(WalkGrid.cell_of(at + stride * i))
		var back := g.is_free(WalkGrid.cell_of(at - stride * i))
		if not ahead or not back:
			return -side if back else side
	return side

## Aim at a lit body first. The one useful glance is a shot at sleeping eyes within hearing,
## to bring them into the light. Don't shoot into the circle's prelude while they cannot wake.
static func _dark_shot(at: Vector2, foes: Array, b: Brazier) -> DarkCreature:
	var lit: DarkCreature = null
	var sleeper: DarkCreature = null
	var awake := false
	for foe: DarkCreature in foes:
		if not foe.can_process():
			continue
		if foe.state != "idle":
			awake = true
		var d := at.distance_to(foe.global_position)
		if d > SliceEnemy.WAKE:
			continue
		if foe.in_light():
			if lit == null or d < at.distance_to(lit.global_position):
				lit = foe
		elif sleeper == null or d < at.distance_to(sleeper.global_position):
			sleeper = foe
	# The target's body is what must be lit. Even after a dodge, or when the next
	# bowl is cold, a lit target is fair game. Save the wake-up shot for our own light.
	if lit != null or awake:
		return lit
	return sleeper if b.burning() and at.distance_to(b.global_position) <= b.radius + 30.0 else null

## One action after the shared door and dodge checks. Returns shots tried, or -1 for a blocked aim.
func _dark_turn(p: Player, near: DarkCreature, targets: Array, g: WalkGrid, ground: Dictionary) -> int:
	var at := p.global_position
	var b := _fight_brazier(at, near, g, ground)
	if b == null or p.is_rolling():
		hold(Vector2.ZERO)
		return 0
	var goal := b.global_position
	if b.can_light() and p.focus == b:
		hold(Vector2.ZERO)
		# A render timer can expire in the same frame as the press, before the player reads E.
		await tap(KEY_E, true)
		return 0
	var foes := targets.filter(func(e: Node) -> bool: return e is DarkCreature)
	var shot := _dark_shot(at, foes, b)
	if shot != null:
		hold(Vector2.ZERO)
		if p.is_shooting():
			return 0
		if not _aim_for_fight(shot.global_position + Vector2(0, -24)):
			return -1
		await click()
		return 1
	if not b.can_light():
		# Draw attackers through the light. If none have noticed us, approach the
		# near edge of the flame so a shot will be heard.
		var centre := Vector2.ZERO
		var awake := 0
		for foe: DarkCreature in foes:
			if foe.state != "idle":
				centre += foe.global_position
				awake += 1
		if awake > 0:
			goal += (centre / float(awake)).direction_to(goal) * 48.0
		elif b.burning() and near.can_process():
			goal += goal.direction_to(near.global_position) * (b.radius - 30.0)
		else:
			goal += goal.direction_to(at) * 48.0
	var step := _around_bowls(at, goal, get_tree())
	# A dodge can carry us behind a wall beside the passage. If the next
	# stride into the prompt is blocked, follow the walk grid out of the corner.
	if b.can_light() and not g.is_free(WalkGrid.cell_of(at + _key_direction(step) * WalkGrid.CELL * 2.0)):
		var plan := g.path(at, goal, Interactable.REACH - WalkGrid.CELL)
		if plan.size() > 1:
			step = plan[mini(2, plan.size() - 1)] - at
	hold(_door_safe(at, step, 40.0))
	return 0

## Old Fang bites only at the spot he marked at the crouch. There is time to walk clear
## even in phase two. Pick a straight run from that fixed spot, favouring the hall's middle.
static func _fang_step(at: Vector2, fang: OldFang, g: WalkGrid) -> Vector2:
	if at.distance_to(fang.spot) >= OldFang.BITE_RADIUS + 12.0:
		return Vector2.ZERO
	var room := fang.arena_global()
	var best := Vector2.ZERO
	var nearest := INF
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var end := fang.spot + dir * (OldFang.BITE_RADIUS + 24.0)
		var d := end.distance_to(room.get_center())
		if d < nearest and room.has_point(end) and g.clear_line(fang.spot, end):
			nearest = d
			best = dir
	return best

## Bait a landing in the light. Wait on the edge facing the next prompt so there is time
## to cross and strike it during the howl, then let it catch before he lands. After the
## roar every bowl is cold: dodge that first dark lunge too, then light one on recovery.
func _fang_turn(p: Player, fang: OldFang, g: WalkGrid) -> int:
	var at := p.global_position
	if p.is_rolling():
		hold(Vector2.ZERO)
		return 0
	if not fang.player_in_arena():
		hold(_door_safe(at, fang.arena_global().get_center() - at, 40.0))
		return 0
	if fang.state == "windup" or fang.state == "lunge":
		hold(_door_safe(at, _fang_step(at, fang, g), OldFang.BITE_RADIUS + 24.0))
		return 0
	if fang.is_dazzled():
		hold(Vector2.ZERO)
		var draw := p.sprite.duration("primary") / p.draw_speed
		if p.is_shooting() or fang.elapsed + draw >= OldFang.DAZZLE[fang.phase_index()]:
			return 0
		var flame := fang.nearest_burning(fang.global_position)
		if flame == null or (not flame.steady and flame.left <= draw):
			return 0   # his light going out ends the dazzle early
		if not _aim_for_fight(fang.global_position + Vector2(0, -18)):
			return -1
		await click()
		return 1
	var light: Brazier = null
	var next: Brazier = null
	for b in fang.braziers():
		if fang.state == "howl" and b == fang.howl_target:
			continue
		if (b.burning() and not b.low()) or b.state == "kindling":
			if light == null or at.distance_to(b.global_position) < at.distance_to(light.global_position):
				light = b
		elif b.usable() and (next == null or at.distance_to(b.global_position) < at.distance_to(next.global_position)):
			next = b
	var goal := at
	if light != null:
		var toward := next.global_position if next != null else at
		goal = light.global_position + light.global_position.direction_to(toward) * (light.radius - 12.0)
	elif next != null:
		if p.focus == next:
			hold(Vector2.ZERO)
			await tap(KEY_E)
			return 0
		goal = next.global_position
	hold(_door_safe(at, _around_bowls(at, goal, get_tree()), 40.0))
	return 0

func _set_fight_lanes(at: Vector2, live: Array) -> void:
	# a draught's lane that neither the player nor any enemy stands in is kept out of, as a door is: a dodge into
	# the ice caves' gallery got the pilot shoved down it, away from the fight, every gust
	_avoid_lanes.clear()
	var dark := live.any(func(e: Node2D) -> bool: return e is DarkCreature)
	for d in Zones.current.find_children("*", "Draught", true, false) if Zones.current != null else []:
		# CircleTrial switches the Frostline wind off for the dark round. Its old lane
		# would cut the pilot off from both western cup stones for the entire fight.
		if dark and not d.can_process():
			continue
		var lane := (d as Draught).lane_rect()
		if lane.has_point(at) or live.any(func(e: Node2D) -> bool: return lane.has_point(e.global_position)):
			continue
		_avoid_lanes.append(lane.grow(24.0))

## Fights whatever is near: aims the mouse at the nearest enemy and clicks, steps or rolls sideways out
## of the lane of a telegraphed attack, closes in when out of range or when a wall is in the way.
## In the dark it lights a brazier with E and draws the creatures through its light.
## Downed, it walks back to where the fight began and goes on (up to MAX_DOWNS times; the log counts
## them). It never dodges or closes in towards a door, and steps out of DOOR_MARGIN of one first, except
## that the Thornback's arena rule wins over a door, the walk back after being downed does not steer
## round doors, and when every turn is blocked it goes straight away from the nearest door (`_door_safe`).
## Ends when no enemy that can be walked to is left in the zone, or after `limit` seconds (a failure).
func fight(limit: float) -> String:
	_clear_route_aim()
	var p := player()
	var start := now()
	var hurt0 := _hurt
	var downs0 := _downs
	var seen_downs := _downs
	var n0 := enemies().size()
	var shots := 0
	var rolls := 0
	var zone: String = SaveGame.data.zone
	var anchor := p.global_position
	var g := grid()
	g.forget()
	# an icicle brought down mid-fight (world/icicle.gd) is a new solid: plan round it from then on
	for ic in Zones.current.find_children("*", "Icicle", true, false) if Zones.current != null else []:
		if not (ic as Icicle).fell.is_connected(_forget_grid):
			(ic as Icicle).fell.connect(_forget_grid)
	var ground := g.reachable(p.global_position)   # enemies behind a closed wall are not this fight's
	var moving_walls := Zones.current != null and not Zones.current.find_children("*", "AnimatableBody2D", true, false).is_empty()
	_set_fight_lanes(p.global_position, enemies())
	_boss_attacks = 0
	_boss_rolled_for = -1
	_boss_last = ""
	var left := n0
	var turns0 := _door_turns
	_fight_gap = 1e9
	_fighting = true
	while now() - start < limit and SaveGame.data.zone == zone:
		if get_tree().paused:
			hold(Vector2.ZERO)
			_fighting = false
			return "game paused during fight"
		if _downs != seen_downs:
			seen_downs = _downs
			if _downs - downs0 > MAX_DOWNS:
				break
			hold(Vector2.ZERO)
			await _sleep(1.2)
			out("  fight: downed (%d), walking back to %s" % [_downs - downs0, anchor.round()])
			await goto(anchor, 30.0)
			g.forget()
			continue
		if not p.is_inside_tree() or p.is_defeated():
			hold(Vector2.ZERO)
			await _sleep(0.2)
			continue
		var near: Node2D = null
		var best := 1e9
		var targets := _fight_targets(g, ground, p.global_position, enemies(), moving_walls)
		left = targets.size()
		for e: Node2D in targets:
			var d: float = e.global_position.distance_to(p.global_position)
			if d < best:
				best = d
				near = e
		if near == null:
			break
		if near is OldFang:
			var fired := await _fang_turn(p, near, g)
			if fired < 0:
				hold(Vector2.ZERO)
				_fighting = false
				return "no HUD-clear fight aim"
			shots += fired
			await _sleep(0.04)
			continue
		if near is ForemanEngine:
			var engine := near as ForemanEngine
			hold(_door_safe(p.global_position, _engine_step(p.global_position, engine), 40.0, false))
			# Finish the shot before it shunts again, so the next locked lane can be dodged on foot.
			if engine.is_stuck() and not p.is_rolling() and not p.is_shooting() \
					and engine.elapsed + p.sprite.duration("primary") / p.draw_speed < ForemanEngine.STUCK:
				if not _aim_for_fight(engine.global_position + Vector2(0, -24)):
					hold(Vector2.ZERO)
					_fighting = false
					return "no HUD-clear fight aim"
				await click()
				shots += 1
			await _sleep(0.04)
			continue
		if near is RimeWyrm:
			var wyrm_rolls := await _wyrm_turn(p, near as RimeWyrm)
			if wyrm_rolls < 0:
				hold(Vector2.ZERO)
				_fighting = false
				return "no HUD-clear fight aim"
			rolls += wyrm_rolls
			continue
		if near is Thornback:
			var boss_rolls := await _boss_turn(p, near as Thornback)
			if boss_rolls < 0:
				hold(Vector2.ZERO)
				_fighting = false
				return "no HUD-clear fight aim"
			rolls += boss_rolls
			continue
		if not near is DarkCreature and not _aim_for_fight(near.global_position + Vector2(0, -24)):
			hold(Vector2.ZERO)
			_fighting = false
			return "no HUD-clear fight aim"
		var out_of_door := _away_from_doors(p.global_position, _door_rects().filter(
			func(r: Rect2) -> bool: return r.has_point(p.global_position)))
		if out_of_door != Vector2.ZERO and not p.is_rolling():
			_door_turns += 1
			hold(out_of_door)   # too near a door: out of its margin before anything else
			await _sleep(0.12)
			continue
		var lee := _out_of_draught(p, g, near is DarkCreature)
		if lee != Vector2.ZERO and not p.is_rolling():
			hold(lee)                # a gust is coming and the player stands in its lane: out of it first
			await _sleep(0.12)
			continue
		var threat := _threat(p)
		if threat != null and not p.is_rolling():
			# out of the lane, to the side the player is already on (or the one with room)
			var dir := _attack_dir(threat, p)
			var rel := p.global_position - threat.global_position
			var side := (rel - dir * rel.dot(dir))
			side = side.normalized() if side.length() > 2.0 else dir.orthogonal()
			if threat is DarkCreature:
				side = _dark_dodge(p.global_position, side, g)
			elif not g.is_free(WalkGrid.cell_of(p.global_position + side * 60.0)):
				side = -side
			side = _door_safe(p.global_position, side, DODGE_REACH, threat is DarkCreature)
			hold(side)
			# In a pool of light, sidestep early. A full roll at every tell carries us out of it.
			var dark := threat as DarkCreature
			var roll := p.is_shooting() or str(threat.get("state")) != "windup" or threat.get("arena") != null or p.roll_charges == p.max_rolls
			if dark != null:
				roll = dark.state != "windup" or dark.windup_time() - dark.elapsed <= 0.2
			if roll and p.roll_charges > 0:
				await _sleep(0.03)
				await tap(KEY_SPACE)
				rolls += 1
				await _sleep(0.28)
			else:
				await _sleep(0.12)
			continue
		if near is DarkCreature:
			var fired := await _dark_turn(p, near, targets, g, ground)
			if fired < 0:
				hold(Vector2.ZERO)
				_fighting = false
				return "no HUD-clear fight aim"
			shots += fired
			await _sleep(0.05)
			continue
		var sight := g.clear_line(p.global_position, near.global_position) or best < 40.0
		if best > 330.0 or not sight:
			var plan := g.path(p.global_position, near.global_position, 40.0)
			var want := near.global_position
			for i in range(mini(plan.size(), 60) - 1, -1, -1):
				if g.clear_line(p.global_position, plan[i]):
					want = plan[i]
					break
			hold(_door_safe(p.global_position, want - p.global_position, 40.0, false))
			await _sleep(0.15)
			continue
		hold(Vector2.ZERO)
		if not p.is_shooting() and not p.is_rolling():
			await click()
			shots += 1
		await _sleep(0.05)
	hold(Vector2.ZERO)
	_fighting = false
	var gap := _fight_gap
	out("FIGHT %.1fs enemies %d -> %d shots=%d rolls=%d hurt=%d downs=%d door_turns=%d nearest_door=%s  %s" % [now() - start, n0, enemies().size(), shots, rolls, _hurt - hurt0, _downs - downs0, _door_turns - turns0, ("%d" % gap) if gap < 1e8 else "none", status()])
	if SaveGame.data.zone != zone:
		return "the zone changed during the fight"
	if _downs - downs0 > MAX_DOWNS:
		return "downed %d times in one fight" % (_downs - downs0)
	if now() - start >= limit:
		return "%d enemies were still near after %.0fs" % [left, limit]
	return ""

## One turn of the fight against the Thornback (bosses/thornback.gd), which the general pilot above loses:
## it now charges a player who stays close and heals 3 s after the player has left its arena. Rolls across
## a charge as it commits or arrives, away from a slam, across a thorn; keeps 170 to 320 texels off and
## inside the arena (outside it its arrows glance); shoots when it is standing still. Returns the rolls,
## or -1 when the unchanged aim ray has no HUD-clear click point.
func _boss_turn(p: Node2D, b: Thornback) -> int:
	var st := b.state
	if st == "windup" and _boss_last != "windup":
		_boss_attacks += 1
	_boss_last = st
	var to := p.global_position - b.global_position
	var d := to.length()
	var want := Vector2.ZERO
	if st == "windup" and b.attack == "charge" and d < 150.0 and b.elapsed >= b.windup_time - 0.12:
		want = to.normalized().rotated(1.4)
	elif st == "act" and b.attack == "charge" and d < 135.0:
		want = b.aim.rotated(1.5708 if b.aim.cross(to) > 0.0 else -1.5708)
	elif st == "windup" and b.attack == "slam" and d < 130.0 and b.elapsed >= b.windup_time - 0.3:
		want = to.normalized()
	else:
		for th: Node in b.thorns:
			if is_instance_valid(th):
				var rel: Vector2 = p.global_position + Vector2(0, -4) - (th as Node2D).global_position
				var dir: Vector2 = th.get("direction")
				if rel.length() < 55.0 and rel.dot(dir) > 0.0 and absf(dir.cross(rel)) < 24.0:
					want = dir.rotated(1.5708 if dir.cross(rel) > 0.0 else -1.5708)
	var arena := Rect2(b.arena.position + b._zone_origin(), b.arena.size)   # texels in the zone, made global
	var centre := arena.get_center() if arena.size != Vector2.ZERO else b.global_position
	if want != Vector2.ZERO and _boss_attacks != _boss_rolled_for and p.roll_charges > 0 and not p.is_rolling():
		want = _door_safe(p.global_position, want, DODGE_REACH, false)   # never towards a door; the arena still wins
		if arena.size != Vector2.ZERO and not arena.grow(-20.0).has_point(p.global_position + want * 100.0):
			want = -want if arena.grow(-20.0).has_point(p.global_position - want * 100.0) else (centre - p.global_position).normalized()
		if b.attack != "volley":
			_boss_rolled_for = _boss_attacks
		hold(want)
		await _sleep(0.03)
		await tap(KEY_SPACE)
		await _sleep(0.3)
		hold(Vector2.ZERO)
		return 1
	if not _aim_for_fight(b.global_position + Vector2(0, -24)):
		return -1
	var move := Vector2.ZERO
	var safe := arena.grow(-45.0)
	if arena.size != Vector2.ZERO and (not safe.has_point(p.global_position) or not b.player_in_arena()):
		move = (centre - p.global_position).normalized()      # never leave the arena: walk back in
	elif d < 170.0 and st != "stagger":
		move = to.normalized()
		if arena.size != Vector2.ZERO and not safe.has_point(p.global_position + move * 30.0):
			# cornered: slip along the wall, towards the roomier side
			var l := move.rotated(1.5708)
			var r := move.rotated(-1.5708)
			move = l if (centre - p.global_position).dot(l) > 0.0 else r
	elif d > 320.0:
		move = -to.normalized()
	if move != Vector2.ZERO:
		move = _door_safe(p.global_position, move, 40.0, false)
	hold(move)
	if move == Vector2.ZERO and not p.is_shooting() and not p.is_rolling():
		await click()
	await _sleep(0.04)
	return 0

func _forget_grid() -> void:
	grid().forget()

## The way out of a draught's lane (world/draught.gd) when its gust is under 0.8 s away and would shove the
## player: towards the nearest edge of the lane whose far side is open floor. Zero when no gust threatens.
func _out_of_draught(p: Node2D, g: WalkGrid, dark: bool) -> Vector2:
	if Zones.current == null:
		return Vector2.ZERO
	var at := p.global_position
	for d in Zones.current.find_children("*", "Draught", true, false):
		var dr := d as Draught
		if dark and not dr.can_process():
			continue   # the disabled wind's clock can still be parked on a gust
		if dr.until_gust() > 0.8 or not dr.exposed(at, [(p as CollisionObject2D).get_rid()]):
			continue
		var r := dr.lane_rect()
		var best := Vector2.ZERO
		var best_d := INF
		for out: Vector2 in [Vector2(r.position.x - 48.0, at.y), Vector2(r.end.x + 48.0, at.y),
				Vector2(at.x, r.position.y - 48.0), Vector2(at.x, r.end.y + 48.0)]:
			if g.is_free(WalkGrid.cell_of(out)) and at.distance_to(out) < best_d:
				best_d = at.distance_to(out)
				best = (out - at).normalized()
		return best
	return Vector2.ZERO

## One turn of the fight against the Rime Wyrm (bosses/rime_wyrm.gd, the ice caves): out of a burst's ring
## once its tell has begun (rolling through its last moment) unless it stands on set rime (a burst never hurts
## there), out of frost that is creeping in, stays on set rime while it holds, and shoots only while it is surfaced, from
## under 360 texels, inside the den. Returns the rolls, or -1 when the aim has no HUD-clear click point.
func _wyrm_turn(p: Node2D, w: RimeWyrm) -> int:
	var arena := w.arena_global()
	var centre := arena.get_center() if arena.size != Vector2.ZERO else w.global_position
	var safe := arena.grow(-36.0) if arena.size != Vector2.ZERO else Rect2(p.global_position - Vector2(999, 999), Vector2(1998, 1998))
	var at := p.global_position
	var want := Vector2.ZERO
	var urgent := false
	if w.state == "tell" and at.distance_to(w.spot) < RimeWyrm.BURST_RADIUS + 36.0 and not w.on_rime(at):
		want = (at - w.spot).normalized() if at.distance_to(w.spot) > 2.0 else (centre - at).normalized()
		urgent = at.distance_to(w.spot) < RimeWyrm.BURST_RADIUS - 10.0 or w.elapsed >= RimeWyrm.TELL[w.phase_index()] - 0.45
	else:
		for patch: Dictionary in w.creeping():
			var c: Vector2 = patch.at
			if at.distance_to(c) < RimeWyrm.PATCH_RADIUS + 24.0:
				want = (at - c).normalized() if at.distance_to(c) > 2.0 else (centre - at).normalized()
				urgent = float(patch.t) >= RimeWyrm.PATCH_TELL[w.phase_index()] - 0.5
				break
	if want != Vector2.ZERO:
		if not safe.has_point(at + want * 100.0):
			want = (want + (centre - at).normalized() * 1.2).normalized()
		hold(want)
		if urgent and p.roll_charges > 0 and not p.is_rolling():
			await _sleep(0.03)
			await tap(KEY_SPACE)
			await _sleep(0.3)
			hold(Vector2.ZERO)
			return 1
		await _sleep(0.08)
		return 0
	if not w.player_in_arena() or not safe.has_point(at):
		hold((centre - at).normalized())
		await _sleep(0.1)
		return 0
	if not _aim_for_fight(w.global_position + Vector2(0, -24)):
		return -1
	var move := Vector2.ZERO
	var d := at.distance_to(w.global_position)
	if w.state == "surfaced":
		if d > 360.0:
			move = (w.global_position - at).normalized()
	elif not w.on_rime(at):
		# under the ice or diving: stand on set rime that will hold through the next burst, if there is one
		for patch: Dictionary in w.patches:
			if bool(patch.set) and float(patch.t) < RimeWyrm.RIME_TIME - 3.0 and at.distance_to(patch.at) < 360.0:
				move = ((patch.at as Vector2) - at).normalized()
				break
	elif w.on_rime(at):
		for patch: Dictionary in w.patches:
			var c: Vector2 = patch.at
			if bool(patch.set) and at.distance_to(c) < RimeWyrm.PATCH_RADIUS and at.distance_to(c) > 24.0:
				move = (c - at).normalized()       # to its middle, out of a burst at its edge
				break
	hold(move)
	if w.state == "surfaced" and move == Vector2.ZERO and not p.is_shooting() and not p.is_rolling():
		await click()
	await _sleep(0.04)
	return 0

func _near_a_door(at: Vector2) -> bool:
	var doors := Zones.current.get_node_or_null("Doors")
	if doors != null:
		for d in doors.get_children():
			if d is Node2D and (d as Node2D).global_position.distance_to(at) < 110.0:
				return true
	return false

## Walks to within a few steps of the nearest enemy and takes every hit, to see what being downed does.
func down(limit: float, first_hit_only := false) -> String:
	_clear_route_aim()
	var p := player()
	var start := now()
	var downs0 := _downs
	var noted := now()
	var g := grid()
	g.forget()
	var zone: String = SaveGame.data.zone
	while now() - start < limit and _downs == downs0:
		if first_hit_only and p.hp < p.max_hp:
			break
		if SaveGame.data.zone != zone:
			hold(Vector2.ZERO)
			return "walked out of %s while waiting to be downed" % zone
		var near: Node2D = null
		var best := 1e9
		for e: Node2D in enemies():
			var d: float = e.global_position.distance_to(p.global_position)
			if d < best:
				best = d
				near = e
		if near == null:
			hold(Vector2.ZERO)
			return "no enemy is left to be downed by"
		if now() - noted > 5.0:
			noted = now()
			out("  down: %s is %d texels away, %s; hp %d" % [near.name, int(best), near.get("state"), p.hp])
		if not p.is_inside_tree() or p.is_defeated():
			hold(Vector2.ZERO)
		elif best > 170.0:
			var plan := g.path(p.global_position, near.global_position, 130.0)
			var want := near.global_position
			for i in range(mini(plan.size(), 60) - 1, -1, -1):
				if g.clear_line(p.global_position, plan[i]):
					want = plan[i]
					break
			hold(want - p.global_position)
		elif best < 105.0 and near.get("arena") != null:
			# a few steps off, not at its feet: within 83 texels the Thornback only throws thorns, and a
			# player standing between their eight lines is never hit (found by this driver, 10 Nov)
			var away := near.global_position.direction_to(p.global_position)
			for turn: float in [0.0, PI / 2.0, -PI / 2.0, PI]:
				var to := p.global_position + away.rotated(turn) * 30.0
				if g.is_free(WalkGrid.cell_of(to)) and not _near_a_door(to):
					away = away.rotated(turn)
					break
			hold(away)
		else:
			hold(Vector2.ZERO)
		await _sleep(0.1)
	hold(Vector2.ZERO)
	if first_hit_only:
		out("HURT after %.1fs -> %s" % [now() - start, status()])
		return "" if p.hp < p.max_hp and _downs == downs0 else "not hurt after %.0fs (hp %d, downed %d times)" % [limit, p.hp, _downs - downs0]
	if _downs == downs0:
		return "not downed after %.0fs (hp %d)" % [limit, p.hp]
	await _sleep(1.0)
	out("DOWN after %.1fs -> %s" % [now() - start, status()])
	return ""
