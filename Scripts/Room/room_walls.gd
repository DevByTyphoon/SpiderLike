extends "res://Scripts/Room/room_floor.gd"
# Walls, webs, and the solid parts you bump into.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

# --- WALLS ---

func paint_walls(node: Node2D):
	if art:
		art.paint_walls(node)
		return
	var random := new_random(20)
	var wall: Color = theme.wall
	var rim: Color = theme.rim
	var gap := DOOR / 2.0

	# Lumpy rocks along every edge, with room left for the doors
	var rocks := []
	for side in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var out := Vector2(side)
		var along := out.orthogonal()
		var reach := half.y if side.x != 0 else half.x
		var steps := int(reach * 2.0 / 22.0)
		for i in steps + 1:
			var slide := lerpf(-reach, reach, float(i) / steps)
			if doors.has(side) and absf(slide) < gap + 12.0:
				continue
			var radius := random.randf_range(13.0, 25.0)
			rocks.append([door_spot(side) + along * slide + out * radius * 0.4, radius])

	for rock in rocks:
		node.draw_circle(rock[0], rock[1] + 4.0, rim.darkened(0.25))
	node.draw_rect(Rect2(-half.x - FAR, -half.y - FAR, size.x + FAR * 2.0, FAR), wall)
	node.draw_rect(Rect2(-half.x - FAR, half.y, size.x + FAR * 2.0, FAR), wall)
	node.draw_rect(Rect2(-half.x - FAR, -half.y, FAR, size.y), wall)
	node.draw_rect(Rect2(half.x, -half.y, FAR, size.y), wall)
	for rock in rocks:
		node.draw_circle(rock[0], rock[1], wall)
		node.draw_circle(rock[0] - Vector2(3, 4), rock[1] * 0.45, wall.lightened(0.07))

	# Tunnels leading out. Each is drawn as if it faced right, then turned
	for side in doors:
		node.draw_set_transform(door_spot(side), Vector2(side).angle())
		node.draw_rect(Rect2(-2, -gap, FAR, DOOR), theme.low.darkened(0.45))
		node.draw_rect(Rect2(-2, -gap, FAR, 5), rim.darkened(0.25))
		node.draw_rect(Rect2(-2, gap - 5, FAR, 5), rim.darkened(0.25))
	node.draw_set_transform(Vector2.ZERO)

func paint_webs(node: Node2D):
	if art:
		art.paint_webs(node)
		return
	var random := new_random(30)
	var silk := Color(1, 1, 1, 0.2)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var root: Vector2 = (half - Vector2(8, 8)) * corner
		var reach := random.randf_range(130.0, 220.0)
		var spokes := []
		for i in 6:
			var angle := PI / 2.0 * i / 5.0 + random.randf_range(-0.05, 0.05)
			spokes.append(Vector2(cos(angle) * -corner.x, sin(angle) * -corner.y))
			node.draw_line(root, root + spokes[i] * reach, silk, 2.0)
		for ring in range(1, 6):
			var radius := reach * ring / 5.5
			var points := PackedVector2Array()
			for i in 6:
				points.append(root + spokes[i] * radius)
				if i < 5:
					points.append(root + (spokes[i] + spokes[i + 1]).normalized() * radius * 0.88)
			node.draw_polyline(points, silk, 2.0)

func make_solids():
	for side in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var out := Vector2(side)
		var along := out.orthogonal().abs()
		var reach := half.y if side.x != 0 else half.x
		var middle := door_spot(side) + out * WALL / 2.0
		var thick := out.abs() * WALL
		if not doors.has(side):
			add_block(middle, thick + along * (reach + WALL) * 2.0)
			continue
		var long := reach + WALL - DOOR / 2.0
		for way in [-1.0, 1.0]:
			add_block(middle + along * way * (DOOR / 2.0 + long / 2.0), thick + along * long)
	for rock in boulders:
		var circle := CircleShape2D.new()
		circle.radius = rock[1] * 0.95
		var shape := CollisionShape2D.new()
		shape.shape = circle
		var solid := StaticBody2D.new()
		solid.collision_layer = ROCK_LAYER
		solid.position = rock[0]
		solid.add_child(shape)
		add_child(solid)
		rock_bodies.append(solid)

func smash_boulder(rock: Array):
	var i := boulders.find(rock)
	if i < 0:
		return
	boulders.remove_at(i)
	rock_bodies[i].queue_free()
	rock_bodies.remove_at(i)
	$Boulders.queue_redraw()
	for j in 3:
		Juice.burst(rock[0], Vector2.RIGHT.rotated(TAU * j / 3.0), 24, theme.rim.lightened(0.2), 70.0, 1.6)
	Juice.play("slam", 1.2, 2.0)
	Juice.shake(1.0)

func open_pit():
	$Pit.show()
	$Pit.scale = Vector2(0.05, 0.05)
	var tween := $Pit.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property($Pit, "scale", Vector2.ONE, 0.6)

func add_block(middle: Vector2, box: Vector2) -> StaticBody2D:
	return add_solid(Rect2(middle - box / 2.0, box))

func add_solid(rect: Rect2) -> StaticBody2D:
	var box := RectangleShape2D.new()
	box.size = rect.size
	var shape := CollisionShape2D.new()
	shape.shape = box
	var solid := StaticBody2D.new()
	solid.position = rect.get_center()
	solid.add_child(shape)
	add_child(solid)
	return solid
