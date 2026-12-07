extends CharacterBody2D

signal died
signal slammed
signal health_changed(hp, max_hp)

@export var max_health = 20
@export var walk_speed = 28.0
@export var charge_speed = 220.0
@export var strike_range = 36.0
@export var windup_time = 0.7
@export var stun_time = 1.2
@export var crash_damage = 4   #how much it hurts itself hitting a wall
@export var start_active = false

enum {IDLE, STALK, STRIKE, WINDUP, CHARGE, STUNNED}

var state = IDLE
var health = 0
var facing = "down"
var charge_dir = Vector2.DOWN
var state_time = 0.0
var stalk_for = 2.0
var hit_this_charge = false
var arena = Rect2()
var player = null
var ignoring_player = false

@onready var sprite = $AnimatedSprite2D


func _ready():
	health = max_health
	sprite.animation_finished.connect(_on_animation_finished)
	sprite.frame_changed.connect(_on_frame_changed)
	sprite.play("walk_down")
	sprite.pause()
	if start_active:
		start()


func start():
	set_state(STALK)


#grows out of the circle
func appear():
	visible = true
	var full = sprite.scale
	sprite.scale = Vector2.ZERO
	sprite.modulate = Color(3, 0.5, 0.5, 0)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", full, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.8)
	await tw.finished


func set_state(new_state):
	state = new_state
	state_time = 0.0
	sprite.speed_scale = 1.0
	sprite.offset = Vector2.ZERO
	sprite.modulate = Color.WHITE

	if state == STALK:
		stalk_for = randf_range(1.5, 2.5)
	elif state == STRIKE:
		sprite.play("attack_" + facing)
	elif state == WINDUP:
		if to_player() != Vector2.ZERO:
			charge_dir = to_player().normalized()
		facing = dir_name(charge_dir)
		sprite.play("attack_" + facing)
		sprite.pause()
		sprite.frame = 1
	elif state == CHARGE:
		hit_this_charge = false
		sprite.play("walk_" + facing)
		sprite.speed_scale = 3.0
	elif state == STUNNED:
		sprite.play("walk_" + facing)
		sprite.pause()


func _physics_process(delta):
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		ignoring_player = false
	#runs through the player instead of getting stuck on them
	if player and not ignoring_player:
		add_collision_exception_with(player)
		ignoring_player = true
	state_time += delta
	velocity = Vector2.ZERO

	if state == STALK:
		var to = to_player()
		facing = dir_name(to)
		if to.length() <= strike_range:
			set_state(STRIKE)
		elif state_time >= stalk_for:
			set_state(WINDUP)
		else:
			velocity = to.normalized() * walk_speed
			sprite.play("walk_" + facing)

	elif state == WINDUP:
		#shakes and glows red before it charges
		var k = state_time / windup_time
		sprite.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * k
		sprite.modulate = Color.WHITE.lerp(Color(2.2, 0.6, 0.5), k)
		if state_time >= windup_time:
			set_state(CHARGE)

	elif state == CHARGE:
		velocity = charge_dir * charge_speed
		if not hit_this_charge and player and global_position.distance_to(player.global_position) < 26:
			hit_this_charge = true
			hurt_player(2)
		if hit_wall():
			crash()
		elif state_time > 1.6:
			set_state(STUNNED)

	elif state == STUNNED:
		if state_time < 0.3:
			sprite.offset.x = sin(state_time * 60.0)
		else:
			sprite.offset = Vector2.ZERO
		if state_time >= stun_time:
			set_state(STALK)

	move_and_slide()
	if state != CHARGE and arena.has_area():
		global_position = global_position.clamp(arena.position, arena.end)

	if state == CHARGE:
		for i in get_slide_collision_count():
			if get_slide_collision(i).get_collider() != player:
				crash()
				break


#slams into the wall, gets stunned and hurts itself
func crash():
	set_state(STUNNED)
	slammed.emit()
	take_damage(crash_damage)


func hit_wall():
	if arena.has_area() and not arena.has_point(global_position):
		global_position = global_position.clamp(arena.position, arena.end)
		return true
	return false


func to_player():
	if player:
		return player.global_position - global_position
	return Vector2.ZERO


func dir_name(v):
	if abs(v.x) > abs(v.y):
		return "right" if v.x > 0 else "left"
	return "down" if v.y > 0 else "up"


func hurt_player(amount):
	if player and player.has_method("take_damage"):
		player.take_damage(amount)


#3rd frame of the attack is the tail hit
func _on_frame_changed():
	if state == STRIKE and sprite.frame == 2 and player:
		if global_position.distance_to(player.global_position) <= strike_range + 10:
			hurt_player(1)


func _on_animation_finished():
	if state == STRIKE:
		set_state(STALK)


func take_damage(amount):
	if state == IDLE:
		return
	health = max(health - amount, 0)
	health_changed.emit(health, max_health)
	sprite.modulate = Color(1, 0.4, 0.4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if health <= 0:
		died.emit()
		queue_free()
