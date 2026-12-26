extends Node2D
# One of the Landlord's holes, about to blow open. The red circle fills, then it bursts.

const RADIUS := 46.0

var wait := 0.8
var count := 7
var time := 0.0
var marked := false

func _ready():
	add_to_group("shots")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _physics_process(delta: float):
	time += delta
	if not marked and time > 0.0:
		marked = true
		Juice.landing_mark(position, RADIUS, wait)
	if time < wait:
		return
	var room = Juice.get_room()
	if room != null and room.has_method("dig_hole"):
		room.dig_hole(position)
	Juice.burst(position, Vector2.UP, 16, Color.LIGHT_GRAY, 180.0, 1.0)
	Juice.play("slam", 1.6, -9.0)
	Juice.shake(0.2)
	Juice.fire_ring(position, count, 155.0, 0, randf() * TAU, 0.0, 4.0)
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.height <= 0.0:
		var away: Vector2 = player.global_position - position
		if away.length() < RADIUS:
			player.take_hit(1, away.normalized() * 450.0)
	queue_free()
