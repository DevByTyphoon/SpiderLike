extends Node2D
# The bite: two bright slashes that hang open, then slam together like jaws.

@export var length := 46.0
@export var tint := Color("ffb060")

const BLOOD := Color("ff3040")

var open_amount := 0.0
var is_open := false
var blood := 0.0
var tween: Tween

func _ready():
	material = Juice.bright
	hide()

func _process(_delta):
	if visible:
		queue_redraw()

func open_wide(charge: float):
	if tween:
		tween.kill()
	scale = Vector2.ONE * lerpf(1.0, 1.7, charge)
	modulate.a = 0.85
	open_amount = 1.0
	blood = 0.0
	is_open = true
	show()

func snap_shut():
	if tween:
		tween.kill()
	is_open = false
	open_amount = 1.0
	modulate.a = 1.0
	tween = create_tween().set_ignore_time_scale(true)
	tween.tween_property(self, "open_amount", 0.0, 0.07).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 0.0, 0.16)
	tween.tween_callback(hide)

func _draw():
	var edge := tint.lerp(BLOOD, blood)
	for side: float in [-1.0, 1.0]:
		# Faded copies behind each jaw make it look like it's moving fast
		if not is_open:
			draw_colored_polygon(slash(side, 16.0, 1.0, 5.0), Color(edge, 0.18))
			draw_colored_polygon(slash(side, 8.0, 1.0, 5.0), Color(edge, 0.35))
		draw_colored_polygon(slash(side, 0.0, 1.0, 6.5), edge)
		draw_colored_polygon(slash(side, 0.0, 0.92, 3.4), Color.WHITE)

# A curved blade shape: thick near the middle, sharp at both ends
func slash(side: float, back: float, long: float, thick: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var apart := 30.0 * open_amount + back + 2.0
	var bulge := 14.0 * open_amount + 4.0
	for i in 15:
		var t := i / 14.0
		var y := side * (apart * (1.0 - t * 0.55) + bulge * pow(sin(PI * t), 0.8))
		var half := thick * pow(sin(PI * minf(t * 0.8 + 0.12, 1.0)), 1.2) * (1.0 - t * 0.35) + 0.2
		top.append(Vector2(length * long * t, y - half))
		bottom.append(Vector2(length * long * t, y + half))
	bottom.reverse()
	top.append_array(bottom)
	return top
