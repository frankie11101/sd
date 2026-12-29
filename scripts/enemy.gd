class_name Enemy
extends CharacterBody3D

enum State { IDLE, WANDER, CHASE, HITSTUN, DEAD }

signal died(enemy: Enemy)

@export_group("References")
@export var model: Node3D
@export var kill_zone: Area3D
@export var door_sensor: Area3D

@export_group("Combat & Drops")
@export var max_hp := 60
@export var lock_on_height := 1.1
@export var hitstun_duration := 0.22
@export var xp_reward := 25
@export var gold_drop_min := 5
@export var gold_drop_max := 20
@export var drop_chance := 0.45
@export var loot_table: Array[ItemData] = []
@export var pickup_scene: PackedScene

@export_group("Animation")
@export var anim_idle := "idle"
@export var anim_walk := ""
@export var anim_run := "run"
@export var anim_hit := "hit"
@export var anim_death := "death"
@export var anim_blend_time := 0.2

@export_group("Movement")
@export var walk_speed := 2.0
@export var run_speed := 5.5
@export var acceleration := 20.0
@export var turn_speed := 8.0
@export var model_faces_plus_z := true

@export_group("Wandering")
@export var wander_radius := 8.0
@export var idle_time_min := 2.0
@export var idle_time_max := 5.0

@export_group("Stuck recovery")
@export var stuck_time := 0.8

@export_group("Detection")
@export var sight_range := 12.0
@export_range(10.0, 360.0, 1.0) var sight_fov_degrees := 110.0
@export var close_detect_range := 2.0
@export var eye_height := 1.6
@export_flags_3d_physics var sight_blocking_mask := 1
@export var hear_run_range := 8.0
@export var memory_time := 3.0

@export_group("Audio")
@export var run_sound: AudioStream
@export var walk_sound: AudioStream
@export_range(-40.0, 6.0, 0.5) var footstep_volume_db := 0.0
@export var footstep_max_distance := 25.0
@export var spotted_sound: AudioStream
@export var chase_loop: AudioStream
@export var chase_loop_is_3d := false
@export_range(-40.0, 6.0, 0.5) var chase_volume_db := 0.0
@export var chase_fade_time := 0.6

var hp := 60
var _stuck := 0.0
var _spotted_player: AudioStreamPlayer3D
var _loop_player
var _audio_tween: Tween
var _walk_player: AudioStreamPlayer3D
var _run_player: AudioStreamPlayer3D
var _foot_mode := 0

var _state := State.IDLE
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _player: CharacterBody3D
var _anim: AnimationPlayer
var _timer := 0.0
var _hitstun_timer := 0.0
var _knockback_vel := Vector3.ZERO
var _last_seen := Vector3.ZERO
var _lost_time := 0.0
var _repath := 0.0
var _frozen := false

@onready var _nav: NavigationAgent3D = $NavigationAgent3D


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_setup_audio()
	if model:
		_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if door_sensor:
		door_sensor.body_entered.connect(_on_door_touched)
		door_sensor.area_entered.connect(_on_door_touched)

	await get_tree().physics_frame
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_enter(State.IDLE)


func get_lock_on_position() -> Vector3:
	return global_position + Vector3.UP * lock_on_height


func is_dead() -> bool:
	return _state == State.DEAD


func _physics_process(delta: float) -> void:
	if _player == null or _frozen or _state == State.DEAD:
		return

	if DialogueManager.is_locked():
		_stop(delta)
		return

	if _state == State.HITSTUN:
		_hitstun_timer -= delta
		_apply_velocity(_knockback_vel, delta)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, acceleration * delta)
		if _hitstun_timer <= 0.0:
			_enter(State.CHASE)
		return

	if kill_zone:
		for body in kill_zone.get_overlapping_bodies():
			if body == _player:
				_catch()
				return

	var sees := _can_see_player()
	var hears := _can_hear_player()

	match _state:
		State.IDLE:
			_stop(delta)
			if sees or hears:
				_spot()
				return
			_timer -= delta
			if _timer <= 0.0:
				_enter(State.WANDER)

		State.WANDER:
			if sees or hears:
				_spot()
				return
			_move_along_path(walk_speed, true, delta)
			if _nav.is_navigation_finished():
				_enter(State.IDLE)

		State.CHASE:
			if sees or hears:
				_last_seen = _player.global_position
				_lost_time = 0.0
			else:
				_lost_time += delta

			_repath -= delta
			if _repath <= 0.0:
				_nav.target_position = _snap_to_nav(_last_seen)
				_repath = 0.15

			_move_along_path(run_speed, false, delta)

			if not (sees or hears) and (_lost_time >= memory_time or _nav.is_navigation_finished()):
				_enter(State.IDLE)


