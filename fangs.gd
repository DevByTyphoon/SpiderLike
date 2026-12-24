extends Node2D

@export var length := 34.0
@export var gap := 14.0
@export var color := Color.WHITE

var open_amount := 0.0
var is_open := false
var tween: Tween

func _ready():
	hide()

func _process(_delta):
	queue_redraw()
	
func open_wide(charge: float):
	if tween:
		tween.kill()
	scale = Vector2.ONE * lerpf(1.0, 1.7, charge)
	modulate.a = 1.0
	open_amount = 1.0
	is_open = true
	show()

func snap_shut():
	if tween:
		tween.kill()
	is_open = false
	open_amount = 1.0
	modulate.a = 1.0
	tween = create_tween().set_ignore_time_scale(true)
	tween.tween_property(self, "open_amount", 0.0, 0.05).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.tween_callback(hide)


func _draw():
	for side: float in [-1.0, 1.0]:
		draw_set_transform(Vector2(0, side * gap), side * open_amount * 0.9)
		var fang := PackedVector2Array([
			Vector2(0, -side * 5),
			Vector2(length * 0.5, 0),
			Vector2(length, -side * gap),
			Vector2(length * 0.6, side * 5),
			Vector2(0, side * 5),
		])
		draw_colored_polygon(fang, color)
