extends RefCounted
# How the wolf spider acts. This only changes how he LOOKS, never how he plays:
# it leans his body, moves his feet, turns his head, and opens his jaws.
#
# Every frame it picks a pose from whatever you're doing. The pose is only a goal,
# and springs pull him toward it, so he always overshoots a little and settles.
#
#   feet: 0 = front pair, 1 and 2 = middle pairs, 3 = back pair

const STIFF := 380.0      # higher = snappier
const DAMP := 27.0        # lower = bouncier
const SLOW := 60.0        # below this speed he counts as standing still

var me                    # the player
var act := ""             # a longer animation: rank1 to rank4, or egg
var clock := 0.0
var time := 0.0
var still := 0.0          # how long you've been standing around
var strength := 1.0       # rank ups are smaller while you're in danger
var beat := 0             # how many drum taps or stomps have happened

var move := Vector2.ZERO
var move_speed := Vector2.ZERO
var size := Vector2.ONE
var turn := 0.0
var turn_speed := 0.0
var head := 0.0
var tail := 0.0
var jaw := 0.1
var hop := 0.0
var flip := 1.0           # 1 is upright, -1 is upside down
var blood := 0.0
var sway := Transform2D.IDENTITY   # moves the tops of the legs along with the body

var thrash := 0.0         # shaking something in his jaws
var low := 0.0            # crouched after a Slam
var skid := 0.0           # sliding out of a spin
var glance := 0.0         # looks back after a Counter
var brake := 0.0          # digging in after a sprint
var stride := 0.0         # where he is in the gallop
var strides := 0
var was_spinning := false
var was_slamming := false

var pull := []            # how far each foot stretches out from its usual spot
var shift := []           # and how far it moves. Y goes away from the body
var hold := []            # how hard it's held there. 0 means it walks like normal

func _init(player):
	me = player
	for n in 8:
		pull.append(Vector2.ONE)
		shift.append(Vector2.ZERO)
		hold.append(0.0)

# --- STARTING THINGS ---

func rank_up(rank: int):
	if act == "egg":
		return
	start("rank%d" % clampi(rank, 1, 4))
	# With something close by, he only does a quick version
	strength = 0.45 if is_in_danger() else 1.0

func start(new_act: String):
	act = new_act
	clock = 0.0
	beat = 0
	strength = 1.0

func on_bite_hit(kind: String):
	blood = 2.5
	thrash = {"crunch": 0.42, "charge": 0.42, "zip": 0.36, "rip": 0.3}.get(kind, 0.16)

func start_sprint():
	# Springs forward from a crouch
	stride = -PI / 2.0
	strides = 0
	brake = 0.0
	act = ""
	move_speed += Vector2(380, 0)

func on_riposte():
	glance = 0.95
	turn_speed += 9.0
	move_speed += Vector2(420, 0)

func is_in_danger() -> bool:
	for enemy in Juice.get_enemies():
		if is_instance_valid(enemy) and enemy.global_position.distance_to(me.global_position) < 280.0:
			return true
	return false

func is_attacking() -> bool:
	return me.is_busy() or me.bite_left > 0.0 or me.dodge_left > 0.0 or me.charging

# --- POSES ---

func feet(pair: int, stretch: Vector2, extra: Vector2, grip: float):
	for n in 8:
		if pair == -1 or n % 4 == pair:
			pull[n] = stretch
			shift[n] = extra
			hold[n] = grip

func foot(n: int, side: float, rest: Vector2) -> Vector2:
	# legs.gd asks this where each foot belongs
	var extra: Vector2 = shift[n]
	return rest * (pull[n] as Vector2) + Vector2(extra.x, extra.y * side)

