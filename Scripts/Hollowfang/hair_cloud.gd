extends Node2D
# Itchy hairs hanging in the air. Real birdeaters kick these at anything behind them.
# You can run through, but don't stay in it.

const RADIUS := 92.0
const HURTS_AFTER := 0.4

var life := 4.0
var drift := Vector2.ZERO   # Hollowfang's last clouds wander toward you
var time := 0.0
var inside := 0.0
var hairs := []
var player

func _ready():
	add_to_group("shots")
	add_to_group("clouds")
	material = Juice.bright
	z_index = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 34:
		var spot := Vector2.RIGHT.rotated(randf() * TAU) * RADIUS * sqrt(randf())
		hairs.append([spot, randf() * TAU, randf_range(-2.0, 2.0)])

func _physics_process(delta: float):
	time += delta
	life -= delta
	position += drift * delta
	if life <= 0.0:
		queue_free()
		return
	modulate.a = clampf(life * 1.5, 0.0, 1.0)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	if player.height <= 0.0 and player.global_position.distance_to(global_position) < RADIUS and time > 0.25:
		inside += delta
		if inside >= HURTS_AFTER:
			inside = 0.0
			player.take_hit(1, (player.global_position - global_position).normalized() * 200.0)
	else:
		inside = maxf(inside - delta, 0.0)
	queue_redraw()

func _draw():
	# It puffs out from the middle, then drifts
	var grown := 1.0 - pow(1.0 - minf(time / 0.35, 1.0), 3.0)
	Juice.dot(self, Vector2.ZERO, RADIUS * grown, Color(0.75, 0.42, 0.25, 0.16 + 0.2 * inside / HURTS_AFTER))
	draw_arc(Vector2.ZERO, RADIUS * grown, 0.0, TAU, 32, Color(1.0, 0.55, 0.3, 0.45), 2.0)
	for hair in hairs:
		var spot: Vector2 = hair[0] * grown + Vector2(sin(time * 1.7 + hair[1]), cos(time * 1.3 + hair[1])) * 7.0
		var way := Vector2.RIGHT.rotated(hair[1] + time * hair[2]) * 6.0
		draw_line(spot - way, spot + way, Color("e8a878"), 2.0)
