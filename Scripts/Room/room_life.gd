extends "res://Scripts/Room/room_doors.gd"
# Things that make a room feel alive: dust, mushrooms, the shopkeeper.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

# --- LIFE ---

func paint_shopkeeper(node: Node2D):
	# A peacock spider. They really do dance and fan out their colors
	var here := Vector2(sin(time * 1.7) * 10.0, -150.0 + absf(sin(time * 3.4)) * -6.0)
	var dark := Color("140e14")
	var fan := [Color("ff5a4a"), Color("ffb040"), Color("60d8c8"), Color("5a8cff"), Color("60d8c8"), Color("ffb040"), Color("ff5a4a")]
	node.draw_circle(here + Vector2(4, 26), 30.0, Color(0, 0, 0, 0.3))
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var knee := here + Vector2(26.0 * side, 4.0 + i * 9.0)
			node.draw_polyline(PackedVector2Array([here, knee, knee + Vector2(8.0 * side, 14.0)]), dark, 6.0)
		# The front legs wave while it dances
		var wave := sin(time * 6.0 + side) * 10.0
		node.draw_polyline(PackedVector2Array([here, here + Vector2(24.0 * side, -12), here + Vector2(30.0 * side, -34 + wave)]), dark, 6.0)
	for i in fan.size():
		var angle := lerpf(-1.25, 1.25, i / (fan.size() - 1.0)) + sin(time * 2.4) * 0.12
		var tip := here + Vector2.UP.rotated(angle) * 44.0
		node.draw_line(here, tip, dark, 20.0)
		node.draw_line(here, tip, fan[i], 14.0)
		node.draw_circle(tip, 9.0, dark)
		node.draw_circle(tip, 6.0, fan[i].lightened(0.25))
	node.draw_circle(here, 19.0, dark)
	node.draw_circle(here, 16.0, Color("3a3050"))
	node.draw_circle(here + Vector2(0, 12), 15.0, dark)
	node.draw_circle(here + Vector2(0, 12), 12.0, Color("54486e"))
	var blink := fmod(time, 3.1) < 0.12
	for side: float in [-1.0, 1.0]:
		node.draw_circle(here + Vector2(6.0 * side, 15), 5.0, Color.BLACK)
		if not blink:
			node.draw_rect(Rect2(here + Vector2(6.0 * side - 2.0, 12), Vector2(3, 3)), Color.WHITE)

func paint_mushrooms(node: Node2D):
	if art:
		art.paint_mushrooms(node)
		return
	var random := new_random(60)
	var glow: Color = theme.glow
	for spot in mushrooms:
		for i in 3:
			var foot := spot + Vector2(random.randf_range(-18, 18), random.randf_range(-8, 8))
			var tall := random.randf_range(8.0, 16.0)
			var wide := random.randf_range(5.0, 9.0)
			node.draw_line(foot, foot - Vector2(0, tall), CREAM.darkened(0.35), 4.0)
			node.draw_set_transform(foot - Vector2(0, tall), 0.0, Vector2(1.0, 0.65))
			node.draw_circle(Vector2.ZERO, wide + 2.0, glow.darkened(0.6))
			node.draw_circle(Vector2.ZERO, wide, glow.darkened(0.15))
			node.draw_circle(Vector2(-2, -3), wide * 0.4, glow.lightened(0.5))
			node.draw_set_transform(Vector2.ZERO)

func make_motes():
	# Slow specks of dust that fade in and out
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.5, Color.WHITE)
	var motes := CPUParticles2D.new()
	motes.amount = 50
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = half
	motes.gravity = Vector2.ZERO
	motes.spread = 180.0
	motes.initial_velocity_min = 6.0
	motes.initial_velocity_max = 20.0
	motes.scale_amount_min = 2.0
	motes.scale_amount_max = 4.0
	motes.color = Color(theme.glow, 0.4)
	motes.color_ramp = ramp
	motes.z_index = 4
	add_child(motes)

func dig_hole(spot: Vector2):
	# A burrow opens up where a spider is about to crawl out
	var hole := Node2D.new()
	hole.position = spot
	hole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	hole.draw.connect(paint_hole.bind(hole, randi()))
	if not Juice.add_decal(hole):
		return
	hole.scale = Vector2(0.1, 0.1)
	var tween := hole.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(hole, "scale", Vector2.ONE, 0.5)

func paint_hole(node: Node2D, hole_seed: int):
	if art:
		art.put(node, "hole%d" % (hole_seed % 2), Vector2.ZERO)
		return
	var random := RandomNumberGenerator.new()
	random.seed = hole_seed
	for i in 12:
		var angle := TAU * i / 12.0
		var crumb := Vector2(cos(angle) * 27.0, sin(angle) * 18.0)
		node.draw_circle(crumb, random.randf_range(4.0, 8.0), theme.rim.darkened(random.randf_range(0.25, 0.5)))
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.65))
	node.draw_circle(Vector2.ZERO, 25.0, theme.wall)
	node.draw_circle(Vector2(0, 4), 19.0, Color(0.02, 0.02, 0.03))
	node.draw_set_transform(Vector2.ZERO)
