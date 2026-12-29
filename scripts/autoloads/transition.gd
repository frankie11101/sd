extends CanvasLayer

const OPEN_RADIUS := 3.0   # Big enough to cover any screen, even when centered in a corner
const CLOSED_RADIUS := -0.02

const SHADER_CODE := """
shader_type canvas_item;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 3.0;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (UV - center) * vec2(aspect, 1.0);
	float a = smoothstep(radius, radius + 0.004, length(p));
	COLOR = vec4(color.rgb, a * color.a);
}
"""

var _rect: ColorRect
var _mat: ShaderMaterial
var _tween: Tween
var _radius := OPEN_RADIUS

## Guards against double-triggering if the player hits a stairwell Area3D twice during a fade.
var _is_transitioning := false


func _ready() -> void:
	layer = 120 # Renders above dialogue box, loot screen, and HUD
	process_mode = Node.PROCESS_MODE_ALWAYS

	_rect = ColorRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shader := Shader.new()
	shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_rect.material = _mat
	_set_radius(OPEN_RADIUS)


## Circle shrinks until the screen is covered. Await it.
func close(duration := 0.6, center := Vector2(0.5, 0.5)) -> void:
	await _animate(CLOSED_RADIUS, duration, center)


## Circle grows until the screen is fully visible again. Await it.
func open(duration := 0.6, center := Vector2(0.5, 0.5)) -> void:
	await _animate(OPEN_RADIUS, duration, center)


## Close, run `middle` while the screen is covered, then open.
func run(middle: Callable, duration := 0.6, center := Vector2(0.5, 0.5)) -> void:
	await close(duration, center)
	await middle.call()
	await open(duration, center)


## Transitions to `scene_path` and places the player at the matching `SpawnPoint`.
## Pass `iris_target` (usually the player) to aim the iris wipe at them.
func change_scene(scene_path: String, spawn_id: StringName = &"default", duration := 0.5, iris_target: Node3D = null) -> void:
	if _is_transitioning:
		return
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		push_error("Transition: Invalid target scene '%s'" % scene_path)
		return

	_is_transitioning = true
	var center: Vector2 = uv_of(iris_target) if iris_target else Vector2(0.5, 0.5)
	await close(duration, center)

	# Clean up any active UI/dialogue states from the floor we are leaving.
	get_tree().paused = false
	DialogueManager.reset()
	InteractPrompt.set_shown(false)

	var old_player: Node = get_tree().get_first_node_in_group("player")
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("Transition: Failed to load '%s' (error %d)" % [scene_path, err])
		await open(duration, Vector2(0.5, 0.5))
		_is_transitioning = false
		return

	# Wait until the new scene's player node is inside the tree (handles any node order).
	var new_player: Node = null
	for i in 20:
		await get_tree().process_frame
		new_player = get_tree().get_first_node_in_group("player")
		if new_player and new_player != old_player:
			break

	# Move the player to the matching SpawnPoint before opening the iris.
	if new_player is Node3D:
		var spawn: SpawnPoint = _find_spawn_point(spawn_id)
		if spawn:
			if new_player.has_method("snap_to_spawn"):
				new_player.snap_to_spawn(spawn.global_position, spawn.global_rotation.y)
			else:
				new_player.global_position = spawn.global_position
				new_player.global_rotation.y = spawn.global_rotation.y

	# Let physics settle one frame so floor collisions/cameras update cleanly while screen is black.
	await get_tree().physics_frame
	var open_center: Vector2 = uv_of(new_player as Node3D) if new_player is Node3D else Vector2(0.5, 0.5)
	await open(duration, open_center)
	_is_transitioning = false


func _find_spawn_point(target_id: StringName) -> SpawnPoint:
	var fallback: SpawnPoint = null
	for node in get_tree().get_nodes_in_group("spawn_points"):
		if node is SpawnPoint:
			if node.spawn_id == target_id:
				return node
			# Keep "default" as a safety fallback if a typo happens while greyboxing.
			if node.spawn_id == &"default" and fallback == null:
				fallback = node
	if fallback == null:
		push_warning("Transition: No SpawnPoint found for id '%s'" % target_id)
	return fallback


func set_color(c: Color) -> void:
	_mat.set_shader_parameter("color", c)


## Screen position (0..1) of a 3D node, to aim the iris at it. `offset` aims at a character's middle, not their feet.
func uv_of(node: Node3D, offset := Vector3.UP) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or node == null:
		return Vector2(0.5, 0.5)
	var pos := node.global_position + offset
	if cam.is_position_behind(pos):
		return Vector2(0.5, 0.5)
	var size := get_viewport().get_visible_rect().size
	return (cam.unproject_position(pos) / size).clamp(Vector2.ZERO, Vector2.ONE)


func _animate(to: float, duration: float, center: Vector2) -> void:
	if _tween:
		_tween.kill()
	_mat.set_shader_parameter("center", center)
	if duration <= 0.0 or is_equal_approx(_radius, to):
		_set_radius(to)
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_radius, _radius, to, duration)
	await _tween.finished
	_set_radius(to)


func _set_radius(r: float) -> void:
	_radius = r
	_mat.set_shader_parameter("radius", r)
	_rect.visible = r < OPEN_RADIUS - 0.001 # Nothing is drawn while fully open
