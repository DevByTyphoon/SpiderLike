extends "res://Scripts/jumping_spider.gd"
# HOLLOWFANG, Elder of the Old Burrow. The boss of the second floor.
#
#   pounce = rears up, jumps on you, and hair flies out where he lands
#   swipe  = slams its front legs down if you're in front of it
#   kick   = throws a cloud of itchy hairs if you hide behind it
#   hiss   = shoves you back and calls his young
#   casts  = stands still and fills the room with hairs. The patterns are in cast()
#
# Phase 2: he pounces twice, and the floor stays cracked and burning
# Phase 3: he pounces three times, and sheds clouds of hair across the arena
#
# Bait a pounce into a boulder and he breaks his own guard.
# Heavy hits (Crunch, Sweep, Slam, lunges, Counters) crack its guard.
# Break it, and it's stunned and takes extra damage.

const Fissure := preload("res://Scripts/fissure.gd")
const Cloud := preload("res://Scripts/hair_cloud.gd")

@export var turn_speed := 2.1
@export var guard := 5            # heavy hits it takes to stun it
@export var stun_time := 2.0
@export var swipe_time := 0.45
@export var swipe_range := 185.0
@export var swipe_wide := 1.0
@export var attack_gap := 1.0

var mode := "walk"
var mode_left := 0.0
var attack_wait := 1.4
var kick_wait := 1.5
var behind_time := 0.0
var attacks := 0
var cracks := 0
var angry := false
var boss := false        # waves.gd turns this on for the real fight
var phase := 1
var shed_wait := 0.0

# What he does, in order, over and over, in each phase
const PLANS := [
	["pounce", "spiral", "fan", "pounce", "flower", "hiss"],
	["pounce", "curtain", "spiral", "pounce", "fan", "flower", "hiss"],
	["storm", "pounce", "flower", "curtain", "pounce", "spiral", "fan"],
]
const CAST_TIMES := {"spiral": 3.0, "fan": 2.1, "flower": 2.8, "curtain": 3.4, "storm": 3.8}

var pattern := ""
var swiped := false     # never two swipes in a row, so you can't hug him forever
var shot_wait := 0.0
var shot_count := 0
var cast_angle := 0.0
var cast_side := 1.0
var gap_at := 0.0

var pounces_left := 0
var planned := false
var thud_wait := 0.0
var full_health := 0

func _init():
	max_health = 22
	bulk = 5
	heavy = true
	girth = 32.0
	shadow_size = 66.0
	packs = false
	creep_speed = 95.0
	crouch_time = 0.8
	lock_time = 0.3
	leap_time = 0.5
	leap_far = 470.0
	leap_high = 120.0
	land_radius = 110.0
	rest_time = 1.0
	personal_space = 150.0
	body_size = 1.0
	normal_color = Color("a8542c")
	eye_spots = [Vector2(21, -2.5), Vector2(21, 2.5)]
	eye_shine = Color("ffb070")

func _ready():
	super()
	body_size = 1.0
	full_health = max_health
	if boss:
		# He is already there when you walk in, just two eyes in the dark
		rising = 0.0
		mode = "asleep"
		$Body/Look.modulate = Color(0.1, 0.09, 0.1)
		$Body/Legs.modulate = Color(0.1, 0.09, 0.1)
	set_circle($CollisionShape2D, 46.0)
	$Body/Fangs.position = Vector2(76, 0)
	$Body/Fangs.scale = Vector2(1.8, 1.8)

