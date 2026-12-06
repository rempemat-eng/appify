class_name CircleTrial
extends Node2D
## The stone circle's trial (docs/vision/regions/circle-trial.md; Claude A's reading, 6 Dec 2026): act 1's
## exam, three rounds, one for each great shard, each a fight the player has already had. It writes no rule
## of its own. The trial is one Camp of rooms (world/camp.gd, data/camps.json): a round is a room, so a
## round's last creature freed sets "camp_cleared:<round id>", a cleared round stays cleared when the player
## goes down, and the last round cleared clears the camp, which is the quest's step. What this node adds is
## the order: it keeps every round's creatures asleep (hidden and switched off, as a Conditional does) until
## their round, and sets what the round is fought in.
##
## A round begins when the quest is past its step `after` (the light carried to the stones), the round before
## it is cleared and the player stands in the ring (`ring` texels from this node). First its condition is set
## and its creatures are seen standing, dim, for the round's `prelude` seconds: nothing can be hurt or hurts
## yet. Then they wake and come (SliceEnemy.hear_alert, as a camp mate's hit wakes them). When the round is
## cleared its condition is lifted, its beat shows (data/leads.json "beats", "camp:<round id>": a card and one
## line) and the stone of its shard lights (a Conditional in the scene on the round's flag); the next round
## waits `rest` seconds and for the player in the ring.
##
## A round's condition, from its entry in data/camps.json:
##   "draught": the path of a Draught of the zone that blows in this round only (the Frostline's)
##   "dark": true: the zone's Dark is on and the cup stones (world/circle_stone.gd) take a light, for this
##           round only (the Brackens'); its creatures are DarkCreatures in the scene
## Going down is the game's own (game.gd: up again at the zone's start, a cache of Glint where you fell): the
## zone loads again, so every round not yet cleared is whole and asleep, and the cleared ones are gone.
##
## Finite and quiet: no timer runs outside the tree, while the game is paused or while a talk is open (the
## player has no input then: a prelude that ran out under a talk woke the round on him), nothing loops, and under
## reduced motion the creatures of a prelude stand at one brightness instead of brightening.

signal round_began(round_id: String)
signal round_woke(round_id: String)
signal round_cleared(round_id: String)

const PRELUDE := 3.0          ## seconds, when a round's entry gives none
const REST := 4.0             ## seconds between a round cleared and the next one's prelude
const DIM := 0.35             ## how faint a round's creatures stand as its prelude begins
const DIM_STILL := 0.6        ## and all through it under reduced motion

@export var camp_path: NodePath
@export var dark_path: NodePath
@export var ring := 216.0     ## texels from this node: the trial's ground
@export var quest := "a1_the_circle_wakes"
@export var after := "stones" ## the quest's step that wakes the ring

var state := "asleep"         ## asleep, waiting, prelude, fight, rest, done
var index := -1               ## the round under way (prelude or fight), or -1
var left := 0.0               ## seconds of the prelude or the rest still to run
var camp: Camp
var dark: Dark
var rounds: Array = []

func _ready() -> void:
	camp = get_node_or_null(camp_path) as Camp
	dark = get_node_or_null(dark_path) as Dark
	if camp == null:
		return
	rounds = Camp.rooms_of(camp.camp_id)
	for i in rounds.size():
		for c in creatures(i):
			_sleep(c)
	_set_condition(-1)
	if camp.is_cleared():
		state = "done"

func _physics_process(delta: float) -> void:
	step(delta)

