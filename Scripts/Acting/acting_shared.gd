extends "res://Scripts/Acting/acting_base.gd"
# Poses more than one spider uses, like leaping and being dizzy.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SHARED POSES ---

func crouch_and_leap(back: float):
	# Used by everything that jumps. Pulls in, trails its legs, then reaches for the ground
	var state: int = me.state
	if state == 1:
		var ready_amount := clampf(1.0 - me.state_left / maxf(me.crouch_time, 0.05), 0.0, 1.0)
		to_move = Vector2(-back * ready_amount, 0)
		to_tail = 0.12 * sin(time * 40.0) * ready_amount
		feet(-1, Vector2(1.0 - 0.14 * ready_amount, 1.0 + 0.12 * ready_amount), Vector2.ZERO, 28.0)
	elif state == 2:
		var flown := clampf(1.0 - me.state_left / me.leap_time, 0.0, 1.0)
		if flown < 0.55:
			feet(-1, Vector2(1.0, 0.55), Vector2(-26, 0), 55.0)
		else:
			# The stretch lets go, so it can spread out for the landing
			to_size = Vector2(0.72, 1.6)
			feet(-1, Vector2(1.0, 1.16), Vector2(3, 0), 55.0)
			feet(0, Vector2(1.0, 1.1), Vector2(18, 0), 55.0)
			feet(1, Vector2(1.0, 1.16), Vector2(13, 0), 55.0)
	if was == "leap" and state != 2:
		landed = 0.0
		tail_speed += 9.0
		move_speed += Vector2(90, 0)
	now("leap" if state == 2 else "ground")

func kick():
	# On its back. Panics at first, then slows down
	var pace := 17.0 - 9.0 * smoothstep(0.8, 2.4, since_flop())
	to_turn = 0.14 * sin(time * pace * 0.55)
	to_tail = 0.25 * sin(time * pace * 0.55 + 1.0)
	to_head = 0.2 * sin(time * pace * 0.7)
	for n in 8:
		pull[n] = Vector2(0.6, 0.6)
		shift[n] = Vector2(14.0 * sin(time * pace + n * 2.1), 11.0 * cos(time * pace * 0.9 + n * 1.7)) * me.kick_size
		hold[n] = 30.0

func since_flop() -> float:
	return me.flop_age

func splay(wide: float, seconds: float):
	# Legs slide out from the landing
	if landed < seconds:
		var left := 1.0 - landed / seconds
		feet(-1, Vector2(1.0 + wide * 0.8 * left, 1.0 + wide * left), Vector2.ZERO, 30.0)

func dizzy(left: float, amount: float):
	# Everything sways, and none of it agrees
	var swing := minf(left, 1.0) * amount
	to_turn = 0.42 * swing * sin(time * 8.0)
	to_head = 0.5 * swing * sin(time * 8.0 + 1.0)
	to_tail = 0.5 * swing * sin(time * 8.0 - 1.0)
	to_move = Vector2(0, 5.0 * swing * sin(time * 6.0))
	for n in 8:
		shift[n] = Vector2(12.0 * sin(time * 8.0 + n * 1.5), 8.0 * cos(time * 8.0 + n)) * swing
		pull[n] = Vector2.ONE * (1.0 + 0.07 * swing)
		hold[n] = 18.0
