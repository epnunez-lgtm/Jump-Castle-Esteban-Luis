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
	GameState.play_sound("click")
	if not GameState.options.closed.is_connected(_on_options_closed):
		GameState.options.closed.connect(_on_options_closed)
	GameState.options.open(false)

func _on_options_closed() -> void:
	if is_inside_tree():
		$OptionsButton.grab_focus()

func _on_quit() -> void:
	get_tree().quit()
