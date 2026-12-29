class_name LinearMover
extends AnimatableBody3D

## Direction of travel, in the parent's space. (1, 0, 0) = along X, (0, 1, 0) = up and down.
@export var direction := Vector3.RIGHT
@export var distance := 5.0
@export var speed := 2.0
## Seconds it waits at each end before turning around.
@export var pause_at_ends := 0.5
@export var is_working := false

var _origin := Vector3.ZERO
var _offset := 0.0      # how far along `direction` it currently is (0 to distance)
var _forward := true
var _wait := 0.0


func _ready() -> void:
	_origin = position


func _physics_process(delta: float) -> void:
	if not is_working:
		return

	if _wait > 0.0:
		_wait -= delta
		return

	_offset += speed * delta * (1.0 if _forward else -1.0)

	if _offset >= distance:
		_offset = distance
		_forward = false
		_wait = pause_at_ends
	elif _offset <= 0.0:
		_offset = 0.0
		_forward = true
		_wait = pause_at_ends

	position = _origin + direction.normalized() * _offset


func toggle() -> void:
	is_working = not is_working


func start() -> void:
	is_working = true


func stop() -> void:
	is_working = false