func _physics_process(delta: float):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	if rise(delta):
		return
	mode_left -= delta
	kick_wait -= delta
	var to_player := player.global_position - global_position

	match mode:
		"asleep":
			stop(delta)
			turn_to(to_player, 1.2, delta)
		"walk":
			walk(to_player, delta)
		"wind_pounce":
			stop(delta)
			if mode_left > lock_time:
				turn_to(to_player + player.velocity * 0.3, turn_speed * 2.5, delta)
			elif not planned:
				planned = true
				aim_pounce()
			if mode_left <= 0.0:
				pounce()
		"air":
			velocity = (leap_to - leap_from) / leap_time
			state_left = mode_left
			if mode_left <= 0.0:
				land()
		"wind_cast":
			stop(delta)
			turn_to(to_player, turn_speed * 2.0, delta)
			if mode_left <= 0.0:
				set_mode("cast", CAST_TIMES[pattern])
		"cast":
			stop(delta)
			cast(to_player, delta)
			if mode_left <= 0.0:
				# Worn out. This is your opening
				attack_wait = 0.4
				set_mode("rest", rest_time * 1.3)
		"wind_swipe":
			stop(delta)
			if mode_left > 0.2:
				turn_to(to_player, turn_speed, delta)
			if mode_left <= 0.0:
				swipe(to_player)
		"wind_kick":
			stop(delta)
			if mode_left <= 0.0:
				kick_hairs()
		"wind_hiss":
			stop(delta)
			turn_to(to_player, turn_speed, delta)
			if mode_left <= 0.0:
				hiss(to_player)
		"roar":
			stop(delta)
			if mode_left <= 0.0:
				attack_wait = 0.0
				set_mode("walk", 0.0)
		"rest", "stunned":
			stop(delta)
			if mode_left <= 0.0:
				set_mode("walk", 0.0)

	shed(delta)
	move_and_slide()
	update_look(delta)
	pose()
	queue_redraw()

func set_mode(new_mode: String, seconds: float):
	mode = new_mode
	mode_left = seconds
	if mode != "air" and state != State.CREEP:
		change_state(State.CREEP, 0.0)

func stop(delta):
	velocity = velocity.move_toward(Vector2.ZERO, 1800.0 * delta)

func turn_to(way: Vector2, speed: float, delta: float):
	$Body.rotation = rotate_toward($Body.rotation, way.angle(), speed * delta)

# --- THINKING ---

func walk(to_player: Vector2, delta: float):
	var distance := to_player.length()
	turn_to(to_player, turn_speed * (1.5 if angry else 1.0), delta)
	var goal := Vector2.RIGHT.rotated($Body.rotation) if distance > 95.0 else Vector2.ZERO
	velocity = velocity.move_toward((goal + spread_out() * 0.3).limit_length(1.0) * creep_speed * (1.35 if angry else 1.0), 700.0 * delta)

	# You can hear it coming
	thud_wait -= delta * velocity.length() / 95.0
	if thud_wait <= 0.0:
		thud_wait = 0.42
		Juice.play("slam", 0.55, -16.0)
		Juice.shake(0.08)

	var off := absf(angle_difference($Body.rotation, to_player.angle()))
	if off > 1.8 and distance < 215.0:
		behind_time += delta
	else:
		behind_time = maxf(behind_time - delta * 2.0, 0.0)
	if behind_time > 0.35 and kick_wait <= 0.0:
		behind_time = 0.0
		set_mode("wind_kick", 0.4)
		return

	attack_wait -= delta
	if attack_wait > 0.0:
		return
	if distance < swipe_range - 15.0 and off < 0.9 and not swiped:
		swiped = true
		set_mode("wind_swipe", swipe_time * (0.8 if angry else 1.0))
		$Body/Fangs.open_wide(1.0)
	else:
		swiped = false
		var plan: Array = PLANS[phase - 1]
		var next: String = plan[attacks % plan.size()]
		attacks += 1
		match next:
			"pounce":
				pounces_left = phase - 1
				start_pounce(crouch_time * (0.8 if angry else 1.0))
			"hiss":
				set_mode("wind_hiss", 0.8)
				Juice.play("kill", 0.35, -2.0)
			_:
				start_cast(next)

# --- ATTACKS ---

