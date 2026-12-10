class_name Draught
extends Node2D
## A draught through the ice caves (docs/vision/regions/ice-caves.md: the caves breathe, and you shelter).
## It runs in a rhythm: calm, then a tell (streaks of snow start at the upwind edge of its lane and reach
## across it, filling as the tell runs and brightening once for its last fifth), then a gust. During the
## gust whoever stands in the lane and is not in the lee of a solid is shoved downwind (`push` texels a
## second, through CharacterBody2D.move_and_collide, so walls stop the shove as they stop a walk). A gust
## never hurts: it costs ground. The lee: a solid (layer 1, low solids too) within `lee` texels upwind of
## the feet. Only the player is shoved; the shardstruck keep their footing.
##
## The node stands at the lane's top-left corner; `lane` is its size in texels. The clock starts when the
## node enters the tree and only runs while the zone is in the tree and the game is not paused, so a
## draught never runs on another screen. Under reduced motion the streaks stand still; the timing and the
## shove are the same.
##
## Besides the numbers a zone may change the look, `streak_colour` and `tell_colour` (the ice caves' snow when
## left out), and what gives a lee, `lee_mask` (the physics layers the lee ray meets; 1 when left out: every
## solid, walls and low solids alike, as in the ice caves and the circle). The foundry's steam vents are
## draughts with a steam look whose lee is the low moulds only (16, the low solids' layer), since the wall
## the steam comes out of can give none (docs/vision/regions/foundry.md): the same rhythm, the same shove,
## never a heart.

signal gust_started
signal pushed(who: Node2D)

const STREAK := Color("#eef6ff")
const TELL := Color("#bcd8f0")
const PLAYER_UP := 4.0          ## the player's body circle sits this far above the feet (actors/player.tscn)

@export var lane := Vector2(336, 576)     ## texels, from this node's position
@export var wind := Vector2.DOWN          ## the way it blows (one of the four directions)
@export var calm := 1.2
@export var tell := 0.9
@export var gust := 1.0
@export var phase := 0.0                  ## seconds into the cycle at the start
@export var push := 450.0                 ## texels a second while the gust blows
@export var lee := 96.0                   ## texels upwind of the feet that a solid shelters
@export var streak_colour := STREAK       ## the gust's streaks (the ice caves' snow when left out)
@export var tell_colour := TELL           ## the tell's streaks
@export_flags_2d_physics var lee_mask := 1   ## the layers whose solids give a lee (1: every solid, as before)

var clock := 0.0

func _ready() -> void:
	clock = phase
	z_index = 2

func period() -> float:
	return calm + tell + gust

## "calm", "tell" or "gust" at clock time `t` (now when left out).
func state_at(t: float = -1.0) -> String:
	var c := fmod(clock if t < 0.0 else t, period())
	if c < calm:
		return "calm"
	if c < calm + tell:
		return "tell"
	return "gust"

func state() -> String:
	return state_at()

## Seconds until the next gust begins (0 while one blows).
func until_gust() -> float:
	var c := fmod(clock, period())
	return 0.0 if c >= calm + tell else calm + tell - c

## How far the tell has run, 0 to 1 (0 outside it).
func tell_progress() -> float:
	var c := fmod(clock, period())
	return clampf((c - calm) / maxf(tell, 0.01), 0.0, 1.0) if state() == "tell" else 0.0

## The lane in global texels.
func lane_rect() -> Rect2:
	return Rect2(global_position, lane)

func in_lane(at: Vector2) -> bool:
	return lane_rect().has_point(at)

## True when a solid on `lee_mask` stands within `lee` texels upwind of `feet` (the body's centre, PLAYER_UP
## above them).
func sheltered(feet: Vector2, exclude: Array[RID] = []) -> bool:
	if not is_inside_tree():
		return false
	var from := feet + Vector2(0, -PLAYER_UP)
	var q := PhysicsRayQueryParameters2D.create(from, from - wind.normalized() * lee, lee_mask, exclude)
	q.collide_with_areas = false
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()

## True when the player at `feet` would be shoved by a gust now blowing.
func exposed(feet: Vector2, exclude: Array[RID] = []) -> bool:
	return in_lane(feet) and not sheltered(feet, exclude)

func _physics_process(delta: float) -> void:
	var was := state()
	clock += delta
	var now := state()
	if now == "gust" and was != "gust":
		gust_started.emit()
	queue_redraw()
	if now != "gust":
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null or not player.is_inside_tree() or Dialogue.busy:
		return
	if player.has_method("is_defeated") and player.is_defeated():
		return
	if exposed(player.global_position, [player.get_rid()]):
		player.move_and_collide(wind.normalized() * push * delta)
		pushed.emit(player)

func _draw() -> void:
	var st := state()
	if st == "calm":
		return
	var still := bool(SaveGame.setting("reduced_motion", false))
	var along := wind.normalized()
	var across := along.orthogonal().abs()
	var length := absf(lane.dot(along))
	var width := absf(lane.dot(across))
	var origin := Vector2.ZERO if along.x >= 0.0 and along.y >= 0.0 else lane * Vector2(1.0 if along.x < 0.0 else 0.0, 1.0 if along.y < 0.0 else 0.0)
	var reach := length * (tell_progress() if st == "tell" else 1.0)
	var colour := tell_colour if st == "tell" else streak_colour
	var alpha := 0.5 if st == "tell" else 0.75
	if st == "tell" and tell_progress() >= 0.8:
		alpha = 0.85                          # the last fifth: brighter, once, no blinking
	var n := int(width / 30.0)
	for i in n:
		var off := across * (15.0 + 30.0 * i)
		var drift := 0.0 if still else fmod(clock * (900.0 if st == "gust" else 240.0) + i * 137.0, 120.0)
		var d := -drift if st == "gust" else 0.0
		while d < reach:
			var a := clampf(d, 0.0, reach)
			var b := clampf(d + (54.0 if st == "gust" else 30.0), 0.0, reach)
			if b > a:
				draw_line(((origin + off + along * a) / 3.0).round() * 3.0, ((origin + off + along * b) / 3.0).round() * 3.0,
					Color(colour, alpha), 3.0)
			d += 120.0
