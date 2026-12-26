extends Node2D
# The eggs she's guarding. They shake more and more, then burst when she's at half health.

const PICTURE := "res://Assets/Sprites/Enemies/Lynx Boss/Lynx Egg Sac.png"
const SILK := Color("e8d8a8")

var time := 0.0
var hatched := false
var sprite: Sprite2D

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sprite = Sprite2D.new()
	sprite.scale = Vector2(4, 4)
	if ResourceLoader.exists(PICTURE):
		sprite.texture = load(PICTURE)
	add_child(sprite)

func _process(delta: float):
	time += delta
	if hatched:
		return
	# A slow heartbeat, with a little kick from inside now and then
	var kick := maxf(sin(time * 2.1) - 0.93, 0.0) * 12.0
	sprite.scale = Vector2(4.0 + 0.12 * sin(time * 3.0) + kick * 0.3, 4.0 - 0.12 * sin(time * 3.0))
	sprite.rotation = sin(time * 40.0) * 0.08 * kick
	queue_redraw()

func hatch():
	if hatched:
		return
	hatched = true
	queue_redraw()
	var tween := create_tween()
	for i in 7:
		tween.tween_property(sprite, "rotation", 0.2 if i % 2 == 0 else -0.2, 0.06)
	tween.tween_property(sprite, "scale", Vector2(5.4, 5.4), 0.12)
	tween.tween_callback(burst)

func burst():
	Juice.burst(global_position, Vector2.UP, 40, SILK, 180.0, 1.6)
	Juice.ring(global_position, 120.0, SILK)
	Juice.fire_ring(global_position, 30, 175.0, 1, 0.0, 0.0, 7.0, 40.0)
	Juice.play("slam", 1.5)
	Juice.shake(0.5)
	# What's left is flat, torn, and empty
	sprite.modulate = Color(0.45, 0.42, 0.4)
	sprite.rotation = 0.3
	sprite.scale = Vector2(4.4, 1.8)

func _draw():
	draw_set_transform(Vector2(6, 20), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	if hatched:
		return
	# Silk holding it up to the wall
	for x: float in [-70.0, -34.0, 30.0, 72.0]:
		draw_line(Vector2(x * 0.3, -14), Vector2(x, -74), Color(0.9, 0.9, 0.82, 0.55), 2.0)
