extends PanelContainer
## The dialogue box, in the HUD's pixel font on its wood panel (ui/ui_style.gd): listens to Dialogue.opened, shows one line at a time with a short type-on
## (instant under reduced motion), advances on E / Enter / gamepad A or Y or a tap on the box, and
## emits Dialogue.closed after the last line. Space and left click stay free for roll and attack.
## When the talk ends in an offer (Dialogue.choice: a seller's gear, core/gear.gd), its answers show as a row of
## buttons under the last line, at least 44 screen px tall: E, Enter, the pad's A or Y, a click or a tap
## presses the focused one (left and right move the focus, which starts on Not now, so paging through with E
## never buys), and the box closes with Dialogue.picked set. A greyed-out answer cannot be pressed. The mouse
## over an answer only lights it (its hover colour): the keyboard focus stays where the keys put it, so a cursor
## drifting over Buy never turns the next E into a purchase; a click or tap presses what it is on. A key that
## arrives with the focus outside the answers (lost to a click elsewhere) puts it back on Not now.

const CHARS_PER_SEC := 60.0

var _lines := PackedStringArray()
var _i := 0
var _shown := 0.0
var _opened_frame := -1
var _held_until := -1                ## the last frame the pause menu still owns the keys
var _name := Label.new()
var _text := Label.new()
var _choices := HBoxContainer.new()
var _choices_frame := -1             ## the frame the answers appeared: the key that showed them does not press one
const CHOICE_ROW := UiStyle.TOUCH + 3

func _ready() -> void:
	add_to_group("dialogue_box")
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -300
	offset_right = 300
	offset_top = -128
	offset_bottom = -44
	add_theme_stylebox_override("panel", UiStyle.panel(6))   # the HUD's wood panel and pixel font
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	add_child(box)
	UiStyle.style_label(_name, UiStyle.TITLE)
	UiStyle.style_label(_text)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(570, UiStyle.LINE * 3)
	box.add_child(_name)
	box.add_child(_text)
	_choices.name = "Choices"
	_choices.add_theme_constant_override("separation", 12)
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.visible = false
	box.add_child(_choices)
	Dialogue.opened.connect(_open)

func _open(speaker: String, lines: PackedStringArray) -> void:
	_lines = lines
	_i = 0
	_name.text = speaker
	_hide_choices()
	_show_line()
	Sound.play(&"talk")
	visible = true
	_opened_frame = Engine.get_process_frames()  # the E that opened the box must not also skip its first line

## The line on the box right now ("" when it is closed), for the play driver and the tests.
func shown_line() -> String:
	return _text.text if visible else ""

func _show_line() -> void:
	_text.text = _lines[_i]
	_shown = float(_text.text.length()) if SaveGame.setting("reduced_motion", false) else 0.0
	_text.visible_characters = int(_shown)

func _process(delta: float) -> void:
	if not visible:
		return
	# This box keeps running under the pause menu (it is drawn there too), but the menu owns the keys:
	# Enter on Resume must not also turn the page, on that frame or the next.
	if get_tree().paused:
		_held_until = Engine.get_process_frames() + 1
		return
	_shown = minf(_shown + CHARS_PER_SEC * delta, _text.text.length())
	_text.visible_characters = int(_shown)
	if Input.is_action_just_pressed("ui_advance") and Engine.get_process_frames() != _opened_frame \
			and Engine.get_process_frames() > _held_until:
		if _choices.visible:
			if Engine.get_process_frames() != _choices_frame:
				var focused := get_viewport().gui_get_focus_owner() as Button
				if focused != null and focused.get_parent() == _choices and not focused.disabled:
					focused.pressed.emit()
				else:
					_focus_not_now()
		else:
			advance()

func _gui_input(event: InputEvent) -> void:
	if get_tree().paused or _choices.visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()

## Finishes the current line, or moves to the next, or closes after the last.
func advance() -> void:
	if _choices.visible:
		return                       # the offer waits for an answer
	Sound.play(&"talk")
	if _shown < _text.text.length():
		_shown = _text.text.length()
		return
	_i += 1
	if _i < _lines.size():
		_show_line()
	elif not Dialogue.choice.is_empty():
		_i = _lines.size() - 1
		_show_choices()
	else:
		visible = false
		Dialogue.closed.emit()

## The offer's answers under its line (Dialogue.choice), the focus on the last (Not now).
func _show_choices() -> void:
	var options: PackedStringArray = Dialogue.choice.get("options", PackedStringArray())
	var enabled: Array = Dialogue.choice.get("enabled", [])
	for i in options.size():
		var b := Button.new()
		b.name = "Choice%d" % i
		b.text = options[i]
		b.disabled = i < enabled.size() and not bool(enabled[i])
		if b.disabled:
			b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, UiStyle.TOUCH)
		b.add_theme_font_override("font", UiStyle.font())
		b.add_theme_font_size_override("font_size", UiStyle.SIZE)
		b.add_theme_color_override("font_color", UiStyle.DIM)
		b.add_theme_color_override("font_disabled_color", Color(UiStyle.DIM, 0.45))
		for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, UiStyle.TITLE)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 8
		empty.content_margin_right = 4
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(state, empty)
		var mark := StyleBoxFlat.new()       # the focused answer: gold, underlined in gold
		mark.draw_center = false
		mark.border_width_bottom = 1
		mark.border_color = UiStyle.TITLE
		b.add_theme_stylebox_override("focus", mark)
		b.pressed.connect(_choose.bind(i))
		_choices.add_child(b)
	offset_top = -128 - CHOICE_ROW
	_choices.visible = true
	_choices_frame = Engine.get_process_frames()
	_focus_not_now()

## The focus on the last answer (Not now).
func _focus_not_now() -> void:
	if _choices.get_child_count() > 0:
		(_choices.get_child(_choices.get_child_count() - 1) as Button).grab_focus()

func _hide_choices() -> void:
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	_choices.visible = false
	offset_top = -128

func _choose(index: int) -> void:
	if not _choices.visible or get_tree().paused:
		return
	Sound.play(&"talk")
	Dialogue.picked = index
	_hide_choices()
	visible = false
	Dialogue.closed.emit()

## The answers on the box now ("" when none), for the play driver and the tests.
func shown_choices() -> PackedStringArray:
	var out := PackedStringArray()
	if visible and _choices.visible:
		for b: Button in _choices.get_children():
			out.append(b.text)
	return out
