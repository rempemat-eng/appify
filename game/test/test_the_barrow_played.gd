extends GdUnitTestSuite
## The barrow's two fights PLAYED (docs/vision/regions/the-barrow.md): a simulated player on the real scene with
## the engine's own physics step. Unlike the stepped simulation in test_the_barrow.gd, this one uses the real
## Player node moved by pressed input actions, real arrows that can miss, the creatures' and the boss's own
## _physics_process and move_and_slide, the braziers' own clocks and the prompt's own focus (a brazier is struck
## only when the game's focus is on it, as E takes it). It runs faster than real time (time scale K and K * 60
## physics ticks a second, so the physics step stays 1/60 s). The pilots are the independent auditor's of #564
## (4 Dec 2026), taken over as they were written, with the light they leave at set to Brazier.LOW.
##
## The chamber's pilot is light-aware, which the play driver's `fight` is not: he strikes the brazier inside the
## door, stands on its far side from those that come, shoots only what is lit, steps or rolls out of a wind-up he
## saw one reaction time ago, and sets out for another brazier when his own starts to burn low. Old Fang's pilot
## keeps a light under his feet (and a spare, unless told not to), leaves the ring, and shoots only while Old Fang
## is dazzled.
##
## The tests here hold what must always be true (a careful player frees the room and the boss with no gear and
## with all of it; with no gear the chamber needs a second brazier). The tables in the page and the PR come from
## the batches at the foot, which only run when BARROW_BATCH is set in the environment:
##   BARROW_BATCH=1 $GODOT --headless --path game -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a res://test/test_the_barrow_played.gd

const SAVE := "user://test_the_barrow_played_save.json"
const K := 8
const BASE := {"max_hp": 5, "arrow_damage": 1, "draw_speed": 1.0, "rolls": 2, "recharge": 1.2}
const ALL_GEAR := {"max_hp": 7, "arrow_damage": 2, "draw_speed": 1.3, "rolls": 3, "recharge": 0.8}
const CAREFUL := {}
const CLUMSY := {"react": 0.4, "miss_dodge": 0.3, "aim_err": 8.0, "shot_pause": 0.25}

var _holder: Node2D
var _player: Player

