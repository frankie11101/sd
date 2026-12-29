extends CanvasLayer

const FONT_PATH := "res://assets/fonts/Redaction35-Bold.ttf"
## Used when an item has no pickup_sound of its own. Leave empty for silence.
const DEFAULT_PICKUP_SOUND_PATH := ""

var _sfx: AudioStreamPlayer
var font_size := 28
var auto_spin_speed := 0.5 ## radians per second
var stick_spin_speed := 3.0
## Ignore the close button for this long after opening (stops the opening press closing it).
var input_guard_ms := 250
## World-space size the mesh is scaled to fit.
var display_size := 1.2

signal closed

var _open := false
var _opened_at := 0

var _root: Control
var _spin: Node3D
var _model_holder: Node3D
var _name_label: Label
var _desc_label: Label


func _ready() -> void:
	_build_ui()


func show_item(item: ItemData, quantity: int) -> void:
	DialogueManager.lock()

	_play_pickup_sound(item)
	_name_label.text = item.display_name if quantity <= 1 else "%s  x%d" % [item.display_name, quantity]
	_desc_label.text = item.description
	_desc_label.visible = item.description != ""

	for c in _model_holder.get_children():
		_model_holder.remove_child(c)
		c.queue_free()
	_model_holder.scale = Vector3.ONE
	_model_holder.position = Vector3.ZERO

	if item.scene:
		_model_holder.add_child(item.scene.instantiate())
		var aabb := ItemData.compute_aabb(_model_holder)
		var k := display_size / maxf(aabb.get_longest_axis_size(), 0.001)
		_model_holder.scale = Vector3.ONE * k
		_model_holder.position = -aabb.get_center() * k
	_spin.rotation = Vector3(deg_to_rad(15.0), 0.0, 0.0)

	_opened_at = Time.get_ticks_msec()
	_open = true
	_root.show()
	get_tree().paused = true

	await closed

	_open = false
	_root.hide()
	get_tree().paused = false
	DialogueManager.unlock()


func _input(event: InputEvent) -> void:
	if not _open or event.is_echo():
		return
	if Time.get_ticks_msec() - _opened_at < input_guard_ms:
		return
	if event.is_action_pressed("dialogue_advance"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _process(delta: float) -> void:
	if not _open:
		return
	var look := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	_spin.rotate(Vector3.UP, auto_spin_speed * delta + look.x * stick_spin_speed * delta)
	_spin.rotate(Vector3.RIGHT, look.y * stick_spin_speed * delta)


func _build_ui() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS # keeps running while the world is paused

	var ui_theme := Theme.new()
	ui_theme.default_font = load(FONT_PATH)
	ui_theme.default_font_size = font_size

	_root = Control.new()
	_root.theme = ui_theme
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.hide()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The 3D preview lives in its own little world so it never mixes with the game.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	container.add_child(vp)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 0.6

	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 50.0
	vp.add_child(cam)
	cam.position = Vector3(0, 0, 2.2)

	var light := DirectionalLight3D.new()
	light.light_energy = 1.4
	vp.add_child(light)
	light.rotation_degrees = Vector3(-40, 30, 0)

	_spin = Node3D.new()
	vp.add_child(_spin)
	_model_holder = Node3D.new()
	_spin.add_child(_model_holder)

	# Text at the bottom, same layout idea as the dialogue box.
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 200)
	margin.add_theme_constant_override("margin_right", 200)
	margin.add_theme_constant_override("margin_bottom", 64)
	_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_name_label)

	_desc_label = Label.new()
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.modulate.a = 0.75
	column.add_child(_desc_label)

	var prompt := Label.new()
	prompt.text = "[ A ]"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(prompt)
	
	# it keeps playing sound while the game is paused.
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = &"Master"
	add_child(_sfx)

func _play_pickup_sound(item: ItemData) -> void:
	var stream := item.pickup_sound
	if stream == null and DEFAULT_PICKUP_SOUND_PATH != "" and ResourceLoader.exists(DEFAULT_PICKUP_SOUND_PATH):
		stream = load(DEFAULT_PICKUP_SOUND_PATH)
	if stream == null:
		return
	_sfx.stream = stream
	_sfx.volume_db = item.pickup_volume_db
	_sfx.play()