func update(delta: float):
	time += delta
	clock += delta
	thrash = maxf(thrash - delta, 0.0)
	low = maxf(low - delta, 0.0)
	skid = maxf(skid - delta, 0.0)
	glance = maxf(glance - delta, 0.0)
	brake = maxf(brake - delta, 0.0)
	blood = maxf(blood - delta, 0.0)
	for n in 8:
		pull[n] = Vector2.ONE
		shift[n] = Vector2.ZERO
		hold[n] = 0.0

	var speed: float = me.velocity.length()
	var calm := clampf(1.0 - speed / 160.0, 0.0, 1.0)
	still = still + delta if speed < SLOW and not is_attacking() else 0.0
	if act != "" and is_attacking():
		act = ""

	# The goals. Everything below only changes these
	var to_move := Vector2.ZERO
	var to_size := Vector2.ONE
	var to_turn := 0.0
	var to_head := 0.0
	var to_tail := 0.0
	var to_jaw := 0.1
	hop = 0.0
	flip = 1.0

	# Low and patient when he's not doing anything
	to_size += Vector2(0.015 * sin(time * 4.0), 0.025 * sin(time * 4.0 + 0.5)) * calm
	to_head = 0.09 * sin(time * 1.7) * calm

	# Coming out of a spin or a Slam
	if was_spinning and me.sweep_left <= 0.0:
		skid = 0.45
		turn_speed += 7.0
		Juice.burst(me.global_position, Vector2.UP, 8, Color.LIGHT_GRAY, 180.0, 0.6)
	was_spinning = me.sweep_left > 0.0
	if was_slamming and me.slam_left <= 0.0:
		low = 0.75
	was_slamming = me.slam_left > 0.0

	var charge: float = me.get_charge() if me.charging else 0.0
	if me.slam_left > 0.0:
		# One barrel roll, then he spreads out for the landing
		var done := clampf(1.0 - me.slam_left / me.SLAM_TIME, 0.0, 1.0)
		if done < 0.75:
			roll(done / 0.75)
			feet(-1, Vector2(0.8, 0.6), Vector2.ZERO, 50.0)
		else:
			feet(-1, Vector2(1.06, 1.28), Vector2(4, 0), 60.0)
		to_jaw = 0.4
	elif me.counter_left > 0.0:
		# Ducks out of the way with his jaws half open
		to_move = Vector2(-15, 0)
		to_size = Vector2(1.08, 0.82)
		to_turn = -0.3
		to_jaw = 0.35
		feet(-1, Vector2(1.12, 1.12), Vector2(-6, 0), 45.0)
	elif charge > 0.0:
		# Pulls back and reaches his front legs out at you
		to_move = Vector2(-13.0 * charge, 0)
		to_jaw = 0.15 + 0.85 * charge
		to_tail = 0.05 * sin(time * 45.0) * charge
		feet(0, Vector2(1.0, 1.0 - 0.38 * charge), Vector2(16.0 * charge, 0), 26.0)
	elif is_instance_valid(me.web_out):
		# Both front feet on the line
		to_move = Vector2(5, 0)
		to_tail = 0.2 * sin(time * 9.0)
		feet(0, Vector2(1.0, 0.32), Vector2(20, 0), 40.0)
	elif me.sprinting:
		# A gallop. The front legs reach while the back legs push, then they swap
		stride += speed * 0.046 * delta
		var push := sin(stride)
		var steer := clampf(angle_difference(me.get_node("Body").rotation, me.velocity.angle()), -1.0, 1.0)
		to_size = Vector2(1.1 + 0.17 * push, 0.92 - 0.12 * push)
		to_move = Vector2(9.0 * sin(stride + 0.6), 0)
		to_turn = 0.07 * sin(stride * 0.5) + 0.35 * steer
		to_head = 0.45 * steer
		to_tail = 0.2 * sin(stride * 0.5 - 0.8) - 0.6 * steer
		to_jaw = 0.4
		hop = 8.0 * maxf(push, 0.0)
		for n in 8:
			var part: float = stride + [0.0, 0.8, 2.5, 3.3][n % 4] + (0.4 if n >= 4 else 0.0)
			shift[n] = Vector2(32.0 * sin(part) + (8.0 if n % 4 == 0 else 0.0), 0)
			pull[n] = Vector2(1.0, 0.76 - 0.16 * cos(part))
			hold[n] = 48.0
		# Dust kicks up every time his back legs push
		if int(stride / TAU) > strides:
			strides = int(stride / TAU)
			var way: Vector2 = me.velocity.normalized()
			Juice.burst(me.global_position - way * 40.0, -way, 5, Color.LIGHT_GRAY, 30.0, 0.5)
	elif brake > 0.0:
		# Front legs out, back end swinging around
		var left := brake / 0.34
		to_move = Vector2(-12.0 * left, 0)
		to_size = Vector2(0.86, 1.14)
		to_turn = 0.2 * left * sin(time * 24.0)
		to_tail = 0.5 * left * sin(time * 24.0 + 1.0)
		feet(-1, Vector2(1.04, 1.16), Vector2(13.0 * left, 0), 34.0)
		feet(0, Vector2(1.0, 1.1), Vector2(24.0 * left, 0), 34.0)
	elif skid > 0.0:
		var left := skid / 0.45
		to_turn = 0.22 * left * sin(time * 26.0)
		for n in 8:
			shift[n] = Vector2(18.0 if n >= 4 else -11.0, 0) * left * calm
			pull[n] = Vector2(1.0, 1.0 + 0.18 * left)
			hold[n] = 24.0 * calm
	elif low > 0.0 and act == "":
		# Stays down for a second, then slowly gets up. Moving ends it
		var down := smoothstep(0.0, 0.4, low) * calm
		to_size = Vector2(1.0 - 0.05 * down, 1.0 + 0.07 * down)
		to_jaw = 0.8 * down
		if down > 0.2:
			feet(-1, Vector2(1.0 + 0.08 * down, 1.0 + 0.22 * down), Vector2.ZERO, 30.0)
	elif act != "":
		var pose := play(calm)
		to_move = pose[0]
		to_size = pose[1]
		to_turn = pose[2]
		to_head = pose[3]
		to_tail = pose[4]
		to_jaw = pose[5]
	elif still > 3.0:
		# Bored. Cleans his fangs, then looks around for a bit
		var part := fmod(still - 3.0, 5.0)
		if part < 1.7:
			var busy := sin(PI * part / 1.7)
			to_head = 0.12 * sin(time * 11.0) * busy
			to_jaw = 0.35 * busy
			var rub := 5.0 * sin(time * 26.0)
			feet(0, Vector2(1.0 - 0.36 * busy, 1.0 - 0.72 * busy), Vector2(rub * busy, 0), 24.0)
		elif part > 2.6 and part < 4.2:
			to_head = 0.4 if part < 3.4 else -0.4

	# Shaking whatever's in his jaws, like a dog with a toy
	if thrash > 0.0:
		var hard := minf(thrash * 3.0, 1.0)
		to_head += 0.5 * sin(time * 48.0) * hard
		to_tail -= 0.35 * sin(time * 48.0) * hard
		turn = 0.2 * sin(time * 48.0) * hard
		to_jaw = 0.15
		if calm > 0.4:
			feet(0, Vector2(1.0, 0.6), Vector2(16, 0), 40.0)
	# Looks back over his shoulder. Yeah, that just happened
	elif glance > 0.0 and glance < 0.6 and not is_attacking():
		to_head = -0.55 * sin(PI * glance / 0.6)

	# The springs
	move_speed += ((to_move - move) * STIFF - move_speed * DAMP) * delta
	move += move_speed * delta
	turn_speed += ((to_turn - turn) * STIFF - turn_speed * DAMP) * delta
	turn += turn_speed * delta
	size = size.lerp(to_size, 1.0 - exp(-24.0 * delta))
	head = lerpf(head, to_head, 1.0 - exp(-18.0 * delta))
	tail = lerpf(tail, to_tail, 1.0 - exp(-22.0 * delta))
	jaw = lerpf(jaw, to_jaw, 1.0 - exp(-30.0 * delta))

