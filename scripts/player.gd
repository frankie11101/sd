extends CharacterBody3D

signal target_changed(target: Node3D)

@export_group("Movement")
@export var move_speed := 6.0
@export var acceleration := 40.0
@export var deceleration := 50.0
@export var jump_velocity := 7.0
@export var turn_speed := 12.0
@export var run_speed := 10.0
@export var gravity_scale := 2.0
@export var fall_multiplier := 1.4
@export var anim_push := ""
@export var anim_wall := ""
@export var wall_anim_delay := 0.15
@export_range(0.5, 1.0, 0.05) var wall_facing_threshold := 0.75

@export_group("OoT Combat & Lock-On")
@export var lock_on_range := 16.0
@export var lock_on_camera_follow := 10.0
@export var dodge_speed := 13.0
@export var dodge_duration := 0.88
@export var dodge_cooldown := 0.25
@export var attack_duration := 0.35
@export var attack_cooldown := 0.15
@export var block_speed_multiplier := 0.55
@export var spell_mana_cost := 10
@export var spell_cooldown := 0.45
@export var melee_hitbox: Area3D
@export var spell_projectile_scene: PackedScene
@export var weapon_mount: Node3D
@export var left_weapon_mount: Node3D

@export_group("Camera Wobble")
@export var wobble_enabled := true
@export var bob_height := 0.035
@export var bob_sway := 0.025
@export var bob_roll_degrees := 0.35
@export var walk_frequency := 0.5
@export var run_frequency := 1.2
@export var run_amplitude := 1.7
@export var wobble_blend := 8.0

@export_group("Crouch")
@export var crouch_speed := 2.5
@export var crouch_height := 1.0
@export var crouch_camera_height := 0.9
@export var crouch_transition_speed := 12.0
@export var crouch_toggle := false
@export var anim_crouch := "Crouch_Idle"
@export var anim_crouch_walk := "Crouch_Walk"

@export_group("Camera")
@export var camera_height := 1.5
@export var stick_sensitivity := 3.0
@export var mouse_sensitivity := 0.003
@export var invert_y := false
@export_range(-89.0, 0.0, 1.0) var min_pitch_degrees := -60.0
@export_range(0.0, 89.0, 1.0) var max_pitch_degrees := 30.0

@export_group("Strafe Orbit")
@export var strafe_orbit_enabled := true
@export_range(0.0, 45.0, 0.5) var strafe_orbit_degrees := 12.0
@export_range(0.0, 1.0, 0.01) var strafe_orbit_delay := 0.15
@export var strafe_orbit_follow := 3.0
@export var strafe_orbit_return := 4.0
@export_range(10.0, 180.0, 1.0) var camera_switch_release_angle := 60.0

@export_group("Footsteps")
@export var footstep_min_speed := 0.8
@export var footstep_min_pitch := 0.6
@export var footstep_max_pitch := 1.4

@export_group("Animation")
@export var anim_idle := "Idle_A"
@export var anim_walk := "Walk"
@export var anim_jump := "Jump_Start"
@export var anim_fall := "Jump_Land"
@export var anim_run := "Run_Female"
@export var anim_carry := ""
@export var anim_carry_walk := ""
@export var anim_attack := ""
@export var anim_dodge := "Roll"
@export var anim_block := ""
@export var anim_cast := ""
@export var anim_blend_time := 0.2

@export_group("Pushing")
@export var push_speed := 1.5
@export var push_force := 150.0

@export_group("Equipment")
@export_flags_3d_physics var slow_free_mask := 0
@export_range(1, 32, 1) var equipment_collision_layer: int = 4
@export var equipment_collision_group: StringName = &"collision_enabling_equipment"

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _actor_animator: ActorAnimator = $ActorAnimator
@onready var walking: AudioStreamPlayer = $soundfx/walking
@onready var talking: AudioStreamPlayer = $soundfx/talking
@onready var jumping: AudioStreamPlayer = $soundfx/jumping
@onready var landing: AudioStreamPlayer = $soundfx/landing
@onready var _anim: AnimationPlayer = _visual.find_child("AnimationPlayer", true, false)
@onready var _player_camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var raycast: RayCast3D = $Visual/RayCast3D
@onready var hold_marker: Marker3D = $Visual/HoldMarker

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _crouching := false
var _stand_height := 1.8
var _stand_shape_y := 0.9
var _camera_height_now := 0.0

