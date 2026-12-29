class_name ItemData
extends Resource

enum Rarity { COMMON, MAGIC, RARE, UNIQUE }
enum ItemType { CONSUMABLE, WEAPON, SHIELD, ARMOR, ACCESSORY, SPELL_TOME, KEY_ITEM, GOLD }
## WEAPON = right hand, OFFHAND = left hand. The order matters: .tres files store the number.
enum EquipSlot { NONE, WEAPON, OFFHAND, CHEST, HEAD, LEGS, FEET, QUICK }

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
@export var scene: PackedScene
## Picture shown in the inventory. Empty = the name is shown instead.
@export var icon: Texture2D
@export var max_stack := 1

@export_group("RPG & Rarity")
@export var item_type: ItemType = ItemType.CONSUMABLE
@export var rarity: Rarity = Rarity.COMMON
@export var equip_slot: EquipSlot = EquipSlot.NONE
@export var gold_value := 10
@export var required_level := 1

@export_group("Audio")
@export var pickup_sound: AudioStream
@export_range(-40.0, 6.0, 0.5) var pickup_volume_db := 0.0
@export var use_sound: AudioStream

@export_group("Use")
@export var heal_amount := 0
@export var mana_amount := 0
@export var consume_on_use := true
@export var can_discard := true

@export_group("Equip & Combat Stats")
@export var equippable := false
@export var equip_scene: PackedScene
@export var equip_speed_multiplier := 1.0
@export var damage_bonus := 0
@export var magic_bonus := 0
@export var armor_bonus := 0
@export_range(0.0, 1.0, 0.05) var block_reduction := 0.0
@export var str_bonus := 0
@export var mag_bonus := 0
@export var dex_bonus := 0
@export var vit_bonus := 0
@export var max_hp_bonus := 0
@export var max_mp_bonus := 0


func get_rarity_color() -> Color:
	match rarity:
		Rarity.MAGIC:
			return Color(0.4, 0.65, 1.0)
		Rarity.RARE:
			return Color(1.0, 0.85, 0.25)
		Rarity.UNIQUE:
			return Color(1.0, 0.5, 0.15)
		_:
			return Color(0.92, 0.92, 0.92)


static func compute_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var inverse := root.global_transform.affine_inverse()
	for n in root.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		var box: AABB = (inverse * vi.global_transform) * vi.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result

#class_name ItemData
#extends Resource
#
#@export var id: StringName
#@export var display_name := ""
#@export_multiline var description := ""
### Shown in the world, the loot screen and later the inventory screen.
#@export var scene: PackedScene
#@export var max_stack := 1
#@export_group("Audio")
### Plays when the item is picked up. Drag a .ogg / .wav / .mp3 here.
#@export var pickup_sound: AudioStream
#@export_range(-40.0, 6.0, 0.5) var pickup_volume_db := 0.0
#
#@export_group("Use")
### HP restored when used from the phone. 0 = can't be used.
#@export var heal_amount := 0
### One is removed from the inventory when used.
#@export var consume_on_use := true
### Turn off for key items, so they can't be thrown away.
#@export var can_discard := true
#@export var use_sound: AudioStream
#
#@export_group("Equip")
### "Use" in the phone equips this item (and unequips it on the next Use) instead of consuming it.
#@export var equippable := false
### Spawned as a child of the player while equipped. Leave empty to reuse `scene`.
#@export var equip_scene: PackedScene
### Multiplies horizontal speed while equipped (0.5 = half speed, 1.0 = no change).
#@export var equip_speed_multiplier := 1.0
#
### Bounding box of every visual under `root`, in `root`'s local space. Needs to be inside the tree.
#static func compute_aabb(root: Node3D) -> AABB:
	#var result := AABB()
	#var first := true
	#var inverse := root.global_transform.affine_inverse()
	#for n in root.find_children("*", "VisualInstance3D", true, false):
		#var vi := n as VisualInstance3D
		#var box: AABB = (inverse * vi.global_transform) * vi.get_aabb()
		#result = box if first else result.merge(box)
		#first = false
	#return result
