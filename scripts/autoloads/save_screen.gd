extends CanvasLayer

@export var root: Control
@export var view: SaveSlotsView

var input_guard_ms := 250

signal _closed

var _open := false
var _opened_at := 0


#func _ready() -> void:
	#root.hide()


func open(location: String) -> void:
	if _open:
		return
	DialogueManager.lock()
	InteractPrompt.set_shown(false)
	view.location_name = location
	view.opened()
	_opened_at = Time.get_ticks_msec()
	_open = true
	root.show()

	await _closed

	_open = false
	root.hide()
	DialogueManager.unlock()


func _process(_delta: float) -> void:
	# The guard stops the button press that opened the screen from also selecting a slot.
	if not _open or Time.get_ticks_msec() - _opened_at < input_guard_ms:
		return

	if Input.is_action_just_pressed("jump"):
		if view.is_confirming():
			view.cancel_confirm()
		else:
			_closed.emit()
	elif Input.is_action_just_pressed("interact"):
		view.accept()
	elif Input.is_action_just_pressed("ui_left"):
		view.navigate(Vector2i.LEFT)
	elif Input.is_action_just_pressed("ui_right"):
		view.navigate(Vector2i.RIGHT)
	elif Input.is_action_just_pressed("ui_up"):
		view.navigate(Vector2i.UP)
	elif Input.is_action_just_pressed("ui_down"):
		view.navigate(Vector2i.DOWN)
