extends "res://Scripts/Lynx/lynx_hurt.gd"
# The boss of the Mossy Den. A giant green lynx spider, guarding her eggs.
# Every attack is something the first floor taught you, but bigger.
#
#   ambush = melts into the moss, circles you, then pounces. Hit her early to find her
#   spray  = a sweep of venom. Spin or Counter to knock it back, and it stuns her
#   bloom  = rings of bullets that curl one way, then the other
#   thorns = slams down and whips around, and thorns fly off her legs
#   brood  = calls her babies. Only after the eggs hatch
#
#   swat   = what you get for standing on top of her
#
# Phase 2: the eggs hatch, she stops hiding, and brambles grow under your feet
# Phase 3: everything is faster, and she hides again, with fake eyes all around you
#
# Her guard soaks up part of every hit, so breaking it is how you really hurt her.
#
# This is the main script. The rest of it is here in the Lynx folder, and each part builds on the last:
#   lynx_base.gd         What every part of her shares: her settings, and the small helpers.
#   lynx_attacks.gd      Everything she does to you.
#   lynx_hurt.gd         Getting hit, breaking her guard, losing her eggs, and dying.
#   egg_sac.gd           The eggs she's guarding. This one is separate.

func _init():
	acts = "lynx"
	kick_size = 2.4
	max_health = 85
	bulk = 4
	heavy = true
	packs = false
	girth = 16.0
	shadow_size = 40.0
	creep_speed = 150.0
	crouch_time = 0.62
	lock_time = 0.3
	leap_time = 0.42
	leap_far = 430.0
	leap_high = 110.0
	land_radius = 84.0
	rest_time = 0.75
	personal_space = 120.0
	normal_color = Color("8cd858")
	# All eight eyes, right where they are in the drawing. The two big ones go first
	eye_spots = [Vector2(12, -4), Vector2(12, 4), Vector2(11.5, -1.5), Vector2(11.5, 1.5),
		Vector2(6.5, -3.5), Vector2(6.5, 3.5), Vector2(7.5, -1.5), Vector2(7.5, 1.5)]
	eye_shine = Color("ffb050")

func _ready():
	super()
	body_size = 1.0  # her own art is already this big
	full_health = max_health
	set_circle($CollisionShape2D, 27.0)
	$Body/Fangs.position = Vector2(64, 0)
	$Body/Fangs.scale = Vector2(1.6, 1.6)
	if boss:
		# She is already there when you walk in, just her eyes in the moss
		rising = 0.0
		mode = "asleep"
		seen = 0.0
		lit = 0.0
		lay_eggs.call_deferred()

func lay_eggs():
	var room = Juice.get_room()
	if room == null or not "half" in room:
		return
	sac = EggSac.new()
	sac.position = Vector2(0, -room.half.y + 74.0)
	room.add_child(sac)

func wake_up():
	# The entrance. run_bosses.gd calls this, then roar()
	create_tween().tween_property(self, "lit", 1.0, 0.7)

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
	var to_player := player.global_position - global_position

	match mode:
		"asleep":
			stop(delta)
			turn_to(to_player, 1.5, delta)
		"walk":
			walk(to_player, delta)
		"hide":
			stop(delta)
			face(to_player, delta)
			if mode_left <= 0.0:
				strafe = -strafe
				set_mode("stalk", stalk_time)
		"stalk":
			stalk(to_player, delta)
		"wind_pounce":
			stop(delta)
			if mode_left > lock_time:
				turn_to(to_player + player.velocity * 0.42, turn_speed * 2.0, delta)
			elif not planned:
				planned = true
				aim_pounce()
			if mode_left <= 0.0:
				leap()
		"air":
			velocity = (leap_to - leap_from) / leap_time
			state_left = mode_left
			if mode_left <= 0.0:
				land()
		"wind_spray":
			stop(delta)
			turn_to(to_player, turn_speed, delta)
			if mode_left <= 0.0:
				spray_from = to_player.angle()
				set_mode("spray", spray_time * mini(phase, 2))
		"spray":
			stop(delta)
			spray(delta)
			if mode_left <= 0.0:
				# All out of venom. This is your opening
				finish_attack(1.4)
		"wind_thorns":
			stop(delta)
			if mode_left <= 0.0:
				slam_thorns()
		"whirl":
			stop(delta)
			whirl(delta)
			if mode_left <= 0.0:
				finish_attack(1.0)
		"bloom":
			stop(delta)
			turn_to(to_player, 1.5, delta)
			bloom(delta)
			if mode_left <= 0.0:
				finish_attack(1.2)
		"wind_brood":
			stop(delta)
			turn_to(to_player, turn_speed, delta)
			if mode_left <= 0.0:
				call_babies()
		"wind_swat":
			stop(delta)
			face(to_player, delta)
			if mode_left <= 0.0:
				swat()
		"swat":
			stop(delta)
			if mode_left <= 0.0:
				finish_attack(0.6)
		"stunned":
			stop(delta)
			if mode_left <= 0.0:
				wake_from_stun()
		"roar", "rest":
			stop(delta)
			if mode_left <= 0.0:
				set_mode("walk", 0.0)

	watch_gap(to_player.length(), delta)
	grow_brambles(delta)
	move_and_slide()
	update_look(delta)
	update_hiding(delta)
	queue_redraw()

