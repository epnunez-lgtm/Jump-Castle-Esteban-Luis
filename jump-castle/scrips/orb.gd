extends Area2D

var time = 0.0

func _process(delta):
	time += delta
	$Sprite2D.position.y = sin(time * 2) * 4

func _on_body_entered(body):
	if body.name == "PlayerMaze":
		body.start_unlimited_stamina()
		queue_free()   
