extends Node2D
# Builds one room: floor, walls, webs, lights, and the door.

const WALL := 80.0
const DOOR := 220.0
const DARKNESS := 0.72
const CREAM := Color("e8dcc0")

const THEMES := [
	{"name": "Mossy Den", "low": Color("2f3d33"), "mid": Color("38493b"), "high": Color("435644"),
		"wall": Color("1b241e"), "rim": Color("56705a"), "glow": Color("9fe070")},
	{"name": "Old Burrow", "low": Color("3d3029"), "mid": Color("483a31"), "high": Color("54453a"),
		"wall": Color("231a16"), "rim": Color("7a6250"), "glow": Color("ffb060")},
	{"name": "Cold Hollow", "low": Color("2d3445"), "mid": Color("363f52"), "high": Color("414b61"),
		"wall": Color("181c28"), "rim": Color("5c6c8c"), "glow": Color("70c8ff")},
	{"name": "The Nest", "low": Color("3c2f40"), "mid": Color("483a4d"), "high": Color("55465b"),
		"wall": Color("221927"), "rim": Color("7a6284"), "glow": Color("e080ff")},
]

static var soft_circle: GradientTexture2D

var size := Vector2(1500, 1000)
var half := Vector2(750, 500)
var theme: Dictionary
var room_seed := 0
var time := 0.0
var door: StaticBody2D
var shadows: Node2D
var arrows: Node2D
var mushrooms: Array[Vector2] = []

func build(new_size: Vector2, number: int):
	size = new_size
	half = size / 2.0
	theme = THEMES[(number - 1) % THEMES.size()]
	room_seed = randi()
	RenderingServer.set_default_clear_color(theme.wall.darkened(1.0 - DARKNESS))

	# Things added first are drawn first, so this goes from the floor up
	make_darkness()
	make_ground()
	add_painter("Details", paint_details)
	add_painter("Decals", func(_node): pass)
	shadows = add_painter("Shadows", paint_shadows)
	add_painter("Walls", paint_walls)
	add_painter("Webs", paint_webs)
	make_solids()
	make_door()
	make_mushrooms()
	make_motes()

func _process(delta):
	time += delta
	shadows.queue_redraw()
	if arrows:
		arrows.queue_redraw()

func open_door():
	door.queue_free()
	Juice.burst(Vector2(half.x + 30, 0), Vector2.LEFT, 45, CREAM, 80.0, 1.3)
	add_child(light(theme.glow, 3.0, 1.1, Vector2(half.x + 60, 0)))
	arrows = add_painter("Arrows", paint_arrows)

# --- HELPERS ---

func add_painter(title: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = title
	node.draw.connect(painter.bind(node))
	add_child(node)
	return node

static func light(color: Color, light_size: float, energy: float, spot := Vector2.ZERO) -> PointLight2D:
	if soft_circle == null:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(0, 0, 0, 0))
		soft_circle = GradientTexture2D.new()
		soft_circle.gradient = fade
		soft_circle.width = 256
		soft_circle.height = 256
		soft_circle.fill = GradientTexture2D.FILL_RADIAL
		soft_circle.fill_from = Vector2(0.5, 0.5)
		soft_circle.fill_to = Vector2(1.0, 0.5)
	var lamp := PointLight2D.new()
	lamp.texture = soft_circle
	lamp.texture_scale = light_size
	lamp.color = color
	lamp.energy = energy
	lamp.position = spot
	return lamp

