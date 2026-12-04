class_name CampNews
extends Node
## Put in a zone: tells the zone when one of its camps is cleared, as a plate, a lever and a restore tell
## theirs (Village.changed with the flag's name: world/pressure_plate.gd, world/seal_lever.gd). A Conditional
## looks again only when a quest moves or the village changes, so a camp cleared while no quest waits on it
## changed nothing on screen until the next talk: the Brackens' flock freed before the drover was asked left
## no sheep at his fire (the audit of #563, finding 1). It reads the camps' own `cleared` signal and changes
## nothing in them; a zone without this node is as it was. The game autosaves on Village.changed, so a camp
## freed here is saved as it is freed.

func _ready() -> void:
	_listen.call_deferred()

func _listen() -> void:
	var zone := get_parent()
	if zone == null:
		return
	for node in zone.find_children("*", "Node2D", true, false):
		var camp := node as Camp
		if camp != null and not camp.cleared.is_connected(_on_cleared):
			camp.cleared.connect(_on_cleared.bind(camp.camp_id))

func _on_cleared(camp_id: String) -> void:
	Village.changed.emit("camp_cleared:" + camp_id)
