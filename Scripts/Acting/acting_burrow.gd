extends "res://Scripts/Acting/acting_den.gd"
# Poses for the wheel spider, the cellar spider, the ogre spider, and Hollowfang.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- OLD BURROW ---

func wheel():
	if me.act == "curl":
		var ready_amount := ease_in(1.0 - me.act_left / me.curl_time)
		to_size = Vector2.ONE * (1.0 - 0.3 * ready_amount)
		to_move = Vector2(-14.0 * ready_amount, 0) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 4.0 * ready_amount
		to_turn = -0.6 * ready_amount * me.strafe
		feet(-1, Vector2(1.0 - 0.75 * ready_amount, 1.0 - 0.72 * ready_amount), Vector2(-8.0 * ready_amount, 0), 26.0)
	elif me.state == 3:
		dizzy(me.state_left, 1.0)

func cellar():
	# Barely holding himself up
	to_turn = 0.13 * sin(time * 3.1)
	to_move = Vector2(5.0 * sin(time * 6.2), 3.0 * sin(time * 3.1))
	to_tail = 0.18 * sin(time * 3.1 + 1.0)
	if me.act == "hum":
		now("hum")
		var ready_amount := ease_in(1.0 - me.act_left / me.hum_time)
		to_size = Vector2(1.0 - 0.18 * ready_amount, 1.0 + 0.18 * ready_amount)
		for n in 8:
			pull[n] = Vector2.ONE * (1.0 - 0.25 * ready_amount)
			shift[n] = Vector2(sin(time * 80.0 + n), cos(time * 73.0 + n)) * 4.0 * ready_amount
			hold[n] = 30.0
		count = -1
	elif me.act == "pulse":
		now("pulse")
		if count != me.pulses:
			# Pops with every ring
			count = me.pulses
			landed = 0.0
			swell_speed += 14.0
		var out := maxf(1.0 - landed / 0.35, 0.0)
		feet(-1, Vector2.ONE * (0.8 + 0.36 * out * out), Vector2.ZERO, 45.0)
		to_size = Vector2.ONE * (0.9 + 0.35 * out * out)
	elif me.state == 3:
		if now("rest"):
			turn_speed += 5.0
		dizzy(1.0, 0.8)

func ogre():
	if me.fallen:
		# On its back, kicking at nothing
		now("fallen")
		to_turn = 0.16 * sin(time * 9.0)
		to_tail = 0.3 * sin(time * 9.0 + 1.0)
		for n in 8:
			pull[n] = Vector2(0.62, 0.62)
			shift[n] = Vector2(15.0 * sin(time * 17.0 + n * 2.1), 12.0 * cos(time * 15.0 + n * 1.7))
			hold[n] = 30.0
	else:
		# Hanging head down, with its back legs up on the thread
		now("hang")
		to_turn = 0.05 * sin(time * 2.6)
		to_move = Vector2(2.0 * sin(time * 1.9), 0)
		place_pair(3, -88.0, 7.0, 18.0)
		place_pair(2, -58.0, 30.0 + 3.0 * sin(time * 2.0), 18.0)
		place_pair(1, 34.0, 44.0 + 3.0 * cos(time * 2.3), 18.0)
		if me.above:
			# Holding the net between its front feet
			place_pair(0, 72.0 + 3.0 * sin(time * 3.0), 18.0, 18.0)
		else:
			place_pair(0, 64.0 + 8.0 * sin(time * 5.0), 36.0 + 7.0 * cos(time * 4.0), 18.0)
		if me.act == "climb" and not me.above:
			# Hand over hand, back up
			for n: int in [2, 3, 6, 7]:
				var lap := time * 15.0 + n * 2.4
				place(n, -62.0 + 26.0 * sin(lap), 9.0, 30.0)
		elif me.state == 3:
			to_turn = 0.3 * sin(time * 11.0)
			for n in 8:
				nudge(n, Vector2(6.0 * sin(time * 19.0 + n * 2.0), 5.0 * cos(time * 17.0 + n)))

