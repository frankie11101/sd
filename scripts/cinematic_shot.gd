# cinematic_shot.gd — attach to a Camera3D. One shot = one "scene".
class_name CinematicShot
extends Camera3D

## One camera shot can have as many lines as it needs
@export var lines: Array[DialogueLine] = []
## Animation (from the Cutscene's AnimationPlayer) that plays during this shot. Empty = static shot.
@export var animation_name: StringName = &""
## Don't move on to the next shot until the animation has finished, even if the dialogue is done.
@export var wait_for_animation_end := true
## Seconds to wait before the first dialogue line appears.
@export var dialogue_delay := 0.0
