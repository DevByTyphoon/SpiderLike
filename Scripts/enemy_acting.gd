extends RefCounted
# How every enemy acts. Like acting.gd for the wolf spider, this only changes how they
# LOOK. It never changes when they attack, how fast they are, or what hits you.
#
# Each frame it picks a pose from whatever the spider is doing, and springs pull it there.
# To change one spider, find its function near the bottom.
#
#   feet: 0 = front pair, 1 and 2 = middle pairs, 3 = back pair

# How each one moves: [stiffness, damping, waddle].
# Stiffer is snappier. Less damping is wobblier. Waddle is how much it rocks when it walks
const FEEL := {
	"jumper": [620.0, 25.0, 0.05],
	"spitter": [330.0, 17.0, 0.11],
	"trapdoor": [430.0, 24.0, 0.08],
	"wheel": [420.0, 18.0, 0.13],
	"cellar": [170.0, 9.0, 0.0],
	"goliath": [150.0, 14.0, 0.0],
	"regius": [520.0, 22.0, 0.09],
	"rattlejaw": [460.0, 20.0, 0.08],
	"landlord": [280.0, 18.0, 0.1],
	"hive": [260.0, 16.0, 0.0],
}

var me
var kind := "jumper"
var stiff := 420.0
var damp := 22.0
var waddle := 0.08
var time := randf() * 10.0

var move := Vector2.ZERO
var move_speed := Vector2.ZERO
var size := Vector2.ONE
var turn := 0.0
var turn_speed := 0.0
var head := 0.0
var tail := 0.0
var tail_speed := 0.0
var swell := 1.0          # how big the abdomen is
var swell_speed := 0.0
var hop := 0.0
var sway := Transform2D.IDENTITY   # keeps the tops of the legs on the body

# The goals. Poses change these
var to_move := Vector2.ZERO
var to_size := Vector2.ONE
var to_turn := 0.0
var to_head := 0.0
var to_tail := 0.0
var to_swell := 1.0

var pull := []
var shift := []
var hold := []

var walk := 0.0           # goes up as it covers ground
var walking := 0.0        # 0 = standing still, 1 = full speed
var was := ""             # what it was doing last frame
var since := 0.0          # and how long it's been doing this
var landed := 9.0         # seconds since it last hit the ground
var look_wait := 0.0
var look_at := 0.0
var count := 0            # for noticing shots
var limp := 9.0           # seconds since it emptied itself out
var beat := 0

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

# --- FEET ---

func feet(pair: int, stretch: Vector2, extra: Vector2, grip: float):
	# pair -1 means all of them. Y goes away from the body
	for n in 8:
		if pair == -1 or n % 4 == pair:
			pull[n] = stretch
			shift[n] = extra
			hold[n] = grip

func nudge(n: int, extra: Vector2):
	shift[n] = (shift[n] as Vector2) + extra

func foot(n: int, side: float, rest: Vector2) -> Vector2:
	# The leg scripts ask this where each foot belongs
	var extra: Vector2 = shift[n]
	return rest * (pull[n] as Vector2) + Vector2(extra.x, extra.y * side)

func sync_late():
	# Runs after everything else has moved the body
	var sprite: Node2D = me.sprite
	sway = Transform2D(sprite.rotation - me.rest_rotation, sprite.scale / me.rest_scale, 0.0, sprite.position - me.rest_position)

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
		"goliath":
			goliath()
		"regius":
			regius(delta)
		"rattlejaw":
			rattlejaw()
		"landlord":
			landlord()
		"hive":
			hive()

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

func now(doing: String) -> bool:
	# True on the first frame of something new
	if doing == was:
		return false
	was = doing
	since = 0.0
	beat = 0
	return true

func ease_in(amount: float) -> float:
	return smoothstep(0.0, 1.0, clampf(amount, 0.0, 1.0))

func glance_around(delta: float, far: float, quick: float):
	# Snaps his head from one thing to the next, like jumping spiders really do
	look_wait -= delta
	if look_wait <= 0.0:
		look_wait = randf_range(0.18, 0.7) * quick
		look_at = [0.0, far, -far, far * 0.4].pick_random()
	to_head = look_at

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

# --- MOSSY DEN ---

func jumper(delta: float):
	crouch_and_leap(9.0)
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
		feet(-1, Vector2(0.45, 0.35), Vector2.ZERO, 40.0)
		return
	if me.state == 1 and not me.buried:
		# Rears up with his front legs out
		var ready_amount := ease_in(1.4 * (1.0 - me.state_left / maxf(me.crouch_time, 0.05)))
		now("rear")
		rear_up(ready_amount, 24.0)
	elif me.state == 2:
		var flown := clampf(1.0 - me.state_left / me.leap_time, 0.0, 1.0)
		now("leap")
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
			# Folds up. His legs slide out from under him
			if fresh:
				turn_speed += 3.0
				tail_speed += 6.0
			var down := ease_in(since * 3.0) * clampf(me.mode_left * 2.5, 0.0, 1.0)
			to_size = Vector2(1.0 + 0.09 * down, 1.0 - 0.13 * down)
			to_turn = 0.1 * down * sin(time * 3.0)
			to_head = 0.32 * down + 0.08 * sin(time * 3.0)
			to_tail = 0.3 * down
			for n in 8:
				pull[n] = Vector2(1.0 + 0.1 * down, 1.0 + (0.24 if n < 4 else 0.12) * down)
				hold[n] = 14.0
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
