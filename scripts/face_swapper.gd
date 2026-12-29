class_name FaceSwapper
extends Node

@export var character_id: StringName = &"player"
@export var mesh: MeshInstance3D
@export var surface_index := 0
## Leave empty for StandardMaterial3D. For a ShaderMaterial, the name of its texture parameter.
@export var shader_parameter := ""
## Put the original face back when the dialogue ends.
@export var reset_after_dialogue := true

var _material: Material
var _default_texture: Texture2D


func _ready() -> void:
	add_to_group("face_swappers")
	# Duplicate so we never modify a material shared with other meshes.
	_material = mesh.get_active_material(surface_index).duplicate()
	mesh.set_surface_override_material(surface_index, _material)
	_default_texture = _get_texture()


func apply_line(line: DialogueLine) -> void:
	if line.character_id == character_id and line.face_texture:
		_set_texture(line.face_texture)


func reset() -> void:
	if reset_after_dialogue:
		_set_texture(_default_texture)


func _get_texture() -> Texture2D:
	if _material is StandardMaterial3D:
		return _material.albedo_texture
	if _material is ShaderMaterial:
		return _material.get_shader_parameter(shader_parameter)
	return null


func _set_texture(tex: Texture2D) -> void:
	if _material is StandardMaterial3D:
		_material.albedo_texture = tex
	elif _material is ShaderMaterial:
		_material.set_shader_parameter(shader_parameter, tex)
