extends Node2D

@export var wing = "top"                 #which levels this gate leads to (see game_state.gd)
@export var spawn_offset = Vector2(0, 18)  #where you come back out, from the bottom of the arch
@export var trigger_rect = Rect2()         #optional bigger "enter" zone (leave empty to use the arch)

@onready var bars = $Bars
@onready var blocker = $Blocker/CollisionShape2D
@onready var sparkle = $Sparkle


func _ready():
	$Trigger.body_entered.connect(_on_trigger)
	if trigger_rect.has_area():
		var shape = $Trigger/CollisionShape2D
		var rect = RectangleShape2D.new()
		rect.size = trigger_rect.size
		shape.shape = rect
		shape.position = trigger_rect.get_center()
	refresh()


func refresh():
	var open = GameState.is_open(wing)
	bars.visible = not open
	blocker.set_deferred("disabled", open)
	sparkle.emitting = open


func spawn_point():
	return to_global(spawn_offset)


func _on_trigger(body):
	if not body is Player:
		return
	if GameState.is_open(wing):
		GameState.enter_wing(wing)
	elif GameState.finished.has(wing):
		GameState.show_message("YOU ALREADY CLEARED THIS GATE")
	elif GameState.wings[wing].is_empty():
		GameState.show_message("THIS GATE IS SEALED")
	else:
		GameState.play_sound("locked")
		GameState.show_message("LOCKED - FIND THE KEY")
