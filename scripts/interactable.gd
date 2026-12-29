class_name Interactable
extends Area3D

@export var lines: Array[DialogueLine] = []
## If set, this becomes an NPC conversation: the camera flies to this marker first.
@export var npc_camera_marker: Marker3D
## What the camera looks at while the NPC talks. Defaults to this Area3D itself.
@export var look_target: Node3D
## If set, interacting plays this cutscene instead of a dialogue.
@export var cutscene: Cinematic
## Can only be used once (disables the area afterward, so the [A] prompt disappears).
@export var one_shot := false

@export_group("Audio")
## Drag a .ogg / .wav / .mp3 from the FileSystem dock into this slot.
@export var interact_sound: AudioStream
@export_range(-40.0, 6.0, 0.5) var interact_volume_db := 0.0
## true = sound comes from the object's position, false = plays flat (like UI).
@export var sound_is_3d := true
@export var sound_bus: StringName = &"Master"

@export_group("Requirement")
## The player must have this item in the inventory to interact. Leave empty for no requirement.
@export var required_item: ItemData
## Remove one from the inventory when it's used.
@export var consume_item := false
## Shown as a hint if the player doesn't have it. Empty = nothing happens at all.
@export var missing_item_message := ""

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if one_shot and SaveManager.is_marked(self):
		set_deferred("monitoring", false) #one-shot interactions (dialogues, cage keys) stay used. (save logic)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("register_interactable"):
		body.register_interactable(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("unregister_interactable"):
		body.unregister_interactable(self)

#func _play_interact_sound() -> void:
	#if interact_sound == null:
		#return
	#var p = AudioStreamPlayer3D.new() if sound_is_3d else AudioStreamPlayer.new()
	#p.stream = interact_sound
	#p.volume_db = interact_volume_db
	#p.bus = sound_bus
	#add_child(p)
	#p.play()
	#p.finished.connect(p.queue_free)

func _play_interact_sound() -> void:
	if interact_sound == null:
		return

	if sound_is_3d:
		var p := AudioStreamPlayer3D.new()
		p.stream = interact_sound
		p.volume_db = interact_volume_db
		p.bus = sound_bus
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
	else:
		var p := AudioStreamPlayer.new()
		p.stream = interact_sound
		p.volume_db = interact_volume_db
		p.bus = sound_bus
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)



func interact(player: Node3D) -> void:
	if required_item:
		if not Inventory.has_item(required_item):
			if missing_item_message != "":
				HintMessage.show_message(missing_item_message)
			return
		if consume_item:
			Inventory.remove_item(required_item, 1)

	_play_interact_sound()

	if cutscene:
		await cutscene.play()
	elif not lines.is_empty():
		if npc_camera_marker:
			var focus: Node3D = self
			if look_target:
				focus = look_target
			await DialogueManager.converse(lines, focus, npc_camera_marker, player)
		else:
			await DialogueManager.say(lines)

	if one_shot:
		player.unregister_interactable(self)
		set_deferred("monitoring", false)
		SaveManager.mark(self)


func _exit_tree() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("unregister_interactable"):
		p.unregister_interactable(self)
