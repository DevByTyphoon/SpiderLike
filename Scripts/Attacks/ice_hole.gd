extends Node2D
# A hole somebody smashed in the ice. The water is freezing, so it slows you down.
# It freezes back over after a while.

var life := 7.0
var radius := 48.0
var edge := []
var player

func _ready():
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 14:
		edge.append(randf_range(0.82, 1.12))

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	if player.height <= 0.0 and player.global_position.distance_to(global_position) < radius * get_size():
		player.puddle_until = Time.get_ticks_msec() + 100

func get_size() -> float:
	# It closes up over the last two seconds
	return clampf(life / 2.0, 0.0, 1.0)

func shape(far: float, down := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in edge.size():
		var spot: Vector2 = Vector2.RIGHT.rotated(TAU * i / edge.size()) * far * edge[i] + Vector2(0, down)
		points.append((spot / 2.0).round() * 2.0)
	return points

func _draw():
	var far := radius * get_size()
	if far < 18.0:
		return
	draw_colored_polygon(shape(far + 6.0), Color("16293f"))
	draw_colored_polygon(shape(far + 3.0), Color("dcf6fc"))
	draw_colored_polygon(shape(far - 3.0), Color("6fa3bd"))
	draw_colored_polygon(shape(far - 7.0, 2.0), Color("0c2036"))
	draw_colored_polygon(shape(far * 0.55, 5.0), Color("081626"))
