extends Node2D
# Builds one room from its spot on the floor plan: ground, walls, doors,
# boulders, sticky webs, cocoons to break, and lights.

const Pixels := preload("res://Scripts/pixels.gd")
const Cocoon := preload("res://Scripts/cocoon.gd")
const DenArt := preload("res://Scripts/den_art.gd")

const WALL := 80.0
const DOOR := 200.0
const DARKNESS := 0.72
const FAR := 800.0
const CREAM := Color("e8dcc0")
const ROCK_LAYER := 4

# What each kind of room looks like from the outside
const JOBS := {
	"start": {"color": Color("e8dcc0"), "icon": ""},
	"fight": {"color": Color("e8dcc0"), "icon": ""},
	"item": {"color": Color("ffd24a"), "icon": "star"},
	"shop": {"color": Color("60d8c8"), "icon": "web"},
	"boss": {"color": Color("ff4030"), "icon": "skull"},
	"elite": {"color": Color("c070ff"), "icon": "claw"},
}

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

var cell: Dictionary
var size := Vector2(1500, 1000)
var half := Vector2(750, 500)
var theme: Dictionary
var art               # den_art.gd, if this theme has a sheet of pixel art yet
var room_seed := 0
var time := 0.0
var shadows: Node2D
var arrows: Node2D
var life: Node2D
var under: Node2D     # the shadow below the ice
var mushrooms: Array[Vector2] = []

var doors := {}       # which side -> the room on the other side
var door_webs := {}   # which side -> the web blocking it
var is_open := false
var boulders := []    # [spot, radius]
var rock_bodies := [] # the solid part of each one, in the same order
var sticky := []      # [spot, radius]
var player

func build(new_cell: Dictionary, floor_number: int, new_doors: Dictionary):
	cell = new_cell
	doors = new_doors
	size = cell.size
	half = size / 2.0
	theme = THEMES[(floor_number - 1) % THEMES.size()].duplicate()
	room_seed = cell.seed
	if DenArt.has_art(theme.name):
		art = DenArt.new(self, theme.name)
		for shade in ["low", "mid", "high", "wall"]:
			theme[shade] = art.look[shade]
	player = get_tree().get_first_node_in_group("player")
	RenderingServer.set_default_clear_color(theme.wall.darkened(1.0 - DARKNESS))
	place_boulders()
	place_sticky_webs()

	# Things added first are drawn first, so this goes from the floor up
	make_darkness()
	if art:
		add_painter("Outside", art.paint_outside)
	make_ground()
	if art and art.has_shadow():
		under = add_painter("Under", art.paint_under)
	add_painter("Details", paint_details)
	if cell.type == "boss":
		add_painter("Pit", paint_pit)
		$Pit.visible = cell.cleared  # a boss stands on it until you win
	add_painter("Decals", func(_node): pass)
	add_painter("Sticky", paint_sticky)
	shadows = add_painter("Shadows", paint_shadows)
	add_painter("Boulders", paint_boulders)
	add_painter("Walls", paint_walls)
	add_painter("Webs", paint_webs)
	make_solids()
	make_doors()
	make_cocoons()
	make_mushrooms()
	make_motes()
	if art:
		art.add_flies()
		life = add_painter("Life", art.paint_life)
		life.material = Juice.bright
		if art.has_center:
			add_child(light(art.look.lamp, 3.2, 0.4, Vector2(0, -half.y + 30.0)))
	if cell.type == "shop":
		add_painter("Shopkeeper", paint_shopkeeper)
		add_child(light(Color("ffcf7a"), 2.4, 0.7, Vector2(0, -140)))
	if cell.type == "item":
		add_child(light(Color("ffd24a"), 2.2, 0.8))

func _process(delta):
	time += delta
	shadows.queue_redraw()
	if arrows:
		arrows.queue_redraw()
	if life:
		life.queue_redraw()
	if under:
		under.queue_redraw()
	if cell.type == "shop":
		$Shopkeeper.queue_redraw()
	if cell.type == "boss":
		$Pit.queue_redraw()

func _physics_process(_delta):
	if player == null:
		return
	player.ground_slow = 1.0
	for patch in sticky:
		if player.global_position.distance_to(patch[0]) < patch[1]:
			player.ground_slow = 0.55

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

func area() -> float:
	return size.x * size.y / 1500000.0

func door_spot(side: Vector2i) -> Vector2:
	return half * Vector2(side)

