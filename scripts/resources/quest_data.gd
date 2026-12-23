class_name QuestData
extends Resource
## A job in the journal. GameState.quests holds each quest's current stage
## (an index into `stages`), or GameState.QUEST_DONE once it's finished.
## Put the .tres files in res://data/quests/.

@export var id: StringName
@export var title := ""
## One line per stage, telling the player what to do next.
@export var stages: PackedStringArray = []
## Shown in the journal once the quest is done.
@export var done_text := ""
## Main-story quests are listed first.
@export var main := false
