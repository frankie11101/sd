class_name FloorTransition
extends Interactable

enum TriggerMode {
	INTERACT,   # Player presses [A] / Interact (trapdoors, locked hatches, elevators, portals)
	AUTO_ENTER, # Triggers as soon as the player walks into the Area3D (open stairwells)
}

@export_group("Destination")
## Target floor .tscn file to load.
@export_file("*.tscn") var target_scene: String = ""
## Matches `spawn_id` on a SpawnPoint (Marker3D) inside the target scene.
@export var target_spawn_id: StringName = &"default"
@export var trigger_mode: TriggerMode = TriggerMode.INTERACT
@export_range(0.1, 2.0, 0.05) var transition_duration: float = 0.5


func _on_body_entered(body: Node3D) -> void:
	if trigger_mode == TriggerMode.AUTO_ENTER:
		if body.is_in_group("player"):
			_execute_transition(body)
		return
	# In INTERACT mode, let Interactable register this zone for the [A] prompt.
	super._on_body_entered(body)


func _on_body_exited(body: Node3D) -> void:
	if trigger_mode == TriggerMode.AUTO_ENTER:
		return
	super._on_body_exited(body)


func interact(player: Node3D) -> void:
	if trigger_mode == TriggerMode.AUTO_ENTER:
		return
	_execute_transition(player)


func _execute_transition(player: Node3D) -> void:
	# Check key/item requirements first (mirrors Interactable logic without running twice).
	if required_item:
		if not Inventory.has_item(required_item):
			if missing_item_message != "":
				HintMessage.show_message(missing_item_message)
			return
		if consume_item:
			Inventory.remove_item(required_item, 1)

	_play_interact_sound()

	# Optional confirmation dialogue or cutscene before leaving the floor.
	if cutscene:
		await cutscene.play()
	elif not lines.is_empty():
		await DialogueManager.say(lines)

	# Unregister prompt cleanly before Transition closes the iris.
	if player.has_method("unregister_interactable"):
		player.unregister_interactable(self)

	await Transition.change_scene(target_scene, target_spawn_id, transition_duration, player)