## The live creatures of round `i`.
func creatures(i: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if camp == null or i < 0 or i >= rounds.size():
		return out
	for creature_name: String in rounds[i].get("creatures", []):
		var c := camp.get_node_or_null(creature_name) as Node2D
		if c != null and not c.is_queued_for_deletion() and not c.get("dead"):
			out.append(c)
	return out

func round_id(i: int) -> String:
	return String(rounds[i].get("id", "")) if i >= 0 and i < rounds.size() else ""

## The first round not yet cleared, or -1.
func next_round() -> int:
	for i in rounds.size():
		if not camp.room_cleared(round_id(i)):
			return i
	return -1

## True once the light is at the stones and the trial is not yet stood.
func armed() -> bool:
	return camp != null and not camp.is_cleared() and Quests.is_past(quest, after)

func in_ring(at: Vector2) -> bool:
	return at.distance_to(global_position) <= ring

## Deterministic advancement (the tests call it without physics).
func step(delta: float) -> void:
	if camp == null or state == "done":
		return
	if camp.is_cleared():
		_finish()
		return
	if not armed():
		return
	if Dialogue.busy:
		return                 # a talk is open: no clock runs, as no draught blows (world/draught.gd)
	match state:
		"asleep", "waiting":
			state = "waiting"
			var p := _player()
			if p != null and in_ring(p.global_position):
				_begin(next_round())
		"prelude":
			left -= maxf(delta, 0.0)
			_show_rising()
			if left <= 0.0:
				_wake()
		"fight":
			if camp.room_cleared(round_id(index)):
				_cleared()
		"rest":
			left -= maxf(delta, 0.0)
			if left <= 0.0:
				state = "waiting"

func _player() -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
	return p if p != null and p.is_inside_tree() else null

func _begin(i: int) -> void:
	if i < 0:
		return
	index = i
	state = "prelude"
	left = float(rounds[i].get("prelude", PRELUDE))
	_set_condition(i)
	for c in creatures(i):
		c.visible = true
	_show_rising()
	round_began.emit(round_id(i))

func _wake() -> void:
	state = "fight"
	var p := _player()
	for c in creatures(index):
		c.modulate = Color.WHITE
		c.process_mode = Node.PROCESS_MODE_INHERIT
		if p != null:
			c.set("target", p)
			if c.has_method("hear_alert"):
				c.hear_alert(p.global_position)
	round_woke.emit(round_id(index))

## A round that is not the last: its condition lifts, its beat shows, its stone lights, and the game saves
## (Village.changed, as world/camp_news.gd tells a camp cleared). The last round clears the camp: _finish.
func _cleared() -> void:
	var id := round_id(index)
	_set_condition(-1)
	index = -1
	state = "rest"
	left = float(rounds[next_round()].get("rest", REST)) if next_round() >= 0 else 0.0
	var beat := Quests.beat("camp:" + id)
	var hud := get_tree().get_first_node_in_group("hud")
	if not beat.is_empty() and hud != null and hud.has_method("show_card"):
		hud.show_card(str(beat.get("title", "")), str(beat.get("subtitle", "")), str(beat.get("text", "")), float(beat.get("seconds", 4.0)))
	Village.changed.emit("camp_cleared:" + id)
	round_cleared.emit(id)

## The trial is stood: the dark and the draught are gone for good and the cup stones burn steady.
func _finish() -> void:
	var id := round_id(index)
	_set_condition(-1)
	index = -1
	state = "done"
	for stone: CircleStone in _stones():
		stone.burn_forever()
	if id != "":
		round_cleared.emit(id)

func _stones() -> Array:
	var zone := get_parent()
	return get_tree().get_nodes_in_group(CircleStone.GROUP_STONES).filter(func(n: Node) -> bool: return zone != null and zone.is_ancestor_of(n)) if is_inside_tree() else []

## Sets what round `i` is fought in, and lifts every other round's condition (-1: all of them).
func _set_condition(i: int) -> void:
	var zone := get_parent()
	var dark_on := i >= 0 and bool(rounds[i].get("dark", false))
	if dark != null and dark.on != dark_on:
		dark.on = dark_on
	if is_inside_tree():
		for stone: CircleStone in _stones():
			if stone.active != dark_on:
				stone.set_active(dark_on)
	for j in rounds.size():
		var path := String(rounds[j].get("draught", ""))
		var draught := zone.get_node_or_null(path) as Draught if zone != null and path != "" else null
		if draught == null:
			continue
		var blows := j == i
		if blows and not draught.visible:
			draught.clock = draught.phase       # its rhythm starts with the round: a calm, a tell, then the first gust
		draught.visible = blows
		draught.process_mode = Node.PROCESS_MODE_INHERIT if blows else Node.PROCESS_MODE_DISABLED

## Asleep: hidden and switched off, as a Conditional leaves what it hides (out of the physics too).
func _sleep(c: Node2D) -> void:
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED

## The prelude's look: the round's creatures stand where they will wake, brightening as it runs (one steady
## brightness under reduced motion).
func _show_rising() -> void:
	var whole := float(rounds[index].get("prelude", PRELUDE))
	var k := 1.0 - clampf(left / maxf(whole, 0.01), 0.0, 1.0)
	var a := DIM_STILL if bool(SaveGame.setting("reduced_motion", false)) else lerpf(DIM, 1.0, k)
	for c in creatures(index):
		c.modulate = Color(1, 1, 1, a)