var _yaw := 0.0
var _pitch := deg_to_rad(-15.0)
var _strafe_offset := 0.0
var _held_time := 0.0
var _held_sign := 0.0

var _pushing := false
var _push_hold := 0.0
var _wall_time := 0.0
var _against_wall := false

var fixed_camera: Camera3D = null
var _move_yaw_lock := NAN
var _lock_input_dir := Vector2.ZERO
var _nearby: Array[Interactable] = []

var _knockback_time := 0.0
var _knockback_velocity := Vector3.ZERO

var _lock_target: Node3D = null
var _blocking := false
var _invulnerable := false
var _dodge_timer := 0.0
var _dodge_cd := 0.0
var _dodge_dir := Vector3.ZERO
var _attack_timer := 0.0
var _attack_cd := 0.0
var _hit_enemies: Array[Node] = []
var _spell_cd := 0.0

var _equipped_nodes: Dictionary = {}

var held_object: RigidBody3D = null
var original_parent: Node = null
var _held_collision_layer: int
var _held_collision_mask: int
var _carrying := false

var _bob_phase := 0.0
var _bob_amount := 0.0


func _ready() -> void:
	var capsule := (_collision.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	_collision.shape = capsule
	_stand_height = capsule.height
	_stand_shape_y = _collision.position.y
	_camera_height_now = camera_height

	_camera_pivot.top_level = true
	_spring_arm.add_excluded_object(get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_camera(0.0, 0.0)
	add_to_group("player")

	if melee_hitbox:
		melee_hitbox.monitoring = false
		melee_hitbox.body_entered.connect(_on_melee_hitbox_body_entered)

	Inventory.equipment_changed.connect(_sync_equipped_visuals)
	child_entered_tree.connect(_on_child_entered_tree)
	child_exiting_tree.connect(_on_child_exiting_tree)
	_sync_equipped_visuals()
	_update_equipment_collision_mask()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not DialogueManager.is_locked():
		if _lock_target == null:
			var y_sign := 1.0 if invert_y else -1.0
			_yaw -= event.relative.x * mouse_sensitivity
			_pitch += event.relative.y * mouse_sensitivity * y_sign
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var locked := DialogueManager.is_locked() or PlayerStats.is_dead()

	_dodge_cd = maxf(_dodge_cd - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_spell_cd = maxf(_spell_cd - delta, 0.0)

	InteractPrompt.set_shown(not locked and not _nearby.is_empty())

	var input_dir := Vector2.ZERO if (locked or _knockback_time > 0.0) else Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if not locked:
		if Input.is_action_just_pressed("lock_on"):
			_toggle_lock_on()
		if Input.is_action_just_pressed("interact"):
			_try_interact()
		_handle_combat_actions(input_dir)
	else:
		_blocking = false

	_validate_lock_target()

	if not locked and fixed_camera == null:
		if _lock_target == null:
			_handle_camera_input(delta)
		else:
			_update_lock_on_camera(delta)

	_update_crouch(delta, locked)
	_update_strafe_orbit(0.0 if _lock_target else input_dir.x, delta)
	_update_camera(delta, input_dir.x)
	_handle_movement(input_dir, delta)
	_update_animation()
	_update_wobble(delta)


func _handle_combat_actions(input_dir: Vector2) -> void:
	_blocking = Input.is_action_pressed("block") and _dodge_timer <= 0.0 and _attack_timer <= 0.0 and not _carrying

	if _dodge_timer > 0.0 or _attack_timer > 0.0 or _carrying:
		return

	if Input.is_action_just_pressed("dodge") and _dodge_cd <= 0.0 and is_on_floor():
		_start_dodge(input_dir)
		return

	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		_start_attack()
		return

	if Input.is_action_just_pressed("use_item"):
		Inventory.use_quick_item()
		return

	if Input.is_action_just_pressed("cast_spell") and _spell_cd <= 0.0:
		_cast_spell()


func _toggle_lock_on() -> void:
	if _lock_target:
		_lock_target = null
		target_changed.emit(null)
		return

	var best: Node3D = null
	var best_dist := lock_on_range * lock_on_range
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or not (n is Node3D):
			continue
		if n.has_method("is_dead") and n.is_dead():
			continue
		var d := global_position.distance_squared_to(n.global_position)
		if d < best_dist:
			best = n
			best_dist = d
	_lock_target = best
	target_changed.emit(_lock_target)


func _validate_lock_target() -> void:
	if _lock_target == null:
		return
	if not is_instance_valid(_lock_target) or (_lock_target.has_method("is_dead") and _lock_target.is_dead()):
		_lock_target = null
		target_changed.emit(null)
	elif global_position.distance_to(_lock_target.global_position) > lock_on_range * 1.35:
		_lock_target = null
		target_changed.emit(null)


func _update_lock_on_camera(delta: float) -> void:
	var to_target := _lock_target.global_position - global_position
	to_target.y = 0.0
	if to_target.length() > 0.05:
		var target_yaw := atan2(-to_target.x, -to_target.z)
		_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-lock_on_camera_follow * delta))


func _start_dodge(input_dir: Vector2) -> void:
	_dodge_timer = dodge_duration
	_dodge_cd = dodge_duration + dodge_cooldown
	_invulnerable = true
	_blocking = false

	var basis_yaw := Basis(Vector3.UP, _camera_move_yaw())
	if input_dir.length() > 0.1:
		_dodge_dir = (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	else:
		_dodge_dir = Vector3(sin(_visual.rotation.y), 0.0, cos(_visual.rotation.y)).normalized()


func _start_attack() -> void:
	_attack_timer = attack_duration
	_attack_cd = attack_duration + attack_cooldown
	_hit_enemies.clear()
	if melee_hitbox:
		melee_hitbox.monitoring = true


func _on_melee_hitbox_body_entered(body: Node3D) -> void:
	if _attack_timer <= 0.0 or body in _hit_enemies:
		return
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		_hit_enemies.append(body)
		var kb_dir := (body.global_position - global_position)
		body.take_damage(PlayerStats.get_melee_damage(), kb_dir, 6.0)


func _cast_spell() -> void:
	if not PlayerStats.use_mana(spell_mana_cost):
		return
	_spell_cd = spell_cooldown
	if _anim and _anim.has_animation(anim_cast):
		_anim.play(anim_cast, anim_blend_time)
	if spell_projectile_scene == null:
		return

	var proj := spell_projectile_scene.instantiate() as Node3D
	get_tree().current_scene.add_child(proj)
	var spawn_pos := global_position + Vector3.UP * 1.1
	var aim_dir := Vector3(sin(_visual.rotation.y), 0.0, cos(_visual.rotation.y)).normalized()
	if _lock_target:
		# Explicit Vector3 type is required because _lock_target is typed as Node3D,
		# so GDScript treats dynamic has_method() calls as returning Variant.
		var t_pos: Vector3 = (
			_lock_target.get_lock_on_position()
			if _lock_target.has_method("get_lock_on_position")
			else (_lock_target.global_position + Vector3.UP)
		)
		aim_dir = (t_pos - spawn_pos).normalized()
	proj.global_position = spawn_pos + aim_dir * 0.6
	if proj.has_method("setup"):
		proj.setup(aim_dir, PlayerStats.get_magic_damage(), self)


func take_hit(amount: int, from_pos: Vector3, launch_height := 0.8, launch_distance := 2.0) -> void:
	if _invulnerable or PlayerStats.is_dead() or DialogueManager.is_locked():
		return
	var final_dmg := amount
	if _blocking:
		final_dmg = maxi(1, int(round(amount * (1.0 - PlayerStats.get_block_reduction()))))
	PlayerStats.damage(final_dmg)
	apply_knockback(global_position - from_pos, launch_height, launch_distance)


func _handle_camera_input(delta: float) -> void:
	var look := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	var y_sign := 1.0 if invert_y else -1.0
	_yaw -= look.x * stick_sensitivity * delta
	_pitch += look.y * stick_sensitivity * delta * y_sign


func _update_strafe_orbit(lateral: float, delta: float) -> void:
	if not strafe_orbit_enabled:
		lateral = 0.0
	var active := absf(lateral) > 0.1
	if active and signf(lateral) == _held_sign:
		_held_time += delta
	else:
		_held_time = 0.0
		_held_sign = signf(lateral) if active else 0.0

	var target := 0.0
	var rate := strafe_orbit_return
	if active and _held_time >= strafe_orbit_delay:
		target = -lateral * deg_to_rad(strafe_orbit_degrees)
		rate = strafe_orbit_follow
	_strafe_offset = lerpf(_strafe_offset, target, 1.0 - exp(-rate * delta))


func _update_camera(_delta: float, _lateral: float) -> void:
	_pitch = clampf(_pitch, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_camera_pivot.global_position = global_position + Vector3.UP * _camera_height_now
	_camera_pivot.rotation.y = _yaw + _strafe_offset
	_spring_arm.rotation.x = _pitch


func _handle_movement(input_dir: Vector2, delta: float) -> void:
	if not is_on_floor():
		var g := _gravity * gravity_scale
		if velocity.y < 0.0:
			g *= fall_multiplier
		velocity.y -= g * delta
	elif not DialogueManager.is_locked() and not _crouching and _knockback_time <= 0.0 and _dodge_timer <= 0.0 and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	if _attack_timer > 0.0:
		_attack_timer -= delta
		if _attack_timer <= 0.0 and melee_hitbox:
			melee_hitbox.monitoring = false

	var move_yaw := _camera_move_yaw()
	if not is_nan(_move_yaw_lock):
		if input_dir.length() < 0.1:
			_move_yaw_lock = NAN
		else:
			if _lock_input_dir == Vector2.ZERO:
				_lock_input_dir = input_dir.normalized()
			elif rad_to_deg(absf(_lock_input_dir.angle_to(input_dir))) > camera_switch_release_angle:
				_move_yaw_lock = NAN
			if not is_nan(_move_yaw_lock):
				move_yaw = _move_yaw_lock

	var basis_yaw := Basis(Vector3.UP, move_yaw)
	var direction := basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)

	var target_speed := move_speed
	if _crouching:
		target_speed = crouch_speed
	elif _blocking:
		target_speed = move_speed * block_speed_multiplier
	elif Input.is_action_pressed("interact") and _lock_target == null:
		target_speed = run_speed
	target_speed *= _current_speed_multiplier()

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		horizontal = _dodge_dir * dodge_speed
		if _dodge_timer <= 0.0:
			_invulnerable = false
	elif _attack_timer > 0.0:
		horizontal = horizontal.move_toward(Vector3.ZERO, deceleration * delta)
	elif direction.length() > 0.01:
		horizontal = horizontal.move_toward(direction * target_speed, acceleration * delta)
	else:
		horizontal = horizontal.move_toward(Vector3.ZERO, deceleration * delta)

	if _lock_target:
		var look_dir := _lock_target.global_position - global_position
		var target_angle := atan2(look_dir.x, look_dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * 1.5 * delta))
	elif direction.length() > 0.01 and _dodge_timer <= 0.0:
		var target_angle := atan2(direction.x, direction.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_angle, 1.0 - exp(-turn_speed * delta))

	if _knockback_time > 0.0:
		_knockback_time -= delta
		horizontal = Vector3(_knockback_velocity.x, 0.0, _knockback_velocity.z)

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var intended := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	_check_wall(direction, delta)
	_push_rigid_bodies(intended, delta)
	_update_footsteps()


func _update_animation() -> void:
	if _actor_animator.active or _anim == null:
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var target := anim_idle

	if _dodge_timer > 0.0 and _anim.has_animation(anim_dodge):
		target = anim_dodge
	elif _attack_timer > 0.0 and _anim.has_animation(anim_attack):
		target = anim_attack
	elif _blocking and _anim.has_animation(anim_block):
		target = anim_block
	elif not is_on_floor():
		target = anim_jump if velocity.y > 0.0 else anim_fall
	elif _crouching and anim_crouch != "":
		target = anim_crouch_walk if (horizontal_speed > 0.5 and anim_crouch_walk != "") else anim_crouch
	elif _pushing and anim_push != "":
		target = anim_push
	elif _against_wall and anim_wall != "":
		target = anim_wall
	elif _carrying:
		target = anim_carry_walk if horizontal_speed > 0.5 else anim_carry
	elif horizontal_speed > move_speed * 1.15:
		target = anim_run
	elif horizontal_speed > 0.5:
		target = anim_walk

	if target == anim_walk:
		_anim.speed_scale = clampf(horizontal_speed / move_speed, 0.5, 1.5)
	elif target == anim_run:
		_anim.speed_scale = clampf(horizontal_speed / run_speed, 0.7, 1.3)
	elif target == anim_crouch_walk:
		_anim.speed_scale = clampf(horizontal_speed / crouch_speed, 0.5, 1.5)
	else:
		_anim.speed_scale = 1.0

	if _anim.current_animation != target and _anim.has_animation(target):
		_anim.play(target, anim_blend_time)


func register_interactable(i: Interactable) -> void:
	if i not in _nearby:
		_nearby.append(i)


func unregister_interactable(i: Interactable) -> void:
	_nearby.erase(i)


func _try_interact() -> void:
	if held_object:
		drop_object()
		return
	pick_up_object()
	if held_object:
		return

	var best: Interactable = null
	var best_dist := INF
	for i in _nearby:
		var d := global_position.distance_squared_to(i.global_position)
		if d < best_dist:
			best = i
			best_dist = d
	if best:
		best.interact(self)


func pick_up_object() -> void:
	if not raycast.is_colliding():
		return
	var collider = raycast.get_collider()
	if collider is RigidBody3D:
		held_object = collider
		original_parent = held_object.get_parent()
		held_object.freeze = true
		held_object.linear_velocity = Vector3.ZERO
		held_object.angular_velocity = Vector3.ZERO
		_held_collision_layer = held_object.collision_layer
		_held_collision_mask = held_object.collision_mask
		held_object.collision_layer = 0
		held_object.collision_mask = 0
		held_object.reparent(hold_marker, false)
		held_object.transform = Transform3D.IDENTITY
		_carrying = true


func drop_object() -> void:
	if not held_object:
		return
	var forward := _visual.global_transform.basis.z
	forward.y = 0
	forward = forward.normalized()
	held_object.reparent(original_parent, true)
	held_object.collision_layer = _held_collision_layer
	held_object.collision_mask = _held_collision_mask
	held_object.freeze = false
	held_object.linear_velocity = (forward * 10.0) + (Vector3.UP * 1.5)
	held_object = null
	original_parent = null
	_carrying = false


func use_fixed_camera(cam: Camera3D) -> void:
	_begin_move_lock()
	fixed_camera = cam
	cam.make_current()


func use_player_camera() -> void:
	_begin_move_lock()
	if fixed_camera:
		_yaw = fixed_camera.global_rotation.y
	fixed_camera = null
	_player_camera.make_current()


func _camera_move_yaw() -> float:
	return fixed_camera.global_rotation.y if fixed_camera else _yaw


func _begin_move_lock() -> void:
	_move_yaw_lock = _camera_move_yaw()
	_lock_input_dir = Vector2.ZERO


func _update_footsteps() -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < footstep_min_speed:
		if walking.playing:
			walking.stop()
		return
	walking.pitch_scale = clampf(speed / move_speed, footstep_min_pitch, footstep_max_pitch)
	if not walking.playing:
		walking.play()


func _push_rigid_bodies(intended: Vector3, delta: float) -> void:
	_push_hold = maxf(_push_hold - delta, 0.0)
	_pushing = _push_hold > 0.0
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as RigidBody3D
		if body == null:
			continue
		var push_dir := -c.get_normal()
		push_dir.y = 0.0
		if push_dir.length() < 0.01:
			continue
		push_dir = push_dir.normalized()
		var into := intended.dot(push_dir)
		if into <= 0.1:
			continue
		var target := push_dir * minf(into, push_speed)
		var accel := push_force / maxf(body.mass, 0.01)
		var v := body.linear_velocity
		var horizontal := Vector3(v.x, 0.0, v.z).move_toward(target, accel * delta)
		body.linear_velocity = Vector3(horizontal.x, v.y, horizontal.z)
		_push_hold = 0.12
		_pushing = true


func _check_wall(direction: Vector3, delta: float) -> void:
	var hit_wall := false
	if is_on_floor() and direction.length() > 0.01:
		var dir := direction.normalized()
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if c.get_collider() is RigidBody3D:
				continue
			var n := c.get_normal()
			if n.y > 0.5:
				continue
			var flat := Vector3(n.x, 0.0, n.z)
			if flat.length() < 0.01:
				continue
			if dir.dot(-flat.normalized()) >= wall_facing_threshold:
				hit_wall = true
				break
	_wall_time = _wall_time + delta if hit_wall else 0.0
	_against_wall = _wall_time >= wall_anim_delay


func _update_crouch(delta: float, locked: bool) -> void:
	var wants := _crouching
	if not locked:
		if crouch_toggle:
			if Input.is_action_just_pressed("crouch"):
				wants = not _crouching
		else:
			wants = Input.is_action_pressed("crouch")

	if wants and not _crouching and not is_on_floor():
		wants = false
	if _crouching and not wants and _blocked_above():
		wants = true
	_crouching = wants

	var capsule := _collision.shape as CapsuleShape3D
	var target_h := maxf(crouch_height if _crouching else _stand_height, capsule.radius * 2.0)
	var k := 1.0 - exp(-crouch_transition_speed * delta)
	capsule.height = lerpf(capsule.height, target_h, k)
	if absf(capsule.height - target_h) < 0.005:
		capsule.height = target_h
	_collision.position.y = _stand_shape_y - (_stand_height - capsule.height) * 0.5
	_camera_height_now = lerpf(_camera_height_now, crouch_camera_height if _crouching else camera_height, k)


func _blocked_above() -> bool:
	var capsule := _collision.shape as CapsuleShape3D
	var shape := CapsuleShape3D.new()
	shape.radius = capsule.radius * 0.9
	shape.height = _stand_height - 0.1
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (_stand_shape_y + 0.05))
	params.collision_mask = collision_mask
	params.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func get_save_data() -> Dictionary:
	var cam_path := str(fixed_camera.get_path()) if fixed_camera else ""
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"facing": _visual.rotation.y,
		"yaw": _yaw,
		"pitch": _pitch,
		"fixed_camera": cam_path,
	}