func goliath():
	# Heavy. Every step rocks him, and nothing about him is quick
	var step := sin(walk * 0.055)
	to_turn = 0.055 * step * walking
	to_tail = -0.12 * step * walking
	to_size += Vector2(0.05, -0.05) * cos(walk * 0.11) * walking
	var mode: String = me.mode
	var fresh := now(mode)
	match mode:
		"wind_pounce", "wind_cast", "wind_hiss", "roar":
			var up := ease_in(since * (2.6 if mode != "roar" else 5.0))
			rear_up(up, 44.0)
			for n in 8:
				hold[n] = 14.0
			if mode in ["roar", "wind_hiss"]:
				# Front legs thrown wide instead of forward
				feet(0, Vector2(1.0, 1.0 + 0.35 * up), Vector2(6.0 * up, 0), 16.0)
				feet(1, Vector2(1.0, 1.0 + 0.18 * up), Vector2(12.0 * up, 0), 16.0)
				to_head = 0.09 * sin(time * 46.0) * up
			to_move += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 5.0 * up
		"air":
			var flown := clampf(1.0 - me.mode_left / me.leap_time, 0.0, 1.0)
			if flown < 0.55:
				feet(-1, Vector2(1.0, 0.72), Vector2(-30, 0), 40.0)
			else:
				feet(-1, Vector2(1.0, 1.2), Vector2(6, 0), 40.0)
				feet(0, Vector2(1.0, 1.05), Vector2(34, 0), 40.0)
				feet(1, Vector2(1.0, 1.15), Vector2(24, 0), 40.0)
				landed = 0.0
		"cast":
			cast_pose()
		"wind_kick":
			scrub(1.0)
		"wind_swipe":
			# Both front legs up and out, ready to slam shut
			var lift := ease_in(since * 3.5)
			to_move = Vector2(-20.0 * lift, 0)
			feet(0, Vector2(1.0, 1.0 + 0.5 * lift), Vector2(10.0 * lift, 0), 20.0)
			feet(1, Vector2(1.0, 1.0 + 0.2 * lift), Vector2(8.0 * lift, 0), 20.0)
		"stunned":
			# On his back, with those huge legs slowly pawing at the air
			if fresh:
				tail_speed += 6.0
			for n in 8:
				var part: float = time * 3.6 + n * 0.8
				pull[n] = Vector2(0.72, 0.72)
				shift[n] = Vector2(24.0 * sin(part), 18.0 * cos(part * 0.9))
				hold[n] = 12.0
			to_tail = 0.1 * sin(time * 3.0)
		"rest":
			splay(0.2, 0.6)
			to_size = Vector2(1.02, 0.97 + 0.04 * sin(time * 5.0))
	if fresh and mode == "rest" and landed < 0.1:
		tail_speed += 7.0

func scrub(amount: float):
	# Real birdeaters do this. The back legs scrape itchy hairs off the abdomen
	to_tail = 0.13 * sin(time * 40.0) * amount
	to_move = Vector2(7, 0) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0
	feet(3, Vector2(1.0, 0.5), Vector2(30, 0), 40.0)
	nudge(3, Vector2(14.0 * sin(time * 40.0), 0))
	nudge(7, Vector2(-14.0 * sin(time * 40.0), 0))

func cast_pose():
	var pattern: String = me.pattern
	var shot: bool = count != me.shot_count
	count = me.shot_count
	if shot:
		landed = 0.0
	var out := maxf(1.0 - landed / 0.4, 0.0)
	match pattern:
		"spiral", "storm":
			scrub(1.0)
		"fan":
			# Rocks forward with every wave
			to_move = Vector2(-18.0 + 32.0 * out * out, 0)
			feet(0, Vector2(1.0, 0.8 + 0.2 * out), Vector2(24.0 * (1.0 - out), 0), 24.0)
			feet(1, Vector2(1.0, 0.9), Vector2(14.0 * (1.0 - out), 0), 24.0)
		"flower":
			to_size = Vector2.ONE * (0.95 + 0.13 * out)
			to_swell = 1.0 + 0.16 * out
			feet(-1, Vector2.ONE * (0.96 + 0.15 * out), Vector2.ZERO, 26.0)
		"curtain":
			var rock := sin(time * 3.2)
			to_turn = 0.1 * rock
			to_tail = 0.22 * rock
			to_move = Vector2(0, 9.0 * rock)
