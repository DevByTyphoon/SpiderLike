extends "res://Scripts/Acting/acting_burrow.gd"
# Poses for the mini bosses.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- MINI BOSSES ---

func regius(delta: float):
	# Struts around like he owns the place
	to_move = Vector2(3.0 * absf(sin(walk * 0.09)), 0) * walking
	if me.shadowing and me.state == 1:
		to_move += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 5.0
	var kept := to_move
	crouch_and_leap(12.0)
	if me.state == 1:
		to_move += kept
	elif me.state == 0:
		glance_around(delta, 0.32, 1.4)
	elif me.state == 3:
		to_size = Vector2(1.0, 1.0 + 0.06 * sin(time * 9.0))
		to_head = 0.2 * sin(time * 4.0)
	if me.state != 2:
		splay(0.24, 0.28)

func rattlejaw():
	if me.state == 2:
		crouch_and_leap(8.0)
		return
	match me.act:
		"gun_wind":
			# Digs his legs in like a turret
			now("wind")
			var ready_amount := ease_in(1.0 - me.act_left / 0.65)
			to_move = Vector2(-18.0 * ready_amount, 0)
			to_swell = 1.0 + 0.16 * ready_amount + 0.05 * sin(time * 40.0)
			to_head = 0.05 * sin(time * 55.0) * ready_amount
			feet(0, Vector2(1.0, 0.88), Vector2(20.0 * ready_amount, 0), 26.0)
			feet(1, Vector2(1.0, 0.92), Vector2(8.0 * ready_amount, 0), 26.0)
			feet(2, Vector2(1.0, 0.92), Vector2(-6.0 * ready_amount, 0), 26.0)
			feet(3, Vector2(1.0, 0.88), Vector2(-18.0 * ready_amount, 0), 26.0)
			count = me.shots
		"gun":
			# His feet stay put, and every shot kicks the barrel that fired
			now("gun")
			to_move = Vector2(-7, 0)
			to_swell = 1.12 + 0.09 * sin(time * 52.0)
			if count != me.shots:
				count = me.shots
				move_speed += Vector2(-210, 0)
				turn_speed += 1.7 * (1.0 if count % 2 == 0 else -1.0)
		"wheel_wind":
			now("coil")
			var ready_amount := ease_in(1.0 - me.act_left / 0.55)
			to_size = Vector2(1.0 - 0.15 * ready_amount, 1.0 - 0.08 * ready_amount)
			to_turn = -0.9 * ready_amount * me.circle_side
			feet(-1, Vector2.ONE * (1.0 - 0.14 * ready_amount), Vector2.ZERO, 24.0)
		"wheel":
			now("wheel")
			to_size = Vector2.ONE * (1.05 + 0.03 * sin(time * 40.0))
			to_swell = 1.1
			to_tail = -0.25 * me.circle_side
		_:
			if me.state == 3:
				# Overheated. Slumps down and smokes
				if now("hot"):
					turn_speed += 6.0
					tail_speed += 7.0
				var down := clampf(me.state_left * 2.0, 0.0, 1.0)
				to_size = Vector2(1.0 + 0.05 * down, 1.0 - 0.12 * down)
				to_head = 0.28 * down * sin(time * 5.0)
				feet(-1, Vector2(1.0 + 0.06 * down, 1.0 + 0.1 * down), Vector2.ZERO, 16.0)
			else:
				now("walk")
				to_move = Vector2(4.0 * sin(walk * 0.16), 0) * walking