func take_damage(amount: int, knockback_dir := Vector3.ZERO, knockback_force := 5.0) -> void:
	if _state == State.DEAD or amount <= 0:
		return
	hp = maxi(hp - amount, 0)
	if hp <= 0:
		_die()
		return

	knockback_dir.y = 0.0
	_knockback_vel = (knockback_dir.normalized() if knockback_dir.length() > 0.01 else Vector3.ZERO) * knockback_force
	_hitstun_timer = hitstun_duration
	_state = State.HITSTUN
	_set_footsteps(0)
	_play(anim_hit)
	if _player:
		_last_seen = _player.global_position
		_lost_time = 0.0


func _die() -> void:
	_state = State.DEAD
	_stop_chase_audio(false)
	_set_footsteps(0)
	velocity = Vector3.ZERO
	_play(anim_death)
	died.emit(self)

	PlayerStats.add_xp(xp_reward)
	_spawn_loot()

	for shape in find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", true)

	await get_tree().create_timer(1.2).timeout
	queue_free()


func _spawn_loot() -> void:
	if pickup_scene == null:
		Inventory.add_gold(randi_range(gold_drop_min, gold_drop_max))
		return

	if gold_drop_max > 0:
		var gold_drop := pickup_scene.instantiate() as ItemPickup
		gold_drop.is_dynamic_drop = true
		gold_drop.gold_amount = randi_range(gold_drop_min, gold_drop_max)
		get_tree().current_scene.add_child(gold_drop)
		gold_drop.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4))

	if not loot_table.is_empty() and randf() <= drop_chance:
		var chosen: ItemData = loot_table.pick_random()
		var item_drop := pickup_scene.instantiate() as ItemPickup
		item_drop.is_dynamic_drop = true
		item_drop.item = chosen
		item_drop.quantity = 1
		get_tree().current_scene.add_child(item_drop)
		item_drop.global_position = global_position + Vector3(randf_range(-0.5, 0.5), 0.2, randf_range(-0.5, 0.5))


func _enter(new_state: State) -> void:
	_stuck = 0.0
	if _state == State.CHASE and new_state != State.CHASE:
		_stop_chase_audio()
	_state = new_state
	match _state:
		State.IDLE:
			_timer = randf_range(idle_time_min, idle_time_max)
		State.WANDER:
			var offset := Vector3(randf_range(-wander_radius, wander_radius), 0.0, randf_range(-wander_radius, wander_radius))
			_nav.target_position = _snap_to_nav(global_position + offset)


func _spot() -> void:
	_last_seen = _player.global_position
	_lost_time = 0.0
	_repath = 0.0
	if _state != State.CHASE:
		_start_chase_audio()
	_enter(State.CHASE)


func _can_see_player() -> bool:
	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	if dist > sight_range:
		return false
	if dist > close_detect_range:
		var forward := global_transform.basis.z * (1.0 if model_faces_plus_z else -1.0)
		forward.y = 0.0
		var flat := Vector3(to_player.x, 0.0, to_player.z)
		if flat.length() > 0.01 and rad_to_deg(forward.normalized().angle_to(flat.normalized())) > sight_fov_degrees * 0.5:
			return false
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * eye_height,
		_player.global_position + Vector3.UP * eye_height,
		sight_blocking_mask)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == _player


func _can_hear_player() -> bool:
	if hear_run_range <= 0.0:
		return false
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	return speed > 7.0 and global_position.distance_to(_player.global_position) <= hear_run_range