class ChamberPilot extends Node:
	signal over
	const WAKE_REACH := SliceEnemy.WAKE - 12.0
	var player: Player
	var braziers: Array[Brazier] = []
	var creatures: Array = []
	var room := Rect2()
	var react := 0.25
	var leave_at := Brazier.LOW    ## seconds of burn left at which he sets out for another light (LOW: as it starts to burn low)
	var builder_stand := false     ## the page's stand at the first brazier (south-west of it), and the west rusher shot first
	var first_offset := Vector2(42, 30)   ## else: where he stands at the first brazier before anything wakes (texels from its foot)
	var limit := 240.0
	var miss_dodge := 0.0          ## the share of wind-ups he does not answer at all
	var aim_err := 0.0             ## degrees (one standard deviation) his aim is off by
	var shot_pause := 0.0          ## seconds he waits between arrows
	var use_rolls := true
	var rng := RandomNumberGenerator.new()
	var _missed := {}
	var _next_shot := 0.0
	var t := 0.0
	var finished := false
	var out := {}
	var hist: Array = []
	var cur: Brazier
	var events: Array = []
	var _dark3 := false
	var _dark_run := 0.0
	var _hp := {}
	var _woken := false
	var _dt_seen := 0.0

	func _ready() -> void:
		process_physics_priority = -100
		out = {"won": false, "time": 0.0, "hearts_lost": 0, "arrows": 0, "hits": 0, "glances": 0, "lit": 0, "rolls": 0,
			"nolight_s": 0.0, "nolight3_s": 0.0, "nolight3_episodes": 0, "longest_nolight": 0.0, "allcold_s": 0.0, "heals": 0}
		player.shot_released.connect(func(_a: Node, _f: int) -> void: out.arrows += 1)
		player.hurt.connect(func(n: int) -> void:
			out.hearts_lost += n
			events.append("%.1f hurt %d" % [t, n]))
		for c: DarkCreature in creatures:
			_hp[c.name] = c.hp
			c.glanced.connect(func() -> void: out.glances += 1)
			c.died.connect(func() -> void: events.append("%.1f freed %s" % [t, c.name]))
		for b in braziers:
			b.caught.connect(func() -> void:
				out.lit += 1
				events.append("%.1f caught %s" % [t, b.name]))
			b.went_out.connect(func(_bl: bool) -> void: events.append("%.1f out %s" % [t, b.name]))

	func _good(b: Brazier) -> bool:
		return b.burning() and (b.steady or b.left > leave_at)

	func _keys(move: Vector2) -> void:
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(a)
		if move.length() < 0.01:
			return
		move = move.normalized()
		if absf(move.x) > 0.01:
			Input.action_press("move_right" if move.x > 0.0 else "move_left", absf(move.x))
		if absf(move.y) > 0.01:
			Input.action_press("move_down" if move.y > 0.0 else "move_up", absf(move.y))

	## Walks round a brazier's bowl that stands on the straight way to `goal`.
	func _toward(me: Vector2, goal: Vector2) -> Vector2:
		var to := goal - me
		if to.length() < 4.0:
			return Vector2.ZERO
		var dir := to.normalized()
		for b in braziers:
			var bc := b.global_position + Vector2(0, -9)
			var rel := bc - me
			var along := rel.dot(dir)
			if along > 0.0 and along < minf(to.length(), 60.0):
				var off := rel - dir * along
				if off.length() < 30.0:
					var side := -off.normalized() if off.length() > 0.5 else dir.orthogonal()
					dir = (dir * 0.5 + side).normalized()
		return dir

	## The wind-up or strike, seen `react` ago, that reaches where he stands: {} or {dir, left, inside}.
	func _threat(seen: Dictionary, me: Vector2) -> Dictionary:
		var best := {}
		for id: String in seen:
			var s: Dictionary = seen[id]
			if not is_instance_valid(s.node) or s.node.dead:
				continue
			if s.state != "windup" and s.state != "attack":
				continue
			var key := "%s@%d" % [id, int(round((t - react - float(s.elapsed)) * 4.0))]
			if not _missed.has(key):
				_missed[key] = rng.randf() < miss_dodge
			if _missed[key]:
				continue
			var dash: float = (125.0 if s.role != "shield" else 45.0) * 3.0 * 0.18
			var rel: Vector2 = me - s.pos
			var f: Vector2 = s.facing
			var along := clampf(rel.dot(f), 0.0, dash)
			var d := (rel - f * along).length()
			if d > 28.0 + 16.0:
				continue
			var left: float = maxf(s.node.windup_time() - (s.elapsed + react), 0.0) if s.state == "windup" else 0.0
			if best.is_empty() or left < best.left:
				var p := f.orthogonal()
				if rel.dot(p) < 0.0:
					p = -p
				elif absf(rel.dot(p)) < 2.0 and cur != null and (cur.global_position - me).dot(p) < 0.0:
					p = -p
				# a wall on that side: the other
				if not room.has_point(me + p * 50.0) and room.has_point(me - p * 50.0):
					p = -p
				best = {"dir": p, "left": left, "inside": d <= 28.0 + 8.0}
		return best

	## Where he stands at brazier `b`: the far side of its foot from those that come (the page's stand at the first one).
	func _stand(b: Brazier, alive: Array, awake: Array) -> Vector2:
		if b == braziers[0] and not _woken:
			return b.global_position + (Vector2(-42, 42) if builder_stand else first_offset)
		if b == braziers[0] and builder_stand:
			return b.global_position + Vector2(-42, 42)
		var centre := Vector2.ZERO
		var from: Array = awake if not awake.is_empty() else alive
		for c: DarkCreature in from:
			centre += c.global_position if not awake.is_empty() else c.home
		centre /= float(from.size())
		var away := (b.global_position - centre).normalized() if b.global_position.distance_to(centre) > 1.0 else Vector2.DOWN
		var at := b.global_position + away * 48.0
		var r := room.grow(-30.0)
		return Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))

	func _nearest(list: Array, at: Vector2, by_home := false) -> DarkCreature:
		var best: DarkCreature = null
		for c: DarkCreature in list:
			var p := c.home if by_home else c.global_position
			if best == null or p.distance_to(at) < (best.home if by_home else best.global_position).distance_to(at):
				best = c
		return best

	func _provoke_spot(b: Brazier, c: DarkCreature) -> Vector2:
		return b.global_position + b.global_position.direction_to(c.global_position) * (b.radius - 30.0)

	func _choose_light(alive: Array, awake: Array, me: Vector2) -> void:
		if cur != null and (_good(cur) or cur.state == "kindling"):
			if awake.is_empty() and _woken:
				# what is left sleeps out of this light's reach: the fight moves to the brazier nearest it
				var c := _nearest(alive, cur.global_position)
				if _provoke_spot(cur, c).distance_to(c.global_position) > WAKE_REACH:
					var pick := cur
					for b in braziers:
						if (_good(b) or b.state == "kindling" or b.can_light()) and b.global_position.distance_to(c.home) < pick.global_position.distance_to(c.home):
							pick = b
					cur = pick
			return
		if cur != null and cur.can_light() and not _woken:
			return
		var ref := me if not awake.is_empty() else _nearest(alive, me, true).home
		var best: Brazier = null
		for b in braziers:
			if not (_good(b) or b.state == "kindling" or b.can_light()):
				continue
			if best == null or b.global_position.distance_to(ref) < best.global_position.distance_to(ref):
				best = b
		if best != null:
			cur = best

	func _physics_process(delta: float) -> void:
		if finished:
			return
		_dt_seen = delta
		t += delta
		var alive: Array = creatures.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.dead)
		if alive.is_empty() or player.hp <= 0 or t >= limit:
			_keys(Vector2.ZERO)
			out.won = alive.is_empty()
			out.time = snappedf(t, 0.1)
			out.hearts_left = player.hp
			finished = true
			over.emit()
			return
		var snap := {}
		for c: DarkCreature in alive:
			snap[c.name] = {"pos": c.global_position, "state": c.state, "elapsed": c.elapsed, "facing": c.facing, "role": c.role, "node": c}
			if c.hp < int(_hp[c.name]):
				out.hits += 1
			elif c.hp > int(_hp[c.name]):
				out.heals += 1
				events.append("%.1f healed %s" % [t, c.name])
			_hp[c.name] = c.hp
		hist.append(snap)
		var seen: Dictionary = hist[maxi(hist.size() - 1 - int(round(react / delta)), 0)]
		if hist.size() > 120:
			hist.pop_front()
		var awake: Array = alive.filter(func(c: DarkCreature) -> bool: return c.state != "idle")
		if not awake.is_empty():
			_woken = true
		# what the question asks: no brazier burning while they are on him
		if not awake.is_empty() and not braziers.any(func(b: Brazier) -> bool: return b.burning()):
			out.nolight_s += delta
			_dark_run += delta
			out.longest_nolight = maxf(out.longest_nolight, _dark_run)
			if awake.size() >= 3:
				out.nolight3_s += delta
				if not _dark3:
					out.nolight3_episodes += 1
					events.append("%.1f no light, three on him" % t)
				_dark3 = true
		else:
			_dark_run = 0.0
			_dark3 = false
		if braziers.all(func(b: Brazier) -> bool: return b.state == "out" and b.cold_t > 0.0):
			out.allcold_s += delta

		var me := player.global_position
		if player.is_rolling():
			return
		_choose_light(alive, awake, me)
		var stand := _stand(cur, alive, awake)
		var th := _threat(seen, me)
		var move := Vector2.ZERO
		if not th.is_empty():
			move = th.dir
			if use_rolls and th.inside and float(th.left) <= 0.2 and player.roll_charges > 0:
				_keys(Vector2.ZERO)
				if player.start_roll(th.dir):
					out.rolls += 1
				return
			_keys(move)
			return
		if cur.can_light():
			# the prompt, as E takes it: only when the game's own focus is on this brazier
			if player.focus == cur:
				cur.interact()
			else:
				move = _toward(me, stand if me.distance_to(cur.global_position) > 50.0 else cur.global_position)
			_keys(move)
			return
		if not cur.burning() and cur.state != "kindling" and not awake.is_empty():
			# no light to be had yet: keep walking, away from the nearest of them, towards the brazier that takes a spark soonest
			var soon: Brazier = cur
			for b in braziers:
				if b.state == "out" and b.cold_t < soon.cold_t:
					soon = b
			var near := _nearest(awake, me)
			var away := near.global_position.direction_to(me)
			var to_b := me.direction_to(soon.global_position) if me.distance_to(soon.global_position) > 60.0 else Vector2.ZERO
			move = (away + to_b * 0.8).normalized() if near.global_position.distance_to(me) < 150.0 else to_b
			if not room.grow(-24.0).has_point(me + move * 30.0):
				move = _toward(me, room.get_center())
			_keys(move)
			return
		var at_light := cur.burning() and me.distance_to(cur.global_position) <= cur.radius + 30.0
		var target: DarkCreature = null
		for c: DarkCreature in alive:
			if c.in_light() and c.global_position.distance_to(me) <= 330.0 \
					and (target == null or c.global_position.distance_to(me) < target.global_position.distance_to(me)):
				target = c
		if target != null and at_light:
			if not player.is_shooting() and t >= _next_shot:
				player.aim = me.direction_to(target.global_position).rotated(deg_to_rad(rng.randfn(0.0, aim_err)) if aim_err > 0.0 else 0.0)
				if player.start_shot():
					_next_shot = t + 0.65 / player.draw_speed + shot_pause
			_keys(Vector2.ZERO)
			return
		if awake.is_empty() and _good(cur) and at_light:
			# nothing is awake: an arrow at the nearest pair of eyes brings them (from the near edge of his light)
			var c: DarkCreature = _nearest(alive, me)
			if builder_stand and not _woken:
				c = creatures[0] as DarkCreature
			var spot: Vector2 = stand if not _woken else _provoke_spot(cur, c)
			if me.distance_to(spot) > 6.0:
				move = _toward(me, spot)
			elif me.distance_to(c.global_position) > SliceEnemy.WAKE:
				move = _toward(me, c.global_position)      # too far for the shot to be heard: a step nearer
			elif not player.is_shooting():
				player.aim = me.direction_to(c.global_position)
				player.start_shot()
			_keys(move)
			return
		if me.distance_to(stand) > 6.0:
			move = _toward(me, stand)
		_keys(move)


