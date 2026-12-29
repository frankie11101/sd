extends Control

@export var reticle_color: Color = Color(1.0, 0.85, 0.15, 0.95)
@export var target_radius: float = 22.0
@export var triangle_size: float = 8.0
@export var spin_speed: float = 2.2

var _angle: float = 0.0
var _radius: float = 28.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func trigger_lock_pulse() -> void:
	# Start wide and snap inward when acquiring a new Z-target.
	_radius = target_radius * 2.3
	_angle = 0.0


func tick(delta: float) -> void:
	_angle += delta * spin_speed
	_radius = lerpf(_radius, target_radius, minf(1.0, delta * 16.0))
	queue_redraw()


func _draw() -> void:
	for i in 4:
		var a: float = _angle + float(i) * PI * 0.5
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var tip: Vector2 = dir * _radius
		var p1: Vector2 = dir * (_radius + triangle_size) + perp * (triangle_size * 0.6)
		var p2: Vector2 = dir * (_radius + triangle_size) - perp * (triangle_size * 0.6)
		draw_colored_polygon(PackedVector2Array([tip, p1, p2]), reticle_color)
