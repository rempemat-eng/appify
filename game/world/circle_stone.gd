class_name CircleStone
extends Brazier
## A cup stone of the stone circle (docs/vision/regions/circle-trial.md): a low standing stone with a hollow in
## its top that takes a light. It is the barrow's Brazier in every way (the prompt "Light", the catch, the burn,
## burning low, out and cold, the circle that is drawn being the circle that counts: world/brazier.gd) with one
## rule more: it takes a light only while the circle's trial says so (`active`, set by world/circle_trial.gd for
## the dark round). Outside that round it has no prompt and cannot be struck, and what burnt is put out when the
## round ends. From its `steady_flag` (the trial stood) it burns without end, as the barrow hall's braziers do.
##
## Its light's circle is a picture for the dark (a PointLight2D that adds to the canvas), so it is drawn only
## while the stone is `active`: in daylight a flame shows on the stone and nothing is added to the ground.
## Lighting is free and nothing is saved. Stand-in drawing (the test build's "unfinished art").

const GROUP_STONES := "circle_stone"
const STONE := Color("#8b8f86")
const STONE_LIT := Color("#a9ab9c")
const STONE_DARK := Color("#5d625c")

## True while the trial lets it be lit (the dark round).
var active := false

func _ready() -> void:
	super._ready()
	add_to_group(GROUP_STONES)

## The trial switches it on for the dark round and off after it. Off, it goes out (a steady one burns on).
func set_active(value: bool) -> void:
	active = value
	if not value and not steady and state != "out":
		put_out(0.0, true)
	_show()

func can_light() -> bool:
	return active and super.can_light()

func _show() -> void:
	super._show()
	if _lamp != null:
		_lamp.visible = _lamp.visible and active

func _draw() -> void:
	# the stone: a squat block with a darker foot and a hollow in its top (the flame stands in it, as in a bowl)
	var tone := STONE_LIT if state == "burning" else STONE
	draw_rect(Rect2(-18, -33, 36, 36), INK)
	draw_rect(Rect2(-15, -30, 30, 30), tone)
	draw_rect(Rect2(-15, -6, 30, 6), STONE_DARK)
	draw_rect(Rect2(-9, -30, 18, 3), STONE_DARK)
