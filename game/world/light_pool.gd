class_name LightPool
extends Node2D
## A steady pool of light in a dark place (world/dark.gd): daylight through the barrow's mouth. It is alight
## for as long as it is in the tree, and a point within `radius` texels of it is lit. Nothing is lit, put
## out, paid or saved. Stand-in drawing (the test build's "unfinished art").

@export var radius := 132.0                    ## texels
@export var colour := Color("#fff4dc")

func _ready() -> void:
	add_to_group(Dark.GROUP)
	var lamp := Dark.lamp(radius, colour)
	lamp.name = "Light"
	add_child(lamp)

func burning() -> bool:
	return true

## True when `at` (global texels) is in this light.
func lights(at: Vector2) -> bool:
	return is_inside_tree() and at.distance_to(global_position) <= radius
