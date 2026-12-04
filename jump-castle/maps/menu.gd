extends Control

func _ready() -> void:
	$PlayButton.pressed.connect(_on_play)
	$OptionsButton.pressed.connect(_on_options)
	$QuitButton.pressed.connect(_on_quit)
	$PlayButton.grab_focus()

func _on_play() -> void:
	get_tree().change_scene_to_file("res://maps/HUD.tscn")  # put your game scene here

func _on_options() -> void:
	print("options: not made yet")

func _on_quit() -> void:
	get_tree().quit()
