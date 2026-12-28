extends Node2D
# Small touches that make a spider feel alive: a swaying abdomen,
# breathing, blinking, and eyes that shine in the dark.

var look: Node2D
var abdomen: Node2D
var head: Node2D
var eyes := []
var shine := Color.WHITE
var breathes := true
var anger := 0.0
var head_turn := 0.0   # acting.gd uses these two
var tail := 0.0
var swell := 1.0

var sway := 0.0
var sway_speed := 0.0
var drag := 0.0
var rest_x := 0.0     # where you put the abdomen in the scene
var last_angle := 0.0
var last_spot := Vector2.ZERO
var time := randf() * 10.0
var blink_wait := randf_range(1.0, 4.0)

func setup(new_look: Node2D, eye_spots: Array, eye_shine: Color, breathing: bool):
	look = new_look
	abdomen = look.get_node("Abdomen")
	rest_x = abdomen.position.x
	head = look.get_node("Head")
	eyes = eye_spots
	shine = eye_shine
	breathes = breathing
	material = Juice.bright
	last_angle = get_parent().global_rotation
	last_spot = get_parent().global_position

func _physics_process(delta: float):
	if delta <= 0.0 or look == null:
		return
	time += delta
	blink_wait -= delta
	if blink_wait < -0.1:
		blink_wait = randf_range(1.5, 5.0)

	var body: Node2D = get_parent()
	var turn := angle_difference(last_angle, body.global_rotation) / delta
	var move := (body.global_position - last_spot) / delta
	var local := move.rotated(-body.global_rotation)
	last_angle = body.global_rotation
	last_spot = body.global_position

	# The abdomen is on a spring, so it swings wide on turns and settles after
	var target := clampf(-turn * 0.045 - local.y * 0.0006, -0.6, 0.6)
	sway_speed += ((target - sway) * 260.0 - sway_speed * 16.0) * delta
	sway += sway_speed * delta
	abdomen.rotation = sway + tail
	head.rotation = -sway * 0.2 + head_turn

	# It also gets left behind a little when the body speeds up
	drag = lerpf(drag, clampf(-local.x * 0.004, -1.8, 1.8), 1.0 - exp(-14.0 * delta))
	abdomen.position.x = rest_x + drag
	if breathes:
		abdomen.scale = Vector2.ONE * (1.0 + sin(time * 3.5) * 0.035) * maxf(swell, 0.3)
	queue_redraw()

func _draw():
	if look == null or blink_wait < 0.0:
		return
	var fade := look.modulate.a
	for eye in eyes:
		var spot: Vector2 = look.transform * (head.transform * (eye as Vector2))
		Juice.dot(self, spot, 5.0 + 8.0 * anger, Color(shine, (0.16 + 0.3 * anger) * fade))
		var dot := Vector2(2, 2) * (1.0 + anger)
		draw_rect(Rect2(spot - dot / 2.0, dot), Color(shine.lightened(0.45), fade))