func start_pounce(seconds: float):
	planned = false
	set_mode("wind_pounce", maxf(seconds, lock_time + 0.05))
	Juice.play("swing", 0.35)

func aim_pounce():
	var way: Vector2 = player.global_position + player.velocity * 0.35 - global_position
	leap_to = global_position + way.limit_length(leap_far)
	var room = Juice.get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(60, 60)
		leap_to = leap_to.clamp(-limit, limit)
	if way.length() > 1.0:
		$Body.rotation = way.angle()
	marker = Juice.landing_mark(leap_to, land_radius, lock_time + leap_time)

func pounce():
	leap_from = global_position
	mode = "air"
	mode_left = leap_time
	change_state(State.LEAP, leap_time)
	Juice.play("swing", 0.45, 2.0)
	Juice.shake(0.4)
	Juice.burst(global_position, Vector2.UP, 26, Color.LIGHT_GRAY, 180.0, 1.1)

func land():
	velocity = Vector2.ZERO
	height = 0.0
	Juice.shake(1.0)
	Juice.play("slam", 0.75, 2.0)
	Juice.crack(global_position, land_radius)
	Juice.ring(global_position, land_radius, Color.WHITE)
	Juice.burst(global_position, Vector2.UP, 40, Color.LIGHT_GRAY, 180.0, 1.5)
	var away: Vector2 = player.global_position - global_position
	if away.length() < land_radius and player.height <= 0.0:
		player.take_hit(2, away.normalized() * 850.0)
	for baby in get_tree().get_nodes_in_group("babies"):
		var out: Vector2 = baby.global_position - global_position
		if out.length() < land_radius:
			baby.hurt(out.normalized())
	if mode != "air":
		return  # a Counter broke its guard on landing

	if smash_boulders():
		break_guard()
		return
	Juice.fire_ring(global_position, 20 + 4 * phase, 205.0, 0, randf() * TAU, 0.0, 7.0, 60.0)
	if phase >= 2:
		Juice.fire_ring(global_position, 14, 130.0, 1, randf() * TAU, 0.0, 7.0, 60.0)
		var fissure := Fissure.new()
		fissure.position = global_position
		get_tree().current_scene.add_child(fissure)
	if pounces_left > 0:
		pounces_left -= 1
		start_pounce(lock_time + 0.18)
	else:
		attack_wait = attack_gap * (0.6 if angry else 1.0)
		set_mode("rest", rest_time)

# --- BULLET PATTERNS ---

func cast(to_player: Vector2, delta: float):
	shot_wait -= delta
	if pattern == "fan":
		turn_to(to_player, turn_speed * 1.5, delta)
	if shot_wait > 0.0:
		return
	# Easier settings leave more room between shots
	var thin: float = [1.45, 1.0, 0.82][clampi(int(Juice.settings.difficulty), 0, 2)]
	shot_count += 1
	match pattern:
		"spiral":
			# Arms of hair that sweep around the room. From phase 2, a second set turns the other way
			shot_wait = 0.1 * thin
			cast_angle += 0.17 * cast_side
			Juice.fire_ring(global_position, 3 + phase, 185.0, 0, cast_angle, 0.0, 7.0, 62.0)
			if phase >= 2 and shot_count % 2 == 0:
				Juice.fire_ring(global_position, 3, 150.0, 1, -cast_angle * 1.3, 0.0, 7.0, 62.0)
		"fan":
			# Aimed right at you. Every other one is shifted, so standing still never works
			shot_wait = 0.42 * thin
			var count := 6 + phase * 2 + shot_count % 2
			for i in count:
				var way := Vector2.RIGHT.rotated(to_player.angle() + lerpf(-0.75, 0.75, i / (count - 1.0)))
				Juice.fire(global_position + way * 62.0, way * 275.0, 1)
		"flower":
			# Rings that curl, one way and then the other
			shot_wait = 0.42 * thin
			cast_side = -cast_side
			cast_angle += 0.31
			Juice.fire_ring(global_position, 14 + phase * 3, 165.0, 2, cast_angle, 0.45 * cast_side, 7.0, 62.0)
		"curtain":
			curtain(thin)
		"storm":
			# Hair rains in from every wall
			shot_wait = 0.075 * thin
			var half := get_half()
			for i in 3:
				var edge := Vector2.RIGHT.rotated(randf() * TAU)
				edge /= maxf(absf(edge.x), absf(edge.y))
				var spot := edge * (half - Vector2(6, 6))
				var goal: Vector2 = player.global_position + Vector2(randf_range(-380, 380), randf_range(-380, 380))
				Juice.fire(spot, (goal - spot).normalized() * randf_range(140.0, 220.0), i % 2)
	if shot_count % 3 == 0 or pattern in ["fan", "flower", "curtain"]:
		Juice.play("swing", 1.7, -13.0)

