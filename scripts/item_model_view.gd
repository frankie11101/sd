class_name ItemModelView
extends SubViewportContainer

## World-space size the model is scaled to fit.
@export var model_size := 1.0
@export var tilt_degrees := 15.0
## Radians per second, used while spinning is on.
@export var spin_speed := 0.8

var _current: ItemData
var _spinning := false
var _tilt: Node3D
var _pivot: Node3D
var _holder: Node3D


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 0.6

	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 40.0
	vp.add_child(cam)
	cam.position = Vector3(0, 0, 2.2)

	var light := DirectionalLight3D.new()
	light.light_energy = 1.4
	vp.add_child(light)
	light.rotation_degrees = Vector3(-40, 30, 0)

	# tilt (fixed) > pivot (spins) > holder (centers and scales the model)
	_tilt = Node3D.new()
	_tilt.rotation_degrees.x = tilt_degrees
	vp.add_child(_tilt)
	_pivot = Node3D.new()
	_tilt.add_child(_pivot)
	_holder = Node3D.new()
	_pivot.add_child(_holder)


func set_item(item: ItemData) -> void:
	if item == _current:
		return
	_current = item

	for c in _holder.get_children():
		_holder.remove_child(c)
		c.queue_free()
	_holder.scale = Vector3.ONE
	_holder.position = Vector3.ZERO

	if item == null or item.scene == null:
		return

	_holder.add_child(item.scene.instantiate())
	var aabb := ItemData.compute_aabb(_holder)
	var k := model_size / maxf(aabb.get_longest_axis_size(), 0.001)
	_holder.scale = Vector3.ONE * k
	_holder.position = -aabb.get_center() * k


func set_spinning(value: bool) -> void:
	_spinning = value
	if not value:
		_pivot.rotation = Vector3.ZERO


func _process(delta: float) -> void:
	if _spinning:
		_pivot.rotate_y(spin_speed * delta)
