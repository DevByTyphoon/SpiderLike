extends RefCounted
# Builds the look of a room out of the pieces on its art sheet: walls, roots,
# burrows with somebody home, webs, boulders, and everything on the ground.
# room.gd uses this for any theme with a sheet. The others still use simple shapes.
#
# One pixel on the sheet is two units in the world, the same as the spiders.

const FOLDER := "res://Assets/Sprites/Rooms/"
const FACE := 96.0        # how tall the wall at the top of the room is
const GAP := 100.0        # half of a doorway
const FAR := 800.0
const BOULDERS := [13, 16, 19, 22, 25, 28, 31, 34]
const WEBS := [35, 40, 45, 50, 55]

# How each sheet's floor is colored, and what glows
const LOOKS := {
	"Mossy Den": {
		"low": Color("2a372d"), "mid": Color("334236"), "high": Color("3b4c3d"), "wall": Color("171d18"),
		"beam": Color("d8f090"), "lamp": Color("ff9050"), "eyes": Color("ff5a3c"), "fly": Color("d8f870"),
	},
}

# Where each piece is on the sheet: x, y, width, height, and which pixel is its anchor
const PIECES := {
	"archway": [529, 447, 100, 62, 50, 62],
	"boulder13_0": [631, 447, 58, 58, 29, 29],
	"boulder13_1": [691, 447, 58, 58, 29, 29],
	"boulder16_0": [397, 447, 64, 64, 32, 32],
	"boulder16_1": [463, 447, 64, 64, 32, 32],
	"boulder19_0": [571, 361, 70, 70, 35, 35],
	"boulder19_1": [643, 361, 70, 70, 35, 35],
	"boulder22_0": [255, 361, 76, 76, 38, 38],
	"boulder22_1": [333, 361, 76, 76, 38, 38],
	"boulder25_0": [87, 361, 82, 82, 41, 41],
	"boulder25_1": [171, 361, 82, 82, 41, 41],
	"boulder28_0": [555, 259, 88, 88, 44, 44],
	"boulder28_1": [645, 259, 88, 88, 44, 44],
	"boulder31_0": [267, 259, 94, 94, 47, 47],
	"boulder31_1": [363, 259, 94, 94, 47, 47],
	"boulder34_0": [1, 259, 100, 100, 50, 50],
	"boulder34_1": [103, 259, 100, 100, 50, 50],
	"burrow0": [533, 570, 42, 38, 21, 19],
	"burrow1": [133, 654, 34, 32, 17, 16],
	"burrow2": [93, 654, 38, 34, 19, 17],
	"clover0": [639, 654, 14, 12, 6, 6],
	"clover1": [655, 654, 14, 12, 6, 6],
	"clover2": [671, 654, 14, 12, 6, 6],
	"clump0": [669, 616, 44, 34, 22, 17],
	"clump1": [715, 616, 44, 34, 22, 17],
	"clump2": [1, 654, 44, 34, 22, 17],
	"clump3": [47, 654, 44, 34, 22, 17],
	"cob0": [379, 515, 47, 47, 1, 1],
	"cob1": [577, 570, 37, 37, 1, 1],
	"cocoon0": [517, 616, 36, 36, 18, 17],
	"cocoon1": [555, 616, 36, 36, 18, 17],
	"cocoon2": [593, 616, 36, 36, 18, 17],
	"cocoon3": [631, 616, 36, 36, 18, 17],
	"dark": [161, 1, 128, 128, 0, 0],
	"door": [629, 1, 42, 104, 21, 52],
	"eggs0": [301, 654, 30, 22, 15, 12],
	"eggs1": [333, 654, 30, 22, 15, 12],
	"face": [1, 515, 256, 53, 0, 0],
	"hole0": [259, 515, 58, 50, 29, 25],
	"hole1": [319, 515, 58, 50, 29, 25],
	"leaf0": [15, 690, 8, 6, 3, 3],
	"leaf1": [25, 690, 8, 6, 3, 3],
	"leaf2": [35, 690, 8, 6, 3, 3],
	"left0": [1, 1, 38, 256, 26, 0],
	"left1": [81, 1, 38, 256, 26, 0],
	"low0": [1, 616, 256, 36, 0, 11],
	"low1": [259, 616, 256, 36, 0, 11],
	"moss0": [437, 654, 24, 20, 12, 11],
	"moss1": [463, 654, 24, 20, 12, 11],
	"moss2": [489, 654, 24, 20, 12, 11],
	"moss3": [515, 654, 24, 20, 12, 11],
	"moss4": [541, 654, 24, 20, 12, 11],
	"pebble0": [687, 654, 14, 10, 6, 5],
	"pebble1": [703, 654, 14, 10, 6, 5],
	"pebble2": [719, 654, 14, 10, 6, 5],
	"pit": [407, 1, 114, 108, 57, 54],
	"post0": [487, 361, 40, 72, 20, 60],
	"post1": [529, 361, 40, 72, 20, 60],
	"right0": [41, 1, 38, 256, 12, 0],
	"right1": [121, 1, 38, 256, 12, 0],
	"rim0": [428, 515, 256, 44, 0, 17],
	"rim1": [1, 570, 256, 44, 0, 17],
	"root0": [1, 447, 64, 66, 32, 3],
	"root1": [67, 447, 64, 66, 32, 3],
	"root2": [133, 447, 64, 66, 32, 3],
	"root3": [199, 447, 64, 66, 32, 3],
	"root4": [265, 447, 64, 66, 32, 3],
	"root5": [331, 447, 64, 66, 32, 3],
	"shroom0": [193, 654, 34, 24, 14, 16],
	"shroom1": [229, 654, 34, 24, 14, 16],
	"shroom2": [265, 654, 34, 24, 14, 16],
	"side0": [365, 654, 34, 20, 14, 10],
	"side1": [401, 654, 34, 20, 20, 10],
	"side2": [169, 654, 22, 32, 11, 20],
	"silk0": [411, 570, 60, 40, 0, 2],
	"silk1": [347, 570, 62, 40, 0, 2],
	"silk2": [473, 570, 58, 40, 0, 2],
	"silk3": [259, 570, 86, 40, 0, 2],
	"stone0": [567, 654, 16, 14, 8, 7],
	"stone1": [585, 654, 16, 14, 8, 7],
	"stone2": [603, 654, 16, 14, 8, 7],
	"stone3": [621, 654, 16, 14, 8, 7],
	"tuft0": [735, 654, 12, 9, 5, 7],
	"tuft1": [749, 654, 12, 9, 5, 7],
	"tuft2": [1, 690, 12, 9, 5, 7],
	"tunnel": [205, 259, 60, 100, 0, 50],
	"web35": [411, 361, 74, 74, 37, 37],
	"web40": [1, 361, 84, 84, 42, 42],
	"web45": [459, 259, 94, 94, 47, 47],
	"web50": [523, 1, 104, 104, 52, 52],
	"web55": [291, 1, 114, 114, 57, 57],
}

