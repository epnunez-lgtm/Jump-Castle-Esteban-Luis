extends CanvasLayer

@export var boss_name = "BIOMECH SPIDER"

@onready var root = $Root
@onready var fill = $Root/Fill
@onready var chip = $Root/Chip

var full_width = 0.0
var home = Vector2.ZERO
var chip_tween = null


func _ready():
	$Root/Name.text = boss_name
	full_width = fill.size.x
	home = root.position
	root.visible = false


#fades in and fills up
func show_bar():
	root.visible = true
	root.modulate.a = 0.0
	fill.size.x = 0.0
	chip.size.x = 0.0
	var tw = create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.3)
	tw.tween_property(fill, "size:x", full_width, 0.8).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(chip, "size:x", full_width, 0.8).set_trans(Tween.TRANS_SINE)


func set_health(hp, max_hp):
	var ratio = clamp(float(hp) / float(max_hp), 0.0, 1.0)
	fill.size.x = full_width * ratio

	#flash + little jolt
	fill.color = Color.WHITE
	create_tween().tween_property(fill, "color", Color("c0302a"), 0.15)
	root.position = home + Vector2(randf_range(-2, 2), randf_range(-1, 1))
	create_tween().tween_property(root, "position", home, 0.1)

	#the pale part catches up a moment later
	if chip_tween:
		chip_tween.kill()
	chip_tween = create_tween()
	chip_tween.tween_interval(0.35)
	chip_tween.tween_property(chip, "size:x", fill.size.x, 0.4).set_trans(Tween.TRANS_SINE)


func hide_bar():
	var tw = create_tween()
	tw.tween_property(root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): root.visible = false)