func curtain(thin: float):
	# Walls of hair with one gap, and the gap moves a little every time
	shot_wait = 0.68 * thin
	var half := get_half()
	var side := cast_side
	gap_at = clampf(gap_at + randf_range(-150.0, 150.0), -half.y + 110.0, half.y - 110.0)
	var y := -half.y + 20.0
	while y < half.y:
		if absf(y - gap_at) > 78.0:
			Juice.fire(Vector2(-side * (half.x - 6.0), y), Vector2(side * 235.0, 0), 2, 0.0, 9.0)
		y += 44.0

func get_half() -> Vector2:
	var room = Juice.get_room()
	return room.half if room != null and "half" in room else Vector2(700, 480)

func start_cast(new_pattern: String):
	pattern = new_pattern
	shot_wait = 0.0
	shot_count = 0
	cast_angle = randf() * TAU
	cast_side = 1.0 if randf() < 0.5 else -1.0
	if pattern == "curtain":
		# It comes from the far side, and the first gap is near you
		cast_side = 1.0 if player.global_position.x > 0.0 else -1.0
		gap_at = player.global_position.y
	set_mode("wind_cast", 0.55)
	Juice.play("swing", 0.4)
	Juice.ring(global_position, 90.0, Color("ff8a3c"))

func smash_boulders() -> bool:
	# Stand near a boulder, dodge at the last second, and he hits it headfirst
	var room = Juice.get_room()
	if room == null or not room.has_method("smash_boulder"):
		return false
	var hit := false
	for rock in room.boulders.duplicate():
		if global_position.distance_to(rock[0]) < rock[1] + 62.0:
			room.smash_boulder(rock)
			hit = true
	return hit

func shed(delta):
	if phase < 3 or mode in ["stunned", "roar"]:
		return
	shed_wait -= delta
	if shed_wait > 0.0 or get_tree().get_nodes_in_group("clouds").size() >= 3:
		return
	shed_wait = 2.6
	var way := Vector2.RIGHT.rotated(randf() * TAU)
	var cloud := Cloud.new()
	cloud.position = player.global_position + way * randf_range(210.0, 300.0)
	cloud.drift = -way * 42.0
	cloud.life = 6.5
	get_tree().current_scene.add_child(cloud)

func wake_up():
	# The entrance. waves.gd calls this, then begin()
	var tween := create_tween().set_parallel()
	tween.tween_property($Body/Look, "modulate", Color.WHITE, 0.7)
	tween.tween_property($Body/Legs, "modulate", Color.WHITE, 0.7)

func roar():
	set_mode("roar", 1.0)
	Juice.wipe_bullets(global_position, 3000.0)
	Juice.ring(global_position, 300.0, Color("ffb070"))
	Juice.ring(global_position, 520.0, Color("ff5030"))
	Juice.shake(1.0)
	Juice.play("kill", 0.28, 4.0)
	Juice.burst(global_position, Vector2.UP, 30, Color.LIGHT_GRAY, 180.0, 1.4)