var room
var sheet: Texture2D
var look: Dictionary
var homes := []           # [spot, how far apart the eyes are, when it blinks]
var flies := []

static func has_art(theme_name: String) -> bool:
	return LOOKS.has(theme_name) and ResourceLoader.exists(FOLDER + theme_name + ".png")

func _init(new_room, theme_name: String):
	room = new_room
	sheet = load(FOLDER + theme_name + ".png")
	look = LOOKS[theme_name]

# --- DRAWING PIECES ---

func put(node: CanvasItem, piece: String, spot: Vector2, flip := Vector2.ONE, tint := Color.WHITE):
	# Flip is (-1, 1) to mirror it, or (1, -1) to turn it upside down
	var info: Array = PIECES[piece]
	var big := Vector2(info[2], info[3]) * 2.0
	var from := Rect2(info[0], info[1], info[2], info[3])
	var corner := -Vector2(info[4], info[5]) * 2.0
	spot = (spot / 2.0).round() * 2.0
	if flip == Vector2.ONE:
		node.draw_texture_rect_region(sheet, Rect2(spot + corner, big), from, tint)
		return
	node.draw_set_transform(spot, 0.0, flip)
	node.draw_texture_rect_region(sheet, Rect2(corner, big), from, tint)
	node.draw_set_transform(Vector2.ZERO)