func landlord():
	if me.digging > 0.0 or me.buried or me.state == 2:
		trapdoor()
		return
	# Drags his old body around
	to_size += Vector2(0.06 * sin(walk * 0.12), 0) * walking
	match me.act:
		"stomp":
			# Knock, knock. Then he brings the whole thing down
			now("stomp")
			var left: float = me.act_left
			if left > 0.42:
				var tap := absf(sin((0.8 - left) / 0.19 * PI))
				feet(0, Vector2(1.0, 0.85), Vector2(6, 0), 30.0)
				pull[4] = Vector2(1.0, 0.6)
				shift[4] = Vector2(18.0 - 22.0 * tap, 10.0 * tap)
				hold[4] = 60.0
				to_turn = 0.05 * tap
			else:
				rear_up(ease_in((0.42 - left) / 0.3), 34.0)
				to_move += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0
		"rush_wind":
			# Paws at the ground like a bull
			now("paw")
			var ready_amount := ease_in(1.0 - me.act_left / 0.6)
			to_move = Vector2(-22.0 * ready_amount, 0)
			to_size = Vector2(1.0 - 0.14 * ready_amount, 1.0 + 0.1 * ready_amount)
			feet(0, Vector2.ONE, Vector2(8, 0), 40.0)
			nudge(0, Vector2(13.0 * sin(time * 24.0), 0) * ready_amount)
			nudge(4, Vector2(-13.0 * sin(time * 24.0), 0) * ready_amount)
		"rush":
			now("rush")
			to_size = Vector2(1.2, 0.85)
			to_move = Vector2(8, 0)
			to_tail = 0.18 * sin(time * 26.0)
		"dirt":
			now("dirt")
			var part := clampf(1.0 - me.shot_wait / 0.3, 0.0, 1.0)
			rear_up(part * 0.75, 24.0)
		_:
			if was == "stomp":
				landed = 0.0
				move_speed += Vector2(420, 0)
				tail_speed += 7.0
			elif was == "rush" and me.state == 3:
				turn_speed += 9.0
			now("walk")
			splay(0.2, 0.5)
			if me.state == 3 and me.state_left > 0.9:
				dizzy(me.state_left - 0.9, 0.9)
			elif me.state == 3:
				# Shakes his head at you
				to_head = 0.22 * sin(time * 13.0)

func hive():
	if me.state == 3:
		if now("broken"):
			turn_speed += 7.0
			tail_speed += 9.0
		if since < 0.5:
			# Her mind snaps
			to_turn = 0.17 * sin(time * 44.0)
			to_swell = 1.0 + 0.2 * sin(time * 50.0)
			for n in 8:
				shift[n] = Vector2(16.0 * sin(time * 40.0 + n * 2.0), 12.0 * cos(time * 37.0 + n * 3.0))
				hold[n] = 50.0
		else:
			var down := clampf(me.state_left * 2.5, 0.0, 1.0)
			to_size = Vector2(1.0 + 0.1 * down, 1.0 - 0.15 * down)
			to_turn = 0.2 * down
			to_tail = 0.3 * down
			to_head = -0.25 * down
			to_swell = 0.88 + 0.03 * sin(time * 3.0)
			for n in 8:
				pull[n] = Vector2(1.0 + 0.14 * down, 1.0 + (0.2 if n >= 4 else 0.13) * down)
				hold[n] = 14.0
			# One leg still twitches
			if int(since * 3.0) % 3 == 0:
				nudge(5, Vector2(6.0 * sin(time * 34.0), 0))
		return

	var mode: String = me.swarm.mode if is_instance_valid(me.swarm) else "gather"
	now(mode)
	if mode.ends_with("_up"):
		# Gathers them in
		var ready_amount := ease_in(since * 1.8)
		to_move = Vector2(-20.0 * ready_amount, 0)
		to_swell = 1.0 + 0.3 * ready_amount + 0.05 * sin(time * 26.0)
		feet(0, Vector2(1.0, 1.0 + 0.3 * ready_amount), Vector2(-20.0 * ready_amount, 0), 22.0)
	elif mode in ["wall", "cage", "scatter", "wheel"] and since < 0.55:
		# ATTACK
		if since < 0.05:
			move_speed += Vector2(120, 0)
			swell_speed -= 2.0
		to_move = Vector2(16, 0)
		feet(0, Vector2(1.0, 0.45), Vector2(32, 0), 45.0)
	else:
		# Conducts them like an orchestra
		var wave := sin(time * 6.2)
		to_turn = 0.09 * wave
		to_tail = -0.14 * wave
		to_head = 0.15 * sin(time * 6.2 + 0.8)
		to_swell = 1.0 + 0.12 * absf(wave)
		for n in [0, 4]:
			var part: float = time * 6.2 + (0.0 if n == 4 else PI)
			pull[n] = Vector2(1.0, 0.76 + 0.28 * cos(part))
			shift[n] = Vector2(-12.0 + 22.0 * sin(part), 0)
			hold[n] = 24.0