class FangPilot extends Node:
	signal over
	var player: Player
	var w: OldFang
	var braziers: Array[Brazier] = []
	var react := 0.25
	var limit := 240.0
	var miss_dodge := 0.0
	var aim_err := 0.0
	var shot_pause := 0.0
	var use_rolls := true
	var spare := true              ## he keeps a second brazier alight, as the page says to
	var rng := RandomNumberGenerator.new()
	var t := 0.0
	var finished := false
	var out := {}
	var hist: Array = []
	var events: Array = []
	var errand: Brazier
	var _missed := {}
	var _next_shot := 0.0

	func _ready() -> void:
		process_physics_priority = -100
		out = {"won": false, "time": 0.0, "hearts_lost": 0, "bites": 0, "arrows": 0, "dazzles": 0, "lunges": 0, "howls": 0, "struck": 0,
			"rolls": 0, "phase2_at": -1.0, "went_home": 0}
		player.shot_released.connect(func(_a: Node, _f: int) -> void: out.arrows += 1)
		player.hurt.connect(func(n: int) -> void:
			out.hearts_lost += n
			out.bites += 1
			events.append("%.1f bitten %d" % [t, n]))
		w.landed.connect(func(_s: Vector2, lit: bool) -> void:
			out.lunges += 1
			if lit:
				out.dazzles += 1
			events.append("%.1f lands %s" % [t, "lit" if lit else "dark"]))
		w.howled.connect(func(b: Node) -> void:
			out.howls += 1
			events.append("%.1f howls out %s" % [t, String(b.name).trim_prefix("HallBrazier")]))
		w.phase_changed.connect(func(_p: int) -> void:
			out.phase2_at = snappedf(t, 0.1)
			events.append("%.1f roar" % t))
		for b in braziers:
			b.caught.connect(func() -> void: events.append("%.1f caught %s" % [t, String(b.name).trim_prefix("HallBrazier")]))

	func _keys(move: Vector2) -> void:
		for a in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(a)
		if move.length() < 0.01:
			return
		move = move.normalized()
		if absf(move.x) > 0.01:
			Input.action_press("move_right" if move.x > 0.0 else "move_left", absf(move.x))
		if absf(move.y) > 0.01:
			Input.action_press("move_down" if move.y > 0.0 else "move_up", absf(move.y))

	func _toward(me: Vector2, goal: Vector2) -> Vector2:
		var to := goal - me
		if to.length() < 4.0:
			return Vector2.ZERO
		var dir := to.normalized()
		for b in braziers:
			var bc := b.global_position + Vector2(0, -9)
			var rel := bc - me
			var along := rel.dot(dir)
			if along > 0.0 and along < minf(to.length(), 60.0):
				var off := rel - dir * along
				if off.length() < 30.0:
					var side := -off.normalized() if off.length() > 0.5 else dir.orthogonal()
					dir = (dir * 0.5 + side).normalized()
		return dir

	func _ok(b: Brazier) -> bool:
		return b.burning() and b.gutter_t <= 0.0 and (b.steady or b.left > 2.5)

	func _physics_process(delta: float) -> void:
		if finished:
			return
		t += delta
		if w.freed or player.hp <= 0 or t >= limit:
			_keys(Vector2.ZERO)
			out.won = w.freed
			out.time = snappedf(t, 0.1)
			out.hearts_left = player.hp
			out.fang_hp = w.hp
			finished = true
			over.emit()
			return
		hist.append({"state": w.state, "spot": w.spot, "dir": w.attack_dir, "elapsed": w.elapsed, "lunges": w.lunges, "phase": w.phase})
		var seen: Dictionary = hist[maxi(hist.size() - 1 - int(round(react / delta)), 0)]
		if hist.size() > 120:
			hist.pop_front()
		var saw := String(seen.state)
		var me := player.global_position
		if player.is_rolling():
			return
		var room := w.arena_global().grow(-12.0)
		if not w.player_in_arena() and saw == "asleep":
			# in from the threshold
			_keys(_toward(me, braziers[0].global_position + Vector2(30, 36)))
			return
		if (saw == "windup" or saw == "lunge") and me.distance_to(seen.spot) < OldFang.BITE_RADIUS + 18.0:
			var key := "%d/%d" % [int(seen.phase), int(seen.lunges)]
			if not _missed.has(key):
				_missed[key] = rng.randf() < miss_dodge
			if not _missed[key]:
				var away: Vector2 = (seen.dir as Vector2).orthogonal()
				if me.distance_to(seen.spot) > 3.0:
					away = (seen.spot as Vector2).direction_to(me)
				elif not room.has_point(me + away * 90.0) or room.get_center().distance_to(me + away * 90.0) > room.get_center().distance_to(me - away * 90.0):
					away = -away
				if not room.has_point(me + away * 60.0):
					away = me.direction_to(room.get_center())
				var tell: float = OldFang.TELL[clampi(int(seen.phase) - 1, 0, 1)]
				var landing: float = maxf(tell - (float(seen.elapsed) + react), 0.0) + OldFang.LUNGE if saw == "windup" else maxf(OldFang.LUNGE - (float(seen.elapsed) + react), 0.0)
				var needs := (OldFang.BITE_RADIUS + 6.0 - me.distance_to(seen.spot)) / player.walk_speed
				if use_rolls and needs > landing - 0.1 and player.roll_charges > 0:
					_keys(Vector2.ZERO)
					if player.start_roll(away):
						out.rolls += 1
					return
				_keys(away)
				return
		if saw == "dazzled" and w.player_in_arena():
			if not player.is_shooting() and t >= _next_shot:
				player.aim = me.direction_to(w.global_position + Vector2(0, -18)).rotated(deg_to_rad(rng.randfn(0.0, aim_err)) if aim_err > 0.0 else 0.0)
				if player.start_shot():
					_next_shot = t + 0.65 / player.draw_speed + shot_pause
			_keys(Vector2.ZERO)
			return
		if saw == "windup" or saw == "lunge":
			_keys(Vector2.ZERO)
			return
		# keeping a light under his feet (the page's "a light kept ready is the whole fight")
		var here: Brazier = null
		var good: Brazier = null
		var coming: Brazier = null
		var cold: Brazier = null
		var others := 0
		for b in braziers:
			var d := me.distance_to(b.global_position)
			if _ok(b) and d <= b.radius - 12.0:
				here = b
			if _ok(b) and (good == null or d < me.distance_to(good.global_position)):
				good = b
			if b.state == "kindling" and (coming == null or d < me.distance_to(coming.global_position)):
				coming = b
			if b.can_light() and (cold == null or d < me.distance_to(cold.global_position)):
				cold = b
		for b in braziers:
			if b != here and (_ok(b) or b.state == "kindling"):
				others += 1
		if errand != null and (not errand.can_light() or others > 0):
			errand = null
		if spare and errand == null and here != null and others == 0 and cold != null \
				and (saw == "recover" or saw == "roar" or saw == "waking" or saw == "dazzled" or (saw == "prowl" and float(seen.elapsed) < 0.8)):
			errand = cold
		var goal := me
		var strike: Brazier = null
		if errand != null:
			strike = errand
			goal = errand.global_position
		elif here != null:
			pass
		elif good != null:
			goal = good.global_position + good.global_position.direction_to(me) * (good.radius - 30.0)
		elif coming != null:
			goal = coming.global_position + coming.global_position.direction_to(me) * 40.0
		elif cold != null:
			strike = cold
			goal = cold.global_position
		if strike != null and player.focus == strike:
			strike.interact()             # what E does at the prompt
			out.struck += 1
			if strike == errand:
				errand = null
			_keys(Vector2.ZERO)
			return
		_keys(_toward(me, goal))