func strip(node: CanvasItem, piece: String, start: Vector2, length: float, down: bool, skip: int):
	# Repeats a long piece along a wall. Skip starts it partway through
	var info: Array = PIECES[piece]
	var full: int = info[3] if down else info[2]
	var left := int(length / 2.0)
	var at := 0
	skip = skip % full
	while left > 0:
		var part := mini(full - skip, left)
		if down:
			node.draw_texture_rect_region(sheet, Rect2(start + Vector2(-info[4] * 2.0, at * 2.0), Vector2(info[2], part) * 2.0), Rect2(info[0], info[1] + skip, info[2], part))
		else:
			node.draw_texture_rect_region(sheet, Rect2(start + Vector2(at * 2.0, -info[5] * 2.0), Vector2(part, info[3]) * 2.0), Rect2(info[0] + skip, info[1], part, info[3]))
		at += part
		left -= part
		skip = 0

func spans(reach: float, broken: bool) -> Array:
	# A wall is one long stretch, or two with a doorway between them
	if broken:
		return [[-reach, reach - GAP], [GAP, reach - GAP]]
	return [[-reach, reach * 2.0]]

# --- WALLS ---

func paint_outside(node: Node2D):
	# Goes under the floor
	var half: Vector2 = room.half
	var y := -half.y - FAR
	while y < half.y + FAR:
		var x := -half.x - FAR
		while x < half.x + FAR:
			if x < -half.x or y < -half.y or x + 256.0 > half.x or y + 256.0 > half.y:
				put(node, "dark", Vector2(x, y))
			x += 256.0
		y += 256.0

