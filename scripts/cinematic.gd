# cinematic.gd — attach to a Node3D that has CinematicShot children.
class_name Cinematic
extends Node3D

signal finished

@export var play_on_ready := false
@export var animation_player: AnimationPlayer
## The camera to return to when the cutscene ends (your player's camera).
@export var return_camera: Camera3D
#@export var soundeffect: AudioStreamPlayer

@export_group("Audio")
## Pause everything in the "world_audio" group while the cutscene plays.
@export var pause_world_audio := true
## Optional music/ambience that plays only during this cutscene.
@export var cutscene_music: AudioStream
@export_range(-40.0, 6.0, 0.5) var cutscene_music_volume_db := 0.0

@export_group("Player")
@export var player: Node3D
var _player_was_visible := true


var _music_player: AudioStreamPlayer


func _set_world_audio_paused(paused: bool) -> void:
	for p in get_tree().get_nodes_in_group("world_audio"):
		p.stream_paused = paused

## Screen is covered, before the first shot starts. Use it to swap models.
signal started_covered
## Screen is covered, before returning to gameplay. Use it to remove or reveal things.
signal ending_covered

@export_group("Transition")
## Circle iris at the start and end of the cutscene.
@export var iris_transition := false
@export var iris_time := 0.7
## Optional: the iris aims at this node (the player works well). Empty = screen center.
@export var iris_focus: Node3D


func _iris_center() -> Vector2:
	if iris_focus:
		return Transition.uv_of(iris_focus)
	return Vector2(0.5, 0.5)


var _playing := false

func _ready() -> void:
	if play_on_ready:
		play()


func play() -> void:
	if _playing: #if the cutscene is already running
		return
	_playing = true
	
	_set_player_hidden(true) #hides the player's model while the cutscene runs
	
	#which camera to return to
	var previous := return_camera if return_camera else get_viewport().get_camera_3d()
	DialogueManager.lock() #freezes the player and blocks interactions, jumps and new dialogues

	if pause_world_audio: #everything tagged "world_audio" (background music, ambience)
		_set_world_audio_paused(true) #resume
	if cutscene_music: # if file. music that plays only during this cutscene (opt)
		_music_player = AudioStreamPlayer.new() #creating it here
		_music_player.stream = cutscene_music #file
		_music_player.volume_db = cutscene_music_volume_db
		add_child(_music_player)
		_music_player.play()

	if iris_transition:
		await Transition.close(iris_time, _iris_center()) #transition paused until tween finishes. nothing below this line will run until the screen is fully covered (tween)
	started_covered.emit() #screen is covered signal for listeners (cagerelease)

	var first := true
	for child in get_children(): #cildren run in tree order, top to bottom
		if not child is CinematicShot: #because i also have animationplayers and whatnot
			continue #skipping those ^
		var shot := child as CinematicShot #must to read their exports
		shot.make_current() #hard cut between shots

		if animation_player and shot.animation_name != &"" and animation_player.has_animation(shot.animation_name):
			animation_player.play(shot.animation_name)

		if first: #opening the iris transition
			first = false #had to know which shot was first in order to open the iris transition
			if iris_transition:
				await Transition.open(iris_time, _iris_center())

		if shot.dialogue_delay > 0.0:
			await get_tree().create_timer(shot.dialogue_delay).timeout

		await DialogueManager.say(shot.lines)

		if shot.wait_for_animation_end and animation_player and animation_player.is_playing():
			var current := animation_player.get_animation(animation_player.current_animation)
			if current and current.loop_mode == Animation.LOOP_NONE:
				await animation_player.animation_finished

	if iris_transition:
		await Transition.close(iris_time, _iris_center())
	ending_covered.emit()
	_set_player_hidden(false)

	if animation_player:
		animation_player.stop(true)
	if previous:
		previous.make_current()
	if _music_player:
		_music_player.queue_free()
		_music_player = null
	if pause_world_audio:
		_set_world_audio_paused(false)

	if iris_transition:
		await Transition.open(iris_time, _iris_center())

	DialogueManager.unlock()
	_playing = false
	finished.emit()


func _set_player_hidden(hidden: bool) -> void:
	if not is_instance_valid(player):
		return

	if hidden:
		_player_was_visible = player.visible
		player.visible = false
	else:
		player.visible = _player_was_visible
