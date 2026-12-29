extends Node

signal changed
signal equipment_changed
signal gold_changed(new_gold: int)

## Each slot: { "item": ItemData, "quantity": int }
var slots: Array[Dictionary] = []
var gold := 0

var equipped: Dictionary = {
	ItemData.EquipSlot.WEAPON: null,
	ItemData.EquipSlot.OFFHAND: null,
	ItemData.EquipSlot.HEAD: null,
	ItemData.EquipSlot.CHEST: null,
	ItemData.EquipSlot.LEGS: null,
	ItemData.EquipSlot.FEET: null,
	ItemData.EquipSlot.QUICK: null,
}


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if amount <= 0 or gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


func add_item(item: ItemData, quantity := 1) -> void:
	var left := quantity
	for s in slots:
		if left <= 0:
			break
		if s.item.id == item.id and s.quantity < item.max_stack:
			var add := mini(left, item.max_stack - s.quantity)
			s.quantity += add
			left -= add
	while left > 0:
		var add := mini(left, item.max_stack)
		slots.append({"item": item, "quantity": add})
		left -= add
	changed.emit()


func count_of(item: ItemData) -> int:
	var total := 0
	for s in slots:
		if s.item.id == item.id:
			total += s.quantity
	return total


func has_item(item: ItemData, quantity := 1) -> bool:
	return count_of(item) >= quantity


func remove_item(item: ItemData, quantity := 1) -> bool:
	if count_of(item) < quantity:
		return false
	var left := quantity
	for i in range(slots.size() - 1, -1, -1):
		if left <= 0:
			break
		var s := slots[i]
		if s.item.id != item.id:
			continue
		var take := mini(left, s.quantity)
		s.quantity -= take
		left -= take
		if s.quantity <= 0:
			slots.remove_at(i)

	# Never keep more copies equipped than you still own.
	for slot_key in equipped:
		if equipped[slot_key] == item and _times_equipped(item) > count_of(item):
			equipped[slot_key] = null
			equipment_changed.emit()

	changed.emit()
	return true


func use_item(item: ItemData) -> bool:
	if item == null or not has_item(item):
		return false

	if item.equippable and item.equip_slot != ItemData.EquipSlot.NONE:
		toggle_equip(item)
		return true

	if item.heal_amount <= 0 and item.mana_amount <= 0:
		return false

	var used := false
	if item.heal_amount > 0 and PlayerStats.hp < PlayerStats.get_effective_max_hp():
		PlayerStats.heal(item.heal_amount)
		used = true
	if item.mana_amount > 0 and PlayerStats.mp < PlayerStats.get_effective_max_mp():
		PlayerStats.restore_mana(item.mana_amount)
		used = true

	if used and item.consume_on_use:
		remove_item(item, 1)
	return used


func toggle_equip(item: ItemData) -> void:
	if item == null or item.equip_slot == ItemData.EquipSlot.NONE:
		return
	if is_equipped(item):
		for slot_key in equipped:
			if equipped[slot_key] == item:
				equipped[slot_key] = null
		equipment_changed.emit()
	else:
		equip(item, item.equip_slot)


func is_hand_slot(slot: int) -> bool:
	return slot == ItemData.EquipSlot.WEAPON or slot == ItemData.EquipSlot.OFFHAND


## Can this item go in this slot? Anything held in one hand can go in either.
func fits_slot(item: ItemData, slot: int) -> bool:
	if item == null:
		return false
	if slot == ItemData.EquipSlot.QUICK:
		return item.item_type == ItemData.ItemType.CONSUMABLE \
				and (item.heal_amount > 0 or item.mana_amount > 0)
	if is_hand_slot(slot):
		return is_hand_slot(item.equip_slot)
	return item.equip_slot == slot


## Every different item you own that fits the slot.
func items_for_slot(slot: int) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for s in slots:
		if fits_slot(s.item, slot) and s.item not in out:
			out.append(s.item)
	return out


func equip(item: ItemData, slot: int) -> void:
	if not fits_slot(item, slot) or not has_item(item):
		return
	put_in_slot(item, slot)
	equipment_changed.emit()


func unequip(slot: int) -> void:
	if equipped.get(slot) == null:
		return
	equipped[slot] = null
	equipment_changed.emit()


## Changes the slot without emitting signals (the inventory screen uses it to preview stats).
func put_in_slot(item: ItemData, slot: int) -> void:
	equipped[slot] = item
	# With only one copy, moving it to a slot takes it out of the other one.
	if item and _times_equipped(item) > count_of(item):
		for slot_key in equipped:
			if slot_key != slot and equipped[slot_key] == item:
				equipped[slot_key] = null
				break


func use_quick_item() -> bool:
	return use_item(get_equipped(ItemData.EquipSlot.QUICK))


func _times_equipped(item: ItemData) -> int:
	return equipped.values().count(item)


func get_equipped(slot: ItemData.EquipSlot) -> ItemData:
	return equipped.get(slot) as ItemData


func is_equipped(item: ItemData) -> bool:
	return item != null and item in equipped.values()


func get_total_stat(property_name: StringName) -> float:
	var total := 0.0
	for slot_key in equipped:
		var item: ItemData = equipped[slot_key]
		if item:
			total += float(item.get(property_name))
	return total

# extends Node

# signal changed

# ## Each slot: { "item": ItemData, "quantity": int }
# var slots: Array[Dictionary] = []

# func add_item(item: ItemData, quantity := 1) -> void:
# 	var left := quantity
# 	for s in slots:
# 		if left <= 0:
# 			break
# 		if s.item.id == item.id and s.quantity < item.max_stack:
# 			var add := mini(left, item.max_stack - s.quantity)
# 			s.quantity += add
# 			left -= add
# 	while left > 0:
# 		var add := mini(left, item.max_stack)
# 		slots.append({"item": item, "quantity": add})
# 		left -= add
# 	changed.emit()

# func count_of(item: ItemData) -> int:
# 	var total := 0
# 	for s in slots:
# 		if s.item.id == item.id:
# 			total += s.quantity
# 	return total


# func has_item(item: ItemData, quantity := 1) -> bool:
# 	return count_of(item) >= quantity


# func remove_item(item: ItemData, quantity := 1) -> bool:
# 	if count_of(item) < quantity:
# 		return false
# 	var left := quantity
# 	for i in range(slots.size() - 1, -1, -1):
# 		if left <= 0:
# 			break
# 		var s := slots[i]
# 		if s.item.id != item.id:
# 			continue
# 		var take := mini(left, s.quantity)
# 		s.quantity -= take
# 		left -= take
# 		if s.quantity <= 0:
# 			slots.remove_at(i)
# 	changed.emit()
# 	return true