func paint_walls(node: Node2D):
	var random: RandomNumberGenerator = room.new_random(20)
	var half: Vector2 = room.half
	var top := -half.y
	var face := top - FACE
	var up: bool = room.doors.has(Vector2i.UP)
	var down: bool = room.doors.has(Vector2i.DOWN)
	homes.clear()

	# Tunnels first, so the walls frame them
	if up:
		put(node, "archway", Vector2(0, top))
	if down:
		put(node, "archway", Vector2(0, half.y), Vector2(1, -1))
	if room.doors.has(Vector2i.RIGHT):
		put(node, "tunnel", Vector2(half.x, 0))
	if room.doors.has(Vector2i.LEFT):
		put(node, "tunnel", Vector2(-half.x, 0), Vector2(-1, 1))

	# The dirt wall along the top
	for part in spans(half.x, up):
		strip(node, "face", Vector2(part[0], face), part[1], false, random.randi() % 256)
	for i in int(half.x / 55.0):
		var x := random.randf_range(-half.x + 40.0, half.x - 40.0)
		if not up or absf(x) > GAP + 30.0:
			put(node, "stone%d" % random.randi_range(0, 3), Vector2(x, face + random.randf_range(50.0, 82.0)))

	# Roots and burrows take turns, with silk strung up between them
	var steps := maxi(int(half.x * 2.0 / 112.0), 4)
	var roots := []
	for i in range(1, steps):
		var x := -half.x + half.x * 2.0 * i / steps + random.randf_range(-14.0, 14.0)
		if up and absf(x) < GAP + 62.0:
			continue
		if i % 2 == 1:
			roots.append(x)
			continue
		var eggs := random.randi_range(1, 3)
		if random.randf() < 0.6:
			var size := random.randi_range(0, 2)
			var spot := (Vector2(x, face + 62.0) / 2.0).round() * 2.0
			put(node, "burrow%d" % size, spot)
			homes.append([spot, [8.0, 4.0, 6.0][size], random.randf() * 9.0])
			eggs = 0
		put(node, "silk%d" % eggs, Vector2(x - (84.0 if eggs == 3 else 58.0), face + 28.0))
	for x: float in roots:
		if random.randf() < 0.75:
			put(node, "root%d" % [0, 1, 2, 5][random.randi_range(0, 3)], Vector2(x, face), Vector2(-1.0 if random.randf() < 0.5 else 1.0, 1))
		else:
			put(node, "root%d" % random.randi_range(3, 4), Vector2(x, face + 6.0))
	if up:
		put(node, "post0", Vector2(-GAP, top))
		put(node, "post1", Vector2(GAP, top))

	# Moss at the bottom of the wall
	for i in int(half.x * 2.0 / 90.0):
		var x := random.randf_range(-half.x + 20.0, half.x - 20.0)
		if not up or absf(x) > GAP + 40.0:
			put(node, "moss%d" % random.randi_range(1, 4), Vector2(x, top + random.randf_range(0.0, 6.0)))
	if random.randf() < 0.7:
		put(node, "eggs%d" % random.randi_range(0, 1), Vector2(-half.x + 40.0, top + 12.0))
	if random.randf() < 0.5:
		put(node, "eggs%d" % random.randi_range(0, 1), Vector2(half.x - 44.0, top + 10.0))
	strip(node, "rim%d" % random.randi_range(0, 1), Vector2(-half.x - 12.0, face), half.x * 2.0 + 24.0, false, random.randi() % 256)

	# The other three sides
	var kind := random.randi_range(0, 1)
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		var open: bool = room.doors.has(side)
		var x := half.x * side.x
		for part in spans(half.y, open):
			var start: float = part[0]
			var length: float = part[1]
			if start < -GAP:
				start -= FACE
				length += FACE
			strip(node, "%s%d" % ["left" if side.x < 0 else "right", kind], Vector2(x, start), length, true, random.randi() % 256)
		for i in 1 + int(half.y / 300.0):
			var y := random.randf_range(top + 60.0, half.y - 60.0)
			if not open or absf(y) > GAP + 50.0:
				put(node, "side0" if side.x < 0 else "side1", Vector2(x, y))
		if open:
			line_tunnel(node, random, Vector2(x, 0), Vector2(side))
	for part in spans(half.x, down):
		strip(node, "low%d" % kind, Vector2(part[0], half.y), part[1], false, random.randi() % 256)
	for i in 1 + int(half.x / 350.0):
		var x := random.randf_range(-half.x + 60.0, half.x - 60.0)
		if not down or absf(x) > GAP + 50.0:
			put(node, "side2", Vector2(x, half.y), Vector2(-1.0 if random.randf() < 0.5 else 1.0, 1))
	if down:
		line_tunnel(node, random, Vector2(0, half.y), Vector2.DOWN)

	for corner: Vector2 in [Vector2(-half.x - 12.0, face), Vector2(half.x + 12.0, face), Vector2(-half.x - 10.0, half.y + 10.0), Vector2(half.x + 10.0, half.y + 10.0)]:
		put(node, "clump%d" % random.randi_range(0, 3), corner)

func line_tunnel(node: Node2D, random: RandomNumberGenerator, middle: Vector2, out: Vector2):
	# Moss grows into the doorway, and fades into the dark. Far ones go first
	for i in [2, 1, 0]:
		var shade: float = [1.0, 0.62, 0.34][i]
		for side: float in [-1.0, 1.0]:
			var spot: Vector2 = middle + out * (16.0 + 36.0 * i) + out.orthogonal() * side * (GAP + 10.0)
			put(node, "clump%d" % random.randi_range(0, 3), spot, Vector2(side, 1), Color(shade, shade, shade))

