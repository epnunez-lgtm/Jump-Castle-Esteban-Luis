extends Node

const HUB = "res://scenes/levels/HUD.tscn"
const MENU = "res://scenes/ui/menu.tscn"

#levels behind each hub gate, in the order you play them
#to add a level: put its path in the right list (and a name in SCENE_NAMES below)
var wings = {
	"top": ["res://scenes/levels/level1-2.tscn", "res://scenes/levels/level2.tscn"],
	"right": ["res://scenes/levels/level3.tscn", "res://scenes/levels/level4.tscn"],
	"left": ["res://scenes/levels/level5.tscn", "res://scenes/levels/level6.tscn"],
	"bottom": ["res://scenes/levels/level7-boss.tscn", "res://scenes/levels/boss.tscn"],
}
#order the gates unlock in
var order = ["top", "right", "left", "bottom"]

var finished = {}
var current_wing = ""
var level_index = 0
var came_from = ""
var new_gate = false
var busy = false

var fade
var message

#loading screen
const SCENE_NAMES = {
	"HUD": "THE HUB", "level1-2": "MAZE 1", "level2": "MAZE 2", "level3": "MAZE 3",
	"level4": "MAZE 4", "level5": "MAZE 5", "level6": "MAZE 6", "level7-boss": "MAZE 7", "boss": "THE SPIDER'S NEST", "menu": "MAIN MENU",
}
const TIPS = [
	"HOLD SHIFT TO SPRINT",
	"STAMINA ORBS GIVE YOU 10 SECONDS OF ENDLESS SPRINT",
	"RED SPIDERS SLEEP UNTIL THEY SEE YOU",
	"SPIDERS BITE, THEN RUN AWAY",
	"WAIT FOR A SPIDER TO WANDER OFF BEFORE YOU PASS",
	"EVERY KEY OPENS A NEW GATE IN THE HUB",
	"MAKE THE BOSS CRASH INTO THE WALLS",
]
const BAR_W = 160.0
const MIN_LOADING_TIME = 3.0   #seconds the loading screen stays up at least (time to read the tip)
var loading
var loading_title
var loading_tip
var loading_fill
var loading_spider
var spider_frames = []
var spider_time = 0.0

#music for each scene (scenes not in here keep the maze music)
const MUSIC = {
	"menu": "res://assets/audio/music/menu.ogg",
	"HUD": "res://assets/audio/music/hub.ogg",
	"level7-boss": "res://assets/audio/music/tombs.mp3",
	"boss": "res://assets/audio/music/boss.mp3",
}
const MAZE_MUSIC = "res://assets/audio/music/maze.ogg"
const MUSIC_VOLUME = -10.0
var music
var music_path = ""
var sounds = []
var options


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer = CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)

	message = Label.new()
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.set_anchors_preset(Control.PRESET_TOP_WIDE)
	message.offset_top = 18
	message.add_theme_font_size_override("font_size", 10)
	message.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	message.add_theme_constant_override("outline_size", 4)
	message.modulate.a = 0.0
	layer.add_child(message)
	make_loading_screen(layer)

	options = preload("res://scripts/options_menu.gd").new()
	add_child(options)

	music = AudioStreamPlayer.new()
	music.volume_db = MUSIC_VOLUME
	music.bus = "Music"
	add_child(music)
	for i in 6:
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sounds.append(p)
	#music for the first scene (the menu, or the level you ran with F6)
	start_music.call_deferred()


#Esc pauses the game and opens the options (Esc again closes them)
func _unhandled_input(event):
	if not event.is_action_pressed("ui_cancel"):
		return
	if options.visible:
		options.close()
	elif not busy and not loading.visible and not is_in_menu():
		options.open(true)
	else:
		return
	get_viewport().set_input_as_handled()


func is_in_menu():
	var scene = get_tree().current_scene
	return scene == null or scene.scene_file_path == MENU


func music_for(path):
	var scene_name = path.get_file().get_basename()
	return MUSIC.get(scene_name, MAZE_MUSIC)


func start_music():
	var scene = get_tree().current_scene
	if scene:
		play_music(music_for(scene.scene_file_path))


func play_music(path):
	if path == music_path and music.playing:
		return
	music_path = path
	var stream = load(path)
	stream.loop = true
	music.stream = stream
	music.volume_db = -40.0
	music.play()
	create_tween().tween_property(music, "volume_db", MUSIC_VOLUME, 1.0)


func fade_music_out(time):
	var tw = create_tween()
	tw.tween_property(music, "volume_db", -40.0, time)
	await tw.finished
	music.stop()
	music_path = ""


#play a sound from assets/audio/sfx, e.g. GameState.play_sound("door")
func play_sound(sound_name, volume = 0.0, pitch = 1.0):
	for p in sounds:
		if not p.playing:
			p.stream = load("res://assets/audio/sfx/%s.wav" % sound_name)
			p.volume_db = volume
			p.pitch_scale = pitch
			p.play()
			return


