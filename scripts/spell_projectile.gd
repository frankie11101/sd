class_name SpellProjectile
extends Area3D

@export var speed := 18.0
@export var lifetime := 2.5

# Set by player.gd right after instantiating via setup().
var _direction := Vector3.FORWARD
var _damage := 10
var _caster: Node = null
var _age := 0.0


func _ready() -> void:
	# Connect collision signals so we hit enemies or stop on walls.
	body_entered.connect(_on_body_entered)


## Called by the caster immediately after adding the projectile to the scene tree.
func setup(direction: Vector3, damage_amount: int, caster: Node) -> void:
	_direction = direction.normalized()
	_damage = damage_amount
	_caster = caster
	# Orient the projectile mesh/particles along its flight path.
	if _direction.length() > 0.01:
		look_at(global_position + _direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	# Move forward in world space and self-destruct if nothing is hit in time.
	global_position += _direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	# Ignore the player who cast the spell.
	if body == _caster:
		return

	# Deal magic damage + light knockback if we struck an enemy.
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		body.take_damage(_damage, _direction, 4.0)

	# Destroy the projectile on any solid impact (enemy or dungeon wall).
	queue_free()
