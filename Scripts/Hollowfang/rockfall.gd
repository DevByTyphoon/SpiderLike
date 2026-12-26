extends Node2D
# A chunk of the ceiling, shaken loose when he lands. The circle shows where it will hit.

const RADIUS := 44.0
const HIGH := 620.0

var wait := 0.0        # some fall a little later than others
var fall_time := 0.85
var time := 0.0
var marked := false
var spin := randf() * TAU
var lumps := []

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	z_index = 3
	for i in 7:
		lumps.append(Vector2.RIGHT.rotated(TAU * i / 7.0) * randf_range(17.0, 25.0))

func _physics_process(delta: float):
	time += delta
	if time < wait:
		return
	if not marked:
		marked = true
		Juice.landing_mark(position, RADIUS, fall_time)
	queue_redraw()
	if time < wait + fall_time:
		return
	Juice.burst(position, Vector2.UP, 16, Color("8a6e4a"), 180.0, 1.1)
	Juice.play("slam", 1.35, -7.0)
	Juice.shake(0.2)
	Juice.fire_ring(position, 6, 150.0, 1, randf() * TAU, 0.0, 4.0)
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.height <= 0.0:
		var away: Vector2 = player.global_position - position
		if away.length() < RADIUS:
			player.take_hit(1, away.normalized() * 500.0)
	queue_free()

func _draw():
	if not marked:
		return
	var part := clampf((time - wait) / fall_time, 0.0, 1.0)
	var high := HIGH * (1.0 - part * part)
	draw_set_transform(Vector2(0, -high), spin + part * 5.0)
	var edge := PackedVector2Array()
	var rock := PackedVector2Array()
	for lump: Vector2 in lumps:
		edge.append(lump * 1.18)
		rock.append(lump)
	draw_colored_polygon(edge, Color("140c08"))
	draw_colored_polygon(rock, Color("6e563c"))
	draw_circle(Vector2(-5, -6), 9.0, Color("947650"))
	draw_set_transform(Vector2.ZERO)
