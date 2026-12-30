extends "res://Scripts/Acting/acting_hollow.gd"
# Poses for the molting spider, the peacock spider, and everyone who lives in The Nest.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- THE MOLTING SPIDER ---

func molting():
	if me.molting > 0.0:
		# Drags his legs out of the old ones, front pair first
		now("molt")
		var part: float = 1.0 - me.molting / me.MOLT_TIME
		for n in 8:
			var free := smoothstep(0.25 + (n % 4) * 0.1, 0.5 + (n % 4) * 0.12, part)
			pull[n] = Vector2(0.3, 0.3).lerp(Vector2(0.9, 0.85), free)
			shift[n] = Vector2(-16.0 * (1.0 - free), 0) + shiver(2.0)
			hold[n] = 40.0
		to_turn = 0.16 * sin(time * 22.0) * (1.0 - part)
	elif me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.2, 0.6)
	elif me.popped < 0.4:
		if now("pop"):
			swell_speed += 10.0
		feet(-1, Vector2(1.2, 1.35), Vector2(6, 0), 60.0)
	elif me.act == "wind":
		# Gets down low, and all his plates rattle
		now("wind")
		var ready_amount := ease_in(1.0 - me.act_left / me.act_total)
		to_move = Vector2(-10.0 * ready_amount, 0) + shiver(2.2 * ready_amount)
		to_size = Vector2(1.0 - 0.12 * ready_amount, 1.0 + 0.12 * ready_amount)
		to_tail = 0.13 * sin(time * 55.0) * ready_amount
		to_swell = 1.0 + 0.12 * ready_amount
		feet(-1, Vector2(1.0, 1.0 + 0.16 * ready_amount), Vector2.ZERO, 26.0)
		# One front leg scrapes the floor, like a bull
		nudge(0, Vector2(16.0 * sin(time * 13.0), 0))
	elif me.act == "charge":
		if now("charge"):
			move_speed += Vector2(220, 0)
		to_size = Vector2(1.2, 0.86)
		feet(0, Vector2(0.95, 0.55), Vector2(-4, 0), 45.0)
		for n: int in [1, 2, 3, 5, 6, 7]:
			var lap := time * 34.0 + n * 2.1
			pull[n] = Vector2(0.95, 0.8)
			shift[n] = Vector2(-10.0 + 15.0 * sin(lap), 5.0 * cos(lap))
			hold[n] = 45.0
	elif me.is_soft():
		# Wobbly new legs, like a baby deer
		now("soft")
		to_size = Vector2(1.0 + 0.05 * sin(time * 9.0), 1.0 - 0.05 * sin(time * 9.0))
		to_turn = 0.12 * sin(time * 5.0)
		to_swell = 1.0 + 0.07 * sin(time * 6.0)
		for n in 8:
			pull[n] = Vector2(0.86, 0.76)
			shift[n] = Vector2(7.0 * sin(walk * 0.12 + n * 2.4), 5.0 * cos(walk * 0.12 + n * 1.7)) + shiver(1.6)
			hold[n] = 16.0
	elif me.stage == 1:
		# Heavy. He leans into every step
		now("stomp")
		to_turn = 0.1 * sin(walk * 0.068) * walking
		to_move = Vector2(3.0 * sin(walk * 0.136), 0) * walking
	elif me.stage == 3:
		# Can't sit still
		now("frantic")
		to_head = 0.25 * sin(time * 19.0)
		to_tail += 0.18 * sin(time * 31.0)

# --- THE PEACOCK SPIDER ---

func peacock(delta: float):
	if me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.2, 0.6)
	elif me.act == "dance":
		# The third pair goes straight up and waves, while he slides from side to side
		now("dance")
		var wave := sin(time * 9.0)
		var slide := sin(time * 4.5)
		to_move = Vector2(3.0 * absf(wave), 13.0 * slide)
		to_turn = 0.1 * slide
		to_head = -0.22 * slide
		hop = 5.0 * absf(wave)
		for side in 2:
			var up := 0.5 + 0.5 * sin(time * 9.0 + PI * side)
			place(1 + side * 4, 40.0 + 12.0 * up, 52.0 + 18.0 * up, 34.0)
			place(2 + side * 4, 8.0 + 8.0 * (1.0 - up), 78.0 + 12.0 * (1.0 - up), 34.0)
	elif me.snap_left > 0.0:
		if now("snap"):
			move_speed += Vector2(-150, 0)
		place_pair(1, 46.0, 72.0, 48.0)
	else:
		# Looks around, very pleased with himself
		now("strut")
		glance_around(delta, 0.4, 1.0)
		to_tail += 0.1 * sin(time * 12.0) * walking

