class_name SavePoint
extends Interactable

## Shown in the slot ("Mansion - Hall").
@export var location_name := "Unknown"


func interact(_player: Node3D) -> void:
	_play_interact_sound()
	await SaveScreen.open(location_name)
