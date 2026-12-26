extends "res://Scripts/Room/room_walls.gd"
# Doors, and the webs that lock them.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

# --- DOORS ---

func make_doors():
	for side in doors:
		var next: Dictionary = doors[side]
		var out := Vector2(side)
		var web := add_block(door_spot(side) + out * WALL / 2.0, out.abs() * WALL + out.orthogonal().abs() * DOOR)
		door_webs[side] = web
		var silk := Node2D.new()
		silk.rotation = out.angle()
		silk.draw.connect(paint_door.bind(silk, JOBS[next.type].color, int(side.x * 3 + side.y * 5)))
		web.add_child(silk)

		# Special rooms show a sign over the door
		if JOBS[next.type].icon != "":
			var sign_spot := door_spot(side) + out * 28.0 + out.orthogonal().abs() * -(DOOR / 2.0 + 44.0)
			var mark := add_painter("Sign", func(node):
				Pixels.draw_icon(node, JOBS[next.type].icon, sign_spot - Vector2(20, 20), 5.0, JOBS[next.type].color))
			mark.material = Juice.bright
			add_child(light(JOBS[next.type].color, 1.3, 0.8, sign_spot))

func paint_door(node: Node2D, tone: Color, extra: int):
	var random := new_random(40 + extra)
	var tall := DOOR / 2.0
	var silk := CREAM.lerp(tone, 0.55)
	if art:
		art.put(node, "door", Vector2.ZERO, Vector2.ONE, silk)
		return
	node.draw_rect(Rect2(-36, -tall, 72, DOOR), Color(silk.darkened(0.6), 0.55))
	for i in 11:
		var points := PackedVector2Array([
			Vector2(random.randf_range(-38, 34), -tall),
			Vector2(random.randf_range(-40, 10), random.randf_range(-40, 40)),
			Vector2(random.randf_range(-38, 34), tall),
		])
		node.draw_polyline(points, silk.darkened(random.randf_range(0.0, 0.35)), 4.0)
	for i in 12:
		var y := -tall + DOOR * (i + 0.5) / 12.0
		node.draw_line(Vector2(-36, y), Vector2(34, y + random.randf_range(-16, 16)), silk.darkened(0.2), 2.0)

func open_doors(loudly := true):
	if is_open:
		return
	is_open = true
	for side in door_webs:
		door_webs[side].queue_free()
		var tone: Color = JOBS[doors[side].type].color
		if loudly:
			Juice.burst(door_spot(side) + Vector2(side) * 30.0, -Vector2(side), 24, CREAM, 70.0, 1.1)
		if not doors[side].visited:
			add_child(light(tone, 2.0, 0.8, door_spot(side) + Vector2(side) * 40.0))
	door_webs.clear()
	arrows = add_painter("Arrows", paint_arrows)
	arrows.material = Juice.bright

func paint_arrows(node: Node2D):
	# Only point at rooms you haven't been to yet
	for side in doors:
		if doors[side].visited:
			continue
		node.draw_set_transform(door_spot(side), Vector2(side).angle())
		for i in 3:
			var glow := 0.15 + 0.6 * maxf(sin(time * 5.0 - i * 0.9), 0.0)
			var x := -120.0 + i * 34.0
			var points := PackedVector2Array([Vector2(x, -18), Vector2(x + 17, 0), Vector2(x, 18)])
			node.draw_polyline(points, Color(JOBS[doors[side].type].color, glow), 6.0)
	node.draw_set_transform(Vector2.ZERO)
