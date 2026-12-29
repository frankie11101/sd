class_name SaveSlotCell
extends Control

@export var slot_label: Label
@export var info_label: Label
## Shown only while this slot is selected (border, glow, arrow...). Optional.
@export var selection_frame: CanvasItem
@export var empty_text := "Empty"
@export var unknown_location_text := "Unknown location"
@export var selected_modulate := Color.WHITE
@export var unselected_modulate := Color(0.75, 0.75, 0.75)


func show_slot(index: int, info: Dictionary) -> void:
	if slot_label:
		slot_label.text = "Slot %d" % (index + 1)
	if info_label == null:
		return
	if info.is_empty():
		info_label.text = empty_text
	else:
		var loc := str(info.location)
		if loc == "":
			loc = unknown_location_text
		info_label.text = "%s\n%s   %s" % [loc, str(info.timestamp).substr(0, 16), _format_time(info.playtime)]


func set_selected(value: bool) -> void:
	if selection_frame:
		selection_frame.visible = value
	modulate = selected_modulate if value else unselected_modulate


@warning_ignore("integer_division")
func _format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, (s % 3600) / 60, s % 60]
