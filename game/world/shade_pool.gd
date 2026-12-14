class_name ShadePool
extends Node2D
## A patch of shade under the sun (world/glare.gd; docs/story/act3.md, the glare): what is drawn as shade is
## shade. Either a circle of `radius` texels round the node (the circle test of world/light_pool.gd: a palm, a
## rock, an awning) or, when `extent` is set, the rectangle of that size from the node's position (a mesa's
## shadow). It stands for as long as it is in the tree: nothing moves, blinks, is paid or is saved. The shape
## that is drawn is the shape that counts. Stand-in drawing (the test build's "unfinished art"): one flat tone
## two steps down from the ground, on the ground and under everyone.

const GROUP := "shade"
const TONE := Color(0.13, 0.1, 0.2, 0.36)

@export var radius := 84.0                     ## texels; used while `extent` is zero
@export var extent := Vector2.ZERO             ## texels; a rectangle from the node's position when set
@export var colour := TONE

func _ready() -> void:
	add_to_group(GROUP)
	z_index = -8            # over the ground (-10), under the props' solids (-5) and everyone who stands

func is_rect() -> bool:
	return extent.x > 0.0 and extent.y > 0.0

## The shade's box in global texels.
func box() -> Rect2:
	if is_rect():
		return Rect2(global_position, extent)
	return Rect2(global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)

## True when `at` (global texels, the feet) stands in this shade.
func shades(at: Vector2) -> bool:
	if not is_inside_tree():
		return false
	if is_rect():
		return Rect2(global_position, extent).has_point(at)
	return at.distance_to(global_position) <= radius

func _draw() -> void:
	if is_rect():
		draw_rect(Rect2(Vector2.ZERO, extent), colour)
		return
	# a disc on the texel grid: rows 3 texels high, each as wide as the circle is there
	var y := -radius
	while y < radius:
		var mid := y + 1.5
		var half := floorf(sqrt(maxf(radius * radius - mid * mid, 0.0)) / 3.0) * 3.0
		if half > 0.0:
			draw_rect(Rect2(-half, y, half * 2.0, 3.0), colour)
		y += 3.0
