class_name MoverSwitch
extends Area3D

#initially made to trigger the movement of an animatablebody3d

enum Mode { TOGGLE, START, STOP }

@export var mover: LinearMover
@export var mode := Mode.TOGGLE
## Seconds before this switch can be used again (stops flicker if the player steps in and out).
@export var cooldown := 0.5

var _ready_at := 0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if mover == null or not body.is_in_group("player"):
		return
	if Time.get_ticks_msec() < _ready_at:
		return
	_ready_at = Time.get_ticks_msec() + int(cooldown * 1000.0)

	match mode:
		Mode.TOGGLE: mover.toggle()
		Mode.START: mover.start()
		Mode.STOP: mover.stop()
