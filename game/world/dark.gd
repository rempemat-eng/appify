class_name Dark
extends CanvasModulate
## The dark of a place no daylight reaches (the barrow: docs/vision/regions/the-barrow.md). One node in the
## zone: it multiplies everything drawn in the world by its colour, and each light source (a Brazier, a
## LightPool) adds its circle back with a PointLight2D. Cheap and finite: one canvas colour and one textured
## quad a light, nothing per frame but the player's glow following him. The HUD, the dialogue box and the test
## build's tag are on their own canvas layer and are not touched.
##
## The rule, read by whoever asks (`Dark.lit(tree, at)`): a point is lit when it is inside the circle of a
## light source that is alight. A source is any node in the group "light_source" with `lights(at)`. The circle
## that is drawn is the circle that counts: a light's picture is a disc of its rule radius (`disc`).
##
## What must be seen in the dark draws unshaded (`Dark.unshaded()`: the canvas colour and the lights leave
## an unshaded item alone): eyes, tells, a flame, the glance mark. The player is always seen: a glow of his
## own goes with him (`glow_radius` texels, cool and dim). The glow is no light source: it is not in the
## group, so nothing that keeps to the dark minds it.
##
## Stand-in drawing (the test build's "unfinished art").

const GROUP := "light_source"
const DENSITY := 3.0
## A light's disc: full to RIM of its radius, then one dimmer step to its edge (texel grid, no gradient).
const RIM := 0.86
const RIM_LEVEL := 0.62

@export var glow_radius := 66.0                 ## texels: the player's own glow (0: none)
@export var glow_energy := 0.42
@export var glow_colour := Color("#b8c4e0")
## False: no dark here for now. Nothing is dimmed and the glow is off, until it is set again (the circle's
## trial is dark for one round only: world/circle_trial.gd). The barrow leaves it true.
@export var on := true:
	set(value):
		on = value
		visible = value
		_follow()

var _glow: PointLight2D

static var _discs := {}
static var _unshaded: CanvasItemMaterial

## True when `at` (global texels) is inside the circle of a light source that is alight.
static func lit(tree: SceneTree, at: Vector2) -> bool:
	if tree == null:
		return false
	for s in tree.get_nodes_in_group(GROUP):
		if (s as Node).is_inside_tree() and s.lights(at):
			return true
	return false

## The light sources of the tree that are in it now.
static func sources(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group(GROUP).filter(func(s: Node) -> bool: return s.is_inside_tree()) if tree != null else []

## The material of what is seen in the dark: unshaded, so neither the dark nor a light changes its colours.
static func unshaded() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded

## A light's picture: a disc `radius` texels across the middle, drawn on the world px grid (3 texels), white to
## RIM of the radius and RIM_LEVEL from there to the edge. One texture a radius, made once.
static func disc(radius: float) -> Texture2D:
	var key := int(round(radius))
	if _discs.has(key):
		return _discs[key]
	var r := radius / DENSITY
	var n := int(ceil(r)) * 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := (Vector2(x + 0.5, y + 0.5) - c).length()
			if d <= r * RIM:
				img.set_pixel(x, y, Color.WHITE)
			elif d <= r:
				img.set_pixel(x, y, Color(RIM_LEVEL, RIM_LEVEL, RIM_LEVEL, 1.0))
	img.resize(n * int(DENSITY), n * int(DENSITY), Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_discs[key] = tex
	return tex

## A PointLight2D showing a circle of `radius` texels in `colour`: the picture of a light source.
static func lamp(radius: float, colour: Color, energy := 1.0) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = disc(radius)
	l.color = colour
	l.energy = energy
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.shadow_enabled = false
	return l

func _ready() -> void:
	visible = on
	if glow_radius > 0.0:
		_glow = lamp(glow_radius, glow_colour, glow_energy)
		_glow.name = "Glow"
		_glow.top_level = true
		add_child(_glow)
	_follow()

func _process(_delta: float) -> void:
	_follow()

func _follow() -> void:
	if _glow == null or not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	_glow.visible = on and p != null and p.is_inside_tree()
	if _glow.visible:
		_glow.global_position = (p.global_position + Vector2(0, -8.0 * DENSITY)).round()
