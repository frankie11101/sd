extends CanvasLayer

const FONT_PATH := "res://assets/fonts/Redaction35-Bold.ttf"

var font_size := 28
var fade_time := 0.3
## Distance from the bottom edge. Higher than the dialogue box so they don't overlap.
var bottom_margin := 170

var _label: Label
var _tween: Tween


func _ready() -> void:
	layer = 98 # below the dialogue box (100) and the [A] prompt (99)

	var ui_theme := Theme.new()
	ui_theme.default_font = load(FONT_PATH)
	ui_theme.default_font_size = font_size

	var margin := MarginContainer.new()
	margin.theme = ui_theme
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 250)
	margin.add_theme_constant_override("margin_right", 250)
	margin.add_theme_constant_override("margin_bottom", bottom_margin)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_label.modulate.a = 0.0
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1.0))
	_label.add_theme_constant_override("shadow_offset_x", 3)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.add_theme_constant_override("shadow_outline_size", 8)
	margin.add_child(_label)


func _process(_delta: float) -> void:
	# Stay out of the way while a dialogue, cutscene or the phone is on screen.
	_label.visible = not DialogueManager.is_locked()


func show_message(text: String, duration := 3.0) -> void:
	if _tween:
		_tween.kill()
	_label.text = text
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 1.0, fade_time)
	_tween.tween_interval(duration)
	_tween.tween_property(_label, "modulate:a", 0.0, fade_time)


func hide_message() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 0.0, fade_time)
