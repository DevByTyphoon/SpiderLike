extends Node

const MAX_DECALS := 220

# Every sound is a list of versions, and a random one plays each time.
# A version is [file, how much louder or quieter, seconds of silence to skip at the start]
# A fourth number changes the pitch, so recordings that don't match can sit together
var sounds := {
	"swing": [[preload("res://Assets/Sound/Swing.wav"), 0.0, 0.0]],
	"hit": [[preload("res://Assets/Sound/Attack.wav"), 0.0, 0.0]],
	"kill": [[preload("res://Assets/Sound/Kill.wav"), 0.0, 0.0]],
	"player_death": [[preload("res://Assets/Sound/DeathV2.wav"), 0.0, 0.0]],
	"death_menu": [[preload("res://Assets/Sound/DeathMenu.mp3"), 0.0, 0.0]],
	"player_squish": [[preload("res://Assets/Sound/PlayerDeath.mp3"), 2.0, 0.06]],
	"dash": [[preload("res://Assets/Sound/Dash.mp3"), 9.0, 0.06]],
	"step": [
		[preload("res://Assets/Sound/Step1.mp3"), 6.0, 0.02, 0.9],
		[preload("res://Assets/Sound/Step2.mp3"), 1.5, 0.02, 1.25],
		[preload("res://Assets/Sound/Step3.mp3"), 16.0, 0.18, 0.92],
	],
	# These two loop for as long as you're hurt
	"low_health": [[preload("res://Assets/Sound/lowhp.mp3"), -10.0, 0.0]],
	"lethal_health": [[preload("res://Assets/Sound/lethalhp.mp3"), -6.0, 0.0]],
	"bite": [
		[preload("res://Assets/Sound/Bite1.mp3"), -3.0, 0.045],
		[preload("res://Assets/Sound/Bite2.mp3"), 0.0, 0.025],
		[preload("res://Assets/Sound/Bite3.mp3"), 0.0, 0.02],
	],
	"enemy_hit": [
		[preload("res://Assets/Sound/Hit1.mp3"), 8.0, 0.02],
		[preload("res://Assets/Sound/Hit2.mp3"), 8.0, 0.02],
		[preload("res://Assets/Sound/Hit3.mp3"), 1.0, 0.175],
	],
	"enemy_death": [
		[preload("res://Assets/Sound/EnemyDeath1.mp3"), 10.0, 0.02],
		[preload("res://Assets/Sound/EnemyDeath2.mp3"), 9.0, 0.02],
		[preload("res://Assets/Sound/EnemyDeath3.mp3"), 3.0, 0.02],
	],
	"slam": [
		[preload("res://Assets/Sound/Slam.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/Slam2.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/Slam3.wav"), -3.0, 0.0],
	],
	"web_get": [[preload("res://Assets/Sound/CoinGet.wav"), -8.0, 0.0]],
	"heart_get": [[preload("res://Assets/Sound/HeartGet.wav"), 4.0, 0.0]],
	"item_get": [[preload("res://Assets/Sound/ItemGet.wav"), -3.0, 0.0]],
	"buy": [[preload("res://Assets/Sound/Buy.wav"), -3.0, 0.0]],
	"cant_afford": [[preload("res://Assets/Sound/Cant_afford.wav"), -6.0, 0.0]],
	"rank_up": [[preload("res://Assets/Sound/RankUp.wav"), -5.0, 0.0]],
	"button_click": [[preload("res://Assets/Sound/ButtonClick.wav"), -6.0, 0.0]],
	"menu_move": [
		[preload("res://Assets/Sound/MenuButtons.wav"), -8.0, 0.0],
		[preload("res://Assets/Sound/MenuButtons2.wav"), -8.0, 0.0],
		[preload("res://Assets/Sound/MenuButtons3.wav"), -10.0, 0.0],
	],
	"run_start": [
		[preload("res://Assets/Sound/RunStart.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/RunStart2.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/RunStart3.wav"), -3.0, 0.0],
	],
}
var last_version := {}

# After you die, only these sounds can play
const DEATH_SOUNDS := ["player_death", "player_squish", "death_menu"]
var hushed := false

var shake_amount := 0.0
var punch := 0.0
var last_camera
var base_zoom := Vector2.ONE

var freezing := false
var game_speed := 1.0
var freeze_ended := 0
var calm_until := 0
var last_played := {}
var decals := []
var corpses := []
var last_kill := Vector2.ZERO
var pull_back := 0.0   # the camera backs up a little while you sprint
var bright := CanvasItemMaterial.new()

