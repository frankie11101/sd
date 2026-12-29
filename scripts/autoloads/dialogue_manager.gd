extends CanvasLayer

const FONT_PATH := "res://assets/fonts/Redaction35-Bold.ttf"

enum State { IDLE, TYPING, PAUSE, WAITING }

# --- Tweak these ---
var chars_per_second := 40.0
var font_size := 28
## Non-final lines continue by themselves after this many seconds (A skips the wait).
var line_pause := 1.2
## Set true to require an A press after EVERY line, not just the last one.
var wait_for_input_between_lines := true
var camera_fly_time := 1.0
var camera_look_smoothing := 6.0
## Height above a node's origin that the camera looks at (head height).
var look_height := 1.5

signal line_started(line: DialogueLine)
signal _typing_finished
signal _advanced

var _state := State.IDLE
var _locks := 0
var _progress := 0.0
var _line_id := 0

var _panel: PanelContainer
var _name_label: Label
var _text: RichTextLabel
var _prompt: Label

# NPC conversation camera state
var _cam: Camera3D
var _gameplay_cam: Camera3D
var _cam_active := false
var _npc_node: Node3D
var _player_node: Node3D
var _look_node: Node3D

# Default voices by speaker. Point these at your VoiceBank files.
const PLAYER_VOICE_PATH := "res://assets/voices/player_voice.tres"
const NPC_VOICE_PATH := "res://assets/voices/npc_voice.tres"

var _player_voice: VoiceBank
var _npc_voice: VoiceBank
var _voice: VoiceBank
var _voice_player: AudioStreamPlayer
var _blip_count := 0

func _ready() -> void:
	_build_ui()
	
	#voice banks
	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = &"Master"
	add_child(_voice_player)
	if ResourceLoader.exists(PLAYER_VOICE_PATH):
		_player_voice = load(PLAYER_VOICE_PATH)
	if ResourceLoader.exists(NPC_VOICE_PATH):
		_npc_voice = load(NPC_VOICE_PATH)


# ---------------------------------------------------------------- public API

## Plain dialogue box, no camera work. Await it to know when it's done.
func say(lines: Array[DialogueLine]) -> void:
	lock()
	await _run_lines(lines)
	unlock()


## NPC conversation: camera flies to the marker, looks at whoever is talking,
## then flies back to the gameplay camera when the dialogue ends.
func converse(lines: Array[DialogueLine], npc: Node3D, camera_marker: Node3D, player: Node3D) -> void:
	lock()
	_npc_node = npc
	_player_node = player
	_look_node = player if (not lines.is_empty() and lines[0].speaker == DialogueLine.Speaker.PLAYER) else npc

	_gameplay_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	get_tree().current_scene.add_child(_cam)
	_cam.global_transform = _gameplay_cam.global_transform
	_cam.fov = _gameplay_cam.fov
	_cam.current = true
	_cam_active = true

	var fly := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.tween_property(_cam, "global_position", camera_marker.global_position, camera_fly_time)
	await fly.finished

	await _run_lines(lines)

	_cam_active = false
	var start := _cam.global_transform
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_method(
		func(w: float): _cam.global_transform = start.interpolate_with(_gameplay_cam.global_transform, w),
		0.0, 1.0, camera_fly_time)
	await back.finished

	_gameplay_cam.current = true
	_cam.queue_free()
	unlock()


func lock() -> void:
	_locks += 1


func unlock() -> void:
	# Wait 2 physics frames so the A press that closed the dialogue can't
	# also trigger a jump or a new interaction.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_locks = maxi(_locks - 1, 0)


func is_locked() -> bool:
	return _locks > 0


# ---------------------------------------------------------------- internals

func _run_lines(lines: Array[DialogueLine]) -> void:
	for i in lines.size():
		var is_last := i == lines.size() - 1
		await _show_line(lines[i], is_last or wait_for_input_between_lines)
	_panel.hide()
	get_tree().call_group("face_swappers", "reset")
	get_tree().call_group("actor_animators", "reset")


func _show_line(line: DialogueLine, wait_for_input: bool) -> void:
	_line_id += 1
	var id := _line_id
	
	if _cam_active:
		match line.speaker:
			DialogueLine.Speaker.PLAYER: _look_node = _player_node
			DialogueLine.Speaker.NPC: _look_node = _npc_node
	
	_name_label.text = line.speaker_name
	_name_label.visible = line.speaker_name != ""
	
	_stop_voice()
	_voice = _voice_for(line)
	_blip_count = 0
	
	get_tree().call_group("face_swappers", "apply_line", line)
	get_tree().call_group("actor_animators", "apply_line", line)
	_text.text = line.text
	_text.visible_characters = 0
	_progress = 0.0
	_prompt.modulate.a = 0.0
	_panel.show()
	_state = State.TYPING
	
	if _voice and _voice.mode == VoiceBank.Mode.PER_LINE:
		_play_voice()
	
	line_started.emit(line)
	await _typing_finished
	
	if wait_for_input:
		_state = State.WAITING
		_prompt.modulate.a = 1.0
	else:
		_state = State.PAUSE
		get_tree().create_timer(line_pause).timeout.connect(func():
			if _state == State.PAUSE and _line_id == id:
				_advanced.emit())
	await _advanced
	_stop_voice()
	_state = State.IDLE