func new_random(extra: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = room_seed + extra
	return random

func spot_inside(random: RandomNumberGenerator, margin: float) -> Vector2:
	return Vector2(
		random.randf_range(-half.x + margin, half.x - margin),
		random.randf_range(-half.y + margin, half.y - margin))

# --- FLOOR ---

func make_darkness():
	var shade := CanvasModulate.new()
	shade.color = Color(DARKNESS, DARKNESS, DARKNESS + 0.05)
	add_child(shade)

func make_ground():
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
	var random := new_random(10)
	var rim: Color = theme.rim
	var low: Color = theme.low

	for i in 10:
		var points := PackedVector2Array([spot_inside(random, 90.0)])
		var way := random.randf() * TAU
		for j in 6:
			way += random.randf_range(-0.8, 0.8)
			points.append(points[-1] + Vector2.RIGHT.rotated(way) * random.randf_range(10.0, 26.0))
		node.draw_polyline(points, low.darkened(0.3), 2.0)

	for i in 80:
		var spot := spot_inside(random, 30.0).snappedf(2.0)
		var stone := Vector2(random.randi_range(2, 6), random.randi_range(2, 4)) * 2.0
		node.draw_rect(Rect2(spot + Vector2(2, 2), stone), low.darkened(0.35))
		node.draw_rect(Rect2(spot, stone), rim.darkened(0.4))
		node.draw_rect(Rect2(spot, Vector2(stone.x, 2)), rim.darkened(0.1))

	for i in 70:
		var spot := spot_inside(random, 30.0)
		for blade in [-0.5, 0.0, 0.5]:
			var top := spot + Vector2.UP.rotated(blade) * random.randf_range(7.0, 14.0)
			node.draw_line(spot, top, rim.darkened(0.2), 2.0)

	for i in 7:
		var spot := spot_inside(random, 60.0)
		if i % 2 == 0:
			spot.y = signf(spot.y) * (half.y - random.randf_range(45.0, 90.0))
		paint_cocoon(node, spot, random.randf() * TAU, random.randf_range(0.7, 1.2))

func paint_cocoon(node: Node2D, spot: Vector2, angle: float, big: float):
	node.draw_set_transform(spot, angle, Vector2(1.0, 0.55) * big)
	node.draw_circle(Vector2(3, 6), 20.0, Color(0, 0, 0, 0.3))
	node.draw_circle(Vector2.ZERO, 20.0, CREAM.darkened(0.55))
	node.draw_circle(Vector2(0, -2), 16.0, CREAM.darkened(0.3))
	for x in [-10.0, -3.0, 4.0, 11.0]:
		node.draw_line(Vector2(x, -13), Vector2(x + 4.0, 13), CREAM.darkened(0.12), 2.0)
	node.draw_set_transform(Vector2.ZERO)

func paint_shadows(node: Node2D):
	# How far we are between two physics steps, so shadows don't jitter
	var behind := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var sizes := {"player": 30.0, "enemies": 24.0, "babies": 10.0}
	for group in sizes:
		var radius: float = sizes[group]
		for who in get_tree().get_nodes_in_group(group):
			if group == "player" and not who.get_node("Body").visible:
				continue
			var spot: Vector2 = who.global_position - who.velocity * behind
			# The higher something jumps, the smaller its shadow gets
			var high: float = who.height / who.leap_high if group != "babies" else 0.0
			node.draw_set_transform(spot + Vector2(0.15, 0.4) * radius, 0.0, Vector2(1.0, 0.65))
			node.draw_circle(Vector2.ZERO, radius * (1.0 - 0.4 * high), Color(0, 0, 0, 0.32 + 0.1 * high))
	node.draw_set_transform(Vector2.ZERO)

# --- WALLS ---

func paint_walls(node: Node2D):
	var random := new_random(20)
	var wall: Color = theme.wall
	var rim: Color = theme.rim
	var gap := DOOR / 2.0
	var far := 700.0

	# Lumpy rocks along every edge: [start, end, direction into the room]
	var edges := [
		[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2.DOWN],
		[Vector2(-half.x, half.y), Vector2(half.x, half.y), Vector2.UP],
		[Vector2(-half.x, -half.y), Vector2(-half.x, half.y), Vector2.RIGHT],
		[Vector2(half.x, -half.y), Vector2(half.x, -gap - 12), Vector2.LEFT],
		[Vector2(half.x, gap + 12), Vector2(half.x, half.y), Vector2.LEFT],
	]
	var rocks := []
	for edge in edges:
		var start: Vector2 = edge[0]
		var finish: Vector2 = edge[1]
		var inward: Vector2 = edge[2]
		var steps := int(start.distance_to(finish) / 22.0)
		for i in steps + 1:
			var radius := random.randf_range(13.0, 25.0)
			rocks.append([start.lerp(finish, float(i) / steps) - inward * radius * 0.4, radius])

	node.draw_rect(Rect2(half.x, -gap, far, DOOR), theme.low.darkened(0.45))
	for rock in rocks:
		node.draw_circle(rock[0], rock[1] + 4.0, rim.darkened(0.25))
	node.draw_rect(Rect2(-half.x - far, -half.y - far, size.x + far * 2.0, far), wall)
	node.draw_rect(Rect2(-half.x - far, half.y, size.x + far * 2.0, far), wall)
	node.draw_rect(Rect2(-half.x - far, -half.y, far, size.y), wall)
	node.draw_rect(Rect2(half.x, -half.y, far, half.y - gap), wall)
	node.draw_rect(Rect2(half.x, gap, far, half.y - gap), wall)
	node.draw_rect(Rect2(half.x, -gap, far, 4), rim.darkened(0.25))
	node.draw_rect(Rect2(half.x, gap - 4, far, 4), rim.darkened(0.25))
	for rock in rocks:
		node.draw_circle(rock[0], rock[1], wall)
		node.draw_circle(rock[0] - Vector2(3, 4), rock[1] * 0.45, wall.lightened(0.07))

func paint_webs(node: Node2D):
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
	var side := (size.y - DOOR) / 2.0
	add_solid(Rect2(-half.x - WALL, -half.y - WALL, size.x + WALL * 2.0, WALL))
	add_solid(Rect2(-half.x - WALL, half.y, size.x + WALL * 2.0, WALL))
	add_solid(Rect2(-half.x - WALL, -half.y, WALL, size.y))
	add_solid(Rect2(half.x, -half.y, WALL, side))
	add_solid(Rect2(half.x, DOOR / 2.0, WALL, side))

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

# --- DOOR ---

func make_door():
	door = add_solid(Rect2(half.x, -DOOR / 2.0, WALL, DOOR))
	var silk := Node2D.new()
	silk.draw.connect(paint_door.bind(silk))
	door.add_child(silk)

func paint_door(node: Node2D):
	var random := new_random(40)
	var tall := DOOR / 2.0
	node.draw_rect(Rect2(-36, -tall, 72, DOOR), Color(CREAM.darkened(0.6), 0.55))
	for i in 11:
		var top := Vector2(random.randf_range(-38, 34), -tall)
		var bottom := Vector2(random.randf_range(-38, 34), tall)
		var middle := Vector2(random.randf_range(-40, 10), random.randf_range(-40, 40))
		node.draw_polyline(PackedVector2Array([top, middle, bottom]), CREAM.darkened(random.randf_range(0.0, 0.35)), 4.0)
	for i in 12:
		var y := -tall + DOOR * (i + 0.5) / 12.0
		node.draw_line(Vector2(-36, y), Vector2(34, y + random.randf_range(-16, 16)), CREAM.darkened(0.2), 2.0)

func paint_arrows(node: Node2D):
	for i in 3:
		var glow := 0.25 + 0.75 * maxf(sin(time * 5.0 - i * 0.9), 0.0)
		var x := half.x - 190.0 + i * 46.0
		var points := PackedVector2Array([Vector2(x, -26), Vector2(x + 24, 0), Vector2(x, 26)])
		node.draw_polyline(points, Color(theme.glow, glow), 8.0)

# --- LIFE ---

func make_mushrooms():
	var random := new_random(50)
	for i in 6:
		var spot := spot_inside(random, 70.0)
		if i % 2 == 0:
			spot.y = signf(spot.y) * (half.y - 50.0)
		mushrooms.append(spot)
		add_child(light(theme.glow, 1.7, 0.6, spot))
	add_painter("Mushrooms", paint_mushrooms).material = Juice.bright

func paint_mushrooms(node: Node2D):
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