func paint_webs(node: Node2D):
	var random: RandomNumberGenerator = room.new_random(30)
	var half: Vector2 = room.half
	for side: float in [-1.0, 1.0]:
		put(node, "cob%d" % random.randi_range(0, 1), Vector2((half.x - 2.0) * side, -half.y - FACE + 20.0), Vector2(-side, 1))
		put(node, "cob%d" % random.randi_range(0, 1), Vector2((half.x - 2.0) * side, half.y - 2.0), Vector2(-side, -1))

# --- THE GROUND ---

func make_ground() -> Sprite2D:
	var size: Vector2 = room.size
	var pixels := Vector2i(size / 2.0)
	var random: RandomNumberGenerator = room.new_random(5)
	var big := FastNoiseLite.new()
	big.seed = room.room_seed
	big.frequency = 0.02
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 low_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 high_color : source_color;
uniform vec4 beam_color : source_color;
uniform vec2 pixels;
uniform vec3 beam_a;
uniform vec3 beam_b;
uniform vec3 beam_c;
uniform vec4 doors;   // which sides are open: right, down, left, up
const float BAYER[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};

float beam(vec3 info, vec2 spot, float dots) {
	// x = where it starts, y = how wide, z = how bright
	float inside = spot.x - (info.x - spot.y * 0.55);
	float edge = min(inside, info.y - inside);
	float strength = min(edge / 9.0, 1.0) * clamp((pixels.y * 0.86 - spot.y) / 60.0, 0.0, 1.0);
	return strength > dots ? info.z : 0.0;
}

