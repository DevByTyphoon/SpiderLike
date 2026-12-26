extends Node2D
# A shadow copy that Regius throws at you. It lands just as hard as he does.

var from := Vector2.ZERO
var to := Vector2.ZERO
var wait := 0.2         # hangs on him until he leaps
var leap_time := 0.35
var radius := 60.0
var look: Node2D
var time := 0.0

func _ready():
	add_to_group("shots")
	z_index = 2
	position = from
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if look != null:
		look.rotation = (to - from).angle()
		look.modulate = Color(0.75, 0.35, 1.3, 0.0)
		add_child(look)

func _physics_process(delta: float):
	time += delta
	var flown := clampf((time - wait) / leap_time, 0.0, 1.0)
	position = from.lerp(to, flown)
	if look != null:
		look.position = Vector2(0, -90.0 * sin(PI * flown))
		look.modulate.a = 0.7 if flown > 0.0 else 0.0
	if flown < 1.0:
		return
	Juice.land(position)
	Juice.fire_ring(position, 8, 170.0, 2, randf() * TAU, 0.0, 3.0)
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.height <= 0.0:
		var away: Vector2 = player.global_position - position
		if away.length() < radius:
			player.take_hit(1, away.normalized() * 500.0)
	queue_free()
