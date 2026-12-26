extends "res://Scripts/Juice/juice_time.gd"
# The bullet list, and quick ways to draw dots.
# It is one part of juice.gd. The parts stack up, and this one can use everything in the parts before it.

# --- FAST DRAWING ---

# draw_circle builds a 64-sided shape every time, which is very slow when
# hundreds are drawn every frame. This stamps one picture of a circle instead
const DOT_SIZE := 64
var dot_picture: ImageTexture

func make_dot():
	var picture := Image.create_empty(DOT_SIZE, DOT_SIZE, false, Image.FORMAT_RGBA8)
	var middle := Vector2.ONE * (DOT_SIZE - 1) / 2.0
	for x in DOT_SIZE:
		for y in DOT_SIZE:
			var inside := Vector2(x, y).distance_to(middle) <= DOT_SIZE / 2.0
			picture.set_pixel(x, y, Color.WHITE if inside else Color(1, 1, 1, 0))
	dot_picture = ImageTexture.create_from_image(picture)

func dot(node: CanvasItem, spot: Vector2, radius: float, color: Color):
	var half := Vector2(radius, radius)
	node.draw_texture_rect(dot_picture, Rect2(spot - half, half * 2.0), false, color)

# --- BULLETS ---

const BULLET_COLORS := [
	[Color("5a1c0c"), Color("ff7a2c"), Color("fff0c0")],   # hair
	[Color("4a0418"), Color("ff2850"), Color("ffd8e0")],   # blood
	[Color("40204a"), Color("e070ff"), Color("ffffff")],   # pale, a bit bigger
	[Color("24380c"), Color("a0e030"), Color("f8ffd0")],   # venom
	[Color("6a4a08"), Color("ffd24a"), Color("ffffff")],   # yours
]
var bullet_pictures := []
var bullets

func make_bullets():
	# A dark edge, a bright color, and a white middle, so they show up on any floor
	for colors in BULLET_COLORS:
		var picture := Image.create_empty(24, 24, false, Image.FORMAT_RGBA8)
		for x in 24:
			for y in 24:
				var far := Vector2(x, y).distance_to(Vector2(11.5, 11.5)) / 12.0
				var color := Color(0, 0, 0, 0)
				if far <= 0.45:
					color = colors[2]
				elif far <= 0.78:
					color = colors[1]
				elif far <= 1.0:
					color = colors[0]
				picture.set_pixel(x, y, color)
		bullet_pictures.append(ImageTexture.create_from_image(picture))

func get_bullets():
	if is_instance_valid(bullets) and not bullets.is_queued_for_deletion():
		return bullets
	var scene := get_tree().current_scene
	if scene == null:
		return null
	bullets = load("res://Scripts/Attacks/bullets.gd").new()
	scene.add_child(bullets)
	return bullets

func fire(spot: Vector2, move: Vector2, kind := 0, turn := 0.0, life := 7.0):
	var holder = get_bullets()
	if holder != null:
		holder.add(spot, move, kind, turn, life)

func fire_ring(spot: Vector2, count: int, speed: float, kind := 0, angle := 0.0, turn := 0.0, life := 7.0, from := 20.0):
	for i in count:
		var way := Vector2.RIGHT.rotated(angle + TAU * i / count)
		fire(spot + way * from, way * speed, kind, turn, life)

func wipe_bullets(spot: Vector2, radius: float, reflect := false):
	if is_instance_valid(bullets):
		bullets.wipes.append([spot, radius, reflect])

# The list of enemies, looked up once per physics step instead of by every enemy
var enemy_list := []
var listed_at := -1

func get_enemies() -> Array:
	var now := Engine.get_physics_frames()
	if now != listed_at:
		listed_at = now
		enemy_list = get_tree().get_nodes_in_group("enemies")
	return enemy_list
