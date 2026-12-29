class_name SpawnPoint
extends Marker3D

## Unique ID for this arrival spot (e.g. "from_1f_closet", "from_b2", "default").
## Must match `target_spawn_id` on the FloorTransition leading here.
@export var spawn_id: StringName = &"default"


func _ready() -> void:
	# Register in group so Transition.change_scene() can locate us regardless of scene tree order.
	add_to_group("spawn_points")
