class_name VoiceBank
extends Resource

enum Mode {
	PER_LINE,       ## One random sound when the line starts
	PER_CHARACTERS, ## A short random blip every few letters while the text types
}

@export var sounds: Array[AudioStream] = []
@export var mode := Mode.PER_LINE
## PER_CHARACTERS only: one sound every this many letters (spaces don't count).
@export_range(1, 12) var characters_per_sound := 3
@export_range(-40.0, 6.0, 0.5) var volume_db := 0.0
## Random pitch shift, so repeated sounds feel less mechanical (0 = none).
@export_range(0.0, 0.5, 0.01) var pitch_variation := 0.0

var _last := -1


## Random sound from the list, never the same one twice in a row.
func pick() -> AudioStream:
	if sounds.is_empty():
		return null
	if sounds.size() == 1:
		return sounds[0]
	var i := randi() % sounds.size()
	while i == _last:
		i = randi() % sounds.size()
	_last = i
	return sounds[i]