func before_test() -> void:
	TestBuild.forced = true
	SaveGame.reset()
	SaveGame.path = SAVE
	_holder = auto_free(Node2D.new())
	add_child(_holder)
	_player = auto_free(load("res://actors/player.tscn").instantiate())
	Zones.current = null
	Zones.attach(_holder, _player)
	Zones.add_test_zones()

func after_test() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = _steps_before
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	TestBuild.forced = null
	for id: String in TestBuild.zones():
		Zones.table.erase(id)
	SaveGame.path = SaveGame.DEFAULT_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Zones.current = null
	Zones.root = null
	SaveGame.reset()

var _steps_before := Engine.max_physics_steps_per_frame

func _gear_up(gear: Dictionary) -> void:
	_player.max_hp = int(gear.max_hp)
	_player.hp = int(gear.max_hp)
	_player.arrow_damage = int(gear.arrow_damage)
	_player.draw_speed = float(gear.draw_speed)
	_player.max_rolls = int(gear.rolls)
	_player.roll_charges = int(gear.rolls)
	_player.roll_recharge = float(gear.recharge)
	_player.input_enabled = true
	_player.use_mouse_aim = false
	_player._iframe_t = 0.0

func _fast(pilot: Node) -> void:
	add_child(pilot)
	Engine.max_physics_steps_per_frame = 64
	Engine.physics_ticks_per_second = 60 * K
	Engine.time_scale = float(K)
	await pilot.over
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = _steps_before

