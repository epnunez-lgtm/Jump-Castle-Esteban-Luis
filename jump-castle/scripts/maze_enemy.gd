extends CharacterBody2D

#roam: wanders through the maze corridors, picking a new spot each time
#patrol: walks back and forth between its start and start + patrol_offset
#chase: waits until it sees you, then chases you
@export_enum("roam", "patrol", "chase") var mode = "roam"
@export var patrol_offset = Vector2(96, 0)
@export var walk_speed = 24.0
@export var chase_speed = 34.0
@export var run_speed = 48.0
@export var sight_range = 110.0
@export var attack_range = 24.0
@export var run_away_time = 1.4
@export var damage = 1
@export var knockback = 140.0
@export var roam_min = 8    #how far (in tiles) it picks its next spot
@export var roam_max = 30

enum {PATROL, SLEEP, CHASE, ATTACK, RUN, RETURN, ROAM}

#one map of the maze shared by every enemy in the level
static var grids = {}

var state = PATROL
var home = Vector2.ZERO
var target = Vector2.ZERO
var going_out = true
var facing = "down"
var timer = 0.0
var lost_sight = 0.0
var hit_done = false
var player = null
var path = []
var stuck_time = 0.0
var last_pos = Vector2.ZERO

@onready var sprite = $AnimatedSprite2D


func _ready():
	home = global_position
	target = home + patrol_offset
	last_pos = global_position
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	if mode == "chase":
		sprite.modulate = Color(1.0, 0.65, 0.6)
		state = SLEEP
		sprite.play("walk_down")
		sprite.pause()
	else:
		state = ROAM if mode == "roam" else PATROL


func idle_state():
	if mode == "roam":
		return ROAM
	if mode == "patrol":
		return PATROL
	return CHASE


func _physics_process(delta):
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	timer += delta
	velocity = Vector2.ZERO
	var to_player = player.global_position - global_position if player else Vector2(9999, 0)

	if state == ROAM:
		if can_see(to_player) and to_player.length() < attack_range * 1.5:
			start_attack(to_player)
		else:
			if path.is_empty():
				path = random_route()
			follow_path(walk_speed, delta)

	elif state == PATROL:
		if can_see(to_player) and to_player.length() < attack_range * 1.5:
			start_attack(to_player)
		else:
			var to = target - global_position
			if to.length() < 3.0:
				going_out = not going_out
				target = home + (patrol_offset if going_out else Vector2.ZERO)
			walk(to, walk_speed)

	elif state == SLEEP:
		if can_see(to_player):
			state = CHASE
			lost_sight = 0.0

	elif state == CHASE:
		if to_player.length() <= attack_range:
			start_attack(to_player)
		else:
			walk(to_player, chase_speed)
			#gives up if you stay out of sight for a while
			if can_see(to_player):
				lost_sight = 0.0
			else:
				lost_sight += delta
				if lost_sight > 2.5:
					state = RETURN
					path = route_to(home)

	elif state == RUN:
		#runs away after hitting you
		walk(-to_player, run_speed)
		if timer > run_away_time:
			state = idle_state()
			lost_sight = 0.0
			path = []
			target = home + (patrol_offset if going_out else Vector2.ZERO)

	elif state == RETURN:
		if global_position.distance_to(home) < 4.0 or (path.is_empty() and global_position.distance_to(home) < 12.0):
			state = SLEEP
			sprite.play("walk_down")
			sprite.pause()
		else:
			if path.is_empty():
				path = route_to(home)
				if path.is_empty():
					walk(home - global_position, walk_speed)
			follow_path(walk_speed, delta)
			if can_see(to_player):
				state = CHASE

	move_and_slide()


func walk(dir, speed):
	if dir.length() < 0.5:
		return
	velocity = dir.normalized() * speed
	facing = dir_name(dir)
	sprite.play("walk_" + facing)


#walks to the next corridor spot, picks a new route if it gets stuck
func follow_path(speed, delta):
	if path.is_empty():
		return
	var to = path[0] - global_position
	if to.length() < 3.0:
		path.pop_front()
		return
	walk(to, speed)
	stuck_time += delta
	if stuck_time > 1.0:
		if global_position.distance_to(last_pos) < 4.0:
			path = []
		stuck_time = 0.0
		last_pos = global_position


func start_attack(to_player):
	state = ATTACK
	hit_done = false
	facing = dir_name(to_player)
	sprite.play("attack_" + facing)


#3rd frame of the attack is the hit
func _on_frame_changed():
	if state == ATTACK and sprite.frame == 2 and not hit_done and player:
		hit_done = true
		if global_position.distance_to(player.global_position) <= attack_range * 1.5:
			hit_player()