# --- THE NEST ---

func sling():
	if me.flying:
		# Stretched out like a dart
		now("fly")
		place_pair(0, 56.0, 7.0, 60.0)
		place_pair(1, 32.0, 14.0, 60.0)
		place_pair(2, -24.0, 13.0, 60.0)
		place_pair(3, -54.0, 7.0, 60.0)
	elif me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.2, 0.7)
	elif me.has_sling:
		# Holds on with its front feet, and hauls the line in with its back ones
		now("pull")
		var tight: float = me.pulled
		place_pair(0, 48.0 + 8.0 * tight, 9.0, 40.0)
		place(3, -50.0 + 8.0 * sin(time * 16.0) * (1.0 - tight), 7.0, 30.0)
		place(7, -50.0 - 8.0 * sin(time * 16.0) * (1.0 - tight), 7.0, 30.0)
		feet(1, Vector2(0.9, 1.0 + 0.2 * tight), Vector2(8.0 * tight, 0), 30.0)
		feet(2, Vector2(0.9, 1.0 + 0.2 * tight), Vector2(6.0 * tight, 0), 30.0)
		to_swell = 1.0 + 0.2 * tight
		to_head = 0.1 * sin(time * 3.0) * (1.0 - tight)
	else:
		# Quick little hops, like it's made of rubber
		now("bounce")
		hop = 5.0 * absf(sin(walk * 0.05)) * walking
		to_size = Vector2(1.0, 1.0) + Vector2(0.09, -0.09) * sin(walk * 0.1) * walking

func bolas():
	if me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.2, 0.5)
	elif me.threw < 0.35:
		# Throws his whole belly into it
		if now("throw"):
			move_speed += Vector2(230, 0)
			turn_speed -= 6.0
		place(4, 100.0, 6.0, 60.0)
	elif me.act == "swing":
		# Leans away from the ball, or he'd fall over
		now("swing")
		var facing: float = me.swing_angle - me.get_node("Body").rotation
		to_move = -Vector2.RIGHT.rotated(facing) * 7.0
		to_turn = 0.07 * sin(facing)
		var hand := Vector2(40, 22) + Vector2.RIGHT.rotated(facing) * 26.0
		place(4, hand.x, hand.y, 50.0)
		feet(3, Vector2(1.05, 1.12), Vector2.ZERO, 26.0)
	elif me.caught:
		# Hand over hand
		now("reel")
		for n: int in [0, 4]:
			var lap := time * 11.0 + (PI if n == 4 else 0.0)
			place(n, 66.0 + 24.0 * cos(lap), 13.0 + 6.0 * sin(lap), 40.0)
		to_move = Vector2(-7.0 + 4.0 * sin(time * 11.0), 0)
		to_tail = 0.1 * sin(time * 11.0)
		feet(3, Vector2(1.08, 1.1), Vector2(-4, 0), 26.0)
	else:
		# All that belly takes a moment to catch up
		now("waddle")
		to_tail = 0.22 * sin(walk * 0.085 - 1.0) * walking
		to_swell = 1.0 + 0.05 * sin(walk * 0.17) * walking
		place(4, 82.0 + 4.0 * sin(time * 2.6), 10.0, 24.0)

func pelican():
	if me.state == 3:
		now("hurt")
		if me.state_left > 0.0:
			feet(-1, Vector2(1.05, 1.05), shiver(2.0), 24.0)
	elif me.stabbing():
		if now("stab"):
			move_speed += Vector2(260, 0)
		feet(0, Vector2(0.9, 1.15), Vector2(6, 0), 40.0)
		feet(3, Vector2(1.15, 1.0), Vector2(-6, 0), 40.0)
	elif me.act == "aim":
		# Leans back on its long legs
		now("aim")
		var ready_amount := ease_in(1.0 - me.act_left / me.act_total)
		to_move = Vector2(-13.0 * ready_amount, 0) + shiver(1.2 * ready_amount)
		to_size = Vector2(1.0 - 0.1 * ready_amount, 1.0 + 0.06 * ready_amount)
		to_swell = 1.0 + 0.16 * ready_amount
		feet(0, Vector2(0.85, 1.2), Vector2(9.0 * ready_amount, 0), 24.0)
		feet(1, Vector2(1.0, 1.1), Vector2(10.0 * ready_amount, 0), 24.0)
	elif me.act == "rear":
		# Sits back, with both front legs cocked
		now("rear")
		var cocked := ease_in(1.0 - me.act_left / me.act_total)
		to_move = Vector2(-14.0 * cocked, 0) + shiver(1.5 * cocked)
		to_size = Vector2(1.0 - 0.16 * cocked, 1.0 + 0.1 * cocked)
		place_pair(0, 62.0 - 32.0 * cocked, 46.0 - 14.0 * cocked, 30.0)
		feet(2, Vector2(1.05, 1.1), Vector2.ZERO, 26.0)
		feet(3, Vector2(1.1, 1.1), Vector2(-4, 0), 26.0)
	elif me.act == "kick":
		# Bam. Both of them at once
		if now("kick"):
			move_speed += Vector2(330, 0)
		to_size = Vector2(1.16, 0.9)
		place_pair(0, 106.0, 9.0, 70.0)
		feet(3, Vector2(1.15, 1.0), Vector2(-8, 0), 40.0)
	else:
		# Struts like a wading bird. Its body stays level, and its feet do all the work
		now("wade")
		to_move = Vector2(4.0 * sin(walk * 0.12), 0) * walking
		to_turn = 0.0

