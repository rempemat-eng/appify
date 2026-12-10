class_name CampRemains
extends Conditional
## A picture of what a freed camp leaves behind (a boss standing cold at home), shown on every visit after it is
## freed and not on the visit it is freed in. A Conditional whose `only_if` (as ever) names the camp cleared, and
## which also waits until the camp at `camp_path` holds none of its creatures: a cleared camp lets them go as the
## zone loads (world/camp.gd), while a boss freed on this visit stays, winding down, until the zone is left. So the
## Foreman Engine, which rolls home over some seconds when freed (bosses/foreman_engine.gd), is never drawn twice;
## the Rime Wyrm, which lies down at home at once, needs none of this (zones/ice_caves If_freed_wyrm).

@export var camp_path := NodePath()

func _ready() -> void:
	super._ready()
	refresh.call_deferred()        # the camp may load after this node and let its creatures go then

func shown() -> bool:
	if not super.shown():
		return false
	var camp := get_node_or_null(camp_path)
	if camp == null:
		return true
	for c in camp.get_children():
		if c.has_signal("died") and not c.is_queued_for_deletion():
			return false
	return true