func hit_player():
	#knock the player back
	var push = (player.global_position - global_position).normalized() * knockback
	player.velocity += push
	GameState.play_sound("bite", 0.0, randf_range(0.9, 1.1))
	if player.has_method("take_damage"):
		player.take_damage(damage)   #the player shows its own hurt blink
	elif player.has_node("AnimatedSprite2D"):
		var s = player.get_node("AnimatedSprite2D")
		s.modulate = Color(1, 0.3, 0.3)
		create_tween().tween_property(s, "modulate", Color.WHITE, 0.3)


func _on_animation_finished():
	if state == ATTACK:
		state = RUN
		timer = 0.0


#can it see the player (close enough and no wall in between)
func can_see(to_player):
	if player == null or to_player.length() > sight_range:
		return false
	var query = PhysicsRayQueryParameters2D.create(global_position, player.global_position)
	query.exclude = [get_rid(), player.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func dir_name(v):
	if abs(v.x) > abs(v.y):
		return "right" if v.x > 0 else "left"
	return "down" if v.y > 0 else "up"


# ---------- maze map + routes ----------

#builds (once per level) which tiles are open floor, from the wall collision in the tilemaps
func grid():
	var level = owner if owner else get_tree().current_scene
	var key = level.get_instance_id()
	if grids.has(key):
		return grids[key]
	var maps = find_maps(level)
	var ref = null
	var most = -1
	for m in maps:
		var n = m.get_used_cells().size() if m is TileMapLayer else m.get_used_cells(0).size()
		if n > most:
			most = n
			ref = m
	var open = {}
	var solid = {}
	for m in maps:
		var layers = [0] if m is TileMapLayer else range(m.get_layers_count())
		var has_physics = m.tile_set and m.tile_set.get_physics_layers_count() > 0
		for l in layers:
			var cells = m.get_used_cells() if m is TileMapLayer else m.get_used_cells(l)
			for c in cells:
				var data = m.get_cell_tile_data(c) if m is TileMapLayer else m.get_cell_tile_data(l, c)
				var rc = ref.local_to_map(ref.to_local(m.to_global(m.map_to_local(c))))
				if has_physics and data and data.get_collision_polygons_count(0) > 0:
					solid[rc] = true
				else:
					open[rc] = true
	for c in solid:
		open.erase(c)
	#only use tiles with open floor on 3+ sides, so routes stay off the wall edges
	var roomy = {}
	for c in open:
		var n = 0
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if open.has(c + d):
				n += 1
		if n >= 3:
			roomy[c] = true
	#routes can go through every open tile (corners too), destinations are picked from roomy ones
	var g = {"ref": ref, "open": open, "nice": roomy if roomy.size() > 20 else open}
	grids[key] = g
	tree_exiting.connect(func(): grids.erase(key))
	return g


func find_maps(node):
	var maps = []
	if node == null:
		return maps
	if node is TileMapLayer or node is TileMap:
		maps.append(node)
	for child in node.get_children():
		maps += find_maps(child)
	return maps


func cell_of(g, pos):
	var c = g.ref.local_to_map(g.ref.to_local(pos))
	if g.open.has(c):
		return c
	for r in range(1, 4):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if g.open.has(c + Vector2i(dx, dy)):
					return c + Vector2i(dx, dy)
	return c


#flood out from where the enemy is; returns distances and how each tile was reached
func flood(g, from):
	var dist = {from: 0}
	var came = {}
	var queue = [from]
	var i = 0
	while i < queue.size() and queue.size() < 6000:
		var c = queue[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n = c + d
			if g.open.has(n) and not dist.has(n):
				dist[n] = dist[c] + 1
				came[n] = c
				queue.append(n)
	return [dist, came]


func build_path(g, came, from, to):
	var cells = []
	var c = to
	while c != from and came.has(c):
		cells.push_front(c)
		c = came[c]
	var points = []
	for cell in cells:
		points.append(g.ref.to_global(g.ref.map_to_local(cell)))
	return points


#a route to some random spot further along the maze
func random_route():
	var g = grid()
	var from = cell_of(g, global_position)
	var f = flood(g, from)
	var picks = []
	for c in f[0]:
		if f[0][c] >= roam_min and f[0][c] <= roam_max and g.nice.has(c):
			picks.append(c)
	if picks.is_empty():
		for c in f[0]:
			if f[0][c] > 2:
				picks.append(c)
	if picks.is_empty():
		return []
	return build_path(g, f[1], from, picks.pick_random())


func route_to(pos):
	var g = grid()
	var from = cell_of(g, global_position)
	var f = flood(g, from)
	return build_path(g, f[1], from, cell_of(g, pos))