func apply_save_data(d: Dictionary) -> void:
	var p: Array = d.get("position", [])
	if p.size() == 3:
		global_position = Vector3(p[0], p[1], p[2])
	velocity = Vector3.ZERO
	_visual.rotation.y = float(d.get("facing", _visual.rotation.y))
	_yaw = float(d.get("yaw", _yaw))
	_pitch = float(d.get("pitch", _pitch))
	_strafe_offset = 0.0
	_lock_target = null
	target_changed.emit(null)

	var cam_path := str(d.get("fixed_camera", ""))
	var cam: Camera3D = get_node_or_null(cam_path) as Camera3D if cam_path != "" else null
	if cam:
		use_fixed_camera(cam)
	else:
		fixed_camera = null
		_player_camera.make_current()
	_update_camera(0.0, 0.0)
	_sync_equipped_visuals()


func apply_knockback(direction: Vector3, height := 1.0, distance := 2.0) -> void:
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.01 else Vector3.RIGHT
	var g_up := _gravity * gravity_scale
	var g_down := g_up * fall_multiplier
	var v_up := sqrt(2.0 * g_up * height)
	var air_time := v_up / g_up + sqrt(2.0 * height / g_down)
	velocity.y = v_up
	_knockback_velocity = direction * (distance / air_time)
	_knockback_time = air_time


