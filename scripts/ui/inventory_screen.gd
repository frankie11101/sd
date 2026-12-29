extends CanvasLayer

## Dark Souls style equipment screen. The layout lives in inventory_screen.tscn:
## move and restyle things there, this script only fills them in.

@export var root: Control
@export var title_label: Label
@export var hint_label: Label
@export var equipment_page: Control
@export var list_page: Control
@export var list_scroll: ScrollContainer
@export var item_grid: GridContainer
## The box used for each item in the list.
@export var cell_scene: PackedScene

@export_group("Details")
## Optional 3D preview: attach item_model_view.gd to the Preview node.
@export var preview: Control
@export var item_name_label: Label
@export var item_description_label: Label
@export var item_stats_label: Label
@export var player_stats_label: RichTextLabel

@export_group("Texts")
@export var equipment_title := "Equipment"
@export var equipment_hint := "[K] Select     [L] Close"
@export var list_hint := "[K] Equip     [L] Back"
@export var remove_text := "Remove"

const SLOT_NAMES := {
	ItemData.EquipSlot.WEAPON: "Right Hand",
	ItemData.EquipSlot.OFFHAND: "Left Hand",
	ItemData.EquipSlot.HEAD: "Head",
	ItemData.EquipSlot.CHEST: "Chest",
	ItemData.EquipSlot.LEGS: "Legs",
	ItemData.EquipSlot.FEET: "Boots",
	ItemData.EquipSlot.QUICK: "Quick Item",
}

var _open := false
var _slots: Array[InventorySlot] = []
## The equipment box whose list is open. null = equipment page.
var _picking: InventorySlot = null
var _last_slot: InventorySlot
var _mouse_mode := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.hide()
	for node in equipment_page.find_children("*", "Button", true, false):
		var box := node as InventorySlot
		if box:
			_slots.append(box)
			box.pressed.connect(_open_list.bind(box))
			box.focus_entered.connect(_show_details.bind(box.item, box))
			box.mouse_entered.connect(box.grab_focus)


func is_open() -> bool:
	return _open


func open() -> void:
	if _open or not _can_open():
		return
	_open = true
	DialogueManager.lock()
	InteractPrompt.set_shown(false)
	get_tree().paused = true
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.show()
	if _last_slot == null:
		_last_slot = _slots[0]
	_show_equipment()


func close() -> void:
	if not _open:
		return
	_open = false
	_picking = null
	root.hide()
	Input.mouse_mode = _mouse_mode
	get_tree().paused = false
	DialogueManager.unlock()


func _can_open() -> bool:
	return get_tree().get_first_node_in_group("player") != null \
			and not get_tree().paused \
			and not DialogueManager.is_locked() \
			and not PlayerStats.is_dead() \
			and not Transition.get("_is_transitioning")


# ------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if event is InputEventMouse or event.is_echo():
		return
	if not _open:
		if event.is_action_pressed("open_inventory") and _can_open():
			get_viewport().set_input_as_handled()
			open()
		return

	get_viewport().set_input_as_handled()
	if event.is_action_pressed("open_inventory"):
		close()
	# Checked before accept, because Space is both "jump" and "ui_accept".
	elif _pressed(event, ["dodge", "jump", "ui_cancel"]):
		_back()
	elif _pressed(event, ["interact", "ui_accept"]):
		var focused := get_viewport().gui_get_focus_owner() as InventorySlot
		if focused:
			focused.pressed.emit()
	elif _pressed(event, ["move_left", "ui_left"]):
		_move(SIDE_LEFT)
	elif _pressed(event, ["move_right", "ui_right"]):
		_move(SIDE_RIGHT)
	elif _pressed(event, ["move_forward", "ui_up"]):
		_move(SIDE_TOP)
	elif _pressed(event, ["move_back", "ui_down"]):
		_move(SIDE_BOTTOM)


func _pressed(event: InputEvent, actions: Array) -> bool:
	for action in actions:
		if event.is_action_pressed(action):
			return true
	return false


func _move(side: Side) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null:
		return
	var next := focused.find_valid_focus_neighbor(side)
	if next is InventorySlot:
		next.grab_focus()


func _back() -> void:
	if _picking:
		_show_equipment()
	else:
		close()


# ------------------------------------------------------------ pages