const SAVE_FILE := "user://spiderlike.cfg"
var settings := {"volume": 0.8, "shake": 1.0, "fullscreen": false, "difficulty": 1}
var records := {"floor": 0, "rooms": 0, "kills": 0}
var skip_title := false

# Your style rank. Enemies fight harder as it climbs
var heat := 0

var shrink: Curve
var screen: ColorRect
var hurt_flash := 0.0
var last_health := 0
var time := 0.0

# Every spider shares this one, so the graphics card only prepares it once
var flash_shader: Shader

func flash_paint() -> ShaderMaterial:
	if flash_shader == null:
		flash_shader = Shader.new()
		flash_shader.code = """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint.rgb, amount);
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = flash_shader
	return paint

func _ready():
	# Anything drawn with this ignores the darkness, so it seems to glow
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	shrink = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.5, 0.8))
	shrink.add_point(Vector2(1, 0))
	make_dot()
	make_bullets()
	make_screen()
	load_game()

# --- SAVING ---

func load_game():
	var file := ConfigFile.new()
	if file.load(SAVE_FILE) == OK:
		for key in settings:
			settings[key] = file.get_value("settings", key, settings[key])
		for key in records:
			records[key] = file.get_value("records", key, records[key])
	apply_settings()

func save_game():
	var file := ConfigFile.new()
	for key in settings:
		file.set_value("settings", key, settings[key])
	for key in records:
		file.set_value("records", key, records[key])
	file.save(SAVE_FILE)

func apply_settings():
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	var full := DisplayServer.WINDOW_MODE_FULLSCREEN
	var is_full := DisplayServer.window_get_mode() == full
	if settings.fullscreen and not is_full:
		DisplayServer.window_set_mode(full)
	elif not settings.fullscreen and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _process(delta):
	time += delta
	update_aim()
	update_camera(delta)
	update_screen(delta)

# --- CAMERA ---

func update_camera(delta):
	shake_amount = move_toward(shake_amount, 0.0, 3.5 * delta)
	punch = lerpf(punch, 0.0, 1.0 - exp(-9.0 * delta))
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	if camera != last_camera:
		last_camera = camera
		base_zoom = camera.zoom
	var strength: float = shake_amount * shake_amount * 16.0 * settings.shake
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength
	camera.zoom = base_zoom * (1.0 + punch * 0.06) * (1.0 - pull_back * 0.05)

func shake(amount: float):
	shake_amount = minf(shake_amount + amount, 1.0)
	if amount >= 0.7:
		punch = 1.0

# --- TIME ---

func freeze(seconds: float):
	# In big fights, leave a gap between small freezes so it never stutters
	var too_soon := Time.get_ticks_msec() - freeze_ended < 70
	if freezing or (too_soon and seconds < 0.1) or Time.get_ticks_msec() < calm_until:
		return
	freezing = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(seconds, true, false, true).timeout
	freezing = false
	update_speed()
	freeze_ended = Time.get_ticks_msec()

func calm(seconds: float):
	# Moves that hit dozens of times skip the freezes, or they would stutter
	calm_until = Time.get_ticks_msec() + int(seconds * 1000.0)

func slow(speed: float, seconds: float):
	game_speed = speed
	update_speed()
	await get_tree().create_timer(seconds, true, false, true).timeout
	game_speed = 1.0
	update_speed()

# Holding Q or F slows time. The player calls aim() every frame while it lasts,
# so if that ever stops, time goes back to normal by itself
const AIM_SPEED := 0.2
var aim_speed := 1.0
var aim_until := 0
var last_tick := 0

func aim():
	aim_until = Time.get_ticks_msec() + 250

func stop_aim(right_now := false):
	aim_until = 0
	if right_now:
		aim_speed = 1.0
		update_speed()

func update_aim():
	# Counts in real time, because game time is the thing that's changing
	var now := Time.get_ticks_msec()
	var passed := minf((now - last_tick) / 1000.0, 0.05)
	last_tick = now
	var goal := AIM_SPEED if now < aim_until else 1.0
	if aim_speed != goal:
		aim_speed = move_toward(aim_speed, goal, passed * 9.0)
		update_speed()

func update_speed():
	if not freezing:
		Engine.time_scale = minf(game_speed, aim_speed)

func bolt(from: Vector2, to: Vector2):
	# A jagged streak of lightning
	var line := Line2D.new()
	var side := (to - from).normalized().orthogonal()
	for i in 8:
		var wiggle := 0.0 if i == 0 or i == 7 else randf_range(-14.0, 14.0)
		line.add_point(from.lerp(to, i / 7.0) + side * wiggle)
	line.width = 6.0
	line.default_color = Color("fff6a0")
	line.material = bright
	line.z_index = 3
	get_tree().current_scene.add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "width", 0.0, 0.18)
	tween.tween_callback(line.queue_free)

func finale():
	# The last kill of a room plays out in slow motion
	game_speed = 0.25
	update_speed()
	punch = 2.5
	play("kill", 0.5)
	await get_tree().create_timer(0.7, true, false, true).timeout
	game_speed = 1.0
	update_speed()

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
	bullets = load("res://Scripts/bullets.gd").new()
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

# --- PARTICLES ---

func burst(spot: Vector2, direction: Vector2, amount: int, color: Color, spread := 35.0, power := 1.0):
	var scene := get_tree().current_scene
	if scene == null:
		return
	var shades := Gradient.new()
	shades.set_color(0, color.darkened(0.3))
	shades.set_color(1, color.lightened(0.3))

	var p := CPUParticles2D.new()
	p.position = spot
	p.direction = direction
	p.spread = spread
	p.amount = maxi(amount, 1)
	p.color_initial_ramp = shades
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.55
	p.lifetime_randomness = 0.4
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 120.0 * power
	p.initial_velocity_max = 620.0 * power
	p.damping_min = 700.0 * power
	p.damping_max = 1100.0 * power
	p.scale_amount_min = 3.0
	p.scale_amount_max = 9.0
	p.scale_amount_curve = shrink
	p.finished.connect(p.queue_free)
	scene.add_child(p)

	# Colorful bursts are blood, and gray ones are only dust
	if color.s < 0.25:
		return
	if amount >= 6:
		spark(spot, direction, clampf(power, 0.6, 1.6))
		splat(spot, direction, color, clampf(amount / 14.0, 0.4, 2.0))
	if amount >= 20:
		throw_legs(spot, color)

func spark(spot: Vector2, direction: Vector2, size: float):
	for i in 4:
		var angle := direction.angle() + PI / 4.0 + PI / 2.0 * i + randf_range(-0.3, 0.3)
		var out := Vector2.RIGHT.rotated(angle)
		var line := Line2D.new()
		line.add_point(out * 8.0)
		line.add_point(out * randf_range(34.0, 58.0) * size)
		line.width = 6.0
		line.default_color = Color.WHITE
		line.material = bright
		line.position = spot
		line.z_index = 3
		line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().current_scene.add_child(line)
		var tween := line.create_tween().set_parallel()
		tween.tween_property(line, "position", spot + out * 26.0 * size, 0.12)
		tween.tween_property(line, "width", 0.0, 0.12)
		tween.chain().tween_callback(line.queue_free)

func ring(spot: Vector2, radius: float, color: Color):
	var line := Line2D.new()
	for i in 32:
		line.add_point(Vector2.RIGHT.rotated(TAU * i / 32.0) * radius)
	line.closed = true
	line.width = 12.0
	line.default_color = color
	line.material = bright
	line.position = spot
	line.scale = Vector2(0.3, 0.3)
	line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().current_scene.add_child(line)
	var tween := line.create_tween().set_parallel()
	tween.tween_property(line, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(line, "width", 0.0, 0.25)
	tween.chain().tween_callback(line.queue_free)

func ghost(source: Node2D, color := Color.WHITE):
	var g := source.duplicate() as Node2D
	g.transform = source.global_transform
	g.modulate = Color(color, 0.5)
	get_tree().current_scene.add_child(g)
	var fade := g.create_tween()
	fade.tween_property(g, "modulate:a", 0.0, 0.25)
	fade.tween_callback(g.queue_free)

# --- THINGS LEFT ON THE FLOOR ---

func get_room() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var ground := scene.get_node_or_null("Floor")
	if ground == null or ground.get_child_count() == 0:
		return null
	return ground.get_child(-1)

func get_holder() -> Node:
	var room := get_room()
	if room != null:
		return room.get_node_or_null("Decals")

	# Test scenes have no rooms, so give them a plain floor to draw on
	var scene := get_tree().current_scene
	if scene == null or scene.has_node("Floor"):
		return null
	var holder := scene.get_node_or_null("TestFloor")
	if holder == null:
		holder = Node2D.new()
		holder.name = "TestFloor"
		holder.z_index = -1
		scene.add_child(holder)
	return holder

func add_decal(decal: Node2D) -> bool:
	var holder := get_holder()
	if holder == null:
		decal.free()
		return false
	holder.add_child(decal)
	decals.append(decal)
	while decals.size() > MAX_DECALS:
		var oldest = decals.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	return true

func splat(spot: Vector2, direction: Vector2, color: Color, size: float):
	add_blob(spot, 13.0 * size, color)
	for i in 2 + int(size * 2.0):
		var way := direction.rotated(randf_range(-0.9, 0.9))
		add_blob(spot + way * randf_range(18.0, 60.0) * size, randf_range(3.0, 7.0) * size, color)

func add_blob(spot: Vector2, radius: float, color: Color):
	var points := PackedVector2Array()
	for i in 10:
		points.append(Vector2.RIGHT.rotated(TAU * i / 10.0) * radius * randf_range(0.65, 1.25))
	var blob := Polygon2D.new()
	blob.polygon = points
	blob.color = Color(color.darkened(0.5), 0.75)
	blob.position = spot
	add_decal(blob)

func throw_legs(spot: Vector2, color: Color):
	for i in 2:
		var leg := Line2D.new()
		leg.add_point(Vector2(-14, 0))
		leg.add_point(Vector2(0, -7))
		leg.add_point(Vector2(16, 3))
		leg.width = 4.0
		leg.default_color = color.darkened(0.65)
		leg.position = spot
		leg.rotation = randf() * TAU
		leg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		if not add_decal(leg):
			return
		var landing := spot + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 130.0)
		var tween := leg.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(leg, "position", landing, 0.45)
		tween.tween_property(leg, "rotation", leg.rotation + randf_range(-9.0, 9.0), 0.45)

func corpse(body: Node2D, push: Vector2, leg_color: Color, dark: Color, big := 1.4):
	# Spiders curl up when they die, so the legs fold in under the body
	var remains := Node2D.new()
	remains.position = body.global_position
	remains.rotation = body.global_rotation
	remains.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var curled := Node2D.new()
	curled.scale = Vector2.ONE * big / 1.4
	curled.draw.connect(paint_curled.bind(curled, leg_color.darkened(0.35), dark, randi()))
	remains.add_child(curled)

	var look := body.get_node("Look").duplicate(0) as Node2D
	look.material = null
	look.position = Vector2.ZERO
	look.rotation = 0.0
	look.scale = Vector2.ONE * big
	look.modulate = Color(0.5, 0.45, 0.5)
	for part in look.get_children():
		part.use_parent_material = false
		part.position = Vector2.ZERO
		part.rotation = 0.0
		part.scale = Vector2.ONE
	remains.add_child(look)

	if not add_decal(remains):
		return
	corpses.append(remains)
	while corpses.size() > 40:
		var oldest = corpses.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	# Flips onto its back, and the legs kick a few times before they fold in
	var flip := look.create_tween()
	flip.tween_property(look, "scale:y", -big, 0.22).set_trans(Tween.TRANS_SINE)
	curled.scale *= 1.7
	var fold := curled.create_tween()
	for i in 4:
		fold.tween_property(curled, "rotation", 0.22 if i % 2 == 0 else -0.22, 0.06)
	fold.parallel().tween_property(curled, "scale", Vector2.ONE * big / 1.4, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fold.tween_property(curled, "rotation", 0.0, 0.1)

	var landing := remains.position + push.limit_length(700.0) * 0.16
	var room = get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(40, 40)
		landing = landing.clamp(-limit, limit)
	var tween := remains.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(remains, "position", landing, 0.5)
	tween.tween_property(remains, "rotation", remains.rotation + randf_range(-3.5, 3.5), 0.5)

func paint_curled(node: Node2D, color: Color, dark: Color, legs_seed: int):
	var random := RandomNumberGenerator.new()
	random.seed = legs_seed
	var hips := [16.0, 9.0, 2.0, -5.0]
	var lean := [7.0, 2.0, -3.0, -8.0]
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var hip := Vector2(hips[i], 9.0 * side)
			var knee := Vector2(hips[i] + lean[i], random.randf_range(21.0, 27.0) * side)
			var tip := Vector2(hips[i] + lean[i] * 2.2, random.randf_range(11.0, 16.0) * side)
			var points := PackedVector2Array([hip, knee, tip])
			node.draw_polyline(points, dark, 8.0)
			node.draw_polyline(points, color, 4.0)

func drip(spot: Vector2, color: Color):
	# A little trail from anything that is badly hurt. It fades by itself
	var holder := get_holder()
	if holder == null:
		return
	var points := PackedVector2Array()
	var radius := randf_range(2.5, 5.0)
	for i in 7:
		points.append(Vector2.RIGHT.rotated(TAU * i / 7.0) * radius * randf_range(0.7, 1.2))
	var drop := Polygon2D.new()
	drop.polygon = points
	drop.color = Color(color.darkened(0.4), 0.8)
	drop.position = spot + Vector2(randf_range(-8, 8), randf_range(-8, 8))
	holder.add_child(drop)
	var tween := drop.create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(drop, "modulate:a", 0.0, 1.0)
	tween.tween_callback(drop.queue_free)

func land(spot: Vector2):
	ring(spot, 48.0, Color(0.75, 0.75, 0.75, 0.5))
	burst(spot, Vector2.UP, 10, Color.LIGHT_GRAY, 180.0, 0.5)

func landing_mark(spot: Vector2, radius: float, seconds: float) -> Node2D:
	# A red circle that fills up. Be somewhere else when it's full
	var holder := get_holder()
	if holder == null:
		return null
	var red := Color("ff4030")
	var mark := Node2D.new()
	mark.position = spot
	mark.material = bright
	mark.draw.connect(func():
		mark.draw_circle(Vector2.ZERO, radius, Color(red, 0.14))
		mark.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(red, 0.8), 4.0))
	var inside := Node2D.new()
	inside.material = bright
	inside.scale = Vector2(0.05, 0.05)
	inside.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	inside.draw.connect(func(): inside.draw_circle(Vector2.ZERO, radius, Color(red, 0.3)))
	mark.add_child(inside)
	holder.add_child(mark)
	var tween := mark.create_tween()
	tween.tween_property(inside, "scale", Vector2.ONE, seconds)
	tween.tween_interval(0.1)
	tween.tween_callback(mark.queue_free)
	return mark

func ember(spot: Vector2, color: Color):
	var bit := Polygon2D.new()
	bit.polygon = PackedVector2Array([Vector2(-3, -3), Vector2(3, -3), Vector2(3, 3), Vector2(-3, 3)])
	bit.color = color.lightened(randf_range(0.0, 0.4))
	bit.material = bright
	bit.z_index = 3
	bit.position = spot + Vector2(randf_range(-34, 34), randf_range(-26, 26))
	bit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().current_scene.add_child(bit)
	var tween := bit.create_tween().set_parallel()
	tween.tween_property(bit, "position", bit.position + Vector2(randf_range(-14, 14), -60), 0.6)
	tween.tween_property(bit, "scale", Vector2.ZERO, 0.6)
	tween.chain().tween_callback(bit.queue_free)

func crack(spot: Vector2, radius: float):
	# Broken ground that stays where you slammed
	var broken := Node2D.new()
	broken.position = spot
	var lines := []
	for i in 9:
		var way := TAU * i / 9.0 + randf_range(-0.25, 0.25)
		var points := PackedVector2Array([Vector2.RIGHT.rotated(way) * 12.0])
		for j in 4:
			way += randf_range(-0.4, 0.4)
			points.append(points[-1] + Vector2.RIGHT.rotated(way) * radius * randf_range(0.12, 0.22))
		lines.append(points)
	broken.draw.connect(func():
		broken.draw_circle(Vector2.ZERO, 26.0, Color(0, 0, 0, 0.35))
		for points in lines:
			broken.draw_polyline(points, Color(0, 0, 0, 0.45), 4.0))
	add_decal(broken)

func streaks(spot: Vector2, way: Vector2, far: float, color: Color):
	# Speed lines along the path of a lunge
	for i in 9:
		var line := Line2D.new()
		var start := spot + way.orthogonal() * randf_range(-42.0, 42.0) + way * randf_range(-30.0, far * 0.5)
		line.add_point(Vector2.ZERO)
		line.add_point(way * randf_range(60.0, 150.0))
		line.width = randf_range(2.0, 5.0)
		line.default_color = Color(color.lightened(0.4), 0.8)
		line.material = bright
		line.position = start
		line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		get_tree().current_scene.add_child(line)
		var tween := line.create_tween().set_parallel()
		tween.tween_property(line, "position", start + way * far * 0.5, 0.25).set_ease(Tween.EASE_OUT)
		tween.tween_property(line, "width", 0.0, 0.25)
		tween.chain().tween_callback(line.queue_free)

func gather(spot: Vector2, color: Color):
	# A streak of light pulled in toward a charging spider
	var out := Vector2.RIGHT.rotated(randf() * TAU)
	var line := Line2D.new()
	line.add_point(Vector2.ZERO)
	line.add_point(out * 16.0)
	line.width = 3.0
	line.default_color = color
	line.material = bright
	line.position = spot + out * randf_range(70.0, 100.0)
	line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().current_scene.add_child(line)
	var tween := line.create_tween().set_parallel().set_ease(Tween.EASE_IN)
	tween.tween_property(line, "position", spot + out * 22.0, 0.2).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(line, "width", 0.0, 0.2)
	tween.chain().tween_callback(line.queue_free)

# --- SCREEN EDGES ---

func make_screen():
	var layer := CanvasLayer.new()
	add_child(layer)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float red = 0.0;
uniform float focus = 0.0;
void fragment() {
	float edge = smoothstep(0.45, 1.05, distance(UV, vec2(0.5)) * 1.4);
	vec3 shade = mix(vec3(0.03, 0.02, 0.04), vec3(0.75, 0.04, 0.08), red);
	COLOR = vec4(shade, edge * max(mix(0.3, 0.85, red), focus * 0.8));
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	screen = ColorRect.new()
	screen.material = paint
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

const LOW_HEALTH := 3
var danger := ""
var danger_player: AudioStreamPlayer

func update_danger(health: int):
	# Loops a warning while you're hurt. It pauses by itself when the game does
	var wanted := ""
	if health == 1:
		wanted = "lethal_health"
	elif health > 1 and health <= LOW_HEALTH:
		wanted = "low_health"
	if hushed:
		wanted = ""
	if wanted == danger:
		return
	danger = wanted
	if is_instance_valid(danger_player):
		danger_player.queue_free()
	danger_player = null
	if wanted == "":
		return
	var version: Array = sounds[wanted][0]
	var stream = version[0]
	stream.loop = true
	danger_player = AudioStreamPlayer.new()
	danger_player.stream = stream
	danger_player.volume_db = version[1]
	add_child(danger_player)
	danger_player.play()

func update_screen(delta):
	hurt_flash = move_toward(hurt_flash, 0.0, 2.0 * delta)
	var red := hurt_flash
	var player = get_tree().get_first_node_in_group("player")
	update_danger(player.health if player else 0)
	if player:
		if player.health < last_health:
			hurt_flash = 1.0
		last_health = player.health
		if player.health == 1:
			red = maxf(red, 0.4 + 0.2 * sin(time * 6.0))
	screen.material.set_shader_parameter("red", red)
	# The edges close in while you aim
	screen.material.set_shader_parameter("focus", (1.0 - aim_speed) / (1.0 - AIM_SPEED))

# --- SOUND ---

func hush():
	# Cut off everything that is playing, and keep it quiet until the next run
	hushed = true
	for s in get_children():
		if s is AudioStreamPlayer:
			s.queue_free()

func stop(sound: String):
	for s in get_children():
		if s is AudioStreamPlayer and s.get_meta("sound", "") == sound:
			s.queue_free()

# Steady sounds always play at the same pitch
func play(sound: String, pitch := 1.0, volume := 0.0, steady := false):
	if hushed and sound not in DEATH_SOUNDS:
		return
	# The same sound twice in one instant only makes it louder and harsher
	var now := Time.get_ticks_msec()
	if now - last_played.get(sound, -100) < 30:
		return
	last_played[sound] = now

	# Pick a version, but never the same one twice in a row
	var versions: Array = sounds[sound]
	var pick := randi() % versions.size()
	if versions.size() > 1 and pick == last_version.get(sound, -1):
		pick = (pick + 1) % versions.size()
	last_version[sound] = pick
	var version: Array = versions[pick]

	var s := AudioStreamPlayer.new()
	s.stream = version[0]
	s.set_meta("sound", sound)
	s.pitch_scale = pitch if steady else pitch * randf_range(0.92, 1.08)
	if version.size() > 3:
		s.pitch_scale *= version[3]
	s.volume_db = volume + version[1]
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.finished.connect(s.queue_free)
	add_child(s)
	s.play(version[2])