func _move_along_path(speed: float, is_walking: bool, delta: float) -> void:
	if _nav.is_navigation_finished():
		_stop(delta)
		return
	var next := _nav.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		dir = dir.normalized()
		var yaw := atan2(dir.x, dir.z) + (0.0 if model_faces_plus_z else PI)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))
		_apply_velocity(dir * speed, delta)
		_check_stuck(speed, delta)
	else:
		_apply_velocity(Vector3.ZERO, delta)

	if is_walking and anim_walk != "":
		_play(anim_walk)
	elif is_walking:
		_play(anim_run, walk_speed / maxf(run_speed, 0.01))
	else:
		_play(anim_run)
	_set_footsteps(1 if is_walking else 2)


func _stop(delta: float) -> void:
	_apply_velocity(Vector3.ZERO, delta)
	_play(anim_idle)
	_set_footsteps(0)


func _apply_velocity(target: Vector3, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y -= _gravity * delta
	move_and_slide()


func _play(clip: String, speed := 1.0) -> void:
	if _anim == null or clip == "" or not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed
	if _anim.current_animation != clip:
		_anim.play(clip, anim_blend_time)


func _on_door_touched(node: Node) -> void:
	var n := node
	for i in 4:
		if n == null:
			return
		if n.has_method("enemy_open"):
			n.enemy_open()
			return
		n = n.get_parent()


func _catch() -> void:
	# Overridden by subclasses (e.g. Zombie) to perform melee attacks.
	pass


func freeze() -> void:
	_stop_chase_audio(true)
	_frozen = true
	velocity = Vector3.ZERO
	if _anim:
		_anim.pause()
	_set_footsteps(0)


func _check_stuck(speed: float, delta: float) -> void:
	var real := get_real_velocity()
	if Vector2(real.x, real.z).length() < speed * 0.2:
		_stuck += delta
	else:
		_stuck = 0.0
	if _stuck >= stuck_time:
		_stuck = 0.0
		match _state:
			State.WANDER:
				_enter(State.WANDER)
			State.CHASE:
				_repath = 0.0


func _snap_to_nav(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), p)


func _setup_audio() -> void:
	if spotted_sound:
		_spotted_player = AudioStreamPlayer3D.new()
		_spotted_player.stream = spotted_sound
		add_child(_spotted_player)
	if chase_loop:
		_loop_player = AudioStreamPlayer3D.new() if chase_loop_is_3d else AudioStreamPlayer.new()
		_loop_player.stream = chase_loop
		_loop_player.volume_db = -60.0
		add_child(_loop_player)
	if walk_sound:
		_walk_player = _make_foot_player(walk_sound)
		_walk_player.finished.connect(func():
			if _foot_mode == 1:
				_walk_player.play())
	if run_sound:
		_run_player = _make_foot_player(run_sound)
		_run_player.finished.connect(func():
			if _foot_mode == 2:
				_run_player.play())


func _start_chase_audio() -> void:
	if _spotted_player:
		_spotted_player.play()
	if _loop_player:
		if _audio_tween:
			_audio_tween.kill()
		if not _loop_player.playing:
			_loop_player.play()
		_audio_tween = create_tween()
		_audio_tween.tween_property(_loop_player, "volume_db", chase_volume_db, chase_fade_time)


func _stop_chase_audio(instant := false) -> void:
	if _loop_player == null:
		return
	if _audio_tween:
		_audio_tween.kill()
	if instant:
		_loop_player.stop()
		return
	_audio_tween = create_tween()
	_audio_tween.tween_property(_loop_player, "volume_db", -60.0, chase_fade_time)
	_audio_tween.tween_callback(_loop_player.stop)


