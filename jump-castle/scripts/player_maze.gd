class_name Player
extends CharacterBody2D

var speed = 80.0
var acceleration = 0.1
var deceleration = 0.1
var exhausted = false
var max_health = 5
var health = 5
var invincible = false
@onready var hearts = $CanvasLayer/Hearts.get_children() if has_node("CanvasLayer/Hearts") else []


var max_stamina = 100.0
var stamina = 100.0
var unlimited_stamina = false
@onready var stamina_bar = get_node_or_null("CanvasLayer/StaminaBar")

#maze player (seen from above) turns to face where it walks,
#hub player (seen from the side) just flips left/right
@export var rotate_to_move = true

@onready var animated_sprite = $AnimatedSprite2D
func _ready() -> void:
	add_to_group("player")
	update_hearts()

func _physics_process(_delta):
	get_input()
	update_animation()
	if stamina_bar == null:
		return
	stamina_bar.value = stamina

	if unlimited_stamina:
		stamina_bar.self_modulate = Color.YELLOW
	else:
		stamina_bar.self_modulate = Color("2b9dff")


func get_input():
	#sprint
	var current_speed = speed
	if stamina <= 0:
		exhausted = true
	elif stamina >= max_stamina:
		exhausted = false
	if Input.is_action_pressed("Sprint") and not exhausted:
		current_speed = speed * 1.75
		if unlimited_stamina == false:
			stamina -= 0.4
	else:
		stamina += 0.15
	stamina = clamp(stamina, 0, max_stamina)

	# lr
	if Input.is_action_pressed("D"):
		velocity.x = lerp(velocity.x, current_speed, acceleration)
	elif Input.is_action_pressed("A"):
		velocity.x = lerp(velocity.x, -current_speed, acceleration)
	else:
		velocity.x = lerp(velocity.x, 0.0, deceleration)

	# ud
	if Input.is_action_pressed("S"):
		velocity.y = lerp(velocity.y, current_speed, acceleration)
	elif Input.is_action_pressed("W"):
		velocity.y = lerp(velocity.y, -current_speed, acceleration)
	else:
		velocity.y = lerp(velocity.y, 0.0, deceleration)

	move_and_slide()


func update_animation():
	if velocity.length() > 10:
		animated_sprite.play("walk")
		if rotate_to_move:
			animated_sprite.rotation = lerp_angle(animated_sprite.rotation, velocity.angle() + PI/2 ,0.2)
		else:
			animated_sprite.rotation = 0.0
			if abs(velocity.x) > 5:
				animated_sprite.flip_h = velocity.x < 0
	else:
		animated_sprite.stop()
		animated_sprite.frame = 0

@onready var stamina_particles = $StaminaParticles

#orb call this
func start_unlimited_stamina():
	unlimited_stamina = true
	stamina = max_stamina
	$StaminaTimer.start()
	stamina_particles.emitting = true

#10s up
func _on_stamina_timer_timeout():
	unlimited_stamina = false
	stamina_particles.emitting = false
	animated_sprite.modulate - Color(1.4,4.1,0.8)


func take_damage(amount = 1):
	if invincible:
		return
	health-= amount
	update_hearts()
	
	if health <= 0:
		get_tree().reload_current_scene.call_deferred()
		return
		
	invincible = true
	animated_sprite.modulate.a=0.5
	await get_tree().create_timer(1.0).timeout
	invincible = false
	animated_sprite.modulate.a = 1.0
	
func update_hearts():
	for i in hearts.size():
		hearts[i].visible = i < health
