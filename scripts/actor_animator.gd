class_name ActorAnimator
extends Node

@export var character_id: StringName = &"player"
## The AnimationPlayer inside the character's model.
@export var animation_player: AnimationPlayer
@export var blend_time := 0.2
## While true, the character's own movement script must NOT change animations.
@export var active := false

var _from_line := false


func _ready() -> void:
	add_to_group("actor_animators")
	active = false


func apply_line(line: DialogueLine) -> void:
	if line.character_id != character_id or line.animation == &"":
		return
	if animation_player.has_animation(line.animation):
		_from_line = true
		active = true
		animation_player.play(line.animation, blend_time)


func reset() -> void:
	if _from_line:
		_from_line = false
		active = false
