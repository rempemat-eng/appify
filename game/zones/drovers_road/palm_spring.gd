extends Node
## The bank, its shade and Mirra are always drawn. Accepting The dry pool
## opens the hurdle and adds the two camps and the bank's interactions.

const POOL := "a3_the_dry_pool"
const ENCOUNTERS := preload("res://zones/drovers_road/palm_spring.tscn")

func _ready() -> void:
	if Quests.check({"started": [POOL]}):
		_open()
	else:
		Quests.started.connect(_on_started)

func _on_started(id: String) -> void:
	if id == POOL:
		_open()
		# On load CampNews sees every camp. A live acceptance adds two after its scan.
		(get_parent().get_node("CampNews") as CampNews)._listen()

func _open() -> void:
	var zone := get_parent()
	# The return spawn from the fan is in the bend. Remove the bank's collision
	# before the first physics step, while queue_free waits for the frame to end.
	zone.get_node("Walls/GroveBank").process_mode = Node.PROCESS_MODE_DISABLED
	get_node("dust_gulch").reparent(zone.get_node("Spawns"), false)
	for path: String in ["Walls/GroveBank", "Props/GroveHurdleBody", "Actors/Pic_GroveHurdle", "Actors/PalmGroveWay"]:
		zone.get_node(path).queue_free()
	zone.get_node("Actors").add_child(ENCOUNTERS.instantiate())
	queue_free()