func enter_phase(number: int):
	phase = number
	angry = true
	cracks = 0
	close_fangs()
	if is_instance_valid(marker):
		marker.queue_free()
	roar()
	shed_wait = 0.6
	attacks = 0
	var words: String = ["", "The floor splits open", "His hair fills the air"][number - 1]
	get_tree().call_group("run", "show_banner", "", words, 1.6)

func swipe(to_player: Vector2):
	$Body/Fangs.snap_shut()
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	velocity = forward * 260.0
	Juice.play("slam", 1.1, -3.0)
	Juice.shake(0.45)
	Juice.burst(global_position + forward * 110.0, forward, 18, Color.LIGHT_GRAY, 60.0, 1.0)
	var off := absf(angle_difference($Body.rotation, to_player.angle()))
	attack_wait = attack_gap * (0.5 if angry else 0.8)
	set_mode("rest", rest_time * 0.45)
	if to_player.length() < swipe_range and off < swipe_wide and player.height <= 0.0:
		player.take_hit(1, to_player.normalized() * 750.0)

func kick_hairs():
	kick_wait = 4.0
	var back := -Vector2.RIGHT.rotated($Body.rotation)
	var cloud := Cloud.new()
	cloud.position = global_position + back * 125.0
	get_tree().current_scene.add_child(cloud)
	Juice.play("swing", 1.3)
	Juice.burst(global_position + back * 40.0, back, 20, Color("c98a5c"), 45.0, 1.0)
	for i in 9:
		var way := back.rotated(lerpf(-0.8, 0.8, i / 8.0))
		Juice.fire(global_position + way * 80.0, way * 230.0, 0)
	set_mode("walk", 0.0)

func hiss(to_player: Vector2):
	Juice.ring(global_position, 260.0, Color("ffb070"))
	Juice.ring(global_position, 420.0, Color("ff5030"))
	Juice.shake(0.7)
	Juice.play("kill", 0.3, 2.0)
	if to_player.length() < 260.0 and player.dodge_left <= 0.0:
		player.velocity = to_player.normalized() * 700.0
	get_tree().call_group("run", "call_brood" if boss else "hurry_pack")
	attack_wait = 0.3
	set_mode("walk", 0.0)

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead or mode == "asleep":
		return
	var hard := push.length() >= 500.0 or charge >= 0.2
	if mode == "stunned":
		amount += 1
	health -= amount
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	Juice.play("enemy_hit", 0.75 if hard else 0.95)
	Juice.burst(global_position - push.normalized() * 30.0, -push.normalized(), 16 if hard else 7, normal_color, 35.0, 1.2)
	if health <= 0:
		die()
		return
	Juice.shake(0.4 if hard else 0.2)
	Juice.freeze(0.05)

	var part := float(health) / full_health
	var now := 3 if part <= 0.33 else (2 if part <= 0.66 else 1)
	if now > phase and mode != "air":
		enter_phase(now)
		return
	if hard and mode != "stunned":
		velocity += push * 0.12
		cracks += 1
		if cracks >= guard:
			break_guard()

func get_bar() -> Dictionary:
	return {
		"left": float(health) / full_health, "notches": [0.33, 0.66],
		"color": [Color("d85030"), Color("e83a28"), Color("ff2038")][phase - 1],
		"guard": guard, "whole": 0 if mode == "stunned" else guard - cracks,
	}

func break_guard():
	cracks = 0
	guard += 1  # tougher every time
	if is_instance_valid(marker):
		marker.queue_free()
	close_fangs()
	set_mode("stunned", stun_time)
	Juice.wipe_bullets(global_position, 3000.0)
	Juice.shake(1.0)
	Juice.freeze(0.14)
	Juice.play("kill", 0.5)
	Juice.ring(global_position, 200.0, Color("ffd24a"))
	get_tree().call_group("run", "show_banner", "Guard Broken!", "Hit it while it's down", 1.2)

