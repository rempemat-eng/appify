extends Node
## One marshal on the platform. He cannot even turn to the player until
## there is steam. His first frame comes from the imported cast at rest.

const MULE := "a3_the_lost_mule"
const WASH := preload("res://zones/dust_gulch/mule_wash.tscn")

@onready var _actors: Node2D = $"../Actors"
@onready var _steam: Conditional = $"../Actors/Steam"
@onready var _cart: Conditional = $"../Ground/CartMule"

func _ready() -> void:
	_steam.visibility_changed.connect(_set_pendle)
	_set_pendle()
	_cart.visibility_changed.connect(_move_shadow)
	_move_shadow()
	if Quests.check({"started": [MULE]}):
		_actors.add_child(WASH.instantiate())
	else:
		Quests.started.connect(_on_started)

func _move_shadow() -> void:
	var feet: Node2D = _cart.get_node("Mule") if _cart.visible else $"../Ground/WashMule/Mule"
	($"../Shades/MuleContact" as ShadePool).global_position = feet.global_position + Vector2(-15, 0)

func _set_pendle() -> void:
	var marshal := _actors.get_node("Pendle") as Interactable
	marshal.verb = "Talk" if _steam.visible else "Look"
	marshal.get_node("Body").set_process(_steam.visible)

func _on_started(id: String) -> void:
	if id == MULE:
		Quests.started.disconnect(_on_started)
		_actors.add_child(WASH.instantiate())
		# A live conversation can add the wash after CampNews scanned the zone.
		($"../CampNews" as CampNews)._listen()
