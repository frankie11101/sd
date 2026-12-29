extends CanvasLayer

## Drag your scene nodes into these slots in the Inspector so you can move/rename them freely.
@export_group("Containers")
@export var root_ui: Control
@export var target_hud: Control
@export var reticle: Control

@export_group("Vitals")
@export var level_label: Label
@export var gold_label: Label
@export var hp_bar: ProgressBar
@export var hp_label: Label
@export var mp_bar: ProgressBar
@export var mp_label: Label
@export var xp_bar: ProgressBar

@export_group("Equipment")
@export var weapon_label: Label
@export var gear_label: Label

@export_group("Z-Target")
@export var target_name_label: Label
@export var target_hp_bar: ProgressBar

var _last_lock_target: Node3D = null


func _process(delta: float) -> void:
	if root_ui == null:
		return

	var player: Node = get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player):
		root_ui.visible = false
		return

	# Hide the combat HUD during pause menus or active dialogue boxes.
	# DialogueManager uses `_state` (0 = IDLE). Guard against null before checking.
	var dm_state = DialogueManager.get("_state") if DialogueManager else 0
	var in_dialogue: bool = dm_state != null and int(dm_state) != 0
	root_ui.visible = not get_tree().paused and not in_dialogue
	if not root_ui.visible:
		return

	_update_vitals(delta)
	_update_equipment()
	_update_z_target(player, delta)


func _update_vitals(delta: float) -> void:
	var hp_val: float = float(PlayerStats.hp)
	var hp_max: float = maxf(1.0, float(PlayerStats.max_hp))
	var mp_val: float = float(PlayerStats.mp)
	var mp_max: float = maxf(1.0, float(PlayerStats.max_mp))
	var xp_val: float = float(PlayerStats.xp)
	var xp_max: float = maxf(1.0, float(PlayerStats.xp_to_next))

	if hp_bar:
		hp_bar.max_value = hp_max
		hp_bar.value = lerpf(hp_bar.value, hp_val, minf(1.0, delta * 14.0))
	if hp_label:
		hp_label.text = "%d / %d" % [int(hp_val), int(hp_max)]

	if mp_bar:
		mp_bar.max_value = mp_max
		mp_bar.value = lerpf(mp_bar.value, mp_val, minf(1.0, delta * 14.0))
	if mp_label:
		mp_label.text = "%d / %d" % [int(mp_val), int(mp_max)]

	if xp_bar:
		xp_bar.max_value = xp_max
		xp_bar.value = lerpf(xp_bar.value, xp_val, minf(1.0, delta * 10.0))

	if level_label:
		level_label.text = "%d" % int(PlayerStats.level)
	if gold_label:
		gold_label.text = "%d" % int(Inventory.gold)


func _update_equipment() -> void:
	var wpn: ItemData = Inventory.equipped.get(ItemData.EquipSlot.WEAPON, null) as ItemData
	if weapon_label:
		if wpn:
			weapon_label.text = "WPN: %s" % wpn.display_name
			weapon_label.add_theme_color_override("font_color", wpn.get_rarity_color())
		else:
			weapon_label.text = "WPN: Bare Hands"
			weapon_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))

	# Show the first equipped non-weapon item without hardcoding other EquipSlot names.
	var gear: ItemData = null
	for slot in Inventory.equipped:
		if slot != ItemData.EquipSlot.WEAPON and Inventory.equipped[slot] != null:
			gear = Inventory.equipped[slot] as ItemData
			break

	if gear_label:
		if gear:
			gear_label.text = "GEAR: %s" % gear.display_name
			gear_label.add_theme_color_override("font_color", gear.get_rarity_color())
		else:
			gear_label.text = "GEAR: None"
			gear_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.85))


func _update_z_target(player: Node, delta: float) -> void:
	var target: Node3D = player.get("_lock_target") as Node3D
	var cam: Camera3D = get_viewport().get_camera_3d()

	if target == null or not is_instance_valid(target) or cam == null:
		if reticle:
			reticle.visible = false
		if target_hud:
			target_hud.visible = false
		_last_lock_target = null
		return

	if target != _last_lock_target:
		_last_lock_target = target
		if reticle and reticle.has_method("trigger_lock_pulse"):
			reticle.trigger_lock_pulse()

	var world_pos: Vector3 = target.global_position + Vector3.UP * 1.2
	if target.has_method("get_lock_on_position"):
		var custom_pos: Vector3 = target.get_lock_on_position()
		world_pos = custom_pos

	if reticle:
		if cam.is_position_behind(world_pos):
			reticle.visible = false
		else:
			reticle.visible = true
			reticle.position = cam.unproject_position(world_pos)
			if reticle.has_method("tick"):
				reticle.tick(delta)

	var enemy_hp = target.get("hp")
	var enemy_max_hp = target.get("max_hp")
	if target_hud and enemy_hp != null and enemy_max_hp != null:
		target_hud.visible = true
		if target_name_label:
			target_name_label.text = target.name
		if target_hp_bar:
			target_hp_bar.max_value = maxf(1.0, float(enemy_max_hp))
			target_hp_bar.value = float(enemy_hp)
	elif target_hud:
		target_hud.visible = false
