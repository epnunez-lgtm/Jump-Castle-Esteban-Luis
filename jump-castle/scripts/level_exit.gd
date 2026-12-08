extends Node2D

#put this on a level's root node and connect an exit Area2D's body_entered to it


func _on_exit_body_entered(body: Node2D) -> void:
	if body is Player:
		GameState.level_finished()