func _chamber(gear: Dictionary, opts: Dictionary) -> Dictionary:
	SaveGame.reset()
	SaveGame.data.settings["reduced_motion"] = true      # no hit-stop (it sets the time scale)
	SaveGame.set_flag("camp_cleared:barrow_passage")
	assert_bool(Zones.go_to("the_barrow", "chamber")).is_true()
	var zone: Zone = Zones.current
	_gear_up(gear)
	var pilot := ChamberPilot.new()
	pilot.player = _player
	pilot.braziers = [zone.get_node("Actors/ChamberBrazierS") as Brazier, zone.get_node("Actors/ChamberBrazierE") as Brazier, zone.get_node("Actors/ChamberBrazierW") as Brazier]
	pilot.cur = pilot.braziers[0]
	pilot.creatures = zone.get_node("Actors/BarrowRoomsCamp").get_children().filter(func(c: Node) -> bool: return c is DarkCreature)
	pilot.creatures.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	pilot.room = Rect2(72 * 3, 208 * 3, 192 * 3, 136 * 3)
	for k: String in opts:
		if k == "seed_":
			pilot.rng.seed = int(opts[k])
		else:
			pilot.set(k, opts[k])
	await _fast(pilot)
	var r: Dictionary = pilot.out
	r.cleared_flag = SaveGame.has_flag("camp_cleared:barrow_rooms")
	r.events = pilot.events
	r.ended_at = _player.global_position.round()
	pilot.queue_free()
	await get_tree().physics_frame
	return r