func _show_equipment() -> void:
	_picking = null
	list_page.hide()
	equipment_page.show()
	title_label.text = equipment_title
	hint_label.text = equipment_hint
	for box in _slots:
		var item := Inventory.get_equipped(box.slot)
		box.show_item(item, Inventory.count_of(item) if item else 0)
	_last_slot.grab_focus()
	_show_details(_last_slot.item, _last_slot)


func _open_list(box: InventorySlot) -> void:
	_picking = box
	_last_slot = box
	equipment_page.hide()
	list_page.show()
	title_label.text = SLOT_NAMES.get(box.slot, "Items")
	hint_label.text = list_hint

	for child in item_grid.get_children():
		item_grid.remove_child(child)
		child.queue_free()

	var worn := Inventory.get_equipped(box.slot)
	var first := _add_cell(null)
	var to_focus := first
	for item in Inventory.items_for_slot(box.slot):
		var cell := _add_cell(item)
		if item == worn:
			to_focus = cell
	list_scroll.scroll_vertical = 0
	to_focus.grab_focus.call_deferred()


func _add_cell(item: ItemData) -> InventorySlot:
	var cell := cell_scene.instantiate() as InventorySlot
	item_grid.add_child(cell)
	cell.empty_text = remove_text
	cell.show_item(item, Inventory.count_of(item) if item else 0,
			item != null and Inventory.is_equipped(item))
	cell.pressed.connect(_choose.bind(item))
	cell.focus_entered.connect(_show_details.bind(item, cell))
	cell.mouse_entered.connect(cell.grab_focus)
	return cell


func _choose(item: ItemData) -> void:
	if _picking == null:
		return
	# Choosing what you already wear takes it off.
	if item == null or item == Inventory.get_equipped(_picking.slot):
		Inventory.unequip(_picking.slot)
	else:
		Inventory.equip(item, _picking.slot)
	_show_equipment()


# ------------------------------------------------------------ details and stats

func _show_details(_bound_item: ItemData, box: InventorySlot) -> void:
	# Read from the box, so equipment page boxes always show what's in them now.
	var item := box.item
	item_name_label.text = item.display_name if item else (
			remove_text if _picking else SLOT_NAMES.get(box.slot, ""))
	item_name_label.modulate = item.get_rarity_color() if item else Color.WHITE
	item_description_label.text = item.description if item else ""
	item_stats_label.text = _item_stats(item)
	if preview and preview.has_method("set_item"):
		preview.set_item(item)
		preview.set_spinning(true)
	_show_player_stats(item)


func _item_stats(item: ItemData) -> String:
	if item == null:
		return ""
	var lines: PackedStringArray = []
	var fields := {
		"Damage": item.damage_bonus, "Magic damage": item.magic_bonus, "Armor": item.armor_bonus,
		"Strength": item.str_bonus, "Magic": item.mag_bonus, "Dexterity": item.dex_bonus,
		"Max HP": item.max_hp_bonus, "Max MP": item.max_mp_bonus,
		"Restores HP": item.heal_amount, "Restores MP": item.mana_amount,
	}
	for label in fields:
		if fields[label] != 0:
			lines.append("%s  %+d" % [label, fields[label]])
	if item.block_reduction > 0.0:
		lines.append("Block  %d%%" % roundi(item.block_reduction * 100.0))
	if not is_equal_approx(item.equip_speed_multiplier, 1.0):
		lines.append("Move speed  %d%%" % roundi(item.equip_speed_multiplier * 100.0))
	return "\n".join(lines)


func _current_stats() -> Dictionary:
	return {
		"Max HP": PlayerStats.get_effective_max_hp(),
		"Max MP": PlayerStats.get_effective_max_mp(),
		"Attack": PlayerStats.get_melee_damage(),
		"Magic": PlayerStats.get_magic_damage(),
		"Armor": PlayerStats.get_armor(),
		"Block %": roundi(PlayerStats.get_block_reduction() * 100.0),
	}


## Shows your stats, and what they would become if you chose the highlighted item.
func _show_player_stats(item: ItemData) -> void:
	var now := _current_stats()
	var then := now
	if _picking:
		var backup := Inventory.equipped.duplicate()
		Inventory.put_in_slot(item, _picking.slot)
		then = _current_stats()
		Inventory.equipped = backup

	var text := "Level %d\n\n" % PlayerStats.level
	for key in now:
		text += "%s   %d" % [key, now[key]]
		if then[key] != now[key]:
			var color := "#7fd67f" if then[key] > now[key] else "#e06c6c"
			text += "  → [color=%s]%d[/color]" % [color, then[key]]
		text += "\n"
	player_stats_label.text = text
