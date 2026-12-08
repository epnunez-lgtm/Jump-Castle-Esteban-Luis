extends Node2D

@export var play_intro = true
@export var zoom_close = 1.15   #zoom when you're right next to the spider
@export var zoom_far = 0.8      #zoom when you're far away from it
@export var look_ahead = 0.25   #how much the camera leans where you're running

@onready var camera = $Camera2D
@onready var tilemap = $TileMap
@onready var spider = $SpiderBoss
@onready var health_bar = $BossHealthBar

var player = null
var follow = false
var shake = 0.0
var shake_fade = 0.0
var zoom_level = 1.0
var punch = 0.0
var door_cells = []


func _ready():
	player = get_tree().get_first_node_in_group("player")
	var cell = Vector2(tilemap.tile_set.tile_size)
	var used = tilemap.get_used_rect()
	var room = Rect2(tilemap.position + Vector2(used.position) * cell, Vector2(used.size) * cell)

	#camera stays inside the room
	camera.offset = Vector2.ZERO
	camera.limit_left = int(room.position.x)
	camera.limit_top = int(room.position.y)
	camera.limit_right = int(room.end.x)
	camera.limit_bottom = int(room.end.y)
	camera.make_current()

	#where the spider can charge (inside the walls)
	spider.arena = Rect2(room.position + Vector2(32, 64), room.size - Vector2(64, 96))
	spider.slammed.connect(_on_spider_slammed)
	spider.died.connect(_on_spider_died)
	spider.health_changed.connect(health_bar.set_health)

	find_door()
	if player:
		camera.global_position = player.global_position

	if play_intro:
		spider.visible = false
		intro()
	else:
		follow = true
		health_bar.show_bar()
		spider.start()


func _process(delta):
	if follow and player:
		var target = player.global_position
		var want_zoom = 1.0
		if is_instance_valid(spider) and spider.visible:
			#keep both in the shot, leaning towards the player
			target = player.global_position.lerp(spider.global_position, 0.35)
			var d = player.global_position.distance_to(spider.global_position)
			want_zoom = remap(clamp(d, 60.0, 240.0), 60.0, 240.0, zoom_close, zoom_far)
		if "velocity" in player:
			target += player.velocity * look_ahead
		camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-6.0 * delta))
		zoom_level = lerp(zoom_level, want_zoom, 1.0 - exp(-3.0 * delta))

	punch = move_toward(punch, 0.0, 1.5 * delta)
	camera.zoom = Vector2.ONE * (zoom_level + punch)

	if shake > 0.0:
		camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		shake = max(shake - shake_fade * delta, 0.0)
	else:
		camera.offset = Vector2.ZERO


func intro():
	if player:
		player.set_physics_process(false)
	await wait(0.5)

	#door slams behind you
	set_door(false)
	GameState.play_sound("door", 0.0, 0.7)
	shake_camera(4.0, 0.3)
	punch = 0.1
	await wait(0.6)

	#look at the circle and push in while the ground rumbles
	await move_camera(spider.global_position, 1.2, 1.25)
	shake_fade = 0.0
	shake = 1.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(self, "shake", 6.0, 1.2)
	tw.tween_property(self, "zoom_level", 1.5, 1.2).set_trans(Tween.TRANS_SINE)
	await wait(1.2)

	#spider bursts out
	GameState.play_sound("boss_roar", 3.0, 0.8)
	await spider.appear()
	shake_camera(9.0, 0.6)
	punch = 0.25
	health_bar.show_bar()
	await wait(0.9)

	#back to the player, fight starts
	if player:
		await move_camera(player.global_position, 0.8, 1.0)
		player.set_physics_process(true)
	follow = true
	spider.start()


func shake_camera(strength, time):
	shake = max(shake, strength)
	shake_fade = strength / time


func move_camera(target, time, zoom_to):
	var tw = create_tween().set_parallel(true)
	tw.tween_property(camera, "global_position", target, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "zoom_level", zoom_to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


func wait(time):
	return get_tree().create_timer(time, true, false, true).timeout


#exit door tiles: closed = atlas x 8-11, open = x 12-15 (rows 4-7)
func find_door():
	for layer in tilemap.get_layers_count():
		for c in tilemap.get_used_cells(layer):
			var a = tilemap.get_cell_atlas_coords(layer, c)
			if a.x >= 8 and a.x <= 15 and a.y >= 4 and a.y <= 7:
				door_cells.append([layer, c])


func door_position():
	if door_cells.is_empty():
		return camera.global_position
	var sum = Vector2.ZERO
	for d in door_cells:
		sum += tilemap.to_global(tilemap.map_to_local(d[1]))
	return sum / door_cells.size()


func set_door(open):
	for d in door_cells:
		var a = tilemap.get_cell_atlas_coords(d[0], d[1])
		var x = a.x
		if open and x < 12:
			x += 4
		elif not open and x >= 12:
			x -= 4
		tilemap.set_cell(d[0], d[1], tilemap.get_cell_source_id(d[0], d[1]), Vector2i(x, a.y))


#walking out the open door wins the game
func add_exit():
	if door_cells.is_empty():
		return
	var area = Area2D.new()
	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(40, 40)
	shape.shape = rect
	area.add_child(shape)
	add_child(area)
	area.global_position = door_position()
	area.body_entered.connect(func(body):
		if body is Player:
			GameState.finish_game())


func _on_spider_slammed():
	GameState.play_sound("boss_crash", 0.0, randf_range(0.9, 1.1))
	shake_camera(5.0, 0.35)
	punch = 0.08


func _on_spider_died():
	var where = spider.global_position
	follow = false
	if player:
		player.set_physics_process(false)

	#slow motion close-up on the spider
	GameState.play_sound("boss_die", 3.0, 0.8)
	GameState.fade_music_out(1.5)
	Engine.time_scale = 0.3
	shake_camera(6.0, 0.5)
	await move_camera(where, 0.25, 1.4)
	await wait(0.8)
	Engine.time_scale = 1.0
	health_bar.hide_bar()

	#show the exit opening
	await move_camera(door_position(), 0.9, 1.1)
	set_door(true)
	GameState.play_sound("door")
	add_exit()
	shake_camera(4.0, 0.4)
	punch = 0.1
	await wait(0.9)

	if player:
		await move_camera(player.global_position, 0.8, 1.0)
		player.set_physics_process(true)
	follow = true