func _fang(gear: Dictionary, opts: Dictionary) -> Dictionary:
	SaveGame.reset()
	SaveGame.data.settings["reduced_motion"] = true
	SaveGame.set_flag("camp_cleared:barrow_passage")
	SaveGame.set_flag("camp_cleared:barrow_rooms")
	assert_bool(Zones.go_to("the_barrow", "threshold")).is_true()
	var zone: Zone = Zones.current
	_gear_up(gear)
	var pilot := FangPilot.new()
	pilot.player = _player
	pilot.w = zone.get_node("Actors/OldFangCamp/OldFang") as OldFang
	for id: String in ["HallBrazierSw", "HallBrazierSe", "HallBrazierNe", "HallBrazierNw"]:
		pilot.braziers.append(zone.get_node("Actors/" + id) as Brazier)
	for k: String in opts:
		if k == "seed_":
			pilot.rng.seed = int(opts[k])
		else:
			pilot.set(k, opts[k])
	await _fast(pilot)
	var r: Dictionary = pilot.out
	r.events = pilot.events
	pilot.queue_free()
	await get_tree().physics_frame
	return r

# --- what must always hold ---------------------------------------------------------------------------
func test_a_careful_player_frees_the_chamber_with_no_gear_and_needs_a_second_brazier(timeout := 300000) -> void:
	for seed_: int in [11, 23]:
		var r: Dictionary = await _chamber(BASE, {"seed_": seed_, "first_offset": Vector2(42, 30) + Vector2(seed_ % 7 - 3, seed_ % 5 - 2)})
		r.erase("events")
		print("the_barrow played, chamber, no gear, careful #%d: %s" % [seed_, r])
		assert_bool(r.won).override_failure_message("the chamber was not freed: %s" % r).is_true()
		assert_bool(r.cleared_flag).is_true()
		assert_int(r.hearts_lost).is_less_equal(2)
		# one burn (12 s) does not carry the room without gear: a second brazier is struck
		assert_int(r.lit).override_failure_message("one brazier carried the room: %s" % r).is_greater_equal(2)
		# and it was done with real arrows on lit creatures (16 strength between the three; two that land in one
		# step are counted once here)
		assert_int(r.hits).is_between(10, 16)
		assert_int(r.arrows).is_greater_equal(r.hits)

