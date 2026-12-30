extends "res://Scripts/Acting/acting_nest.gd"
# How every enemy acts. Like acting.gd for the wolf spider, this only changes how they
# LOOK. It never changes when they attack, how fast they are, or what hits you.
#
# Each frame it picks a pose from whatever the spider is doing, and springs pull it there.
# To change one spider, find its function near the bottom.
#
#   feet: 0 = front pair, 1 and 2 = middle pairs, 3 = back pair
#
# This is the main script. The rest of it is in the Acting folder, and each part builds on the last:
#   acting_base.gd       What every spider shares: the springs, the feet, and small helpers.
#   acting_shared.gd     Poses more than one spider uses, like leaping and being dizzy.
#   acting_den.gd        Poses for the jumper, the spitter, and the trapdoor.
#   acting_burrow.gd     Poses for the wheel spider, the cellar spider, and Hollowfang.
#   acting_bosses.gd     Poses for the mini bosses, and the lynx boss.
#   acting_hollow.gd     Poses for the Cold Hollow spiders.
#   acting_nest.gd       Poses for the molting spider, the peacock spider, and The Nest.

func _init(spider, new_kind: String):
	me = spider
	kind = new_kind
	var feel: Array = FEEL[kind]
	stiff = feel[0]
	damp = feel[1]
	waddle = feel[2]
	for n in 8:
		pull.append(Vector2.ONE)
		shift.append(Vector2.ZERO)
		hold.append(0.0)

# --- EVERY FRAME ---

func update(delta: float):
	time += delta
	landed += delta
	limp += delta
	since += delta
	var speed: float = me.velocity.length()
	walking = clampf(speed / maxf(me.creep_speed, 1.0), 0.0, 1.0)
	walk += speed * delta
	for n in 8:
		pull[n] = Vector2.ONE
		shift[n] = Vector2.ZERO
		hold[n] = 0.0

	# Breathing, and a bit of a waddle
	to_move = Vector2.ZERO
	to_size = Vector2(1.0 + 0.02 * sin(time * 4.5), 1.0 + 0.03 * sin(time * 4.5 + 0.6))
	to_turn = waddle * sin(walk * 0.09) * walking
	to_tail = -1.6 * waddle * sin(walk * 0.09 - 0.7) * walking
	to_head = 0.0
	to_swell = 1.0
	hop = 0.0

	match kind:
		"jumper":
			jumper(delta)
		"spitter":
			spitter()
		"trapdoor":
			trapdoor()
		"wheel":
			wheel()
		"cellar":
			cellar()
		"bell":
			bell()
		"mirror":
			mirror()
		"fishing":
			fishing()
		"ogre":
			ogre()
		"molting":
			molting()
		"peacock":
			peacock(delta)
		"sling":
			sling()
		"bolas":
			bolas()
		"pelican":
			pelican()
		"dewdrop":
			dewdrop()
		"goliath":
			goliath()
		"lynx":
			lynx(delta)
		"regius":
			regius(delta)
		"rattlejaw":
			rattlejaw()
		"landlord":
			landlord()
		"hive":
			hive()

	# Stunts take over the legs
	if me.flopping and not me.kicking:
		stun_pose()
	elif me.kicking:
		kick()
	elif me.tuck > 0.0:
		for n in 8:
			pull[n] = (pull[n] as Vector2).lerp(Vector2(0.42, 0.42), me.tuck)
			shift[n] = (shift[n] as Vector2) * (1.0 - 0.6 * me.tuck)
			hold[n] = maxf(hold[n], 45.0)
	elif me.flare > 0.0:
		feet(0, Vector2(0.85, 1.45), Vector2(8.0, 5.0) * me.kick_size, 40.0)
		feet(1, Vector2(0.8, 1.3), Vector2(5.0, 3.0) * me.kick_size, 40.0)

	# The springs
	move_speed += ((to_move - move) * stiff - move_speed * damp) * delta
	move += move_speed * delta
	turn_speed += ((to_turn - turn) * stiff - turn_speed * damp) * delta
	turn += turn_speed * delta
	tail_speed += ((to_tail - tail) * stiff * 0.6 - tail_speed * damp * 0.55) * delta
	tail += tail_speed * delta
	swell_speed += ((to_swell - swell) * stiff * 0.8 - swell_speed * damp * 0.6) * delta
	swell += swell_speed * delta
	size = size.lerp(to_size, 1.0 - exp(-24.0 * delta))
	head = lerpf(head, to_head, 1.0 - exp(-(30.0 if kind in ["jumper", "regius"] else 14.0) * delta))
