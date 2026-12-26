extends Node2D
# Venom glue on the floor. It slows you down until it dries up.

const MOST := 14

var life := 4.5
var radius := 34.0
var spots := []
var player

func _ready():
	add_to_group("puddles")
	add_to_group("shots")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in 6:
		spots.append([Vector2.RIGHT.rotated(randf() * TAU) * randf_range(8.0, radius * 0.7), randf_range(9.0, 16.0)])
	var others := get_tree().get_nodes_in_group("puddles")
	if others.size() > MOST:
		others[0].queue_free()

func _physics_process(delta: float):
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	modulate.a = clampf(life, 0.0, 1.0)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	if player.height <= 0.0 and player.global_position.distance_to(global_position) < radius + 8.0:
		player.puddle_until = Time.get_ticks_msec() + 100

func _draw():
	for spot in spots:
		Juice.dot(self, spot[0], spot[1] + 3.0, Color("4a5a2c"))
	for spot in spots:
		Juice.dot(self, spot[0], spot[1], Color("a8c060"))
	for spot in spots.slice(0, 3):
		Juice.dot(self, spot[0] + Vector2(-3, -3), spot[1] * 0.35, Color("e4f0b0"))
