extends "res://Scripts/Acting/acting_shared.gd"
# Poses for the jumper, the spitter, and the trapdoor.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- MOSSY DEN ---

func jumper(delta: float):
	crouch_and_leap(9.0)
	if me.state == 1:
		# Wiggles its butt, just like a cat
		var tense := clampf(1.0 - me.state_left / maxf(me.crouch_time, 0.05), 0.0, 1.0)
		to_tail = 0.42 * sin(time * 24.0) * tense
		to_turn = 0.1 * sin(time * 24.0 + 1.0) * tense
	elif me.state == 2:
		# Both paws go for you, one after the other
		for n: int in [0, 4]:
			nudge(n, Vector2(15.0 * sin(time * 34.0 + (PI if n == 4 else 0.0)), 0))
	if me.state == 0:
		glance_around(delta, 0.5, 1.0)
	elif me.state == 3:
		to_head = 0.25 * sin(time * 5.0)
	if me.state != 2:
		splay(0.26, 0.3)

func spitter():
	var filling: float = 1.0 - me.aim_left / me.spit_time if me.aim_left > 0.0 else 0.0
	if me.state == 2:
		crouch_and_leap(8.0)
		return
	if me.stream_left > 0.0:
		# Hosing you down, and getting emptier
		now("stream")
		to_swell = 1.1 + 0.75 * me.stream_left / me.stream_time + 0.07 * sin(time * 50.0)
		to_move = Vector2(-10.0 + 5.0 * sin(time * 50.0), 0)
		feet(-1, Vector2(1.04, 1.1), Vector2.ZERO, 26.0)
		limp = 0.0
	elif filling > 0.0:
		# Leans way back and fills up
		now("fill")
		var full := ease_in(filling)
		to_swell = 1.0 + 0.85 * full + 0.07 * sin(time * 30.0) * full
		to_move = Vector2(-30.0 * full, 0)
		to_size = Vector2(1.0 - 0.14 * full, 1.0 + 0.14 * full)
		feet(0, Vector2(1.0, 1.0 - 0.45 * full), Vector2(-28.0 * full, 0), 24.0)
		feet(1, Vector2(1.0, 1.0 - 0.14 * full), Vector2(6.0 * full, 0), 24.0)
		feet(2, Vector2(1.0, 1.0 - 0.14 * full), Vector2(6.0 * full, 0), 24.0)
		feet(3, Vector2(1.0, 1.0 - 0.18 * full), Vector2(18.0 * full, 0), 24.0)
	else:
		if was == "fill" and me.state != 3:
			# Whips forward and lets go of everything
			move_speed += Vector2(820, 0)
			swell_speed -= 9.0
			tail_speed += 8.0
			limp = 0.0
		now("walk")
		to_move = Vector2(5.0 * sin(walk * 0.18), 0) * walking
		if limp < 0.35:
			feet(-1, Vector2(1.04, 1.12), Vector2(8, 0), 30.0)
			to_swell = 0.86
		elif limp < 1.3 and walking < 0.6:
			# Wipes his mouth
			var wipe := sin(PI * (limp - 0.35) / 0.95)
			to_head = 0.25 * sin(time * 16.0) * wipe
			feet(0, Vector2(1.0, 1.0 - 0.75 * wipe), Vector2(-44.0 * wipe + 6.0 * sin(time * 24.0), 0), 22.0)
	if me.state == 3:
		to_turn = 0.16 * sin(time * 13.0)

func trapdoor():
	if me.digging > 0.0:
		now("dig")
		if me.digging > me.dig_total * 0.5:
			# Shuffles around in a circle
			for n in 8:
				shift[n] = Vector2(9.0 * sin(time * 40.0 + n * 2.0), 0)
				hold[n] = 34.0
		else:
			# Legs trail behind, straight up out of the hole
			feet(-1, Vector2(0.42, 0.62), Vector2(-34, 0), 34.0)
		return
	if me.state == 1 and not me.buried:
		# Rears up with his front legs out
		var ready_amount := ease_in(1.4 * (1.0 - me.state_left / maxf(me.crouch_time, 0.05)))
		now("rear")
		rear_up(ready_amount, 24.0)
	elif me.state == 2:
		var flown := clampf(1.0 - me.state_left / me.leap_time, 0.0, 1.0)
		now("leap")
		if me.bursting and flown < 0.5:
			# Front legs thrown wide, back ones still down the hole
			feet(0, Vector2(0.85, 1.5), Vector2(12, 5), 60.0)
			feet(1, Vector2(0.7, 1.5), Vector2(6, 3), 60.0)
			feet(2, Vector2(0.6, 0.8), Vector2(-6, 0), 60.0)
			feet(3, Vector2(0.5, 0.5), Vector2(-10, 0), 60.0)
			return
		feet(-1, Vector2(1.0, 0.7), Vector2(-26, 0), 55.0)
		feet(0, Vector2(1.0, 0.85), Vector2(24, 0), 55.0)
		feet(1, Vector2(1.0, 0.9), Vector2(22, 0), 55.0)
		if flown > 0.7:
			to_size = Vector2(0.75, 1.5)
	elif me.throw_left > 0.0:
		now("scoop")
		rear_up(ease_in(1.0 - me.throw_left / 0.4) * 0.7, 18.0)
		to_head = 0.2 * sin(time * 30.0)
	else:
		if was == "leap":
			landed = 0.0
			tail_speed += 8.0
		elif was == "scoop":
			move_speed += Vector2(520, 0)
		now("ground")
		splay(0.24, 0.35)
		if me.state == 3 and landed > 0.35:
			to_turn = 0.1 * sin(time * 9.0)

func rear_up(amount: float, reach: float):
	to_move = Vector2(-0.7 * reach * amount, 0)
	to_size = Vector2(1.0 - 0.18 * amount, 1.0 + 0.14 * amount)
	feet(0, Vector2(1.0, 1.0 - 0.42 * amount), Vector2(reach * amount, 0), 30.0)
	feet(1, Vector2(1.0, 1.0 - 0.3 * amount), Vector2(reach * 0.8 * amount, 0), 30.0)
	feet(3, Vector2.ONE, Vector2(-7.0 * amount, 0), 30.0)
