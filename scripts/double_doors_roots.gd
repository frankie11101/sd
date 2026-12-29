extends Node3D

@export var open_angle := 90.0
@export var duration := 0.6
@export var interact_action := "interact"

@export_group("Lock")
@export var locked := false
## The key item (drag a .tres here). Leave empty on a locked door that can't be opened.
@export var required_key: ItemData
## Remove the key from the inventory when it unlocks the door.
@export var consume_key := false
@export var locked_message := "It's locked."
@export var unlock_message := "Unlocked."
@export var locked_sound: AudioStream
@export var unlock_sound: AudioStream

@onready var area: Area3D = $Area3D
@onready var door_left: AnimatableBody3D = $DoorLeft
@onready var door_right: AnimatableBody3D = $DoorRight

var player_in_range := false
var is_open := false
var tween: Tween

func _ready():
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	if SaveManager.is_marked(self, "unlocked"):
		locked = false
	if SaveManager.is_marked(self, "open"):
		is_open = true
		door_left.rotation_degrees.y = open_angle
		door_right.rotation_degrees.y = -open_angle

func _on_body_entered(body: Node3D):
	if body.is_in_group("player"):
		player_in_range = true
	elif body.is_in_group("enemies"):
		enemy_open()

func _on_body_exited(body: Node3D):
	if body.is_in_group("player"):
		player_in_range = false

func enemy_open() -> void:
	if not locked and not is_open:
		toggle()

func _unhandled_input(event):
	if not (player_in_range and event.is_action_pressed(interact_action)):
		return
	if DialogueManager.is_locked():
		return
	if locked and not _try_unlock():
		return
	toggle()

func toggle():
	is_open = !is_open
	SaveManager.mark(self, "open", is_open)
	if tween and tween.is_running():
		tween.kill()
	tween = create_tween()
	tween.set_parallel(true)
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var angle := open_angle if is_open else 0.0
	tween.tween_property(door_left, "rotation_degrees:y", angle, duration)
	tween.tween_property(door_right, "rotation_degrees:y", -angle, duration)

func _try_unlock() -> bool:
	if required_key and Inventory.has_item(required_key):
		locked = false
		SaveManager.mark(self, "unlocked")
		if consume_key:
			Inventory.remove_item(required_key, 1)
		if unlock_message != "":
			HintMessage.show_message(unlock_message)
		_play(unlock_sound)
		return true

	if locked_message != "":
		HintMessage.show_message(locked_message)
	_play(locked_sound)
	return false


func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
