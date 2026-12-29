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
	ItemData.EquipSlot.ARMOR: null,
	ItemData.EquipSlot.RING_1: null,
	ItemData.EquipSlot.RING_2: null,
	ItemData.EquipSlot.AMULET: null,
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

	if not has_item(item):
		for slot_key in equipped:
			if equipped[slot_key] == item:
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
	if equipped.get(item.equip_slot) == item:
		equipped[item.equip_slot] = null
	else:
		equipped[item.equip_slot] = item
	equipment_changed.emit()


func get_equipped(slot: ItemData.EquipSlot) -> ItemData:
	return equipped.get(slot) as ItemData


func is_equipped(item: ItemData) -> bool:
	if item == null or item.equip_slot == ItemData.EquipSlot.NONE:
		return false
	return equipped.get(item.equip_slot) == item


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
