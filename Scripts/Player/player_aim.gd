extends "res://Scripts/Player/player_combos.gd"
# Aiming and shooting webs and bristles.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- ATTACKS ---

var charge_buffer := 0.0

# --- MORE MOVES ---
# Web (Q) yanks an enemy to you.  Bristles (F) is a shotgun blast of hairs.
# Counter (Space) blocks one hit and throws it back.

const Web := preload("res://Scripts/Attacks/web.gd")

@export var web_cooldown := 1.6
@export var bristle_count := 9

var web_wait := 0.0

# --- AIMING ---
# Tap Q or F to fire right away. Hold to slow time and aim, then let go.

const AIM_AFTER := 0.12  # hold longer than this and it counts as aiming
const AIM_LIMIT := 1.5   # real seconds of slow motion before it fires by itself
const FOCUS_TIME := 0.7  # how long bristles take to squeeze into a tight cone
const WEB_REACH := 680.0

var aiming := ""
var aim_time := 0.0

# Slow motion runs on focus. It refills slowly, and faster when you kill
const FOCUS_REFILL := 0.14
const FOCUS_KILL := 0.12
var focus := AIM_LIMIT

func start_aim(what: String):
	aiming = what
	aim_time = 0.0
	charging = false
	buffer_left = 0.0
	charge_buffer = 0.0
	update_aim()

func end_aim():
	aiming = ""
	Juice.stop_aim()

func update_aim():
	if is_busy():
		# Starting a spin while you aim bristles turns it into a Storm
		var storm: bool = aiming == "bristles" and sweep_left > 0.0 and not storming
		end_aim()
		if storm:
			start_storm()
		return

	# This counts real time, so the slow motion doesn't stretch it
	var was_aimed := aim_time >= AIM_AFTER
	aim_time += 1.0 / Engine.physics_ticks_per_second
	var aimed := aim_time >= AIM_AFTER
	if aimed:
		$Body.rotation = get_aim()
		if focus > 0.0:
			focus -= 1.0 / Engine.physics_ticks_per_second
			Juice.aim()
		else:
			Juice.stop_aim()
		if not was_aimed:
			Juice.play("swing", 0.45, -8.0)

	if Input.is_action_pressed(aiming) and not Input.is_action_just_pressed("bite") and aim_time < AIM_LIMIT:
		return
	var what := aiming
	end_aim()
	if what == "web":
		shoot_web(aimed)
	else:
		shoot_bristles(aimed)

func get_aim() -> float:
	return (get_global_mouse_position() - global_position).angle()

func get_focus() -> float:
	return clampf((aim_time - AIM_AFTER) / FOCUS_TIME, 0.0, 1.0)

func bristle_spread(focus: float) -> float:
	return lerpf(0.45, 0.13, focus)

func bristle_life(focus: float) -> float:
	return lerpf(0.24, 0.46, focus)

func draw_aim():
	if aiming == "" or aim_time < AIM_AFTER:
		return
	var way := Vector2.RIGHT.rotated(get_aim())
	var color := Color("f4eee0") if aiming == "web" else GOLD
	if aiming == "web":
		draw_web_aim(way, color)
	else:
		# The cone shows exactly where the hairs will go
		var focus := get_focus()
		var spread := bristle_spread(focus)
		var reach := 36.0 + Bristle.SPEED * bristle_life(focus)
		var cone := PackedVector2Array([way * 36.0])
		for i in 13:
			cone.append(way.rotated(lerpf(-spread, spread, i / 12.0)) * reach)
		draw_colored_polygon(cone, Color(color, 0.1 + 0.14 * focus))
		cone.append(way * 36.0)
		draw_polyline(cone, Color(color, 0.5 + 0.5 * focus), 4.0)

	# This ring is how much slow motion you have left
	var left := clampf(focus / AIM_LIMIT, 0.0, 1.0)
	draw_arc(Vector2.ZERO, 58.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, color, 5.0)

func draw_web_aim(way: Vector2, color: Color):
	# Find the first enemy on the line
	var reach := WEB_REACH
	var target = null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var gap: Vector2 = enemy.global_position - global_position
		var along := gap.dot(way)
		if not enemy.dead and not enemy.buried and along > 20.0 and along < reach and absf(gap.cross(way)) < 28.0 + enemy.girth:
			reach = along
			target = enemy

	# Dashes slide along the line, and stop at the wall
	var room = Juice.get_room()
	var spot := 40.0 + fmod(Time.get_ticks_msec() * 0.15, 26.0)
	while spot < reach - 14.0:
		if room != null and "half" in room:
			var place: Vector2 = global_position + way * spot
			if absf(place.x) > room.half.x or absf(place.y) > room.half.y:
				break
		draw_line(way * spot, way * (spot + 13.0), Color(color, 0.8), 4.0)
		spot += 26.0
	if target != null:
		var middle: Vector2 = target.global_position - global_position
		draw_arc(middle, 34.0, 0.0, TAU, 24, GOLD, 5.0)
		Juice.dot(self, middle, 32.0, Color(GOLD, 0.15))

func shoot_web(aimed := false):
	web_wait = web_cooldown * style_speed
	charging = false
	$Body.rotation = get_aim() if aimed else aim_at_enemy(460.0, 24.0)
	var web := Web.new()
	if aimed:
		web.far = WEB_REACH
		web.speed = 2000.0
	web_out = web
	web.owner_spider = self
	web.way = Vector2.RIGHT.rotated($Body.rotation)
	web.position = global_position + web.way * 44.0
	get_tree().current_scene.add_child(web)
	kick_speed = -220.0
	sprite.scale = rest_scale * Vector2(0.8, 1.2)
	Juice.play("swing", 1.7, -4.0)

func on_yank(enemy):
	# It lands right in front of you, set up for a Crunch or a Slam
	combo = 2
	combo_left = 1.0
	enemy.velocity = Vector2.ZERO
	enemy.state_left = 0.9
	Juice.land(enemy.global_position)

func shoot_bristles(aimed := false):
	stop_moving()
	since_bristles = 0.0
	bristle_wait = bristle_cooldown * style_speed
	charging = false
	$Body.rotation = get_aim() if aimed else aim_at_enemy(240.0, 20.0)
	var focus := get_focus() if aimed else 0.0
	var wide := bristle_spread(focus)
	var life := bristle_life(focus)
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	for i in bristle_count:
		var spread := lerpf(-wide, wide, float(i) / maxi(bristle_count - 1, 1))
		shoot_hair(forward.rotated(spread + randf_range(-0.04, 0.04) * (1.0 - focus)), "bristles", life)
		if two_way:
			shoot_hair(-forward.rotated(spread), "bristles", life)
	# The blast throws you backward, so it's an attack and an escape
	velocity = -forward * 720.0
	kick_speed = -340.0
	sprite.scale = rest_scale * Vector2(0.6, 1.45)
	Juice.play("swing", 0.9)
	Juice.play("hit", 1.5, -6.0)
	Juice.shake(0.55)
	Juice.burst(global_position + forward * 40.0, forward, 18, Color.LIGHT_GRAY, 35.0, 1.2)

# --- LOOKS ---

var kick_speed := 0.0