func make_loading_screen(layer):
	loading = ColorRect.new()
	loading.color = Color("0e0d13")
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loading.visible = false
	layer.add_child(loading)
	layer.move_child(loading, 0)

	loading_title = Label.new()
	loading_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_title.set_anchors_preset(Control.PRESET_CENTER)
	loading_title.position = Vector2(-150, -60)
	loading_title.size = Vector2(300, 20)
	loading_title.add_theme_font_size_override("font_size", 16)
	loading_title.add_theme_color_override("font_color", Color("d1d1c4"))
	loading.add_child(loading_title)

	#the spider is the loading bar: it crawls along and spins a web thread behind it
	var path = ColorRect.new()   #faint line = the way still to go
	path.color = Color("24232b")
	path.set_anchors_preset(Control.PRESET_CENTER)
	path.position = Vector2(-BAR_W / 2, 0)
	path.size = Vector2(BAR_W, 1)
	loading.add_child(path)
	loading_fill = ColorRect.new()   #web thread = how much is loaded
	loading_fill.color = Color("c9c7bf")
	loading_fill.size = Vector2(0, 1)
	path.add_child(loading_fill)
	var anchor = ColorRect.new()   #where the thread is tied
	anchor.color = Color("c9c7bf")
	anchor.position = Vector2(-1, -1)
	anchor.size = Vector2(3, 3)
	path.add_child(anchor)

	for n in [9, 10, 11, 12]:
		spider_frames.append(load("res://assets/enemies/spider/topdown/biomech_spider_topdown %d.png" % n))
	loading_spider = TextureRect.new()
	loading_spider.texture = spider_frames[0]
	loading_spider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loading_spider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	loading_spider.set_anchors_preset(Control.PRESET_CENTER)
	loading_spider.size = Vector2(48, 48)
	loading_spider.position = Vector2(-BAR_W / 2 - 24, -24)
	loading.add_child(loading_spider)

	var label = Label.new()
	label.text = "LOADING"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.position = Vector2(-60, 26)
	label.size = Vector2(120, 12)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", Color("7d8796"))
	loading.add_child(label)

	loading_tip = Label.new()
	loading_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	loading_tip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	loading_tip.position = Vector2(-140, -30)
	loading_tip.size = Vector2(280, 24)
	loading_tip.add_theme_font_size_override("font_size", 8)
	loading_tip.add_theme_color_override("font_color", Color("87b35e"))
	loading.add_child(loading_tip)


func _process(delta):
	if loading and loading.visible:
		#spider sits at the end of its thread, legs moving while it loads
		spider_time += delta
		loading_spider.texture = spider_frames[int(spider_time * 9.0) % spider_frames.size()]
		#offsets (not position) so it stays relative to the screen centre
		var x = -BAR_W / 2 + loading_fill.size.x - 14
		loading_spider.offset_left = x
		loading_spider.offset_right = x + 48
		loading_spider.offset_top = -24
		loading_spider.offset_bottom = 24


func new_game():
	finished = {}
	current_wing = ""
	level_index = 0
	came_from = ""
	new_gate = false
	go_to(HUB)


#the gate that's open right now (only one at a time)
func open_wing():
	for w in order:
		if not finished.has(w) and not wings[w].is_empty():
			return w
	return ""


func is_open(wing):
	return wing == open_wing()


func enter_wing(wing):
	if not is_open(wing) or busy:
		return
	play_sound("door")
	current_wing = wing
	level_index = 0
	go_to(wings[wing][0])


#call this when the player reaches the end of a level
func level_finished():
	if busy:
		return
	play_sound("door")
	find_where_we_are()
	var list = wings.get(current_wing, [])
	level_index += 1
	if level_index < list.size():
		go_to(list[level_index])
	else:
		finish_wing()


#the key at the end of a gate's last maze
func key_found():
	find_where_we_are()
	play_sound("key")
	show_message("KEY FOUND!")
	await get_tree().create_timer(1.2).timeout
	finish_wing()


func finish_wing():
	if current_wing != "":
		#every gate before this one counts as done too
		#(so testing one level with F6 still opens the right next gate)
		for w in order:
			finished[w] = true
			if w == current_wing:
				break
		came_from = current_wing
	current_wing = ""
	new_gate = open_wing() != ""
	go_to(HUB)


func finish_game():
	show_message("YOU ESCAPED THE MAZE!")
	await get_tree().create_timer(2.5).timeout
	go_to(MENU)


#lets a level work when you run it on its own with F6
func find_where_we_are():
	var path = get_tree().current_scene.scene_file_path
	for w in wings:
		var i = wings[w].find(path)
		if i >= 0:
			current_wing = w
			level_index = i
			return


func go_to(path):
	if busy:
		return
	busy = true
	#new song? fade the old one out while the screen goes dark
	if music_for(path) != music_path:
		fade_music_out(0.6)
	await fade_to(1.0, 0.25)

	#show the loading screen and load the next scene in the background
	loading_title.text = SCENE_NAMES.get(path.get_file().get_basename(), path.get_file().get_basename().to_upper())
	loading_tip.text = TIPS.pick_random()
	loading_fill.size.x = 0
	spider_time = 0.0
	loading.visible = true
	await fade_to(0.0, 0.2)

	ResourceLoader.load_threaded_request(path)
	var elapsed = 0.0
	var shown = 0.0
	while true:
		var progress = []
		var status = ResourceLoader.load_threaded_get_status(path, progress)
		elapsed += get_process_delta_time()
		#bar never runs ahead of the real loading, and fills smoothly
		var goal = min(progress[0] if progress.size() > 0 else 0.0, elapsed / MIN_LOADING_TIME)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			goal = min(1.0, elapsed / MIN_LOADING_TIME)
		shown = move_toward(shown, goal, get_process_delta_time() * 2.5)
		loading_fill.size.x = BAR_W * shown
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			break
		if status == ResourceLoader.THREAD_LOAD_LOADED and shown >= 1.0:
			break
		await get_tree().process_frame

	await fade_to(1.0, 0.2)
	loading.visible = false
	var scene = ResourceLoader.load_threaded_get(path)
	if scene:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	play_music(music_for(path))
	await fade_to(0.0, 0.3)
	busy = false


func fade_to(alpha, time):
	var tw = create_tween()
	tw.tween_property(fade, "color:a", alpha, time)
	await tw.finished


func show_message(text, time = 2.0):
	message.text = text
	var tw = create_tween()
	tw.tween_property(message, "modulate:a", 1.0, 0.2)
	tw.tween_interval(time)
	tw.tween_property(message, "modulate:a", 0.0, 0.4)
