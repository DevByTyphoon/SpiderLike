extends Node2D
# Thorns that burst out of the floor where you were standing, and stay there for a while.

const RADIUS := 36.0
const WARNING := 0.7
const STAYS := 3.2

var time := 0.0
var up := false
var spikes := []
var player

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Juice.landing_mark(position, RADIUS, WARNING)
	for i in 9:
		var way := Vector2.RIGHT.rotated(TAU * i / 9.0 + randf_range(-0.2, 0.2))
		spikes.append([way * randf_range(4.0, 24.0), randf_range(26.0, 44.0), randf_range(-0.35, 0.35)])
	spikes.sort_custom(func(a, b): return a[0].y < b[0].y)

func _physics_process(delta: float):
	time += delta
	if time < WARNING:
		return
	if not up:
		up = true
		Juice.burst(position, Vector2.UP, 12, Color("8cd858"), 180.0, 0.8)
		Juice.play("slam", 1.9, -10.0)
		Juice.shake(0.12)
	if time > WARNING + STAYS:
		queue_free()
		return
	queue_redraw()
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	# They stop hurting as soon as they start to sink
	if time < WARNING + STAYS - 0.4 and player.height <= 0.0:
		var away: Vector2 = player.global_position - global_position
		if away.length() < RADIUS:
			player.take_hit(1, away.normalized() * 520.0)

func _draw():
	if not up:
		return
	var tall := minf((time - WARNING) / 0.1, 1.0) * clampf((WARNING + STAYS - time) / 0.4, 0.0, 1.0)
	for spike: Array in spikes:
		var foot: Vector2 = spike[0]
		var tip: Vector2 = foot + Vector2.UP.rotated(spike[2]) * spike[1] * tall
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-9, 2), tip + Vector2(0, -5), foot + Vector2(9, 2)]), Color("121f14"))
		if tall > 0.3:
			draw_colored_polygon(PackedVector2Array([foot + Vector2(-6, 0), tip, foot + Vector2(6, 0)]), Color("469a34"))
			draw_colored_polygon(PackedVector2Array([foot + Vector2(1, 0), tip, foot + Vector2(6, 0)]), Color("c8c832"))