func test_a_careful_player_frees_the_chamber_with_all_gear(timeout := 300000) -> void:
	var r: Dictionary = await _chamber(ALL_GEAR, {"seed_": 5})
	r.erase("events")
	print("the_barrow played, chamber, all gear, careful: %s" % r)
	assert_bool(r.won).is_true()
	assert_int(r.hearts_lost).is_less_equal(2)

func test_a_careful_player_frees_old_fang_with_no_gear_and_with_all_of_it(timeout := 300000) -> void:
	var base: Dictionary = await _fang(BASE, {"seed_": 3})
	base.erase("events")
	print("the_barrow played, Old Fang, no gear, careful: %s" % base)
	assert_bool(base.won).override_failure_message("Old Fang was not freed: %s" % base).is_true()
	assert_int(base.dazzles).is_greater_equal(4)
	assert_float(base.phase2_at).is_greater(0.0)
	assert_int(base.hearts_lost).is_less_equal(2)
	var all: Dictionary = await _fang(ALL_GEAR, {"seed_": 3})
	all.erase("events")
	print("the_barrow played, Old Fang, all gear, careful: %s" % all)
	assert_bool(all.won).is_true()
	assert_int(all.dazzles).is_greater_equal(2)       # the roar shuts the first window whatever the bow
	assert_float(all.time).is_less(base.time)

