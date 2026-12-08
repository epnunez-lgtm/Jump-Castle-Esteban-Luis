extends CanvasLayer

#audio options: opened from the main menu, or with Esc while playing (pauses the game)
signal closed

const SAVE_FILE = "user://settings.cfg"

var music_volume = 80
var sfx_volume = 80
var paused_game = false

var title
var music_slider
var sfx_slider
var music_value
var sfx_value
var back_button
var resume_button
var menu_button
var last_test_sound = 0


func _ready():
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	make_buses()
	load_settings()
	build()
	apply()


#separate volume for music and for sound effects
func make_buses():
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")


func build():
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = Color("0e0d13")
	style.border_color = Color("c9c7bf")
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", style)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(180, 0)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	dim.add_child(box)

	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	box.add_child(list)

	title = make_label("OPTIONS", 12, Color("d1d1c4"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)

	var music_row = make_row("MUSIC", list)
	music_slider = music_row[0]
	music_value = music_row[1]
	var sfx_row = make_row("EFFECTS", list)
	sfx_slider = sfx_row[0]
	sfx_value = sfx_row[1]

	music_slider.value = music_volume
	sfx_slider.value = sfx_volume
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

	resume_button = make_button("RESUME", list)
	resume_button.pressed.connect(close)
	menu_button = make_button("MAIN MENU", list)
	menu_button.pressed.connect(_on_main_menu)
	back_button = make_button("BACK", list)
	back_button.pressed.connect(close)


func make_label(text, font_size, color):
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func make_row(text, parent):
	var row = HBoxContainer.new()
	parent.add_child(row)
	var label = make_label(text, 8, Color("7d8796"))
	label.custom_minimum_size = Vector2(44, 0)
	row.add_child(label)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value = make_label("", 8, Color("87b35e"))
	value.custom_minimum_size = Vector2(26, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return [slider, value]


func make_button(text, parent):
	var button = Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 8)
	button.focus_mode = Control.FOCUS_ALL
	parent.add_child(button)
	return button


#in_game = true pauses the game and shows RESUME / MAIN MENU instead of BACK
func open(in_game):
	paused_game = in_game
	title.text = "PAUSED" if in_game else "OPTIONS"
	resume_button.visible = in_game
	menu_button.visible = in_game
	back_button.visible = not in_game
	if in_game:
		get_tree().paused = true
	visible = true
	music_slider.grab_focus()


func close():
	if not visible:
		return
	visible = false
	save_settings()
	if paused_game:
		get_tree().paused = false
		paused_game = false
	GameState.play_sound("click")
	closed.emit()


func _on_main_menu():
	close()
	Engine.time_scale = 1.0
	GameState.go_to(GameState.MENU)


func _on_music_changed(v):
	music_volume = int(v)
	apply()


func _on_sfx_changed(v):
	sfx_volume = int(v)
	apply()
	#let you hear how loud the effects are (not on every tiny step)
	if Time.get_ticks_msec() - last_test_sound > 150:
		last_test_sound = Time.get_ticks_msec()
		GameState.play_sound("click")


func apply():
	set_bus("Music", music_volume)
	set_bus("SFX", sfx_volume)
	if music_value:
		music_value.text = "%d%%" % music_volume
		sfx_value.text = "%d%%" % sfx_volume


func set_bus(bus_name, volume):
	var i = AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(i, linear_to_db(volume / 100.0))
	AudioServer.set_bus_mute(i, volume <= 0)


func load_settings():
	var config = ConfigFile.new()
	if config.load(SAVE_FILE) == OK:
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "effects", sfx_volume)


func save_settings():
	var config = ConfigFile.new()
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "effects", sfx_volume)
	config.save(SAVE_FILE)
