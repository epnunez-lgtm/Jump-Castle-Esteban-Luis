extends CharacterBody2D

var speed = 40.0
var acceleration = 0.1
var deceleration = 0.1


var max_stamina = 100.0
var stamina = 100.0
var unlimited_stamina = false

@onready var animated_sprite = $AnimatedSprite2D
func _ready() -> void:
	add_to_group("player")

func _physics_process(_delta):
	get_input()
	update_animation()


func get_input():
	#sprint
	var current_speed = speed
	if Input.is_action_pressed("Sprint") and stamina > 0:
		current_speed = speed * 1.75
		if unlimited_stamina == false:
			stamina -= 0.5
	else:
		stamina += 0.25
	stamina = clamp(stamina, 0, max_stamina)

	# lr
	if Input.is_action_pressed("D"):
		velocity.x = lerp(velocity.x, current_speed, acceleration)
		animated_sprite.flip_h = false
	elif Input.is_action_pressed("A"):
		velocity.x = lerp(velocity.x, -current_speed, acceleration)
		animated_sprite.flip_h = true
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
	else:
		animated_sprite.stop()
		animated_sprite.frame = 0


#orb call this
func start_unlimited_stamina():
	unlimited_stamina = true
	stamina = max_stamina
	$StaminaTimer.start()


#10s up
func _on_stamina_timer_timeout():
	unlimited_stamina = false