# --- the tables (only with BARROW_BATCH set) ---------------------------------------------------------
func _batch(what: String, label: String, gear: Dictionary, base_opts: Dictionary, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(what + label)
	var wins := 0
	var times: Array = []
	var lost: Array = []
	var lit: Array = []
	var extra: Array = []
	for i in n:
		var opts := base_opts.duplicate()
		opts["react"] = float(base_opts.get("react", 0.25)) + rng.randf_range(-0.03, 0.03)
		opts["seed_"] = rng.randi()
		var r: Dictionary
		if what == "chamber":
			opts["first_offset"] = Vector2(42, 30) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-9, 9))
			r = await _chamber(gear, opts)
			lit.append(r.lit)
			extra.append(snappedf(r.nolight_s, 0.1))
		else:
			r = await _fang(gear, opts)
			lit.append("%d/%d/%d" % [r.dazzles, r.lunges, r.howls])
			extra.append(r.get("fang_hp", -1))
		var events: Array = r.events
		r.erase("events")
		print("BATCH %s %s #%d: %s" % [what, label, i, r])
		if not r.won:
			print("BATCH   lost %s %s #%d: %s" % [what, label, i, " | ".join(events)])
		if r.won:
			wins += 1
			times.append(r.time)
		lost.append(r.hearts_lost)
	print("BATCH SUMMARY %s %s: won %d of %d | times %s | hearts lost %s | %s %s | %s %s" % [what, label, wins, n, times, lost,
		"braziers lit" if what == "chamber" else "windows/lunges/howls", lit, "seconds with no light" if what == "chamber" else "his strength left", extra])

func test_zz_batches(timeout := 3600000) -> void:
	if OS.get_environment("BARROW_BATCH") == "":
		return
	var only := OS.get_environment("BARROW_BATCH")
	for what: String in ["chamber", "fang"]:
		if only != "1" and only != what:
			continue
		await _batch(what, "no gear, careful", BASE, CAREFUL, 8)
		await _batch(what, "no gear, clumsy", BASE, CLUMSY, 8)
		await _batch(what, "all gear, careful", ALL_GEAR, CAREFUL, 8)
		await _batch(what, "all gear, clumsy", ALL_GEAR, CLUMSY, 8)