func roll(amount: float):
	# Never quite zero, or he'd disappear for a frame
	var up := cos(TAU * smoothstep(0.0, 1.0, clampf(amount, 0.0, 1.0)))
	flip = up if absf(up) > 0.12 else 0.12 * (1.0 if up >= 0.0 else -1.0)

func sync(sprite: Node2D, rest_scale: Vector2, spin: float):
	# So the tops of his legs stay attached when his body squashes and leans
	sway = Transform2D(sprite.rotation - spin, sprite.scale / rest_scale, 0.0, sprite.position)

# --- LONGER ANIMATIONS ---

func every(gap: float) -> bool:
	# True once for each tap or stomp
	if clock >= gap * (beat + 1):
		beat += 1
		return true
	return false

func thump(ahead: float, aside: float, wide: float, color: Color):
	var spot: Vector2 = me.get_node("Body").to_global(Vector2(ahead, aside))
	Juice.ring(spot, wide, color)

func play(calm: float) -> Array:
	# Gives back: move, size, turn, head, tail, jaw
	var to_move := Vector2.ZERO
	var to_size := Vector2.ONE
	var to_turn := 0.0
	var to_head := 0.0
	var to_tail := 0.0
	var to_jaw := 0.1
	var full := strength
	var color := Color(me.rank_color, 0.6)
	# Only his front legs act while he's walking. The rest keep walking
	var planted := calm > 0.5

	match act:
		"rank1":
			# Clicks his fangs twice and rolls his shoulders
			var click := fmod(clock, 0.22) / 0.22
			if clock < 0.44:
				to_jaw = 1.0 if click < 0.6 else 0.0
				to_head = 0.2 if clock < 0.22 else -0.2
				if every(0.2):
					Juice.play("hit", 2.3, -14.0)
			else:
				to_turn = 0.16 * sin((clock - 0.44) * TAU * 2.0) * full
				to_tail = -0.3 * sin((clock - 0.44) * TAU * 2.0) * full
			if clock > 0.95:
				act = ""
		"rank2":
			# Drums on the ground. Real wolf spiders do this
			var side := 1.0 if beat % 2 == 0 else -1.0
			to_move = Vector2(4, 0)
			to_tail = 0.14 * sin(clock * 38.0)
			feet(0, Vector2(1.0, 0.62), Vector2(12, 0), 60.0)
			var up := 4 if side > 0.0 else 0
			shift[up] = Vector2(-10, 6)
			if every(0.11):
				thump(76.0, 24.0 * side, 26.0, color)
				Juice.play("hit", 1.5, -13.0)
				Juice.shake(0.05)
			if clock > 1.0 * full + 0.2:
				act = ""
		"rank3":
			# Rears all the way up and roars
			if clock < 0.3:
				to_move = Vector2(-22, 0) * full
				to_size = Vector2(0.86, 1.1)
				to_jaw = 1.0
			elif clock < 0.95:
				to_move = Vector2(-15, 0) * full
				to_size = Vector2(0.88, 1.12)
				to_jaw = 1.0
				to_head = 0.14 * sin(clock * 60.0)
				if every(0.3):
					Juice.shake(0.5 * full)
					Juice.play("kill", 0.5, -7.0)
					thump(26.0, 0.0, 90.0, color)
				elif beat < 4 and clock > 0.3 + 0.14 * beat:
					beat += 1
					thump(40.0, 0.0, 70.0 + 30.0 * beat, color)
			else:
				act = ""
				move_speed += Vector2(300, 0)
				Juice.shake(0.3)
			feet(0, Vector2(1.0, 1.36), Vector2(-4, 0), 40.0)
			if planted:
				feet(1, Vector2(1.0, 1.18), Vector2(7, 0), 34.0)
		"rank4":
			# Stomps one side, then the other, flips, and dares anyone to come closer
			if clock < 0.36 and full == 1.0:
				var side := -1.0 if clock < 0.18 else 1.0
				to_turn = 0.13 * side
				if every(0.17):
					Juice.shake(0.4)
					Juice.play("slam", 1.7, -10.0)
					thump(0.0, -50.0 * side, 60.0, color)
			elif clock < 0.86 and full == 1.0:
				var done := (clock - 0.36) / 0.5
				if done > 0.2:
					roll((done - 0.2) / 0.8)
					hop = 48.0 * sin(PI * (done - 0.2) / 0.8)
				else:
					to_size = Vector2(0.84, 0.88)
				if planted:
					feet(-1, Vector2(0.78, 0.62), Vector2.ZERO, 50.0)
			else:
				if beat < 5:
					beat = 5
					Juice.shake(0.9 * full)
					Juice.play("slam", 1.1, -5.0)
					Juice.play("kill", 0.45, -5.0)
					Juice.ring(me.global_position, 150.0, me.rank_color)
					Juice.burst(me.global_position, Vector2.UP, 18, Color.LIGHT_GRAY, 180.0, 1.0)
				to_move = Vector2(-10, 0)
				to_size = Vector2(0.92, 1.1)
				to_jaw = 1.0
				to_head = 0.1 * sin(clock * 50.0)
				feet(0, Vector2(1.0, 1.34), Vector2(2, 0), 40.0)
				if planted:
					for pair in [1, 2, 3]:
						feet(pair, Vector2(1.08, 1.2), Vector2.ZERO, 34.0)
			if clock > (1.7 if full == 1.0 else 0.6):
				act = ""
		"egg":
			# Squats and wiggles, then gives it a proud little pat
			if clock < 0.35:
				to_tail = 0.42 * sin(clock * 30.0)
				to_turn = 0.07 * sin(clock * 30.0 + 1.0)
				to_move = Vector2(6, 0)
			elif clock < 1.1 and planted:
				var pat := absf(sin((clock - 0.35) * 11.0))
				to_head = 0.6
				to_turn = 0.12
				pull[7] = Vector2.ZERO
				shift[7] = Vector2(-52.0 - 8.0 * pat, 14.0 - 6.0 * pat)
				hold[7] = 40.0
			else:
				act = ""
	return [to_move, to_size, to_turn, to_head, to_tail, to_jaw]
