class_name InventorySlot
extends Button

## Which equipment slot this box is. Only used by the boxes on the equipment page.
@export var slot: ItemData.EquipSlot = ItemData.EquipSlot.NONE
## Shown when there is nothing in the box.
@export var empty_text := ""

@export_group("Nodes")
@export var icon_rect: TextureRect
@export var name_label: Label
@export var count_label: Label
@export var equipped_mark: CanvasItem

var item: ItemData


func show_item(new_item: ItemData, count := 0, is_worn := false) -> void:
	item = new_item
	icon_rect.texture = item.icon if item else null
	name_label.visible = item == null or item.icon == null
	name_label.text = item.display_name if item else empty_text
	name_label.modulate = item.get_rarity_color() if item else Color(1, 1, 1, 0.4)
	count_label.text = str(count) if count > 1 else ""
	equipped_mark.visible = is_worn
