class_name DarkCreature
extends SliceEnemy
## A shardstruck creature of a dark place (the barrow: docs/vision/regions/the-barrow.md). It is Codex's
## SliceEnemy in every way (roles, notice, leash, wind-up, strike, home and heal) with one rule more: it can
## only be hurt where it is lit (world/dark.gd). In the dark an arrow glances off it (enemies/glance.gd, the
## clink), though the shot still wakes it as a hit would, so it comes for the archer, into whatever light she
## stands in. Lit is asked at the middle of its body (BODY above its feet), not at its feet, so what looks lit
## is what can be hurt (the audit of #564: at a circle's south rim its body stood in the light and clinked). And a
## lit creature never clinks for being asleep: an arrow that reaches it where it stands lit at home wakes it and
## counts, from anywhere inside its leash (SliceEnemy alone glances a sleeper shot from beyond WAKE; an arrow
## flies 126 px, WAKE is 110). In the dark the canvas hides its body, so two children draw unshaded what must be read there:
## `Eyes` (its eyes while it is unlit, pale while it winds up, and the glance mark) and `Tell` (its wind-up's
## lines as SliceEnemy draws them, shown only while it winds up, so its tell reads in the dark as it does in
## daylight). No blinking. Stand-in drawing (the test build's "unfinished art").

const EYE := Color("#ffb347")
const EYE_TELL := Color("#fff1c2")
const TELL := Color(1.0, 0.65, 0.15, 0.85)
const BODY := Vector2(0, -15)       ## texels from its feet to the middle of its body: where light is asked

var eyes: Node2D
var tell: Node2D

func _ready() -> void:
	super._ready()
	eyes = _mark("Eyes", _draw_eyes)
	tell = _mark("Tell", _draw_tell)
	tell.visible = false

func _mark(node_name: String, drawer: Callable) -> Node2D:
	var n := Node2D.new()
	n.name = node_name
	n.material = Dark.unshaded()
	n.z_index = 1                       # over its look, which the dresser adds after this (enemies/creature_dresser.gd)
	n.draw.connect(drawer)
	add_child(n)
	return n

func _changed(current: LimboState, previous: LimboState) -> void:
	super._changed(current, previous)
	if tell != null:
		tell.visible = state == "windup"
		tell.queue_redraw()

## True where it stands in light: it can be hurt, and its body shows.
func in_light() -> bool:
	return is_inside_tree() and Dark.lit(get_tree(), global_position + BODY)

func step(delta: float) -> void:
	super.step(delta)
	if eyes != null:
		eyes.queue_redraw()

func take_hit(amount: int, dir: Vector2, knockback: float = 200.0) -> bool:
	if dead or amount <= 0:
		return false
	if not in_light():
		glance_t = Glance.TIME
		Glance.clink(global_position)
		glanced.emit()
		queue_redraw()
		# a shot out of the dark is still heard: it comes for the archer, as a hit would bring it
		var archer: Node2D = target if is_instance_valid(target) else null
		if archer != null and (state == "idle" or state == "leash") and can_come_for(archer.global_position):
			_wake(archer.global_position)
		return false
	# lit and asleep (or walking home, hearing): the arrow that reached it wakes it, so it is no clink in the light
	var shooter: Node2D = target if is_instance_valid(target) else null
	if shooter != null and (state == "idle" or (state == "leash" and not _gave_up)) and home.distance_to(shooter.global_position) <= LEASH \
			and global_position.distance_to(home) <= LEASH and not can_come_for(shooter.global_position):
		_wake(shooter.global_position)
	var counted := super.take_hit(amount, dir, knockback)
	if dead and tell != null:
		tell.visible = false            # freed mid wind-up: its tell goes with it
	return counted

func _draw_eyes() -> void:
	if dead or in_light():
		return
	var c := EYE_TELL if state == "windup" or state == "attack" else EYE
	var h := -24.0 if role != "shield" else -18.0
	eyes.draw_rect(Rect2(-9, h, 6, 3 if state != "windup" else 6), c)
	eyes.draw_rect(Rect2(3, h, 6, 3 if state != "windup" else 6), c)
	Glance.draw(eyes, Vector2(0, -54), glance_t)

## The wind-up's lines, as SliceEnemy draws them, where the dark would hide them.
func _draw_tell() -> void:
	if dead or state != "windup":
		return
	if role == "shooter":
		tell.draw_line(Vector2.ZERO, facing * reach(), TELL, 4.0)
	elif role == "shield":
		tell.draw_arc(Vector2.ZERO, reach(), 0, TAU, 32, TELL, 3.0)
	else:
		var tip := facing * reach()
		tell.draw_line(Vector2.ZERO, tip + facing.orthogonal() * 18.0, TELL, 3.0)
		tell.draw_line(Vector2.ZERO, tip - facing.orthogonal() * 18.0, TELL, 3.0)
