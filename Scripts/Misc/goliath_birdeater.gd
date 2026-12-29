extends "res://Scripts/Hollowfang/hollowfang_moves.gd"
# HOLLOWFANG, Elder of the Old Burrow. The boss of the second floor.
#
#   pounce = rears up, jumps on you, and hair flies out where he lands
#   swipe  = slams its front legs down if you're in front of it
#   kick   = throws a cloud of itchy hairs if you hide behind it
#   hiss   = shoves you back and calls his young
#   casts  = stands still and fills the room with hairs. The patterns are in cast()
#
# Every pounce shakes rocks loose from the ceiling.
#
# Phase 2: he pounces three times, the floor stays cracked and burning, and he aims at you mid-pattern
# Phase 3: he pounces four times, and sheds clouds of hair across the arena
#
# Bait a pounce into a boulder and he breaks his own guard.
# Heavy hits (Crunch, Sweep, Slam, lunges, Counters) crack its guard.
# Break it, and it's stunned and takes extra damage.
#
# This is the main script. The rest of it is in the Hollowfang folder, and each part builds on the last:
#   hollowfang_base.gd   What every part of Hollowfang shares: his settings, and the small helpers.
#   hollowfang_bullets.gd His bullet patterns, hair clouds, swipes, and roars.
#   hollowfang_hurt.gd   Getting hit, breaking his guard, and dying.
#   hollowfang_moves.gd  Walking and pouncing.

func _init():
	acts = "goliath"
	kick_size = 2.4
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
	rest_time = 0.8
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
		"stunned":
			stop(delta)
			if mode_left <= 0.0:
				wake_from_stun()
		"rest":
			stop(delta)
			if mode_left <= 0.0:
				set_mode("walk", 0.0)

	watch_gap(to_player, delta)
	snipe(to_player, delta)
	shed(delta)
	move_and_slide()
	update_look(delta)
	pose()
	queue_redraw()

# --- LOOKS ---

func pose():
	# Rears up before big attacks, and slumps when its guard breaks
	var tremble := Vector2(randf_range(-1, 1), randf_range(-1, 1))
	match mode:
		"wind_pounce", "wind_hiss", "wind_cast", "roar":
			# The rearing up itself is in enemy_acting.gd
			$Body.scale *= 1.06
			flair.anger = 1.0
		"cast":
			# He shakes the hairs loose
			sprite.position += tremble * 1.5
			flair.anger = 0.8
		"asleep":
			flair.anger = 0.5
		"stunned":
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

# --- STUNTS ---
# He's way too heavy to flip. Everything he does is about how big he is

func stunts(_delta: float):
	match mode:
		"wind_pounce", "wind_cast", "wind_hiss", "roar", "wind_swipe":
			if acting.since > 0.1:
				show_view("rise", Vector2(0.75, 1.0))
		"air":
			# Goes up face first, and comes down flat on top of you
			var flown := clampf(1.0 - mode_left / leap_time, 0.0, 1.0)
			if flown < 0.45:
				show_view("rise", Vector2(0.75, 1.0))
			else:
				$Body.scale *= 1.0 + 0.12 * sin(PI * flown)
		"wind_kick":
			show_view("dive", Vector2(0.6, 1.0))
		"cast":
			# Sticks his back end up to kick the hairs off
			if pattern in ["spiral", "storm"]:
				show_view("dive", Vector2(0.6, 1.0))
		"stunned":
			topple()

var toppled := false

func topple():
	# He goes over like a tree. Slowly, then all at once
	var age := stun_time - mode_left
	var turn := 0.5
	if age < 0.55:
		toppled = false
		turn = 0.5 * pow(age / 0.55, 2.6)
		$Body.position.y -= 14.0 * sin(PI * age / 0.55)
	elif mode_left < 0.4:
		turn = 1.0 - 0.5 * mode_left / 0.4
		$Body.position.y -= 20.0 * sin(PI * mode_left / 0.4)
	elif not toppled:
		toppled = true
		Juice.shake(0.9)
		Juice.play("slam", 0.55, 1.0)
		Juice.crack(global_position, 90.0)
		Juice.burst(global_position, Vector2.UP, 30, Color.LIGHT_GRAY, 180.0, 1.2)
	show_roll(turn)
	tuck = 0.0