void fragment() {
	vec2 spot = floor(UV * pixels);
	ivec2 cell = ivec2(spot) % 4;
	float dots = (BAYER[cell.y * 4 + cell.x] + 0.5) / 16.0;
	float height = texture(TEXTURE, UV).r + (dots - 0.5) * 0.13;
	vec3 color = height < 0.4 ? low_color.rgb : (height > 0.62 ? high_color.rgb : mid_color.rgb);
	color = mix(color, beam_color.rgb, beam(beam_a, spot, dots));
	color = mix(color, beam_color.rgb, beam(beam_b, spot, dots));
	color = mix(color, beam_color.rgb, beam(beam_c, spot, dots));
	// It gets darker near the walls, most of all under the tall one
	// The doorways stay clear, so the floor runs straight into the tunnel
	vec2 off = abs(spot - pixels / 2.0);
	float across = off.x < 48.0 ? 99.0 : 0.0;
	float along = off.y < 48.0 ? 99.0 : 0.0;
	float edge = pixels.x - 1.0 - spot.x + doors.x * along;
	edge = min(edge, pixels.y - 1.0 - spot.y + doors.y * across);
	edge = min(edge, spot.x + doors.z * along);
	edge = min(edge, spot.y - 4.0 + doors.w * across);
	float shade = 1.0;
	if (edge < 3.0) {
		shade = 0.66;
	} else if (edge < 7.0) {
		shade = (7.0 - edge) / 4.0 > dots ? 0.66 : 0.8;
	} else if (edge < 13.0) {
		shade = (13.0 - edge) / 6.0 > dots ? 0.8 : 1.0;
	}
	COLOR = vec4(color * shade, 1.0);
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("low_color", look.low)
	paint.set_shader_parameter("mid_color", look.mid)
	paint.set_shader_parameter("high_color", look.high)
	paint.set_shader_parameter("beam_color", look.beam)
	paint.set_shader_parameter("pixels", Vector2(pixels))
	var open := []
	for side in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		open.append(1.0 if room.doors.has(side) else 0.0)
	paint.set_shader_parameter("doors", Vector4(open[0], open[1], open[2], open[3]))
	var wide := float(pixels.x)
	paint.set_shader_parameter("beam_a", Vector3(random.randf_range(0.6, 0.95) * wide, random.randf_range(40.0, 60.0), 0.13))
	paint.set_shader_parameter("beam_b", Vector3(random.randf_range(0.3, 0.55) * wide, random.randf_range(14.0, 24.0), 0.09))
	paint.set_shader_parameter("beam_c", Vector3(random.randf_range(1.05, 1.3) * wide, random.randf_range(24.0, 44.0), 0.1))
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = ImageTexture.create_from_image(big.get_image(pixels.x, pixels.y))
	ground.scale = Vector2(2, 2)
	ground.material = paint
	return ground

func paint_details(node: Node2D):
	var random: RandomNumberGenerator = room.new_random(10)
	var much: float = room.area()
	for info: Array in [["pebble", 45.0], ["leaf", 70.0], ["clover", 100.0], ["tuft", 190.0]]:
		for i in int(info[1] * much):
			put(node, "%s%d" % [info[0], random.randi_range(0, 2)], room.spot_inside(random, 26.0), Vector2(-1.0 if random.randf() < 0.5 else 1.0, 1))

func paint_boulders(node: Node2D):
	var rocks: Array = room.boulders.duplicate()
	rocks.sort_custom(func(a, b): return a[0].y < b[0].y)
	for rock: Array in rocks:
		var spot: Vector2 = rock[0]
		# Each one keeps its own shape, even after others get smashed
		var kind := absi(int(spot.x) * 31 + int(spot.y)) % 4
		put(node, "boulder%d_%d" % [nearest(BOULDERS, rock[1] / 2.0), kind % 2], spot, Vector2(-1.0 if kind > 1 else 1.0, 1))

func paint_sticky(node: Node2D):
	for patch: Array in room.sticky:
		put(node, "web%d" % nearest(WEBS, patch[1] / 2.0), patch[0])

func nearest(sizes: Array, wanted: float) -> int:
	var best: int = sizes[0]
	for size: int in sizes:
		if absf(size - wanted) < absf(best - wanted):
			best = size
	return best

func paint_mushrooms(node: Node2D):
	var random: RandomNumberGenerator = room.new_random(60)
	for spot: Vector2 in room.mushrooms:
		put(node, "shroom%d" % random.randi_range(0, 2), spot)

# --- THINGS THAT MOVE ---

func add_flies():
	var random: RandomNumberGenerator = room.new_random(65)
	for i in int(11.0 * room.area()) + 3:
		flies.append([room.spot_inside(random, 60.0), random.randf() * 20.0])

func paint_life(node: Node2D):
	# Somebody lives in those holes. They blink, and they watch you
	var time: float = room.time
	for home: Array in homes:
		var spot: Vector2 = home[0]
		var beat := fmod(time + home[2], 9.0)
		if beat < 0.16 or (beat > 0.3 and beat < 0.42) or beat > 7.6:
			continue
		var aim := Vector2.ZERO
		if room.player != null:
			aim = (spot.direction_to(room.player.global_position) * 3.0 / 2.0).round() * 2.0
		for side: float in [-1.0, 1.0]:
			node.draw_rect(Rect2(spot + aim + Vector2(home[1] * side * 0.5 - 1.0, -2), Vector2(2, 2)), look.eyes)
			if home[1] > 4.0:
				node.draw_rect(Rect2(spot + aim + Vector2(home[1] * side - 1.0, -6), Vector2(2, 2)), look.eyes)

	for fly: Array in flies:
		var t: float = time * 0.5 + fly[1]
		var spot: Vector2 = fly[0] + Vector2(sin(t) * 46.0 + sin(t * 2.3) * 14.0, cos(t * 1.4) * 30.0)
		var glow := clampf(sin(t * 2.7) * 1.6 + 0.5, 0.0, 1.0)
		if glow <= 0.0:
			continue
		spot = (spot / 2.0).round() * 2.0
		Juice.dot(node, spot, 7.0, Color(look.fly, 0.22 * glow))
		node.draw_rect(Rect2(spot - Vector2(2, 1), Vector2(4, 2)), Color(look.fly.lightened(0.35), glow))
