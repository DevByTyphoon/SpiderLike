extends "res://Scripts/Room/room_base.gd"
# The ground, and everything lying on it.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

# --- FLOOR ---

func make_darkness():
	var shade := CanvasModulate.new()
	shade.color = Color(DARKNESS, DARKNESS, DARKNESS + 0.05)
	add_child(shade)

func make_ground():
	if art:
		add_child(art.make_ground())
		return
	# One pixel here is two units in the world, the same as the sprites
	var pixels := Vector2i(size / 2.0)
	var big := FastNoiseLite.new()
	big.seed = room_seed
	big.frequency = 0.018
	var small := FastNoiseLite.new()
	small.seed = room_seed + 1
	small.frequency = 0.22

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D detail : filter_nearest;
uniform vec4 low_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 high_color : source_color;
uniform vec2 pixels;
void fragment() {
	float height = texture(TEXTURE, UV).r + (texture(detail, UV).r - 0.5) * 0.35;
	vec3 color = mid_color.rgb;
	if (height < 0.42) {
		color = low_color.rgb;
	} else if (height > 0.6) {
		color = high_color.rgb;
	}
	vec2 spot = UV * pixels;
	float edge = min(min(spot.x, pixels.x - spot.x), min(spot.y, pixels.y - spot.y));
	float shade = floor(clamp(edge / 34.0, 0.0, 1.0) * 5.0) / 5.0;
	COLOR = vec4(color * mix(0.6, 1.0, shade), 1.0);
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("detail", ImageTexture.create_from_image(small.get_image(pixels.x, pixels.y)))
	paint.set_shader_parameter("low_color", theme.low)
	paint.set_shader_parameter("mid_color", theme.mid)
	paint.set_shader_parameter("high_color", theme.high)
	paint.set_shader_parameter("pixels", Vector2(pixels))

	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = ImageTexture.create_from_image(big.get_image(pixels.x, pixels.y))
	ground.scale = Vector2(2, 2)
	ground.material = paint
	add_child(ground)

func paint_details(node: Node2D):
	if art:
		art.paint_details(node)
		return
	var random := new_random(10)
	var rim: Color = theme.rim
	var low: Color = theme.low

	for i in int(8 * area()) + 3:
		var points := PackedVector2Array([spot_inside(random, 90.0)])
		var way := random.randf() * TAU
		for j in 6:
			way += random.randf_range(-0.8, 0.8)
			points.append(points[-1] + Vector2.RIGHT.rotated(way) * random.randf_range(10.0, 26.0))
		node.draw_polyline(points, low.darkened(0.3), 2.0)

	for i in int(80 * area()):
		var spot := spot_inside(random, 30.0).snappedf(2.0)
		var stone := Vector2(random.randi_range(2, 6), random.randi_range(2, 4)) * 2.0
		node.draw_rect(Rect2(spot + Vector2(2, 2), stone), low.darkened(0.35))
		node.draw_rect(Rect2(spot, stone), rim.darkened(0.4))
		node.draw_rect(Rect2(spot, Vector2(stone.x, 2)), rim.darkened(0.1))

	for i in int(70 * area()):
		var spot := spot_inside(random, 30.0)
		for blade in [-0.5, 0.0, 0.5]:
			var top := spot + Vector2.UP.rotated(blade) * random.randf_range(7.0, 14.0)
			node.draw_line(spot, top, rim.darkened(0.2), 2.0)

func paint_boulders(node: Node2D):
	if art:
		art.paint_boulders(node)
		return
	var random := new_random(75)
	var wall: Color = theme.wall
	var rim: Color = theme.rim
	for rock in boulders:
		var spot: Vector2 = rock[0]
		var radius: float = rock[1]
		# Each one keeps its own shape, even after others get smashed
		random.seed = room_seed + int(spot.x) * 31 + int(spot.y)
		node.draw_set_transform(spot + Vector2(6, 14), 0.0, Vector2(1.0, 0.85))
		node.draw_circle(Vector2.ZERO, radius + 6.0, Color(0, 0, 0, 0.35))
		node.draw_set_transform(Vector2.ZERO)
		var lumps := []
		for i in 7:
			lumps.append([spot + Vector2.RIGHT.rotated(TAU * i / 7.0 + random.randf()) * radius * 0.42, radius * random.randf_range(0.5, 0.64)])
		for lump in lumps:
			node.draw_circle(lump[0], lump[1] + 4.0, rim.darkened(0.2))
		for lump in lumps:
			node.draw_circle(lump[0], lump[1], wall.lightened(0.05))
		node.draw_circle(spot - Vector2(0.15, 0.22) * radius, radius * 0.55, wall.lightened(0.13))
		node.draw_circle(spot - Vector2(0.25, 0.36) * radius, radius * 0.24, wall.lightened(0.24))

func paint_ice(node: Node2D):
	if art and art.has_ice():
		art.paint_ice(node)
		return
	for patch in ice:
		node.draw_circle(patch[0], patch[1], Color(0.65, 0.88, 1.0, 0.35))

func paint_sticky(node: Node2D):
	if art:
		art.paint_sticky(node)
		return
	var random := new_random(85)
	for patch in sticky:
		var spot: Vector2 = patch[0]
		var radius: float = patch[1]
		node.draw_circle(spot, radius, Color(1, 1, 1, 0.05))
		var spokes := []
		for i in 9:
			spokes.append(Vector2.RIGHT.rotated(TAU * i / 9.0 + random.randf_range(-0.15, 0.15)) * radius)
			node.draw_line(spot, spot + spokes[i], Color(1, 1, 1, 0.3), 2.0)
		for ring in range(1, 5):
			var points := PackedVector2Array()
			for i in 10:
				points.append(spot + spokes[i % 9] * ring / 4.4)
			node.draw_polyline(points, Color(1, 1, 1, 0.24), 2.0)

func paint_pit(node: Node2D):
	# The way down. One day, something big will be guarding this
	if art:
		art.put(node, "pit", Vector2.ZERO)
	else:
		var random := new_random(95)
		for i in 22:
			var angle := TAU * i / 22.0
			node.draw_circle(Vector2(cos(angle), sin(angle)) * random.randf_range(84.0, 96.0), random.randf_range(12.0, 22.0), theme.rim.darkened(random.randf_range(0.3, 0.5)))
		node.draw_circle(Vector2.ZERO, 82.0, theme.wall)
		for i in 5:
			node.draw_circle(Vector2(0, 3.0 * i), 72.0 - i * 13.0, theme.wall.darkened(0.25 + i * 0.17))
	for i in 3:
		var pulse := fmod(time * 0.5 + i / 3.0, 1.0)
		node.draw_arc(Vector2.ZERO, 110.0 - 80.0 * pulse, 0.0, TAU, 36, Color(theme.glow, 0.5 * sin(PI * pulse)), 3.0)

func paint_shadows(node: Node2D):
	# How far we are between two physics steps, so shadows don't jitter
	var behind := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var sizes := {"player": 30.0, "enemies": 24.0, "babies": 10.0}
	for group in sizes:
		var radius: float = sizes[group]
		for who in get_tree().get_nodes_in_group(group):
			if group == "player" and not who.get_node("Body").visible:
				continue
			if group == "enemies" and who.buried:
				continue
			if group == "enemies":
				radius = who.shadow_size
			var spot: Vector2 = who.global_position - who.velocity * behind
			# The higher something jumps, the smaller its shadow gets
			var high: float = who.height / who.leap_high if group != "babies" else 0.0
			node.draw_set_transform(spot + Vector2(0.15, 0.4) * radius, 0.0, Vector2(1.0, 0.65))
			Juice.dot(node, Vector2.ZERO, radius * (1.0 - 0.4 * high), Color(0, 0, 0, 0.32 + 0.1 * high))
	node.draw_set_transform(Vector2.ZERO)
