class_name DungeonTrap
extends Area3D

@export var damage := 20
@export var cooldown := 1.0
@export var knockback_height := 0.7
@export var knockback_distance := 2.5

# Prevents the same trap from hitting every single physics frame.
var _cooldown_timer := 0.0


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
		return

	# Check overlapping bodies each tick so standing in a hazard still hurts after cooldown.
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and not PlayerStats.is_dead():
			_cooldown_timer = cooldown
			if body.has_method("take_hit"):
				body.take_hit(damage, global_position, knockback_height, knockback_distance)
			else:
				PlayerStats.damage(damage)
			break
