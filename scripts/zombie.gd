class_name Zombie
extends Enemy

@export_group("Attack")
@export var attack_animation := "attack"
@export var damage := 25
@export var hit_delay := 0.3
@export var attack_cooldown := 1.5
@export var launch_height := 0.8
@export var launch_distance := 2.0
@export var attack_sound: AudioStream
@export_range(-40.0, 6.0, 0.5) var attack_volume_db := 0.0
@export var attack_sound_max_distance := 25.0
@export var attack_sound_on_hit := false

@export_group("Random sounds")
@export var groan_sounds: Array[AudioStream] = []
@export var groan_interval_min := 4.0
@export var groan_interval_max := 10.0
@export_range(-40.0, 6.0, 0.5) var groan_volume_db := 0.0
@export var groan_max_distance := 25.0
@export_range(0.0, 0.5, 0.01) var groan_pitch_variation := 0.1

var _attack_player: AudioStreamPlayer3D
var _attack_t := -1.0
var _attack_len := 0.8
var _hit_time := 0.0
var _hit_done := false
var _cooldown := 0.0
var _groan_player: AudioStreamPlayer3D
var _groan_t := 0.0
var _last_groan := -1


func _ready() -> void:
	super()
	if attack_sound:
		_attack_player = AudioStreamPlayer3D.new()
		_attack_player.stream = attack_sound
		_attack_player.volume_db = attack_volume_db
		_attack_player.max_distance = attack_sound_max_distance
		add_child(_attack_player)
	add_to_group("zombies")

	_groan_t = randf_range(groan_interval_min, groan_interval_max)
	if not groan_sounds.is_empty():
		_groan_player = AudioStreamPlayer3D.new()
		_groan_player.volume_db = groan_volume_db
		_groan_player.max_distance = groan_max_distance
		add_child(_groan_player)


func _physics_process(delta: float) -> void:
	if _frozen or _state == State.DEAD:
		return

	_cooldown = maxf(_cooldown - delta, 0.0)
	if not DialogueManager.is_locked():
		_update_groans(delta)

	if _attack_t >= 0.0:
		if DialogueManager.is_locked() or _state == State.HITSTUN:
			_attack_t = -1.0
		else:
			_run_attack(delta)
			return

	super(delta)


func _catch() -> void:
	if _cooldown > 0.0:
		_stop(get_physics_process_delta_time())
		return
	_start_attack()


func _start_attack() -> void:
	_attack_t = 0.0
	_hit_done = false
	_attack_len = 0.8
	if _anim and _anim.has_animation(attack_animation):
		_anim.speed_scale = 1.0
		_anim.play(attack_animation, anim_blend_time)
		_attack_len = _anim.get_animation(attack_animation).length
	_hit_time = minf(hit_delay, _attack_len)
	_set_footsteps(0)
	if not attack_sound_on_hit:
		_play_attack_sound()


func _run_attack(delta: float) -> void:
	_attack_t += delta
	_face_player(delta)
	_apply_velocity(Vector3.ZERO, delta)

	if not _hit_done and _attack_t >= _hit_time:
		_hit_done = true
		_deal_damage()

	if _attack_t >= _attack_len:
		_attack_t = -1.0
		_cooldown = attack_cooldown


func _deal_damage() -> void:
	if attack_sound_on_hit:
		_play_attack_sound()
	if kill_zone == null or _player not in kill_zone.get_overlapping_bodies():
		return
	if _player.has_method("take_hit"):
		_player.take_hit(damage, global_position, launch_height, launch_distance)
	else:
		PlayerStats.damage(damage)


func _face_player(delta: float) -> void:
	if _player == null:
		return
	var dir := _player.global_position - global_position
	dir.y = 0.0
	if dir.length() > 0.01:
		var yaw := atan2(dir.x, dir.z) + (0.0 if model_faces_plus_z else PI)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


func _update_groans(delta: float) -> void:
	if _groan_player == null:
		return
	_groan_t -= delta
	if _groan_t > 0.0:
		return
	_groan_t = randf_range(groan_interval_min, groan_interval_max)
	var i := randi() % groan_sounds.size()
	if groan_sounds.size() > 1 and i == _last_groan:
		i = (i + 1) % groan_sounds.size()
	_last_groan = i
	_groan_player.stream = groan_sounds[i]
	_groan_player.pitch_scale = randf_range(1.0 - groan_pitch_variation, 1.0 + groan_pitch_variation)
	_groan_player.play()


func _play_attack_sound() -> void:
	if _attack_player:
		_attack_player.play()
