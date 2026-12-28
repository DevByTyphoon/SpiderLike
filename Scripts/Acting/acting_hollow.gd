extends "res://Scripts/Acting/acting_bosses.gd"
# Poses for the Cold Hollow spiders.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- COLD HOLLOW ---

func bell():
	if me.state == 3:
		now("hurt")
		if me.bubble > 0:
			# Tumbles around inside the bubble
			to_turn = 0.35 * sin(time * 14.0)
			feet(-1, Vector2(0.72, 0.72), Vector2.ZERO, 26.0)
		else:
			dizzy(me.state_left + 0.4, 1.0)
	elif me.blow_left > 0.0:
		now("blow")
		to_move = Vector2(8.0 + 3.0 * sin(time * 45.0), 0)
		to_swell = 0.75 + 0.45 * me.blow_left / me.blow_time
		to_size = Vector2(1.12, 0.92)
		feet(-1, Vector2(0.95, 1.08), Vector2(-4, 0), 26.0)
	elif me.aim_left > 0.0:
		# Leans back and takes a huge breath
		now("breathe")
		var ready_amount := ease_in(1.0 - me.aim_left / me.aim_time)
		to_move = Vector2(-11.0 * ready_amount, 0)
		to_swell = 1.0 + 0.45 * ready_amount
		feet(0, Vector2(0.75, 1.15), Vector2(10.0 * ready_amount, 0), 26.0)
		feet(3, Vector2(0.9, 1.0), Vector2.ZERO, 26.0)
	elif me.grow_left > 0.0:
		# Pulls its legs in, and works the back ones to build the bubble
		now("grow")
		feet(-1, Vector2(0.7, 0.7), Vector2.ZERO, 24.0)
		for n: int in [3, 7]:
			var lap := time * 16.0 + (PI if n == 7 else 0.0)
			nudge(n, Vector2(9.0 * cos(lap), 7.0 * sin(lap)))
		to_tail = 0.16 * sin(time * 16.0)
		to_swell = 1.0 + 0.1 * sin(time * 12.0)
	elif me.bubble > 0:
		# Floats along, rocking and paddling
		now("float")
		to_turn = 0.1 * sin(time * 2.3)
		to_tail = 0.14 * sin(time * 2.3 - 0.8)
		to_move = Vector2(0, 3.0 * sin(time * 1.7))
		for n in 8:
			var lap := time * (3.0 + 5.0 * walking) + n * 1.9
			pull[n] = Vector2(0.84, 0.84)
			shift[n] = Vector2(6.0 * sin(lap), 3.5 * cos(lap))
			hold[n] = 16.0
	else:
		# No bubble, and it's not happy about it
		now("panic")
		to_head = 0.35 * sin(time * 15.0)
		to_tail += 0.2 * sin(time * 20.0)

func mirror():
	if me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.3, 0.7)
	elif me.aim_left > 0.0:
		# Gets low, and tips its mirrors up to catch the light
		now("aim")
		var ready_amount := ease_in(1.0 - me.aim_left / me.aim_time)
		to_move = Vector2(-8.0 * ready_amount, 0) + shiver(1.6 * ready_amount)
		to_swell = 1.0 + 0.35 * ready_amount
		feet(-1, Vector2(1.0, 1.0 + 0.1 * ready_amount), Vector2.ZERO, 26.0)
		feet(0, Vector2(0.8, 1.35), Vector2(12.0 * ready_amount, 0), 26.0)
	elif me.fired < 0.4:
		# Everything flies out with the shot
		if now("fire"):
			swell_speed -= 9.0
		var left: float = 1.0 - me.fired / 0.4
		feet(-1, Vector2.ONE * (1.0 + 0.22 * left), Vector2.ZERO, 34.0)
	elif me.freeze_left > 0.0 and walking < 0.2:
		# Completely still, except for one front leg feeling around
		now("still")
		to_size = Vector2.ONE
		place(0 if me.strafe > 0.0 else 4, 62.0 + 7.0 * sin(time * 9.0), 26.0 + 9.0 * cos(time * 6.0), 18.0)
		if me.dull_left > 0.0:
			to_swell = 0.86
	else:
		now("scurry")
		to_tail += 0.12 * sin(time * 26.0) * walking

func fishing():
	if me.under and me.act == "crack":
		# Pulls everything in, ready to burst
		now("crack")
		var ready_amount := ease_in(1.0 - me.act_left / me.act_total)
		to_size = Vector2.ONE * (1.0 - 0.15 * ready_amount)
		to_move = shiver(3.0 * ready_amount)
		feet(-1, Vector2.ONE * (1.0 - 0.45 * ready_amount), Vector2.ZERO, 22.0)
	elif me.under:
		# Long, slow strokes, one side and then the other
		now("swim")
		to_tail = 0.12 * sin(time * 4.0)
		to_turn = 0.07 * sin(time * 4.0 + 0.8)
		for n in 8:
			var lap := time * (3.0 + 3.0 * walking) + (n % 4) * 0.7 + (PI if n > 3 else 0.0)
			pull[n] = Vector2(1.0, 0.92 + 0.12 * cos(lap))
			shift[n] = Vector2(16.0 * sin(lap), 0)
			hold[n] = 14.0
	elif me.state == 3:
		now("hurt")
		dizzy(me.state_left + 0.3, 0.8)
	elif me.broke < 0.45:
		# Every leg flies out at once
		now("burst")
		var left: float = 1.0 - me.broke / 0.45
		hop = 34.0 * sin(PI * clampf(me.broke / 0.4, 0.0, 1.0))
		feet(-1, Vector2.ONE * (1.0 + 0.35 * left), Vector2.ZERO, 40.0)
		feet(0, Vector2(1.1, 1.3), Vector2(16.0 * left, 0), 40.0)
	else:
		# Low and wide, with its front legs out feeling for you
		now("fight")
		to_move = Vector2(3.0 * sin(time * 3.0), 0)
		if walking < 0.5:
			feet(0, Vector2(1.08, 0.8), Vector2(8.0 + 5.0 * sin(time * 8.0), 4.0 * cos(time * 6.0)), 18.0)
