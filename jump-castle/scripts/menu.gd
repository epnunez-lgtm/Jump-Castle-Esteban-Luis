extends Control

func _ready() -> void:
	$PlayButton.pressed.connect(_on_play)
	$OptionsButton.pressed.connect(_on_options)
	$QuitButton.pressed.connect(_on_quit)
	$PlayButton.grab_focus()

func _on_play() -> void:
	GameState.play_sound("click")
	GameState.new_game()

func _on_options() -> void:
	print("options: not made yet")

func _on_quit() -> void:
	get_tree().quit()
