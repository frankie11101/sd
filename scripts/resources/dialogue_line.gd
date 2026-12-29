class_name DialogueLine
extends Resource

enum Speaker { NONE, PLAYER, NPC }

@export var speaker: Speaker = Speaker.NONE
@export var speaker_name := ""
@export_multiline var text := ""
## Which character's face to change (must match a FaceSwapper's character_id). Empty = no change.
@export var character_id: StringName = &""
@export var face_texture: Texture2D
## Animation to play on the character matching character_id when this line starts.
@export var animation: StringName = &""
## Overrides the default voice for this one line (e.g. a specific NPC's voice).
@export var voice: VoiceBank
