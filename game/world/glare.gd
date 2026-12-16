class_name Glare
extends Node2D
## The glare of the open sun (docs/story/act3.md, "The two new mechanics", 1; Claude A's reading, 14 Dec 2026).
## One node in a zone that lies under the sun. While the player stands in the open its count runs up; at `limit`
## seconds the glare is on, and the roll's charges stop coming back (actors/player.gd `roll_recharge_paused`,
## the one thing this node sets there). In shade the count runs down, from full to nothing in `clear` seconds, and
## the charges come back at the rate he owns from the moment he is in it. Charges he holds can always be spent.
## It costs no heart and no ground, and it changes nothing else of the roll: its length, its speed and its
## invulnerability are the player's own (Matt, 3 Dec, of a gust: "None, just pushback").
##
## Shade is what is drawn as shade: every ShadePool of the zone (world/shade_pool.gd, the circle test of
## world/light_pool.gd), and, where `lee` is set, the lee test of world/draught.gd with the sun in place of the
## wind: a tall solid (layer 1 and not the low layer) within `lee` texels of the feet on the sunward side.
##
## The count only runs while this node is in the tree and the game is not paused, and stands still while a talk
## is open or the player is down. Leaving the tree clears the player's flag, so no other zone is touched.
##
## What is seen (stand-in drawing, the test build's "unfinished art"): a sun beside the player's head that
## fills as the count runs (`Dial`), and a ring of rays round it while the glare is on (`Hot`); both are gone
## when the count is nothing. The HUD draws the same dial beside the roll meter (ui/hud.gd) for as long as a
## Glare is in the tree, empty while the count is nothing, with rays of its own while the glare is on, and lights
## the roll icons' rims while the charges are held back. All of it is steady: it shows a count and a state, and does
## not blink or move on its own. Under reduced motion the dial fills in four steps, each shown once it is
## reached (a quarter from 2 s, a half from 4, three quarters from 6), so it is full only while the glare is on.

signal turned(on: bool)

const GROUP := "glare"
const LOW_LAYER := 16                 ## the low solids' layer (docs/physics.md): a low solid shades nobody
const PLAYER_UP := 4.0                ## the player's body circle sits this far above the feet
const DIAL_OFFSET := Vector2(72, -72)  ## beside the head, clear of a creature coming from the north
const RIM := Color("#3a2a1a")
const EMPTY := Color("#8a7a5a")
const FULL := Color("#ffd24a")
const HOT := Color("#ff8a3a")

@export var limit := 8.0              ## seconds in the open before the glare is on
@export var clear := 1.0              ## seconds of shade that empty a full count
@export var lee := 0.0                ## texels sunward of the feet that a tall solid shades (0: ShadePools only)
@export var sun := Vector2(-1, -1)    ## the way to the sun (the house light is from the upper left)

var count := 0.0
var in_shade := false

var _player: Player
var _was_hot := false
var _dial: Mark
var _hot: Mark

## One of the two things drawn beside the player's head; it asks the glare what to draw.
class Mark extends Node2D:
	var rays := false

	func _draw() -> void:
		var g := get_parent() as Glare
		if g == null:
			return
		if rays:
			Glare.draw_rays(self, Vector2.ZERO, 12.0)
		else:
			Glare.draw_dial(self, Vector2.ZERO, 12.0, g.shown_fill(), g.hot())

func _ready() -> void:
	add_to_group(GROUP)
	z_index = 3
	_dial = Mark.new()                # made here, not with the node: a glare that never enters a tree leaves nothing
	_hot = Mark.new()
	_dial.name = "Dial"
	_hot.name = "Hot"
	_hot.rays = true
	_dial.visible = false
	_hot.visible = false
	add_child(_hot)
	add_child(_dial)

func _exit_tree() -> void:
	_release()

## True while the glare is on: the count is full.
func hot() -> bool:
	return count >= limit

## How full the count is, 0 to 1.
func fill() -> float:
	return clampf(count / maxf(limit, 0.01), 0.0, 1.0)

