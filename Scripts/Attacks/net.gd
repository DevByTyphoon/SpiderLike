extends Node2D
# The ogre spider's net. It drops from the ceiling, lands, and lies there for a bit.
# If you're stuck in it, it stays until you chew your way out.

var radius := 66.0
var fall_time := 0.28
var falling := 0.28
var life := 1.6
var landed := false
var stuck = null         # the player, if they're in it
var bites := 0
var shake := 0.0
var on_land: Callable    # what to do when it hits the ground

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	material = Juice.bright
	z_index = 3
	falling = fall_time

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	queue_redraw()
	if not landed:
		falling -= delta
		if falling <= 0.0:
			landed = true
			Juice.burst(global_position, Vector2.UP, 12, Color("e8e0d0"), 180.0, 0.7)
			Juice.play("swing", 0.6)
			Juice.shake(0.25)
			if on_land.is_valid():
				on_land.call()
			var player = get_tree().get_first_node_in_group("player")
			if player != null and player.net_left > 0 and player.global_position.distance_to(global_position) < radius:
				stuck = player
				bites = player.net_left
		return
	shake = move_toward(shake, 0.0, delta * 5.0)
	if stuck != null and is_instance_valid(stuck) and stuck.health > 0 and stuck.net_left > 0:
		# It jumps with every bite
		if stuck.net_left != bites:
			bites = stuck.net_left
			shake = 1.0
		return
	if stuck != null:
		Juice.burst(global_position, Vector2.UP, 16, Color("e8e0d0"), 180.0, 0.9)
		queue_free()
		return
	life -= delta
	if life <= 0.0:
		queue_free()

func _draw():
	var size := radius
	var fade := 0.9
	if not landed:
		# Starts big and faint, because it's still close to the ceiling
		var up := clampf(falling / fall_time, 0.0, 1.0)
		size *= 1.0 + 0.9 * up
		fade = lerpf(0.9, 0.15, up)
	elif stuck == null:
		fade *= clampf(life / 0.5, 0.0, 1.0)
	paint_net(self, size * (1.0 + 0.12 * shake * sin(shake * 20.0)), Color(0.93, 0.9, 0.83, fade), 2.0)

static func paint_net(node: Node2D, size: float, color: Color, thick: float):
	# A square net with its corners pulled in, like the real thing
	var lines := 7
	for i in lines:
		var across := lerpf(-1.0, 1.0, i / (lines - 1.0))
		var far := sqrt(maxf(1.0 - across * across * 0.72, 0.0))
		var down := PackedVector2Array()
		var side := PackedVector2Array()
		for step in 7:
			var along := lerpf(-far, far, step / 6.0)
			var sag := across * (1.0 - 0.14 * (1.0 - along * along))
			down.append(Vector2(sag, along) * size)
			side.append(Vector2(along, sag) * size)
		var wide := thick * (1.6 if i == 0 or i == lines - 1 else 1.0)
		node.draw_polyline(down, color, wide)
		node.draw_polyline(side, color, wide)
