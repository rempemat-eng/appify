class_name GoneIf
extends Node
## Takes its parent out of the zone while `gone_if` (a quest condition as JSON, core/quests.gd) holds: hidden and
## disabled, exactly as a Conditional hides and disables its children (world/conditional.gd), and re-checked on
## the same news. It is for a thing whose own node must keep its place in the scene, where a Conditional round it
## would move it: the water-seller on the Rift's east bank, whom routes and tests find by her path, and who is
## gone from there once she has crossed to Palm Spring (data/plans/rift_crossing.json; docs/story/act3.md,
## Speakers: never both). With `gone_if` empty the parent is never touched.

@export var gone_if := ""

var _cond: Variant = null

func _ready() -> void:
	_cond = JSON.parse_string(gone_if) if gone_if != "" else null
	Quests.started.connect(func(_id: String) -> void: refresh())
	Quests.advanced.connect(func(_id: String, _s: int) -> void: refresh())
	Quests.completed.connect(func(_id: String) -> void: refresh())
	Village.changed.connect(func(_id: String) -> void: refresh())
	refresh()

func gone() -> bool:
	return gone_if != "" and Quests.check(_cond)

func refresh() -> void:
	var host := get_parent() as CanvasItem
	if host == null or gone_if == "":
		return
	var off := gone()
	host.visible = not off
	host.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
	if off:
		# a talk area switched off does not report body_exited: let go of the player's focus here
		var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
		if player != null and player.get("focus") is Node and (player.focus == host or host.is_ancestor_of(player.focus)):
			player.focus = null
