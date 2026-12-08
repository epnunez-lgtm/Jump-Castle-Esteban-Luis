extends Node2D

@onready var player = $Player_Hub


func _ready():
	#come back out of the gate you went into
	var from = GameState.came_from
	if from != "":
		for gate in $Gates.get_children():
			if gate.wing == from:
				player.global_position = gate.spawn_point()
		GameState.came_from = ""

	if GameState.new_gate:
		GameState.new_gate = false
		GameState.play_sound("gate_open")
		GameState.show_message("A NEW GATE HAS OPENED")
	elif GameState.finished.is_empty():
		GameState.show_message("FIND THE OPEN GATE")
