class_name MillraceSlip
extends Node2D
## The Millrace landslip (docs/vision/regions/millrace-slip.md; Claude A's reading, 7 Dec 2026): the cutting's
## boars, a room after another. It writes no rule of its own. The slip is one Camp of rooms (world/camp.gd,
## data/camps.json): a room's last creature freed sets "camp_cleared:<room id>", a cleared room stays cleared
## when the player goes down, and the last room cleared clears the camp, which is the quest's step. The
## creatures are Codex's (enemies/slice_enemy.gd) and the shepherd's dog's kind (enemies/road_runner.gd),
## unchanged. What this node adds is the order:
##
##   - A room is **dug in** until its entry's `wake_if` holds (a quest condition: the halt's platform rebuilt
##     for the first room, the room before it cleared for the others): its creatures are seen, dim and still,
##     and are switched off, as a Conditional leaves what it hides. Until its heap goes a room is behind a
##     solid. For the rest after that it is in the open, so each dug-in creature has a body where it stands
##     (a wall's: a circle of the creature's own size on the walls' layer): nobody walks into it or stands in
##     it, and an arrow stops on it as on a stone. It cannot be hurt.
##   - Once `wake_if` holds the room waits `rest` seconds and wakes: the bodies go and its creatures are
##     themselves again, each from idle, the runners on their rails. From idle whatever happened while it was
##     dug in: a camp mate hit within 100 px alerts it (enemies/slice_enemy.gd hear_alert, which does not ask
##     whether it is switched on), and without the reset the next room's first boar woke already coming (the
##     audit of 7 Dec, 3). The wait runs again after every load of the zone, so a player who gets up at the
##     halt after going down has that long before a boar is on its run.
##   - A room cleared is told to the zone (Village.changed with the flag's name, as world/camp_news.gd tells a
##     camp): the heap that stood on its flag goes (a Conditional in the scene), the game saves, the room's beat
##     shows (data/leads.json "beats", "camp:<room id>") and dust settles where the heap stood
##     (world/camp_settle.gd, finite, still under reduced motion). The last room clears the camp, whose beat and
##     settling are game.gd's own.
##
## Finite and quiet: no clock runs outside the tree, while the game is paused or while a talk is open, and
## nothing loops.

signal room_woke(room_id: String)
signal room_cleared(room_id: String)

const REST := 2.0             ## seconds between a room's waking condition and its waking, when its entry gives none
const DUG_IN := Color(0.62, 0.58, 0.52, 1.0)   ## a dug-in creature's tint: earth on its back
const BODY := 12.0            ## texels: a dug-in creature's body, the creatures' own radius (enemies/slice_enemy.gd)

@export var camp_path: NodePath

var camp: Camp
var rooms: Array = []
var awake: Array[bool] = []
var left: Array[float] = []   ## seconds each room still waits once its condition holds
var _told := {}               ## room id -> true once its clearing has been told (or was so at load)
var _bodies := {}             ## dug-in creature -> the wall's body that stands for it

func _ready() -> void:
	camp = get_node_or_null(camp_path) as Camp
	if camp == null:
		return
	rooms = Camp.rooms_of(camp.camp_id)
	for i in rooms.size():
		awake.append(false)
		left.append(float(rooms[i].get("rest", REST)))
		if camp.room_cleared(room_id(i)):
			_told[room_id(i)] = true
		for c in creatures(i):
			_dig_in(c)

func _physics_process(delta: float) -> void:
	step(delta)

func room_id(i: int) -> String:
	return String(rooms[i].get("id", "")) if i >= 0 and i < rooms.size() else ""

## The live creatures of room `i`.
func creatures(i: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if camp == null or i < 0 or i >= rooms.size():
		return out
	for creature_name: String in rooms[i].get("creatures", []):
		var c := camp.get_node_or_null(creature_name) as Node2D
		if c != null and not c.is_queued_for_deletion() and not c.get("dead"):
			out.append(c)
	return out

## True once what wakes room `i` holds (its entry's `wake_if`; none: at once).
func due(i: int) -> bool:
	return i >= 0 and i < rooms.size() and Quests.check(rooms[i].get("wake_if"))

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	if camp == null or Dialogue.busy:
		return                 # a talk is open: no clock runs, as no draught blows (world/draught.gd)
	for i in rooms.size():
		var id := room_id(i)
		if camp.room_cleared(id):
			if not _told.has(id):
				_told[id] = true
				_tell(i)
			continue
		if awake[i] or not due(i):
			continue
		left[i] -= maxf(delta, 0.0)
		if left[i] <= 0.0:
			_wake(i)

func _wake(i: int) -> void:
	awake[i] = true
	for c in creatures(i):
		_free_body(c)
		# back to idle, whatever an alert did to it while it was dug in: every room wakes as the first one does
		var hsm := c.get("hsm") as LimboHSM
		if hsm != null and str(c.get("state")) != "idle":
			if c.has_method("_cancel_attack"):
				c.call("_cancel_attack")
			hsm.dispatch(&"idle")
		c.modulate = Color.WHITE
		c.process_mode = Node.PROCESS_MODE_INHERIT
	room_woke.emit(room_id(i))

## The wall's body standing for the dug-in creature `c`, or null once it is awake (or gone).
func body_of(c: Node2D) -> StaticBody2D:
	var body: Variant = _bodies.get(c)
	return body as StaticBody2D if is_instance_valid(body) else null

func _free_body(c: Node2D) -> void:
	var body := body_of(c)
	_bodies.erase(c)
	if body != null:
		body.collision_layer = 0      # gone from the physics now, not at the end of the frame
		body.queue_free()

## Dug in: seen, dim and switched off (out of the physics too), as a Conditional leaves what it hides, with a
## wall's body of its own size where it stands.
func _dig_in(c: Node2D) -> void:
	c.modulate = DUG_IN
	c.process_mode = Node.PROCESS_MODE_DISABLED
	var body := StaticBody2D.new()
	body.name = "DugIn" + String(c.name)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = BODY
	shape.shape = circle
	body.add_child(shape)
	add_child(body)
	body.global_position = c.global_position
	_bodies[c] = body

## Room `i` was cleared in play. Its heap goes and the game saves (Village.changed). A room that is not the last
## also gets its beat and its dust here; the last one clears the camp, and the camp's beat is game.gd's.
func _tell(i: int) -> void:
	var id := room_id(i)
	Village.changed.emit("camp_cleared:" + id)
	room_cleared.emit(id)
	if camp.is_cleared() or not is_inside_tree():
		return
	var beat := Quests.beat("camp:" + id)
	var hud := get_tree().get_first_node_in_group("hud")
	if not beat.is_empty() and hud != null and hud.has_method("show_card"):
		hud.show_card(str(beat.get("title", "")), str(beat.get("subtitle", "")), str(beat.get("text", "")), float(beat.get("seconds", 4.0)))
	var heap := get_node_or_null(id) as Node2D
	if heap != null:
		var settle := CampSettle.new()
		settle.name = "HeapSettle"
		add_child(settle)
		settle.global_position = heap.global_position
