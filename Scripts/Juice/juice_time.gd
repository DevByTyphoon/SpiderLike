extends "res://Scripts/Juice/juice_sound.gd"
# Freezes, slow motion, and the camera.
# It is one part of juice.gd. The parts stack up, and this one can use everything in the parts before it.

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
