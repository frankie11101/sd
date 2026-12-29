class_name ItemPickup
extends Interactable

@export var item: ItemData
@export var quantity := 1
@export var gold_amount := 0
## Set true for enemy/chest drops so they aren't tracked by static scene SaveManager paths.
@export var is_dynamic_drop := false
@export var auto_spawn_model := true


func _ready() -> void:
	super._ready()
	if not is_dynamic_drop and SaveManager.is_marked(self):
		queue_free()
		return
	if auto_spawn_model and item and item.scene:
		add_child(item.scene.instantiate())


func interact(player: Node3D) -> void:
	if gold_amount > 0:
		Inventory.add_gold(gold_amount)
	if item:
		Inventory.add_item(item, quantity)
		if not is_dynamic_drop:
			await LootScreen.show_item(item, quantity)

	player.unregister_interactable(self)
	if not is_dynamic_drop:
		SaveManager.mark(self)
	queue_free()

#class_name ItemData
#extends Resource
#
#enum Rarity { COMMON, MAGIC, RARE, UNIQUE }
#enum ItemType { CONSUMABLE, WEAPON, SHIELD, ARMOR, ACCESSORY, SPELL_TOME, KEY_ITEM, GOLD }
#enum EquipSlot { NONE, WEAPON, OFFHAND, ARMOR, RING_1, RING_2, AMULET }
#
#@export var id: StringName
#@export var display_name := ""
#@export_multiline var description := ""
#@export var scene: PackedScene
#@export var max_stack := 1
#
#@export_group("RPG & Rarity")
#@export var item_type: ItemType = ItemType.CONSUMABLE
#@export var rarity: Rarity = Rarity.COMMON
#@export var equip_slot: EquipSlot = EquipSlot.NONE
#@export var gold_value := 10
#@export var required_level := 1
#
#@export_group("Audio")
#@export var pickup_sound: AudioStream
#@export_range(-40.0, 6.0, 0.5) var pickup_volume_db := 0.0
#@export var use_sound: AudioStream
#
#@export_group("Use")
#@export var heal_amount := 0
#@export var mana_amount := 0
#@export var consume_on_use := true
#@export var can_discard := true
#
#@export_group("Equip & Combat Stats")
#@export var equippable := false
#@export var equip_scene: PackedScene
#@export var equip_speed_multiplier := 1.0
#@export var damage_bonus := 0
#@export var magic_bonus := 0
#@export var armor_bonus := 0
#@export_range(0.0, 1.0, 0.05) var block_reduction := 0.0
#@export var str_bonus := 0
#@export var mag_bonus := 0
#@export var dex_bonus := 0
#@export var vit_bonus := 0
#@export var max_hp_bonus := 0
#@export var max_mp_bonus := 0
#
#
#func get_rarity_color() -> Color:
	#match rarity:
		#Rarity.MAGIC:
			#return Color(0.4, 0.65, 1.0)
		#Rarity.RARE:
			#return Color(1.0, 0.85, 0.25)
		#Rarity.UNIQUE:
			#return Color(1.0, 0.5, 0.15)
		#_:
			#return Color(0.92, 0.92, 0.92)
#
#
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
#
## class_name ItemPickup
## extends Interactable
#
## @export var item: ItemData
## @export var quantity := 1
## ## Spawns the item's scene in the world. Turn off if you placed your own model.
## @export var auto_spawn_model := true
#
#
## func _ready() -> void:
## 	super._ready()
## 	if SaveManager.is_marked(self): #a taken item doesn't come back (save logic)
## 		queue_free()
## 		return
## 	if auto_spawn_model and item and item.scene:
## 		add_child(item.scene.instantiate())
#
#
## func interact(player: Node3D) -> void:
## 	if item == null:
## 		return
#
## 	Inventory.add_item(item, quantity)
## 	await LootScreen.show_item(item, quantity)
#
## 	player.unregister_interactable(self)
## 	SaveManager.mark(self)
## 	queue_free()
