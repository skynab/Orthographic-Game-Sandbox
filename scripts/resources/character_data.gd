class_name CharacterData
extends Resource
## Who's talking: name, colours, portrait and voice. Dialogue lines refer to a
## character by `id` ("Ilse: ..." uses id "ilse", case-insensitive). Put the
## .tres files in res://data/characters/ and the Dialogue autoload finds them.

enum PortraitStyle { FACE, RADIO }
enum HairStyle { SHORT, LONG, CROPPED, TIED, BALD, CURLY }
enum Beard { NONE, STUBBLE, FULL, MOUSTACHE }
enum Brows { LEVEL, STERN, RAISED }

@export var id: StringName
@export var display_name := ""
## Clothes / body colour, also used for the name plate.
@export var color := Color(0.6, 0.5, 0.4)
@export var skin := Color(0.85, 0.68, 0.55)
## Portrait background.
@export var accent := Color(0.2, 0.18, 0.25)
## Real art, when there is some. Without it PortraitPainter paints one from
## the colours and the Portrait group below.
@export var portrait: Texture2D
@export var portrait_style := PortraitStyle.FACE

@export_group("Portrait")
@export var hair_style := HairStyle.SHORT
@export var hair_color := Color(0.28, 0.2, 0.15)
@export var beard := Beard.NONE
@export var brows := Brows.LEVEL
## Crow's feet and smile lines.
@export var lines := false
@export var scar := false
@export var earring := false

@export_group("Model")
## Humanoid.Hat: 0 none, 1 brim, 2 cap, 3 hood, 4 goggles, 5 headset, 6 beanie.
@export var hat := 0
@export var hat_color := Color(0.3, 0.25, 0.22)
@export var scarf := false
@export var backpack := false

@export_group("Voice")
## Pitch of the typewriter blips (1.0 = default).
@export var blip_pitch := 1.0
@export var blip_variance := 0.06
@export var silent := false
