class_name CutsceneTrigger
extends Area3D

@export var cutscene: Cinematic
## Only plays once; after that the area stops detecting the player.
@export var one_shot := true
## Seconds to wait after entering before the cutscene starts.
@export var delay := 0.0
## If set, the cutscene starts when THIS body enters (e.g. the pushed crate) instead of the player.
@export var trigger_body: Node3D

var _used := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if one_shot and SaveManager.is_marked(self): #a played cutscene doesn't play again.
		_used = true
		set_deferred("monitoring", false)

func _on_body_entered(body: Node3D) -> void:
	if _used or cutscene == null:
		return
	if trigger_body:
		if body != trigger_body:
			return
	elif not body.is_in_group("player"):
		return
	elif DialogueManager.is_locked():
		return

	if one_shot:
		_used = true
		set_deferred("monitoring", false)
		SaveManager.mark(self)

	# A crate can arrive while a dialogue is open; wait for it instead of missing the moment.
	if trigger_body:
		while DialogueManager.is_locked():
			await get_tree().physics_frame

	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	cutscene.play()
