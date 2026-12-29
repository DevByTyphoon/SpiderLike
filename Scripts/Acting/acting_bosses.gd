extends "res://Scripts/Acting/acting_burrow.gd"
# Poses for the mini bosses, and the lynx boss.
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
	# Her legs just hang there while she floats, like a jellyfish
	for n in 8:
		var drift: float = time * 2.4 - (n % 4) * 0.7
		pull[n] = Vector2(0.72, 0.74) + Vector2(0.07, 0.1) * sin(drift)
		shift[n] = Vector2(-9.0 * walking + 7.0 * sin(drift - 0.8), 5.0 * cos(drift))
		hold[n] = 11.0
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

# --- THE LYNX ---

func lynx(delta: float):
	# All legs. Each attack has its own shape, so you can tell what's coming
	var mode: String = me.mode
	var fresh := now(mode)
	match mode:
		"walk":
			# Front legs up, feeling the air
			for n in [0, 4]:
				var part: float = time * 5.0 + (1.9 if n == 4 else 0.0)
				place(n, 150.0 + 26.0 * sin(part), 62.0 + 20.0 * cos(part * 0.8), 16.0)
			hop = 5.0 * absf(sin(walk * 0.05)) * walking
			to_size += Vector2(0.06, -0.05) * sin(walk * 0.1) * walking
			glance_around(delta, 0.3, 1.2)
		"asleep", "hide", "stalk":
			# Stretches out flat, like a twig. Real ones do this
			var beat_part := 3.0 * sin(time * 5.0)
			for n in 8:
				var spot: Vector2 = [Vector2(210, 20), Vector2(150, 34), Vector2(-104, 34), Vector2(-206, 20)][n % 4]
				place(n, spot.x + beat_part * (1.0 if n % 4 < 2 else -1.0), spot.y, 14.0)
				if mode == "stalk":
					var part: float = time * 15.0 + (n % 4) * 1.4 + (PI if n > 3 else 0.0)
					nudge(n, Vector2(26.0 * sin(part), 9.0 * maxf(cos(part), 0.0)))
					hold[n] = 24.0
			to_size = Vector2(1.16, 0.8)
			to_tail = 0.05 * sin(time * 6.0)
		"wind_pounce":
			# Coils up and wiggles, like a cat
			var ready_amount := ease_in(since / 0.34)
			var tense := clampf((since - 0.3) / 0.3, 0.0, 1.0)
			to_move = Vector2(-40.0 * ready_amount, 0) + shiver(2.5 * tense)
			to_size = Vector2(1.0 - 0.2 * ready_amount, 1.0 + 0.18 * ready_amount)
			to_tail = 0.34 * sin(time * 27.0) * tense
			to_turn = 0.09 * sin(time * 27.0 + 1.0) * tense
			to_head = 0.05 * sin(time * 40.0) * tense
			place_pair(0, 172.0 - 46.0 * ready_amount, 85.0 + 44.0 * ready_amount, 22.0)
			place_pair(1, 75.0 - 6.0 * ready_amount, 130.0 - 18.0 * ready_amount, 22.0)
			place_pair(2, -44.0 - 4.0 * ready_amount, 129.0 - 34.0 * ready_amount, 22.0)
			place_pair(3, -153.0 + 42.0 * ready_amount, 92.0 - 14.0 * ready_amount, 22.0)
		"air":
			# Flies like a spear, then opens up like a hand
			var flown := clampf(1.0 - me.mode_left / me.leap_time, 0.0, 1.0)
			if me.hopping:
				# Springs backward like a grasshopper, with all her legs left behind
				place_pair(0, 205.0, 24.0, 40.0)
				place_pair(1, 168.0, 50.0, 40.0)
				place_pair(2, 60.0, 110.0 - 40.0 * flown, 40.0)
				place_pair(3, -120.0, 70.0 + 30.0 * flown, 40.0)
				to_size = Vector2(1.25, 0.8)
				landed = 0.0
				return
			if flown < 0.5:
				place_pair(0, -30.0, 46.0, 40.0)
				place_pair(1, -90.0, 56.0, 40.0)
				place_pair(2, -150.0, 46.0, 40.0)
				place_pair(3, -205.0, 24.0, 40.0)
				to_size = Vector2.ONE
			else:
				place_pair(0, 196.0, 58.0, 34.0)
				place_pair(1, 142.0, 112.0, 34.0)
				place_pair(2, 30.0, 150.0, 34.0)
				place_pair(3, -90.0, 128.0, 34.0)
				to_size = Vector2(0.72, 1.55)
			landed = 0.0
		"rest":
			if fresh:
				move_speed += Vector2(260, 0)
				tail_speed += 9.0
			if since < 0.45:
				var left := 1.0 - since / 0.45
				feet(-1, Vector2(1.0 + 0.16 * left, 1.0 + 0.3 * left), Vector2(10.0 * left, 0), 22.0)
			to_size = Vector2(1.0 + 0.02 * sin(time * 11.0), 0.93 + 0.08 * sin(time * 11.0))
			to_head = 0.12 * sin(time * 5.5)
		"wind_spray":
			# Throws her front legs up and fills with venom
			var full := ease_in(since / 0.4)
			var tense := clampf((since - 0.35) / 0.3, 0.0, 1.0)
			to_move = Vector2(-46.0 * full - 10.0 * tense, 0) + shiver(2.0 * tense)
			to_size = Vector2(1.0 - 0.2 * full, 1.0 + 0.14 * full)
			to_swell = 1.0 + 0.5 * full + 0.07 * sin(time * 36.0) * full
			to_head = 0.07 * sin(time * 46.0) * full
			for n in [0, 4]:
				place(n, 172.0 - 66.0 * full + 8.0 * sin(time * 22.0 + n), 85.0 + 88.0 * full, 24.0)
			for n in [1, 5]:
				place(n, 75.0 + 44.0 * full, 130.0 + 16.0 * full + 6.0 * sin(time * 22.0 + n), 24.0)
		"spray":
			if fresh:
				move_speed += Vector2(1100, 0)
				count = me.shots
			if count != me.shots:
				# Every blob kicks her back
				count = me.shots
				move_speed += Vector2(-330, 0)
				swell_speed += 5.0
				tail_speed += 2.4 if count % 2 == 1 else -2.4
			to_move = Vector2(22, 0)
			to_swell = 1.0 + 0.3 * clampf(me.mode_left / 1.7, 0.0, 1.0)
			place_pair(0, 150.0, 122.0, 24.0)
			place_pair(1, 58.0, 140.0, 24.0)
		"wind_thorns":
			# Up on her toes, twisting tight like a spring
			var up := ease_in(since / 0.55)
			hop = 44.0 * up
			to_turn = -0.75 * up + 0.05 * sin(time * 55.0) * up
			to_tail = 0.5 * up
			to_size = Vector2.ONE * (1.0 + 0.12 * up)
			feet(-1, Vector2(1.0 - 0.4 * up, 1.0 - 0.36 * up), Vector2.ZERO, 22.0)
		"whirl":
			if fresh:
				tail_speed -= 14.0
			feet(-1, Vector2(1.16, 1.16), Vector2.ZERO, 26.0)
			to_size = Vector2(1.1, 0.9)
		"bloom":
			# Opens and closes like a flower, once for every ring
			if fresh:
				count = me.shots
			if count != me.shots:
				count = me.shots
				landed = 0.0
				swell_speed += 9.0
			var open := maxf(1.0 - landed / 0.32, 0.0)
			hop = 20.0 * (1.0 - open)
			feet(-1, Vector2.ONE * (0.72 + 0.42 * open * open), Vector2.ZERO, 34.0)
			to_size = Vector2.ONE * (0.94 + 0.2 * open * open)
			to_turn = 0.12 * sin(time * 4.0)
			to_tail = 0.25 * sin(time * 4.0 - 0.8)
		"wind_swat":
			# All four front legs go up
			var up := ease_in(since / 0.2)
			to_move = Vector2(-26.0 * up, 0)
			to_size = Vector2(1.0 - 0.14 * up, 1.0 + 0.14 * up)
			to_head = 0.1 * sin(time * 50.0)
			place_pair(0, 104.0, 150.0, 30.0)
			place_pair(1, 80.0, 176.0, 30.0)
		"swat":
			# And come down on you
			if fresh:
				move_speed += Vector2(900, 0)
				tail_speed += 8.0
			to_size = Vector2(1.14, 0.88)
			place_pair(0, 176.0, 14.0, 60.0)
			place_pair(1, 150.0, 58.0, 60.0)
		"wind_brood":
			# Drums on the ground, and they hear her
			to_move = Vector2(-16, 0)
			to_swell = 1.0 + 0.16 * absf(sin(time * 17.0))
			to_tail = 0.2 * sin(time * 17.0)
			for n in [0, 4]:
				var tap := absf(sin(time * 17.0 + (PI / 2.0 if n == 4 else 0.0)))
				place(n, 176.0 - 66.0 * tap, 60.0 + 26.0 * tap, 55.0)
		"roar":
			var up := ease_in(since / 0.18)
			to_move = Vector2(-30.0 * up, 0) + shiver(4.0 * up)
			to_size = Vector2(1.0 - 0.16 * up, 1.0 + 0.16 * up)
			to_head = 0.14 * sin(time * 50.0)
			to_swell = 1.2
			hop = 8.0 * absf(sin(time * 20.0))
			place_pair(0, 120.0, 178.0, 24.0)
			place_pair(1, 118.0, 132.0, 24.0)
			for n in [0, 1, 4, 5]:
				nudge(n, shiver(9.0))
		"stunned":
			# Curls up like a dead spider, with a twitch in every leg
			if fresh:
				turn_speed += 9.0
				tail_speed += 10.0
			if me.mode_left > 0.35:
				var curl := ease_in(since / 0.22)
				for n in 8:
					var twitch := sin(time * 44.0 + n) * 7.0 if sin(time * 3.1 + n * 2.3) > 0.72 else 0.0
					pull[n] = Vector2.ONE * (1.0 - 0.6 * curl)
					shift[n] = Vector2(twitch, absf(twitch) * 0.6)
					hold[n] = 20.0
				to_size = Vector2(0.94, 0.9 + 0.04 * sin(time * 4.0))
				to_turn = 0.35 + 0.05 * sin(time * 3.0)
				to_tail = 0.45
				to_head = -0.3
			else:
				# Snaps back open. She's awake
				feet(-1, Vector2(1.14, 1.2), Vector2.ZERO, 30.0)
				to_head = 0.4 * sin(time * 44.0)