func _sync_equipped_visuals() -> void:
	for slot_key in _equipped_nodes:
		var old_node: Node = _equipped_nodes[slot_key]
		if is_instance_valid(old_node):
			old_node.queue_free()
	_equipped_nodes.clear()

	for slot_key in Inventory.equipped:
		var item: ItemData = Inventory.equipped[slot_key]
		if item == null or slot_key == ItemData.EquipSlot.QUICK:
			continue
		var mount: Node3D = _visual
		var packed: PackedScene = item.equip_scene
		if Inventory.is_hand_slot(slot_key):
			var hand := left_weapon_mount if slot_key == ItemData.EquipSlot.OFFHAND else weapon_mount
			if hand:
				mount = hand
			if packed == null:
				packed = item.scene
		if packed:
			var inst := packed.instantiate()
			inst.add_to_group(equipment_collision_group)
			mount.add_child(inst)
			_equipped_nodes[slot_key] = inst
	_update_equipment_collision_mask()


func _current_speed_multiplier() -> float:
	if _on_slow_free_surface():
		return 1.0
	var mult := 1.0
	for slot_key in Inventory.equipped:
		var item: ItemData = Inventory.equipped[slot_key]
		if item:
			mult *= item.equip_speed_multiplier
	return mult


func _on_slow_free_surface() -> bool:
	if slow_free_mask == 0 or not is_on_floor():
		return false
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.1,
		global_position + Vector3.DOWN * 0.4,
		slow_free_mask)
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _on_child_entered_tree(node: Node) -> void:
	if node.is_in_group(equipment_collision_group):
		_update_equipment_collision_mask()


