extends Area2D

var time = 0.0
var taken = false

@onready var sprite = $Sprite2D


func _ready():
	body_entered.connect(_on_body_entered)


func _process(delta):
	time += delta
	sprite.position.y = sin(time * 3.0) * 2.0
	sprite.rotation = sin(time * 2.0) * 0.15


func _on_body_entered(body):
	if taken or not body is Player:
		return
	taken = true
	$Sparkle.emitting = false
	var tw = create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", sprite.scale * 2.0, 0.4)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.4)
	GameState.key_found()
