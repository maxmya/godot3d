extends Control

## End-of-game top-3 podium. Populated from GameManager's final standings.

@onready var _place1: VBoxContainer = $Center/Content/PodiumRow/Place1
@onready var _place2: VBoxContainer = $Center/Content/PodiumRow/Place2
@onready var _place3: VBoxContainer = $Center/Content/PodiumRow/Place3
@onready var _return_button: Button = $Center/Content/ReturnButton


func _ready() -> void:
	_return_button.pressed.connect(_on_return_pressed)


func show_standings(standings: Array[Dictionary]) -> void:
	_fill_place(_place1, standings, 0)
	_fill_place(_place2, standings, 1)
	_fill_place(_place3, standings, 2)
	visible = true


func _fill_place(column: VBoxContainer, standings: Array[Dictionary], index: int) -> void:
	var name_label: Label = column.get_node("NameLabel")
	var score_label: Label = column.get_node("ScoreLabel")
	if index < standings.size():
		name_label.text = standings[index]["name"]
		score_label.text = str(standings[index]["score"])
	else:
		name_label.text = "—"
		score_label.text = "0"


func _on_return_pressed() -> void:
	Net.leave_game()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
