extends CanvasLayer

const FONT_PATH := "res://assets/fonts/Redaction35-Bold.ttf"

var prompt_text := "[Interact]"
var font_size := 28
var fade_time := 0.15

var _label: Label
var _shown := false
var _tween: Tween


func _ready() -> void:
	layer = 99 # just below the dialogue box (100)

	var ui_theme := Theme.new()
	ui_theme.default_font = load(FONT_PATH)
	ui_theme.default_font_size = font_size

	var margin := MarginContainer.new()
	margin.theme = ui_theme
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_label = Label.new()
	_label.text = prompt_text
	_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_label.modulate.a = 0.0
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1.0))
	_label.add_theme_constant_override("shadow_offset_x", 4)
	_label.add_theme_constant_override("shadow_offset_y", 4)
	_label.add_theme_constant_override("shadow_outline_size", 6)
	margin.add_child(_label)


func set_shown(value: bool) -> void:
	if value == _shown:
		return
	_shown = value
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_label, "modulate:a", 1.0 if value else 0.0, fade_time)
