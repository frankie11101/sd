extends Node

signal about_to_load

const SLOT_COUNT := 8
const SAVE_DIR := "user://saves"
const VERSION := 1

## World-state flags ("this pickup was taken", "this door is open"). Saved in every slot.
var flags := {}
var playtime := 0.0
var _loading := false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func _process(delta: float) -> void:
	playtime += delta


# ------------------------------------------------------------ world flags

func _key(node: Node, tag: String) -> String:
	return "%s#%s" % [node.get_path(), tag]


func is_marked(node: Node, tag := "done") -> bool:
	return bool(flags.get(_key(node, tag), false))


func mark(node: Node, tag := "done", value := true) -> void:
	flags[_key(node, tag)] = value


# ------------------------------------------------------------ slots

func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func any_save() -> bool:
	for i in SLOT_COUNT:
		if has_slot(i):
			return true
	return false


func get_slot_info(slot: int) -> Dictionary:
	var d := _read_slot(slot)
	if d.is_empty():
		return {}
	return {
		"location": str(d.get("location", "")),
		"timestamp": str(d.get("timestamp", "")),
		"playtime": float(d.get("playtime", 0.0)),
	}


func _read_slot(slot: int) -> Dictionary:
	if not has_slot(slot):
		return {}
	var f := FileAccess.open(_slot_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


func save_to_slot(slot: int, location := "") -> bool:
	var data := {
		"version": VERSION,
		"timestamp": Time.get_datetime_string_from_system(false, true),
		"playtime": playtime,
		"location": location,
		"scene": get_tree().current_scene.scene_file_path,
		"inventory": _serialize_inventory(),
		"equipped": _serialize_equipped(),
		"flags": flags,
		"hp": PlayerStats.hp,
	}
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("get_save_data"):
		data["player"] = player.get_save_data()

	# Write to a temp file first, so a crash mid-save can't corrupt the slot.
	var path := _slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: couldn't write %s" % tmp)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(tmp, path)
	return true


func load_slot(slot: int) -> void:
	if _loading:
		return
	var data := _read_slot(slot)
	if data.is_empty():
		return
	_loading = true

	await Transition.close(0.5)
	about_to_load.emit()

	# Clean up anything the old scene left running.
	get_tree().paused = false
	DialogueManager.reset()
	InteractPrompt.set_shown(false)

	flags = data.get("flags", {})
	playtime = float(data.get("playtime", 0.0))
	_restore_inventory(data.get("inventory", []))
	_restore_equipped(data.get("equipped", {}))
	
	PlayerStats.set_hp(int(data.get("hp", PlayerStats.max_hp)))

	var scene_path := str(data.get("scene", ""))
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		scene_path = get_tree().current_scene.scene_file_path

	var old_player := get_tree().get_first_node_in_group("player")
	get_tree().change_scene_to_file(scene_path)

	var player: Node = null
	for i in 20:
		await get_tree().process_frame
		player = get_tree().get_first_node_in_group("player")
		if player and player != old_player:
			break
	if player and player.has_method("apply_save_data"):
		player.apply_save_data(data.get("player", {}))

	await get_tree().physics_frame
	await Transition.open(0.6)
	_loading = false


# ------------------------------------------------------------ inventory

func _serialize_inventory() -> Array:
	var out := []
	for s in Inventory.slots:
		var item: ItemData = s.item
		if item.resource_path != "":
			out.append({"path": item.resource_path, "quantity": s.quantity})
	return out


func _restore_inventory(entries: Array) -> void:
	Inventory.slots.clear()
	for e in entries:
		var p := str(e.get("path", ""))
		if ResourceLoader.exists(p):
			var item := load(p) as ItemData
			if item:
				Inventory.add_item(item, int(e.get("quantity", 1)))
	Inventory.changed.emit()


func _serialize_equipped() -> Dictionary:
	var out := {}
	for slot_key in Inventory.equipped:
		var item: ItemData = Inventory.equipped[slot_key]
		if item and item.resource_path != "":
			out[str(slot_key)] = item.resource_path
	return out


func _restore_equipped(entries: Dictionary) -> void:
	for slot_key in Inventory.equipped:
		var p := str(entries.get(str(slot_key), ""))
		Inventory.equipped[slot_key] = load(p) as ItemData if ResourceLoader.exists(p) else null
	Inventory.equipment_changed.emit()
