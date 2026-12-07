extends Camera2D

@export var zoom_level = 0.75   #0.5, 0.75, 1.0, 1.5 keep the pixels sharp at 1280x720
@export var follow_speed = 6.0
@export var look_ahead = 0.25   #leans a bit where the player is running
@export var edge_margin = 0     #extra space allowed past the edge of the map
@export var background = Color("0e0d13")  #color of the empty space around the map
@export var vignette = 0.65   #how dark the screen edges get (0 = off, 1 = black)

var player = null


func _ready():
	zoom = Vector2.ONE * zoom_level
	position_smoothing_enabled = false
	RenderingServer.set_default_clear_color(background)
	add_vignette()
	set_limits()
	make_current()
	await get_tree().process_frame
	find_player()
	if player:
		global_position = player.global_position
		reset_smoothing()


#dark soft edges around the screen
func add_vignette():
	if vignette <= 0.0:
		return
	var grad = Gradient.new()
	grad.set_offset(0, 0.45)
	grad.set_color(0, Color(background, 0.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(background, vignette))
	var tex = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	tex.width = 320
	tex.height = 180

	var rect = TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var layer = CanvasLayer.new()
	layer.layer = 5
	layer.add_child(rect)
	add_child(layer)


func find_player():
	player = get_tree().get_first_node_in_group("player")


func _process(delta):
	if player == null or not is_instance_valid(player):
		find_player()
		return
	var target = player.global_position
	if "velocity" in player:
		target += player.velocity * look_ahead
	global_position = global_position.lerp(target, 1.0 - exp(-follow_speed * delta))


#keeps the camera inside the map so you never see the empty void around it
func set_limits():
	var area = Rect2()
	var first = true
	var level = owner if owner else get_tree().current_scene
	for map in find_maps(level):
		var used = map.get_used_rect()
		if used.size == Vector2i.ZERO:
			continue
		var cell = Vector2(map.tile_set.tile_size)
		var a = map.to_global(Vector2(used.position) * cell)
		var b = map.to_global(Vector2(used.end) * cell)
		var r = Rect2(a, Vector2.ZERO).expand(b)
		area = r if first else area.merge(r)
		first = false
	if first:
		return
	limit_left = int(area.position.x) - edge_margin
	limit_top = int(area.position.y) - edge_margin
	limit_right = int(area.end.x) + edge_margin
	limit_bottom = int(area.end.y) + edge_margin


func find_maps(node):
	var maps = []
	if node == null:
		return maps
	if node is TileMapLayer or node is TileMap:
		maps.append(node)
	for child in node.get_children():
		maps += find_maps(child)
	return maps