func _finish_typing() -> void:
	_text.visible_characters = -1
	_state = State.IDLE
	_typing_finished.emit()


func _input(event: InputEvent) -> void:
	if _state == State.IDLE or event.is_echo() or not event.is_action_pressed("dialogue_advance"):
		return
	get_viewport().set_input_as_handled()
	match _state:
		State.TYPING:
			_finish_typing()
		State.WAITING, State.PAUSE:
			_advanced.emit()


func _process(delta: float) -> void:
	if _state == State.TYPING:
		var before := int(_progress)
		_progress += chars_per_second * delta
		var total := _text.get_total_character_count()
		#if int(_progress) >= _text.get_total_character_count():
		if int(_progress) >= total:
			_voice_tick(before, total)
			_finish_typing()
		else:
			_text.visible_characters = int(_progress)
			_voice_tick(before, int(_progress))

	if _cam_active and is_instance_valid(_look_node):
		var t := _cam.global_transform
		var target := _look_node.global_position + Vector3.UP * look_height
		var desired := t.looking_at(target, Vector3.UP).basis.get_rotation_quaternion()
		var current := t.basis.get_rotation_quaternion()
		t.basis = Basis(current.slerp(desired, 1.0 - exp(-camera_look_smoothing * delta)))
		_cam.global_transform = t


func _build_ui() -> void:
	layer = 100
	
	var ui_theme := Theme.new()
	ui_theme.default_font = load(FONT_PATH)
	ui_theme.default_font_size = font_size
	
	var margin := MarginContainer.new()
	margin.theme = ui_theme
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 200)
	margin.add_theme_constant_override("margin_right", 200)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	# Pushes the panel to the bottom, centered horizontally by the margins.
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	
	_panel = PanelContainer.new()
	# this is the background for the dialogues
	#var style := StyleBoxFlat.new()
	#style.bg_color = Color(0, 0, 0, 0.75)
	#style.set_corner_radius_all(12)
	#style.set_content_margin_all(20)
	#_panel.add_theme_stylebox_override("panel", style)
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_panel.hide()
	column.add_child(_panel)
	
	var inner := VBoxContainer.new()
	_panel.add_child(inner)
	
	_name_label = Label.new()
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	inner.add_child(_name_label)
	
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	inner.add_child(_text)
	
	_prompt = Label.new()
	_prompt.text = "[ A ]"
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt.modulate.a = 0.0
	inner.add_child(_prompt)
	
	_apply_shadow(_text)
	_apply_shadow(_name_label)
	_apply_shadow(_prompt)

# drop shadow for the text
func _apply_shadow(node: Control) -> void:
	node.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1.0)) # fully opaque
	node.add_theme_constant_override("shadow_offset_x", 3)
	node.add_theme_constant_override("shadow_offset_y", 2)
	node.add_theme_constant_override("shadow_outline_size", 8) # makes the shadow thicker

#voices
func _voice_for(line: DialogueLine) -> VoiceBank:
	if line.voice:
		return line.voice
	match line.speaker:
		DialogueLine.Speaker.PLAYER: return _player_voice
		DialogueLine.Speaker.NPC: return _npc_voice
	return null # Speaker NONE = silent


func _play_voice() -> void:
	if _voice == null:
		return
	var s := _voice.pick()
	if s == null:
		return
	_voice_player.stream = s
	_voice_player.volume_db = _voice.volume_db
	_voice_player.pitch_scale = 1.0 + randf_range(-_voice.pitch_variation, _voice.pitch_variation)
	_voice_player.play()


func _stop_voice() -> void:
	if _voice_player:
		_voice_player.stop()


## Plays a blip for every `characters_per_sound` letters revealed between two frames.
func _voice_tick(from_chars: int, to_chars: int) -> void:
	if _voice == null or _voice.mode != VoiceBank.Mode.PER_CHARACTERS:
		return
	var parsed := _text.get_parsed_text()
	for i in range(from_chars, mini(to_chars, parsed.length())):
		if parsed[i].strip_edges() == "":
			continue
		_blip_count += 1
		if _blip_count % _voice.characters_per_sound == 0:
			_play_voice()
			return


# save logic
# (it clears a stuck lock when a load happens mid-dialogue or while the phone is open)

func reset() -> void:
	_locks = 0
	_state = State.IDLE
	_cam_active = false
	_panel.hide()
