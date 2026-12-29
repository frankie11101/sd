class_name SaveSlotsView
extends Control

enum Mode { SAVE, LOAD }

signal saved(slot: int)

@export var mode := Mode.SAVE
@export var grid: GridContainer
@export var title_label: Label
@export var status_label: Label

@export_group("Texts")
@export var save_title := "Save Game"
@export var load_title := "Load Game"
@export var select_hint := "[A] Select"
@export var empty_slot_text := "Empty slot"
@export var saved_text := "Saved to slot %d."
@export var save_failed_text := "Couldn't save."
@export var confirm_text := "Overwrite slot %d?   [A] Yes   Back: No"

var location_name := ""
var _cells: Array[SaveSlotCell] = []
var _selected := 0
var _confirming := false


func _ready() -> void:
	if grid == null:
		push_error("SaveSlotsView '%s': assign Grid (and Title/Status labels) in the Inspector." % name)
		return
	for c in grid.get_children():
		if c is SaveSlotCell:
			_cells.append(c)
	if _cells.size() != SaveManager.SLOT_COUNT:
		push_warning("SaveSlotsView: found %d slot cells, expected %d." % [_cells.size(), SaveManager.SLOT_COUNT])
	refresh()


func opened() -> void:
	_confirming = false
	refresh()


func navigate(dir: Vector2i) -> void:
	if _confirming or _cells.is_empty():
		return
	var columns := maxi(grid.columns, 1)
	var target := _selected
	if dir == Vector2i.LEFT:
		target -= 1
	elif dir == Vector2i.RIGHT:
		target += 1
	elif dir == Vector2i.UP:
		target -= columns
	elif dir == Vector2i.DOWN:
		target += columns
	target = clampi(target, 0, _cells.size() - 1)
	if target != _selected:
		_selected = target
		_restyle()


func accept() -> void:
	if _cells.is_empty():
		return
	if mode == Mode.LOAD:
		if SaveManager.has_slot(_selected):
			SaveManager.load_slot(_selected)
		return

	if SaveManager.has_slot(_selected) and not _confirming:
		_confirming = true
		_update_status()
		return

	_confirming = false
	var ok := SaveManager.save_to_slot(_selected, location_name)
	refresh()
	if ok:
		saved.emit(_selected)
	if status_label:
		status_label.text = (saved_text % (_selected + 1)) if ok else save_failed_text


func is_confirming() -> bool:
	return _confirming


func cancel_confirm() -> void:
	_confirming = false
	_update_status()


func refresh() -> void:
	if title_label:
		title_label.text = save_title if mode == Mode.SAVE else load_title
	for i in _cells.size():
		_cells[i].show_slot(i, SaveManager.get_slot_info(i))
	_restyle()


func _restyle() -> void:
	for i in _cells.size():
		_cells[i].set_selected(i == _selected)
	_update_status()


func _update_status() -> void:
	if status_label == null:
		return
	if _confirming:
		status_label.text = confirm_text % (_selected + 1)
	elif mode == Mode.LOAD and not SaveManager.has_slot(_selected):
		status_label.text = empty_slot_text
	else:
		status_label.text = select_hint

#class_name SaveSlotsView
#extends PhoneApp
#
#enum Mode { SAVE, LOAD }
#
#signal saved(slot: int)
#
#@export var mode := Mode.SAVE
### The GridContainer holding the 8 SaveSlotCell instances.
#@export var grid: GridContainer
#@export var title_label: Label
#@export var status_label: Label
#
#@export_group("Texts")
#@export var save_title := "Save Game"
#@export var load_title := "Load Game"
#@export var select_hint := "[A] Select"
#@export var empty_slot_text := "Empty slot"
#@export var saved_text := "Saved to slot %d."
#@export var save_failed_text := "Couldn't save."
#@export var confirm_text := "Overwrite slot %d?   [A] Yes   Back: No"
#
### Set by the save point; stored in the slot ("Mansion - Hall").
#var location_name := ""
#
#var _cells: Array[SaveSlotCell] = []
#var _selected := 0
#var _confirming := false
#
#
#func _ready() -> void:
	#if grid == null:
		#push_error("SaveSlotsView '%s': assign Grid (and Title/Status labels) in the Inspector." % name)
		#return
	#
	#for c in grid.get_children():
		#if c is SaveSlotCell:
			#_cells.append(c)
	#if _cells.size() != SaveManager.SLOT_COUNT:
		#push_warning("SaveSlotsView: found %d slot cells, expected %d." % [_cells.size(), SaveManager.SLOT_COUNT])
	#refresh()
#
#
## ---------------------------------------------------------------- PhoneApp interface
#
#func opened() -> void:
	#_confirming = false
	#refresh()
#
#
#func navigate(dir: Vector2i) -> void:
	#if _confirming or _cells.is_empty():
		#return
	#var columns := maxi(grid.columns, 1)
	#var target := _selected
	#if dir == Vector2i.LEFT:
		#target -= 1
	#elif dir == Vector2i.RIGHT:
		#target += 1
	#elif dir == Vector2i.UP:
		#target -= columns
	#elif dir == Vector2i.DOWN:
		#target += columns
	#target = clampi(target, 0, _cells.size() - 1)
	#if target != _selected:
		#_selected = target
		#_restyle()
#
#
#func accept() -> void:
	#if _cells.is_empty():
		#return
#
	#if mode == Mode.LOAD:
		#if SaveManager.has_slot(_selected):
			#SaveManager.load_slot(_selected)
		#return
#
	## Saving over an existing slot asks first.
	#if SaveManager.has_slot(_selected) and not _confirming:
		#_confirming = true
		#_update_status()
		#return
#
	#_confirming = false
	#var ok := SaveManager.save_to_slot(_selected, location_name)
	#refresh()
	#if ok:
		#saved.emit(_selected)
	#if status_label:
		#status_label.text = (saved_text % (_selected + 1)) if ok else save_failed_text
#
#
#func is_confirming() -> bool:
	#return _confirming
#
#
#func cancel_confirm() -> void:
	#_confirming = false
	#_update_status()
#
#
## ---------------------------------------------------------------- display
#
#func refresh() -> void:
	#if title_label:
		#title_label.text = save_title if mode == Mode.SAVE else load_title
	#for i in _cells.size():
		#_cells[i].show_slot(i, SaveManager.get_slot_info(i))
	#_restyle()
#
#
#func _restyle() -> void:
	#for i in _cells.size():
		#_cells[i].set_selected(i == _selected)
	#_update_status()
#
#
#func _update_status() -> void:
	#if status_label == null:
		#return
	#if _confirming:
		#status_label.text = confirm_text % (_selected + 1)
	#elif mode == Mode.LOAD and not SaveManager.has_slot(_selected):
		#status_label.text = empty_slot_text
	#else:
		#status_label.text = select_hint
