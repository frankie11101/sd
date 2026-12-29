extends Node

signal hp_changed(hp: int, max_hp: int)
signal mp_changed(mp: int, max_mp: int)
signal damaged(amount: int)
signal healed(amount: int)
signal died
signal leveled_up(new_level: int)
signal stats_changed

var max_hp := 100
var hp := 100
var max_mp := 50
var mp := 50

var level := 1
var xp := 0
var xp_to_next := 100
var stat_points := 0
var skill_points := 0

var strength := 10
var magic := 10
var dexterity := 10
var vitality := 10

## Small skill tree ranks: { &"fireball": 1, &"whirlwind": 0, ... }
var skills: Dictionary = {}

## Cutscenes, dialogues and menus can't be interrupted by damage.
var ignore_damage_while_locked := true
var _dead := false


func _ready() -> void:
	Inventory.equipment_changed.connect(_on_equipment_changed)


func _on_equipment_changed() -> void:
	hp = mini(hp, get_effective_max_hp())
	mp = mini(mp, get_effective_max_mp())
	hp_changed.emit(hp, get_effective_max_hp())
	mp_changed.emit(mp, get_effective_max_mp())
	stats_changed.emit()


func get_effective_max_hp() -> int:
	return max_hp + int(Inventory.get_total_stat(&"max_hp_bonus")) + (vitality - 10) * 5


func get_effective_max_mp() -> int:
	return max_mp + int(Inventory.get_total_stat(&"max_mp_bonus")) + (magic - 10) * 4


func get_melee_damage() -> int:
	var total_str := strength + int(Inventory.get_total_stat(&"str_bonus"))
	var weapon_dmg := int(Inventory.get_total_stat(&"damage_bonus"))
	# Only the right hand attacks, so a weapon in the left hand adds no damage.
	var left := Inventory.get_equipped(ItemData.EquipSlot.OFFHAND)
	if left:
		weapon_dmg -= left.damage_bonus
	return maxi(1, 5 + weapon_dmg + int(total_str * 0.6))


func get_magic_damage() -> int:
	var total_mag := magic + int(Inventory.get_total_stat(&"mag_bonus"))
	var spell_bonus := int(Inventory.get_total_stat(&"magic_bonus"))
	return maxi(1, 8 + spell_bonus + int(total_mag * 0.8))


func get_armor() -> int:
	var total_dex := dexterity + int(Inventory.get_total_stat(&"dex_bonus"))
	return int(Inventory.get_total_stat(&"armor_bonus")) + int(total_dex * 0.25)


func get_block_reduction() -> float:
	var offhand := Inventory.get_equipped(ItemData.EquipSlot.OFFHAND)
	if offhand and offhand.item_type == ItemData.ItemType.SHIELD:
		return clampf(offhand.block_reduction, 0.1, 0.95)
	return 0.4


func damage(amount: int, show_death_screen := true) -> void:
	if _dead or amount <= 0:
		return
	if ignore_damage_while_locked and DialogueManager.is_locked():
		return

	var mitigated := maxi(1, amount - int(get_armor() * 0.5))
	hp = maxi(hp - mitigated, 0)
	damaged.emit(mitigated)
	hp_changed.emit(hp, get_effective_max_hp())
	if hp <= 0:
		_dead = true
		died.emit()
		if show_death_screen:
			DeathScreen.show_death()


func heal(amount: int) -> void:
	if _dead or amount <= 0:
		return
	var eff_max := get_effective_max_hp()
	var before := hp
	hp = mini(hp + amount, eff_max)
	if hp != before:
		healed.emit(hp - before)
		hp_changed.emit(hp, eff_max)


func use_mana(amount: int) -> bool:
	if _dead or amount < 0 or mp < amount:
		return false
	mp -= amount
	mp_changed.emit(mp, get_effective_max_mp())
	return true


func restore_mana(amount: int) -> void:
	if _dead or amount <= 0:
		return
	var eff_max := get_effective_max_mp()
	var before := mp
	mp = mini(mp + amount, eff_max)
	if mp != before:
		mp_changed.emit(mp, eff_max)


func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		stat_points += 5
		skill_points += 1
		xp_to_next = int(xp_to_next * 1.35)
		hp = get_effective_max_hp()
		mp = get_effective_max_mp()
		hp_changed.emit(hp, hp)
		mp_changed.emit(mp, mp)
		leveled_up.emit(level)
	stats_changed.emit()


func allocate_stat(stat_name: StringName) -> bool:
	if stat_points <= 0:
		return false
	match stat_name:
		&"strength": strength += 1
		&"magic": magic += 1
		&"dexterity": dexterity += 1
		&"vitality": vitality += 1
		_: return false
	stat_points -= 1
	_on_equipment_changed()
	return true


func upgrade_skill(skill_id: StringName, max_rank := 5) -> bool:
	var current := int(skills.get(skill_id, 0))
	if skill_points <= 0 or current >= max_rank:
		return false
	skills[skill_id] = current + 1
	skill_points -= 1
	stats_changed.emit()
	return true


func set_hp(value: int) -> void:
	hp = clampi(value, 0, get_effective_max_hp())
	_dead = false
	hp_changed.emit(hp, get_effective_max_hp())


func set_mp(value: int) -> void:
	mp = clampi(value, 0, get_effective_max_mp())
	mp_changed.emit(mp, get_effective_max_mp())


func is_dead() -> bool:
	return _dead


func kill() -> void:
	if _dead:
		return
	hp = 0
	_dead = true
	hp_changed.emit(hp, get_effective_max_hp())
	died.emit()

#extends Node

#signal hp_changed(hp: int, max_hp: int)
#signal damaged(amount: int)
#signal healed(amount: int)
#signal died
#
#var max_hp := 100
#var hp := 100
### Cutscenes, dialogues and the phone can't be interrupted by damage.
#var ignore_damage_while_locked := true
#
#var _dead := false
#
#
#func damage(amount: int, show_death_screen := true) -> void:
	#if _dead or amount <= 0:
		#return
	#if ignore_damage_while_locked and DialogueManager.is_locked():
		#return
	#hp = maxi(hp - amount, 0)
	#damaged.emit(amount)
	#hp_changed.emit(hp, max_hp)
	#if hp <= 0:
		#_dead = true
		#died.emit()
		#if show_death_screen:
			#DeathScreen.show_death()
#
#
#func heal(amount: int) -> void:
	#if _dead or amount <= 0:
		#return
	#var before := hp
	#hp = mini(hp + amount, max_hp)
	#if hp != before:
		#healed.emit(hp - before)
		#hp_changed.emit(hp, max_hp)
#
#
### Used by loading. Also clears the dead state.
#func set_hp(value: int) -> void:
	#hp = clampi(value, 0, max_hp)
	#_dead = false
	#hp_changed.emit(hp, max_hp)
#
#
#func is_dead() -> bool:
	#return _dead
#
#
### Sets HP to 0 and marks the player as dead, whatever the lock state.
#func kill() -> void:
	#if _dead:
		#return
	#hp = 0
	#_dead = true
	#hp_changed.emit(hp, max_hp)
	#died.emit()