func _make_foot_player(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = footstep_volume_db
	p.max_distance = footstep_max_distance
	add_child(p)
	return p


func _set_footsteps(mode: int) -> void:
	if mode == _foot_mode:
		return
	_foot_mode = mode
	if _walk_player:
		_walk_player.stop()
	if _run_player:
		_run_player.stop()
	if mode == 1 and _walk_player:
		_walk_player.play()
	elif mode == 2 and _run_player:
		_run_player.play()

#class_name Enemy
#extends CharacterBody3D
#
#enum State { IDLE, WANDER, CHASE }
#
#@export_group("References")
#@export var model: Node3D
#@export var kill_zone: Area3D
#@export var door_sensor: Area3D
#
#@export_group("Animation")
#@export var anim_idle := "idle"
#@export var anim_walk := "" ## optional; falls back to the run animation, slowed down
#@export var anim_run := "run"
#@export var anim_blend_time := 0.2
#
#@export_group("Movement")
#@export var walk_speed := 2.0
#@export var run_speed := 5.5
#@export var acceleration := 20.0
#@export var turn_speed := 8.0
### true if your model faces +Z (like your player). Flip it if the enemy walks backwards.
#@export var model_faces_plus_z := true
#
#@export_group("Wandering")
#@export var wander_radius := 8.0
#@export var idle_time_min := 2.0
#@export var idle_time_max := 5.0
#
#@export_group("Stuck recovery")
### Seconds without making progress before the enemy re-plans.
#@export var stuck_time := 0.8
#
#var _stuck := 0.0
#
#@export_group("Detection")
#@export var sight_range := 12.0
#@export_range(10.0, 360.0, 1.0) var sight_fov_degrees := 110.0
### Inside this distance the enemy notices you even from behind.
#@export var close_detect_range := 2.0
#@export var eye_height := 1.6
#@export_flags_3d_physics var sight_blocking_mask := 1
### The enemy hears you running within this distance (0 = disabled).
#@export var hear_run_range := 8.0
### Seconds it keeps chasing after losing you, before giving up.
#@export var memory_time := 3.0
#
#@export_group("On catching the player")
### The cinematic that plays when the player touches the KillZone. The game closes when it ends.
#@export var death_cutscene: Cinematic
#
#@export_group("Audio")
#@export var run_sound: AudioStream
#@export var walk_sound: AudioStream
#@export_range(-40.0, 6.0, 0.5) var footstep_volume_db := 0.0
#@export var footstep_max_distance := 25.0
### One-shot when he first notices player (roar, sting...). Plays from the enemy's position.
#@export var spotted_sound: AudioStream
### Loops for as long as the chase lasts (chase music, heavy breathing...).
### Needs Loop enabled in the file's Import tab.
#@export var chase_loop: AudioStream
### false = plays flat like music, true = comes from the enemy and gets louder as he gets closer.
#@export var chase_loop_is_3d := false
#@export_range(-40.0, 6.0, 0.5) var chase_volume_db := 0.0
#@export var chase_fade_time := 0.6
#
#var _spotted_player: AudioStreamPlayer3D
#var _loop_player # AudioStreamPlayer or AudioStreamPlayer3D, they share the properties we use
#var _audio_tween: Tween
#var _walk_player: AudioStreamPlayer3D
#var _run_player: AudioStreamPlayer3D
#var _foot_mode := 0 # 0 = none, 1 = walking, 2 = running
#
#var _state := State.IDLE
#var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
#var _player: CharacterBody3D
#var _anim: AnimationPlayer
#var _timer := 0.0
#var _last_seen := Vector3.ZERO
#var _lost_time := 0.0
#var _repath := 0.0
#var _caught := false
#
#@onready var _nav: NavigationAgent3D = $NavigationAgent3D
#
#
#func _ready() -> void:
	#add_to_group("enemies")
	#_setup_audio()
	#
	#_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	#if door_sensor:
		#door_sensor.body_entered.connect(_on_door_touched)
		#door_sensor.area_entered.connect(_on_door_touched)
#
	## Let the navigation map sync before the first path request.
	#await get_tree().physics_frame
	#_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	#_enter(State.IDLE)
#
#
#func _physics_process(delta: float) -> void:
	#if _player == null or _caught: # caught = no movement if no player or caught
		#return
#
	## Frozen during dialogues, cutscenes and the phone.
	#if DialogueManager.is_locked():
		#_stop(delta)
		#return
#
	#if kill_zone:
		#for body in kill_zone.get_overlapping_bodies():
			#if body == _player:
				#_catch()
				#return
#
	#var sees := _can_see_player()
	#var hears := _can_hear_player()
#
	#match _state:
		#State.IDLE:
			#_stop(delta)
			#if sees or hears:
				#_spot()
				#return
			#_timer -= delta
			#if _timer <= 0.0:
				#_enter(State.WANDER)
#
		#State.WANDER:
			#if sees or hears:
				#_spot()
				#return
			#_move_along_path(walk_speed, true, delta)
			#if _nav.is_navigation_finished():
				#_enter(State.IDLE)
#
		#State.CHASE:
			#if sees or hears:
				#_last_seen = _player.global_position
				#_lost_time = 0.0
			#else:
				#_lost_time += delta
#
			#_repath -= delta
			#if _repath <= 0.0:
				##_nav.target_position = _last_seen
				#_nav.target_position = _snap_to_nav(_last_seen)
				#_repath = 0.15
#
			#_move_along_path(run_speed, false, delta)
#
			## Lost the player: give up after memory_time, or once the last known spot is reached.
			#if not (sees or hears) and (_lost_time >= memory_time or _nav.is_navigation_finished()):
				#_enter(State.IDLE)
#
#
#func _enter(new_state: State) -> void:
	#_stuck = 0.0
	#_state = new_state
	#var was_chase := _state == State.CHASE
	#
	#if new_state == State.CHASE and not was_chase:
		#_start_chase_audio()
	#elif was_chase and new_state != State.CHASE:
		#_stop_chase_audio()
	#
	#match new_state:
		#State.IDLE:
			#_timer = randf_range(idle_time_min, idle_time_max)
		#State.WANDER:
			#var cand := global_position + Vector3(
				#randf_range(-wander_radius, wander_radius), 0.0,
				#randf_range(-wander_radius, wander_radius))
			#_nav.target_position = NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), cand)
		#State.CHASE:
			#_lost_time = 0.0
			#_repath = 0.0
#
#
#func _spot() -> void:
	#_last_seen = _player.global_position
	#_enter(State.CHASE)
#
#
## ------------------------------------------------------------ detection
#
#func _can_see_player() -> bool:
	#var eye := global_position + Vector3.UP * eye_height
	#var target := _player.global_position + Vector3.UP * 1.0
	#var to := target - eye
	#var dist := to.length()
	#if dist > sight_range:
		#return false
#
	#if dist > close_detect_range:
		#var flat := Vector3(to.x, 0.0, to.z).normalized()
		#var forward := global_basis.z if model_faces_plus_z else -global_basis.z
		#if rad_to_deg(forward.angle_to(flat)) > sight_fov_degrees * 0.5:
			#return false
#
	#var query := PhysicsRayQueryParameters3D.create(eye, target, sight_blocking_mask)
	#query.exclude = [get_rid()]
	#var hit := get_world_3d().direct_space_state.intersect_ray(query)
	#return hit.is_empty() or hit.collider == _player
#
#
#func _can_hear_player() -> bool:
	#if hear_run_range <= 0.0:
		#return false
	#var move_speed = _player.get("move_speed")
	#if move_speed == null:
		#return false
	#var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	#if speed <= move_speed * 1.15: # not running
		#return false
	#return global_position.distance_to(_player.global_position) <= hear_run_range
#
#
## ------------------------------------------------------------ movement
#
#func _move_along_path(speed: float, is_walking: bool, delta: float) -> void:
	#if _nav.is_navigation_finished():
		#_stop(delta)
		#return
#
	#var dir := _nav.get_next_path_position() - global_position
	#dir.y = 0.0
	#if dir.length() < 0.01:
		#_stop(delta)
		#return
	#dir = dir.normalized()
#
	#_apply_velocity(dir * speed, delta)
	#_check_stuck(speed,delta)
	#var angle := atan2(dir.x, dir.z) if model_faces_plus_z else atan2(-dir.x, -dir.z)
	#rotation.y = lerp_angle(rotation.y, angle, 1.0 - exp(-turn_speed * delta))
#
	##if is_walking and anim_walk == "":
		##_play(anim_run, walk_speed / run_speed)
	##else:
		##_play(anim_walk if is_walking else anim_run)
	#if is_walking:
		#if anim_walk == "":
			#_play(anim_run, walk_speed / run_speed)
		#else:
			#_play(anim_walk)
	#else:
		#_play(anim_run, 6.1) # <-- Change 1.3 to whatever speed multiplier you want
	#
	#_set_footsteps(1 if is_walking else 2)
#
#func _stop(delta: float) -> void:
	#_apply_velocity(Vector3.ZERO, delta)
	#_play(anim_idle)
	#_set_footsteps(0)
#
#
#func _apply_velocity(target: Vector3, delta: float) -> void:
	#var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target, acceleration * delta)
	#velocity.x = horizontal.x
	#velocity.z = horizontal.z
	#velocity.y -= _gravity * delta
	#move_and_slide()
#
#
#func _play(clip: String, speed := 1.0) -> void:
	#if _anim == null or clip == "" or not _anim.has_animation(clip):
		#return
	#_anim.speed_scale = speed
	#if _anim.current_animation != clip:
		#_anim.play(clip, anim_blend_time)
#
#
## ------------------------------------------------------------ doors / death
#
#func _on_door_touched(node: Node) -> void:
	#var n := node
	#for i in 4: # the sensor may touch the door's collider; look a few parents up for the door script
		#if n == null:
			#return
		#if n.has_method("enemy_open"):
			#n.enemy_open()
			#return
		#n = n.get_parent()
#
#func _catch() -> void:
	#_caught = true         # no movement
	#get_tree().call_group("enemies", "freeze") # stops every enemy, including this one
#
	#if death_cutscene:              # from inspector @export Cinematic
		#await death_cutscene.play()
	#else:
		#push_error("Enemy: no Death Cutscene assigned, closing the game.")
#
	#DeathScreen.show_death()           # death screen after death cutscene
#
### Called by GameOver on every enemy when the death cutscene starts.
#func freeze() -> void:
	#_stop_chase_audio(true)
	#_caught = true
	#velocity = Vector3.ZERO
	#if _anim:
		#_anim.pause()
	#_set_footsteps(0)
#
#
#func _check_stuck(speed: float, delta: float) -> void:
	#var real := get_real_velocity()
	#if Vector2(real.x, real.z).length() < speed * 0.2:
		#_stuck += delta
	#else:
		#_stuck = 0.0
#
	#if _stuck >= stuck_time:
		#_stuck = 0.0
		#match _state:
			#State.WANDER:
				#_enter(State.WANDER) # pick a different random spot
			#State.CHASE:
				#_repath = 0.0 # force a fresh path next frame
#
#
#func _snap_to_nav(p: Vector3) -> Vector3:
	#return NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), p)
#
#func _setup_audio() -> void:
	#if spotted_sound:
		#_spotted_player = AudioStreamPlayer3D.new()
		#_spotted_player.stream = spotted_sound
		#add_child(_spotted_player)
#
	#if chase_loop:
		#if chase_loop_is_3d:
			#_loop_player = AudioStreamPlayer3D.new()
		#else:
			#_loop_player = AudioStreamPlayer.new()
		#_loop_player.stream = chase_loop
		#_loop_player.volume_db = -60.0
		#add_child(_loop_player)
	#
	#if walk_sound:
		#_walk_player = _make_foot_player(walk_sound)
		#_walk_player.finished.connect(func():
			#if _foot_mode == 1:
				#_walk_player.play())
	#if run_sound:
		#_run_player = _make_foot_player(run_sound)
		#_run_player.finished.connect(func():
			#if _foot_mode == 2:
				#_run_player.play())
#
#
#func _start_chase_audio() -> void:
	#if _spotted_player:
		#_spotted_player.play()
	#if _loop_player:
		#if _audio_tween:
			#_audio_tween.kill()
		#if not _loop_player.playing:
			#_loop_player.play()
		#_audio_tween = create_tween()
		#_audio_tween.tween_property(_loop_player, "volume_db", chase_volume_db, chase_fade_time)
#
#
#func _stop_chase_audio(instant := false) -> void:
	#if _loop_player == null:
		#return
	#if _audio_tween:
		#_audio_tween.kill()
	#if instant:
		#_loop_player.stop()
		#return
	#_audio_tween = create_tween()
	#_audio_tween.tween_property(_loop_player, "volume_db", -60.0, chase_fade_time)
	#_audio_tween.tween_callback(_loop_player.stop)
#
#func _make_foot_player(stream: AudioStream) -> AudioStreamPlayer3D:
	#var p := AudioStreamPlayer3D.new()
	#p.stream = stream
	#p.volume_db = footstep_volume_db
	#p.max_distance = footstep_max_distance
	#add_child(p)
	#return p
#
#
#func _set_footsteps(mode: int) -> void:
	#if mode == _foot_mode:
		#return
	#_foot_mode = mode
	#if _walk_player:
		#_walk_player.stop()
	#if _run_player:
		#_run_player.stop()
	#if mode == 1 and _walk_player:
		#_walk_player.play()
	#elif mode == 2 and _run_player:
		#_run_player.play()