func is_clear(spot: Vector2, room_for: float) -> bool:
	for rock in boulders:
		if spot.distance_to(rock[0]) < rock[1] + room_for:
			return false
	return true

func free_spot(away_from: Vector2, gap: float) -> Vector2:
	# A random open spot, not too close to the player
	var spot := Vector2.ZERO
	for attempt in 60:
		spot = Vector2(randf_range(-half.x + 80, half.x - 80), randf_range(-half.y + 80, half.y - 80))
		# Small rooms can't always manage the full distance, so ease off
		if is_clear(spot, 34.0) and spot.distance_to(away_from) > gap * (1.0 - attempt / 90.0):
			return spot
	return spot

func exit_side(spot: Vector2) -> Vector2i:
	# Which door this spot has walked out of, if any
	for side in doors:
		var out := Vector2(side)
		if (spot - door_spot(side)).dot(out) > 12.0:
			return side
	return Vector2i.ZERO

# --- WHAT'S IN THE ROOM ---

func add_boulder(spot: Vector2, radius: float):
	if absf(spot.x) > half.x - radius * 0.6 or absf(spot.y) > half.y - radius * 0.6:
		return
	for side in doors:
		if spot.distance_to(door_spot(side)) < radius + 190.0:
			return
	boulders.append([spot, radius])

func place_boulders():
	var random := new_random(70)
	match cell.layout:
		"pillars":
			var across := 3 if size.x > 1500 else 2
			var down := 3 if size.y > 1200 else 2
			for x in across:
				for y in down:
					var spot := Vector2(lerpf(-0.5, 0.5, x / (across - 1.0)), lerpf(-0.45, 0.45, y / (down - 1.0))) * half
					add_boulder(spot, random.randf_range(40.0, 56.0))
		"center":
			add_boulder(Vector2.ZERO, 66.0)
			for i in 3:
				add_boulder(Vector2.RIGHT.rotated(TAU * i / 3.0 + random.randf()) * 88.0, random.randf_range(34.0, 48.0))
		"corners":
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				add_boulder(corner * half * 0.58, random.randf_range(52.0, 70.0))
		"scatter":
			for i in int(8 * area()) + 2:
				add_boulder(spot_inside(random, 120.0), random.randf_range(26.0, 58.0))
		"wall":
			# A broken wall down the middle of the longer side
			var flip := size.y > size.x
			var long := half.x if flip else half.y
			var step := -long + 40.0
			while step < long:
				if absf(step) > 110.0 and absf(step) < long - 100.0:
					var spot := Vector2(step, random.randf_range(-14, 14)) if flip else Vector2(random.randf_range(-14, 14), step)
					add_boulder(spot, random.randf_range(36.0, 46.0))
				step += 62.0
		"ring":
			for i in 8:
				var way := Vector2.RIGHT.rotated(TAU * (i + 0.5) / 8.0)
				add_boulder(way * half * 0.52, random.randf_range(30.0, 42.0))

func place_sticky_webs():
	var random := new_random(80)
	if cell.type != "fight" or random.randf() > 0.4:
		return
	for i in 2 + int(area() * 2.0):
		var spot := spot_inside(random, 150.0)
		if is_clear(spot, 60.0):
			sticky.append([spot, random.randf_range(70.0, 115.0)])

func make_cocoons():
	# Break them open for webs. Broken ones stay broken when you come back
	var random := new_random(90)
	if cell.type != "fight":
		return
	for i in 2 + int(area() * 4.0):
		var spot := spot_inside(random, 55.0)
		var angle := random.randf() * TAU
		if i in cell.broken or not is_clear(spot, 40.0):
			continue
		var near_door := false
		for side in doors:
			near_door = near_door or spot.distance_to(door_spot(side)) < 170.0
		if near_door:
			continue
		var cocoon := Cocoon.new()
		cocoon.position = spot
		cocoon.angle = angle
		cocoon.broken.connect(func(): cell.broken.append(i))
		add_child(cocoon)

func make_mushrooms():
	var random := new_random(50)
	for i in 3 + int(area() * 3.0):
		var spot := spot_inside(random, 70.0)
		if i % 2 == 0:
			spot.y = signf(spot.y) * (half.y - 50.0)
		if not is_clear(spot, 20.0) or mushrooms.size() >= 7:
			continue
		mushrooms.append(spot)
		if art:
			add_child(light(art.look.lamp, 1.7, 0.4, spot))
		else:
			add_child(light(theme.glow, 1.7, 0.6, spot))
	add_painter("Mushrooms", paint_mushrooms).material = Juice.bright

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
