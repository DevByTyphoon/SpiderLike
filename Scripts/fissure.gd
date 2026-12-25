extends Node2D
# Cracks Hollowfang leaves in the floor. They glow, then burn, then go cold.

const WARN := 0.45
const HOT := 3.2
const REACH := 250.0

var time := 0.0
var cracks := []
var player

func _ready():
	add_to_group("shots")
	material = Juice.bright
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var turn := randf() * TAU
	for i in 5:
		var way := turn + TAU * i / 5.0
		var points := PackedVector2Array([Vector2.RIGHT.rotated(way) * 30.0])
		for j in 5:
			way += randf_range(-0.35, 0.35)
			points.append(points[-1] + Vector2.RIGHT.rotated(way) * REACH / 5.5 * randf_range(0.8, 1.2))
		cracks.append(points)

func _physics_process(delta: float):
	time += delta
	if time > WARN + HOT + 0.6:
		queue_free()
		return
	queue_redraw()
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	if time < WARN or time > WARN + HOT or player.height > 0.0:
		return
	var spot := to_local(player.global_position)
	for points: PackedVector2Array in cracks:
		for i in points.size() - 1:
			var near := Geometry2D.get_closest_point_to_segment(spot, points[i], points[i + 1])
			if near.distance_to(spot) < 15.0:
				player.take_hit(1, (spot - near).normalized() * 260.0)
				return

func _draw():
	var hot := clampf((time - WARN) * 8.0, 0.0, 1.0)
	var fade := clampf((WARN + HOT + 0.6 - time) / 0.6, 0.0, 1.0)
	var pulse := 0.8 + 0.2 * sin(time * 16.0)
	for points: PackedVector2Array in cracks:
		draw_polyline(points, Color(1.0, 0.25, 0.1, fade * lerpf(0.25, 0.55, hot)), lerpf(4.0, 18.0 * pulse, hot))
		draw_polyline(points, Color(1.0, 0.8, 0.45, fade * lerpf(0.3, 1.0, hot)), lerpf(2.0, 5.0, hot))