func daze(_seconds: float):
	pass  # too big to stun. Breaking its guard is the only way

func stun(_seconds: float):
	if not dead and mode != "stunned":
		break_guard()

func chip(amount: int, color: Color):
	if mode != "asleep":
		super.chip(amount, color)

func take_nibble(push: Vector2):
	if mode != "asleep":
		super.take_nibble(push)

func die():
	dead = true
	queue_redraw()
	$CollisionShape2D.set_deferred("disabled", true)
	Juice.shake(1.0)
	Juice.play("enemy_death", 0.5, 4.0)
	await Juice.freeze(0.25)
	for i in 3:
		Juice.burst(global_position, Vector2.RIGHT.rotated(TAU * i / 3.0), 36, normal_color, 60.0, 1.8)
	Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 1.7)
	Juice.ring(global_position, 300.0, Color.WHITE)
	Juice.last_kill = global_position
	get_tree().call_group("player", "on_kill")
	get_tree().call_group("run", "on_enemy_dead", global_position, true)
	get_tree().call_group("run", "on_goliath_dead", global_position)
	queue_free()

func is_deadly() -> bool:
	return false  # landing on babies is handled in land()

func is_committed() -> bool:
	return false

# --- LOOKS ---

func pose():
	# Rears up before big attacks, and slumps when its guard breaks
	var tremble := Vector2(randf_range(-1, 1), randf_range(-1, 1))
	match mode:
		"wind_pounce", "wind_hiss", "wind_cast", "roar":
			sprite.scale = rest_scale * Vector2(0.86, 1.1)
			sprite.position = rest_position + Vector2(-8, 0) + tremble * 2.0
			$Body.scale *= 1.1
			flair.anger = 1.0
			$Body/Legs.strike = 0.6
			$Body/Legs.strike_side = 0.0
		"cast":
			# He shakes the hairs loose
			sprite.position = rest_position + tremble * 2.5
			flair.anger = 0.8
		"asleep":
			flair.anger = 0.5
		"air":
			sprite.scale = rest_scale * Vector2(1.1, 0.92)
		"wind_kick":
			sprite.rotation = rest_rotation + sin(mode_left * 60.0) * 0.12
		"stunned":
			sprite.scale = rest_scale * Vector2(1.08, 0.9)
			if flash_left <= 0.0:
				set_tint(Color("ffd24a"), 0.2 + 0.15 * sin(mode_left * 14.0))
	if angry:
		flair.anger = maxf(flair.anger, 0.6)

func _draw():
	if dead:
		return
	if mode == "wind_swipe":
		var ready_amount := clampf(1.0 - mode_left / swipe_time, 0.0, 1.0)
		var cone := PackedVector2Array([Vector2.ZERO])
		for i in 13:
			cone.append(Vector2.RIGHT.rotated($Body.rotation + lerpf(-swipe_wide, swipe_wide, i / 12.0)) * swipe_range)
		draw_colored_polygon(cone, Color(1.0, 0.25, 0.18, 0.1 + 0.25 * ready_amount))
		draw_polyline(cone.slice(1), Color(1.0, 0.3, 0.2, 0.9), 4.0)
	# A small health bar, unless he has the big one at the top of the screen
	if boss:
		return
	var corner := Vector2(-70, -124)
	draw_rect(Rect2(corner - Vector2(4, 4), Vector2(148, 24)), Color("14100e"))
	draw_rect(Rect2(corner, Vector2(140.0 * clampf(float(health) / full_health, 0.0, 1.0), 8)), Color("ff3030") if angry else Color("d85030"))
	var wide := 140.0 / guard
	for i in guard:
		var whole := i < guard - cracks and mode != "stunned"
		draw_rect(Rect2(corner + Vector2(wide * i + 1.0, 11), Vector2(wide - 3.0, 5)), Color("ffd24a") if whole else Color("3a302a"))