func _on_child_exiting_tree(node: Node) -> void:
	if node.is_in_group(equipment_collision_group):
		call_deferred("_update_equipment_collision_mask")


func _update_equipment_collision_mask() -> void:
	var has_equipment := false
	for child in get_children():
		if child.is_in_group(equipment_collision_group):
			has_equipment = true
			break
	set_collision_mask_value(equipment_collision_layer, has_equipment)


func _update_wobble(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var active := wobble_enabled and is_on_floor() and fixed_camera == null \
			and not DialogueManager.is_locked() and speed > 0.5 and _dodge_timer <= 0.0
	var target := clampf(speed / move_speed, 0.0, 1.0) if active else 0.0
	_bob_amount = lerpf(_bob_amount, target, 1.0 - exp(-wobble_blend * delta))
	var run_t := clampf((speed - move_speed) / maxf(run_speed - move_speed, 0.01), 0.0, 1.0)
	if active:
		_bob_phase += delta * lerpf(walk_frequency, run_frequency, run_t) * TAU
	var a := _bob_amount * lerpf(1.0, run_amplitude, run_t)
	_player_camera.v_offset = sin(_bob_phase * 2.0) * bob_height * a
	_player_camera.h_offset = cos(_bob_phase) * bob_sway * a
	_player_camera.rotation.z = deg_to_rad(cos(_bob_phase) * bob_roll_degrees * a)

## Places the player at a SpawnPoint and aligns both character facing and camera yaw.
func snap_to_spawn(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_visual.rotation.y = yaw
	_yaw = yaw
	_strafe_offset = 0.0
