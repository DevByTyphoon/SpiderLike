extends Node2D
# A second pair of eyes in the moss that isn't really there. It copies whatever she does
# from another side of you. Only the real one rustles the leaves.

var mother             # the real one
var turn := 0.0        # how far around you from her
var shown := 0.0
var struck := false
var player

func _ready():
	add_to_group("shots")
	material = Juice.bright
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _physics_process(delta: float):
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(mother) or mother.dead:
		queue_free()
		return
	var from: Vector2 = (mother.global_position - player.global_position).rotated(turn)
	if not struck:
		global_position = mother.keep_inside(player.global_position + from, 40.0)
		rotation = (player.global_position - global_position).angle()
	if mother.is_hidden():
		shown = move_toward(shown, 1.0, delta * 2.0)
	elif mother.mode == "air" and not struck:
		# She leaps, and it spits thorns at the same moment
		struck = true
		for i in 5:
			var way := Vector2.RIGHT.rotated(rotation + lerpf(-0.4, 0.4, i / 4.0))
			Juice.fire(global_position + way * 20.0, way * 270.0, 1, 0.0, 5.0)
		Juice.burst(global_position, Vector2.UP, 12, Color("8cd858"), 180.0, 0.7)
	elif not mother.mode in ["wind_pounce", "air"]:
		struck = true
	if struck:
		shown -= delta * 5.0
		if shown <= 0.0:
			queue_free()
			return
	queue_redraw()

func _draw():
	for i in mother.eye_spots.size() if is_instance_valid(mother) else 0:
		var big := 1.0 if i < 2 else 0.45
		var spot: Vector2 = mother.eye_spots[i] * 2.0
		Juice.dot(self, spot, 12.0 * big, Color(mother.eye_shine, 0.25 * shown))
		Juice.dot(self, spot, 4.0 * big, Color(mother.eye_shine.lightened(0.3), shown))
