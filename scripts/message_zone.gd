class_name MessageZone
extends Area3D

@export_multiline var text := ""
## Seconds the message stays fully visible (fading in and out takes extra time).
@export var duration := 3.0
## Only show it the first time the player enters.
@export var one_shot := true
## Fade the message out as soon as the player leaves the area.
@export var hide_on_exit := false

@export_group("Audio")
@export var sound: AudioStream
@export_range(-40.0, 6.0, 0.5) var volume_db := 0.0

var _used := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if _used or not body.is_in_group("player"):
		return
	if one_shot:
		_used = true

	HintMessage.show_message(text, duration)
	_play_sound()


func _on_body_exited(body: Node3D) -> void:
	if hide_on_exit and body.is_in_group("player"):
		HintMessage.hide_message()


func _play_sound() -> void:
	if sound == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = sound
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