func dewdrop():
	if me.leaving > 0.0:
		# Up the thread, two feet at a time
		now("climb")
		for n in 8:
			var lap := time * 24.0 + (PI if n % 2 == 1 else 0.0)
			pull[n] = Vector2(0.45, 0.4)
			shift[n] = Vector2(9.0 * sin(lap), 3.0 * cos(lap))
			hold[n] = 50.0
	elif me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.2, 0.8)
	elif me.act == "run":
		# Pedals so fast that you can't see its feet
		now("run")
		for n in 8:
			var lap := time * 42.0 + (n % 4) * 1.5 + (PI if n > 3 else 0.0)
			pull[n] = Vector2(0.85, 0.8)
			shift[n] = Vector2(13.0 * sin(lap), 6.0 * cos(lap))
			hold[n] = 55.0
		if me.carrying > 0:
			feet(3, Vector2.ZERO, Vector2(-32.0, 14.0), 40.0)
		to_tail = 0.1 * sin(time * 40.0)
	elif me.act == "sneak":
		# Lifts one foot at a time, way too high
		now("sneak")
		to_size = Vector2(0.94, 0.94)
		to_head = 0.35 * sin(time * 2.6)
		for n in 8:
			var lift := maxf(sin(time * 7.0 + (n % 4) * 1.6 + (PI if n > 3 else 0.0)), 0.0)
			pull[n] = Vector2(0.9, 0.78 + 0.34 * lift)
			shift[n] = Vector2(9.0 * lift, 0)
			hold[n] = 26.0
	else:
		now("scurry")
		glance_around(0.016, 0.5, 0.7)
		if me.carrying > 0:
			feet(3, Vector2.ZERO, Vector2(-32.0, 14.0), 30.0)

# --- STUNNED ---

func stun_pose():
	var age: float = me.flop_age
	match kind:
		"molting":
			# Everything goes in the shell
			feet(-1, Vector2(0.34, 0.36), Vector2(4, 0), 36.0)
			to_swell = 0.86
			to_size = Vector2(0.94, 1.04)
		"peacock":
			# Covers his face with his front legs, and peeks
			var peek := smoothstep(0.55, 0.95, sin(time * 3.0))
			place_pair(0, 25.0, 3.0 + 13.0 * peek, 26.0)
			place_pair(1, 20.0, 9.0 + 13.0 * peek, 26.0)
			feet(2, Vector2(0.55, 0.6), Vector2.ZERO, 26.0)
			feet(3, Vector2(0.55, 0.6), Vector2.ZERO, 26.0)
			to_swell = 0.82
			to_move = shiver(1.4)
		"sling":
			# Every leg is a spring now
			var beat := cos(age * 34.0) * exp(-1.1 * age)
			feet(-1, Vector2.ONE * (0.92 + 0.34 * beat), Vector2.ZERO, 55.0)
			to_tail = 0.3 * beat
		"bolas":
			# His feet don't reach the floor. They try, though
			for n in 8:
				pull[n] = Vector2(0.62, 0.66)
				shift[n] = Vector2(9.0 * sin(time * 10.0 + n * 0.8), 5.0 * cos(time * 10.0 + n * 0.8))
				hold[n] = 24.0
			to_swell = 1.1
		"pelican":
			# Does the splits
			var down := smoothstep(0.0, 0.25, age)
			feet(-1, Vector2(1.0 + 0.16 * down, 1.0 + 0.24 * down), Vector2.ZERO, 26.0)
			to_size = Vector2(1.04, 0.94)
		"dewdrop":
			# Balls up
			feet(-1, Vector2(0.46, 0.48), Vector2.ZERO, 40.0)
			for n in 8:
				nudge(n, shiver(2.5))
		_:
			super()