## What the dial shows: the fill, or under reduced motion the fill in four steps, each shown once the count has
## reached it, so the full disc is shown only while the glare is on (hot), as it is in normal motion.
func shown_fill() -> float:
	if bool(SaveGame.setting("reduced_motion", false)):
		return floorf(fill() * 4.0 + 0.0001) / 4.0
	return fill()

## True when `feet` (global texels) stand in shade: in a ShadePool of the tree, or in the lee of a tall solid.
func shaded(feet: Vector2, exclude: Array[RID] = []) -> bool:
	if not is_inside_tree():
		return false
	for pool in get_tree().get_nodes_in_group(ShadePool.GROUP):
		if (pool as ShadePool).shades(feet):
			return true
	return lee > 0.0 and _in_lee(feet, exclude)

func _in_lee(feet: Vector2, exclude: Array[RID]) -> bool:
	var from := feet + Vector2(0, -PLAYER_UP)
	var to := from + sun.normalized() * lee
	var skip: Array[RID] = exclude.duplicate()
	for i in 4:
		var q := PhysicsRayQueryParameters2D.create(from, to, 1, skip)
		q.collide_with_areas = false
		var hit := get_world_2d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return false
		var body := hit.collider as CollisionObject2D
		if body == null or (body.collision_layer & LOW_LAYER) == 0:
			return true
		skip.append(hit.rid)          # a low solid: the sun comes over it, look further
	return false

func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or not p.is_inside_tree():
		_release()
		return
	_player = p
	in_shade = shaded(p.global_position, [p.get_rid()])
	if not Dialogue.busy and not p.is_defeated():
		if in_shade:
			count = maxf(count - delta * limit / maxf(clear, 0.01), 0.0)
		else:
			count = minf(count + delta, limit)
	p.roll_recharge_paused = hot() and not in_shade
	if hot() != _was_hot:
		_was_hot = hot()
		turned.emit(_was_hot)
	var centre := to_local(p.global_position + DIAL_OFFSET).round()
	_dial.position = centre
	_hot.position = centre
	_dial.visible = count > 0.0
	_hot.visible = hot()
	_dial.queue_redraw()

## The player's flag goes back to what it is everywhere else.
func _release() -> void:
	if _player != null and is_instance_valid(_player):
		_player.roll_recharge_paused = false
	_player = null

## The sun as a dial: a rim (`rim` texels wide), a dim disc, and the part of it that `fill` (0 to 1) has lit,
## from the top round by the right; the whole disc in the hot tone while the glare is on.
static func draw_dial(on: CanvasItem, at: Vector2, r: float, fill: float, hot: bool, rim := 3.0) -> void:
	on.draw_circle(at, r + rim, RIM)
	on.draw_circle(at, r, EMPTY)
	if hot or fill >= 1.0:
		on.draw_circle(at, r, HOT if hot else FULL)
		return
	if fill < 0.04:
		return                # too thin a slice to draw
	var points := PackedVector2Array([at])
	var steps := maxi(int(ceilf(fill * 24.0)), 1)
	for i in steps + 1:
		var a := -PI / 2.0 + TAU * fill * float(i) / float(steps)
		points.append(at + Vector2(cos(a), sin(a)) * r)
	on.draw_colored_polygon(points, FULL)

## Eight short rays round a dial of radius `r`: each starts `gap` texels off the disc, is `length` long and
## `width` wide in the hot tone, with a dark edge of `edge` texels each side.
static func draw_rays(on: CanvasItem, at: Vector2, r: float, gap := 6.0, length := 6.0, width := 3.0, edge := 1.0) -> void:
	for i in 8:
		var way := Vector2.RIGHT.rotated(TAU * float(i) / 8.0)
		on.draw_line(at + way * (r + gap), at + way * (r + gap + length), RIM, width + 2.0 * edge)
		on.draw_line(at + way * (r + gap), at + way * (r + gap + length), HOT, width)