func walk(to_player: Vector2, delta: float):
	# Circles you at a distance, always facing you
	face(to_player, delta)
	var far := to_player.length()
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * strafe * 0.9
	if far > keep_back + 50.0:
		goal += toward
	elif far < keep_back - 50.0:
		goal -= toward
	# Darts and stops, darts and stops
	var dart := 0.3 + 1.4 * maxf(sin(acting.time * 8.0), 0.0)
	velocity = velocity.move_toward((goal + spread_out() * 0.3).limit_length(1.0) * creep_speed * [1.0, 1.25, 1.5][phase - 1] * dart, 2600.0 * delta)
	prick(to_player, delta)
	attack_wait -= delta
	if attack_wait <= 0.0:
		strafe = -strafe
		next_attack()

# --- LOOKS ---

func update_hiding(delta: float):
	# She fades until only her eyes are left. The eyes are drawn in _draw()
	var goal := 0.0 if is_hidden() or mode == "asleep" else 1.0
	if mode == "asleep":
		seen = lit
	else:
		seen = move_toward(seen, goal, delta * (2.0 if goal == 0.0 else 7.0))
	var shade := Color(0.25, 0.4, 0.25).lerp(Color.WHITE, seen)
	shade.a = lerpf(0.1, 1.0, seen)
	$Body/Look.modulate = shade
	$Body/Legs.modulate = Color(shade.r, shade.g, shade.b)
	shadow_size = lerpf(8.0, 40.0, seen)
	if mode in ["wind_pounce", "wind_spray", "wind_brood", "wind_thorns", "roar", "spray", "bloom"]:
		flair.anger = 1.0
	elif phase >= 2:
		flair.anger = maxf(flair.anger, 0.4)
	if mode == "stunned" and flash_left <= 0.0:
		set_tint(Color("ffd24a"), 0.2 + 0.15 * sin(mode_left * 14.0))
	elif mode == "wind_pounce" and mode_left <= lock_time:
		set_tint(Color.WHITE, 0.6)

func _draw():
	if dead:
		return
	if seen < 0.7:
		# Eight eyes in the moss, watching
		var glow := 1.0 - seen / 0.7
		for i in eye_spots.size():
			var big := 1.0 if i < 2 else 0.45
			var spot: Vector2 = $Body.transform * (sprite.transform * (eye_spots[i] as Vector2))
			Juice.dot(self, spot, 12.0 * big, Color(eye_shine, 0.25 * glow))
			Juice.dot(self, spot, 4.0 * big, Color(eye_shine.lightened(0.3), glow))
	if mode == "wind_spray":
		# Where the venom will start, and how far it will reach
		var ready_amount := clampf(1.0 - mode_left / 0.7, 0.0, 1.0)
		var cone := PackedVector2Array([Vector2.ZERO])
		for i in 13:
			cone.append(Vector2.RIGHT.rotated($Body.rotation + lerpf(-spray_wide, spray_wide, i / 12.0)) * 420.0)
		draw_colored_polygon(cone, Color(0.75, 1.0, 0.3, 0.04 + 0.1 * ready_amount))
		var edge := Vector2.RIGHT.rotated($Body.rotation - spray_wide * spray_side)
		draw_line(edge * 60.0, edge * 420.0, Color(0.85, 1.0, 0.4, 0.3 + 0.5 * ready_amount), 4.0)
	elif mode == "wind_swat":
		var ready_amount := clampf(1.0 - mode_left / 0.34, 0.0, 1.0)
		draw_circle(Vector2.ZERO, swat_range * ready_amount, Color(1.0, 0.3, 0.2, 0.16))
		draw_arc(Vector2.ZERO, swat_range, 0.0, TAU, 40, Color(1.0, 0.35, 0.25, 0.8), 4.0)
	elif mode == "wind_thorns":
		var ready_amount := clampf(1.0 - mode_left / 0.7, 0.0, 1.0)
		draw_arc(Vector2.ZERO, lerpf(170.0, 70.0, ready_amount), 0.0, TAU, 32, Color(LEAF, 0.2 + 0.6 * ready_amount), 4.0)

# --- STUNTS ---

# She's all spring and thorns, and the corkscrew is hers

func stunts(_delta: float):
	match mode:
		"air":
			if not hopping:
				# Drills through the air, thorns out
				show_roll(smoothstep(0.04, 0.94, 1.0 - mode_left / leap_time) * 2.0)
				tuck = 0.0
		"wind_spray":
			# Rises up like a cobra, swaying
			if mode_left < 0.5:
				show_view("rise", Vector2(0.7, 1.0))
				acting.yaw = 0.16 * sin(mode_left * 13.0)
		"roar":
			show_view("rise", Vector2(0.7, 1.0))
			$Body.scale *= 1.1
		"stunned":
			# Curls up tight on her back, like a dead spider. acting_bosses.gd does the legs
			var turn := 0.5 * smoothstep(0.0, 0.3, stun_time - mode_left)
			if mode_left < 0.25:
				turn = 1.0 - 0.5 * mode_left / 0.25
			show_roll(turn)
			tuck = 0.0
			acting.yaw = 0.2 * sin(mode_left * 2.6)
