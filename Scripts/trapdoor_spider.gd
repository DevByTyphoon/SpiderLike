extends "res://Scripts/jumping_spider.gd"
# Waits under a lid of dirt and silk, and bursts out when you walk past.
# Then it stays up and fights: a couple of lunges and some thrown dirt.
# After that it dives, and comes up again somewhere near you.
#
# State.CREEP  = hiding while buried, circling you while roaming, or going home
# State.CROUCH = the lid is rattling, get away
# State.LEAP   = bursting out
# State.REST   = worn out, hit it

@export var trip_range := 125.0   # how close you can get before it wakes up
@export var patience := 1.1       # seconds before it tunnels closer to you
@export var tunnel_speed := 360.0
@export var dig_time := 0.4
@export var caught_stun := 1.3    # how long it's stunned if you dig it up first

const BURST_RADIUS := 50.0

var lid: Node2D
var silk: Node2D
var rattle := 0.0
var wait_left := 0.0
var arming := 0.0
var planned := false
var tunnel_left := 0.0
var tunnel_to := Vector2.ZERO
var dust_wait := 0.0
var home := Vector2.ZERO
var run_left := 0.0

var roaming := false
var attacks_left := 0    # how many more before it goes back under
var attack_wait := 0.0
var throw_left := 0.0
var side := 1.0 if randf() < 0.5 else -1.0
var digging := 0.0

func _init():
	max_health = 4
	creep_speed = 215.0
	crouch_time = 0.5
	lock_time = 0.22
	leap_time = 0.27
	leap_far = 230.0
	leap_high = 46.0
	land_radius = 50.0
	rest_time = 0.7
	extra_leaps = 0
	packs = false
	normal_color = Color("c8763c")
	eye_spots = [Vector2(7.5, -3.5), Vector2(7.5, 3.5)]
	eye_shine = Color("ffb060")

func _ready():
	super()
	rising = 0.0
	buried = true
	$Body.hide()
	arming = 0.8
	# The first ambush is the patient one
	wait_left = randf_range(1.5, 3.0)

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	state_left -= delta
	if buried:
		wait_below(delta)
		return

	match state:
		State.CREEP:
			if roaming:
				roam(delta)
			else:
				run_home(delta)
		State.CROUCH:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left > lock_time:
				face(player.global_position - global_position, delta)
			elif not planned:
				planned = true
				plan_leap()
			if state_left <= 0.0:
				leap()
		State.LEAP:
			fly()
		State.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left <= 0.0:
				after_rest()

	move_and_slide()
	update_look(delta)
	if digging > 0.0:
		# Sinks into the ground, wriggling
		var left := digging / dig_time
		$Body.scale *= maxf(left, 0.1)
		$Body.rotation += sin(digging * 60.0) * 0.12
	queue_redraw()

# --- UNDERGROUND ---

func wait_below(delta):
	velocity = Vector2.ZERO
	rattle = maxf(rattle - delta * 2.0, 0.0)
	var to_player := player.global_position - global_position

	if state == State.CROUCH:
		rattle = 1.0
		if state_left <= lock_time and not planned:
			planned = true
			plan_leap()
		if state_left <= 0.0:
			burst_out()
			return
	elif tunnel_left > 0.0:
		tunnel(delta)
	else:
		arming -= delta
		wait_left -= delta
		if arming <= 0.0 and to_player.length() < trip_range and player.height <= 0.0:
			wake_up()
		elif wait_left <= 0.0:
			start_tunnel()

	if not is_instance_valid(lid):
		make_lid()
	if is_instance_valid(lid):
		lid.visible = buried and tunnel_left <= 0.0
		lid.queue_redraw()
		silk.queue_redraw()

func wake_up():
	change_state(State.CROUCH, crouch_time)
	planned = false
	leaps_left = extra_leaps
	Juice.landing_mark(global_position, BURST_RADIUS, crouch_time)
	Juice.burst(global_position, Vector2.UP, 6, Color.LIGHT_GRAY, 180.0, 0.4)
	Juice.play("hit", 2.2, -4.0)

func burst_out():
	unbury()
	leap()
	Juice.play("slam", 1.5, -6.0)
	Juice.fire_ring(global_position, 12, 180.0, 0, randf() * TAU, 0.0, 2.6)
	Juice.shake(0.35)
	# Standing right on top of the lid is the worst place to be
	var away: Vector2 = player.global_position - global_position
	if away.length() < BURST_RADIUS and player.height <= 0.0:
		chomp(player, away.normalized())

func unbury():
	buried = false
	attacks_left = randi_range(2, 3)
	tunnel_left = 0.0
	digging = 0.0
	$Body.show()
	$Body.scale = Vector2.ONE * body_size
	sprite.scale = rest_scale * Vector2(1.6, 0.6)
	if is_instance_valid(lid):
		lid.hide()
	var room = Juice.get_room()
	if room != null and room.has_method("dig_hole"):
		room.dig_hole(global_position)
	Juice.burst(global_position, Vector2.UP, 24, Color.LIGHT_GRAY, 180.0, 1.0)

func start_tunnel():
	# Nobody came, so it goes to you. The dirt trail gives it away
	var room = Juice.get_room()
	tunnel_to = global_position
	for i in 10:
		var spot: Vector2 = player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(80.0, 140.0)
		if room == null or not "half" in room:
			tunnel_to = spot
			break
		var limit: Vector2 = room.half - Vector2(60, 60)
		spot = spot.clamp(-limit, limit)
		if room.is_clear(spot, 34.0):
			tunnel_to = spot
			break
	tunnel_left = 2.5

func tunnel(delta):
	tunnel_left -= delta
	dust_wait -= delta
	var way := tunnel_to - global_position
	velocity = way.normalized() * tunnel_speed
	collision_mask = 1 | 4
	move_and_slide()
	if dust_wait <= 0.0:
		dust_wait = 0.07
		Juice.burst(global_position, Vector2.UP, 4, Color.LIGHT_GRAY, 180.0, 0.35)
	if tunnel_left <= 0.0 or way.length() < 14.0:
		settle()

func settle():
	tunnel_left = 0.0
	velocity = Vector2.ZERO
	rattle = 0.7
	arming = 0.45
	# The last one alive doesn't make you wait around
	var alone: bool = Juice.get_enemies().size() <= 2
	wait_left = 1.5 if alone else patience * randf_range(0.8, 1.4)
	if is_instance_valid(lid):
		lid.position = global_position

# --- OUT IN THE OPEN ---

func after_rest():
	if attacks_left <= 0:
		roaming = false
		find_home()
		return
	change_state(State.CREEP, 0.0)
	roaming = true
	attack_wait = randf_range(0.35, 0.8)

func circle_player(to_player: Vector2, delta: float):
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * side * 0.9
	if to_player.length() > 230.0:
		goal += toward
	elif to_player.length() < 140.0:
		goal -= toward
	goal = (goal + spread_out() * 0.6).limit_length(1.0)
	velocity = velocity.move_toward(goal * creep_speed, 1700.0 * delta)

func roam(delta: float):
	var to_player := player.global_position - global_position
	if throw_left > 0.0:
		# Digs its jaws in, then flings dirt at you
		throw_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		face(to_player, delta)
		if throw_left <= 0.0:
			throw_dirt([5, 7, 9][clampi(int(Juice.settings.difficulty), 0, 2)], 0.6, 245.0)
			change_state(State.REST, rest_time * 0.7)
		return
	circle_player(to_player, delta)
	attack_wait -= delta
	if attack_wait > 0.0:
		return
	attacks_left -= 1
	side = -side
	if to_player.length() < 260.0 and randf() < 0.65:
		planned = false
		leaps_left = extra_leaps
		change_state(State.CROUCH, crouch_time * 0.9)
	else:
		throw_left = 0.4
		sprite.scale = rest_scale * Vector2(0.75, 1.3)

func throw_dirt(count: int, wide: float, pace: float):
	var aim: float = $Body.rotation
	for i in count:
		var way := Vector2.RIGHT.rotated(aim + lerpf(-wide, wide, i / (count - 1.0)))
		Juice.fire(global_position + way * 36.0, way * pace, 0, 0.0, 5.0)
	var forward := Vector2.RIGHT.rotated(aim)
	velocity = -forward * 200.0
	sprite.scale = rest_scale * Vector2(1.4, 0.75)
	Juice.play("swing", 0.7)
	Juice.burst(global_position + forward * 30.0, forward, 12, Color.LIGHT_GRAY, 40.0, 0.9)

func leap():
	leap_from = global_position
	change_state(State.LEAP, leap_time)
	$Body/Fangs.open_wide(0.7)
	Juice.play("swing", 0.6)

func fly():
	velocity = (leap_to - leap_from) / leap_time
	if height < leap_high * 0.7:
		for body in $HitArea.get_overlapping_bodies():
			if body.has_method("take_hit"):
				chomp(body, velocity.normalized())
	if state != State.LEAP or state_left > 0.0:
		return
	if player.global_position.distance_to(global_position) < land_radius:
		chomp(player, (player.global_position - global_position).normalized())
	velocity = velocity.normalized() * 80.0
	close_fangs()
	Juice.land(global_position)
	Juice.shake(0.15)
	sprite.scale = rest_scale * Vector2(0.75, 1.35)
	if state != State.LEAP:
		return  # it got countered on landing, so it stays stunned
	if leaps_left > 0:
		leaps_left -= 1
		planned = false
		change_state(State.CROUCH, lock_time)
	else:
		change_state(State.REST, rest_time)

func find_home():
	# The closest of a few open spots that aren't right next to you
	change_state(State.CREEP, 0.0)
	run_left = 1.6
	digging = 0.0
	home = global_position
	var room = Juice.get_room()
	if room == null or not room.has_method("free_spot"):
		var away: Vector2 = (global_position - player.global_position).normalized()
		home = global_position + away.rotated(randf_range(-0.8, 0.8)) * 220.0
		return
	var best := INF
	for i in 6:
		var spot: Vector2 = room.free_spot(player.global_position, 230.0)
		var far := spot.distance_to(global_position)
		if far < best:
			best = far
			home = spot

func run_home(delta):
	if digging > 0.0:
		digging -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 3000.0 * delta)
		dust_wait -= delta
		if dust_wait <= 0.0:
			dust_wait = 0.08
			Juice.burst(global_position, Vector2.UP, 4, Color.LIGHT_GRAY, 180.0, 0.5)
		if digging <= 0.0:
			bury()
		return
	run_left -= delta
	var way := home - global_position
	if way.length() < 18.0 or run_left <= 0.0:
		digging = dig_time
		return
	face(way, delta)
	var goal := (way.normalized() + spread_out() * 0.5).limit_length(1.0)
	velocity = velocity.move_toward(goal * creep_speed, 1800.0 * delta)

func bury():
	buried = true
	roaming = false
	throw_left = 0.0
	$Body.hide()
	change_state(State.CREEP, 0.0)
	settle()

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	# Hit the lid before it wakes up and you catch it off guard
	var caught := buried
	if caught:
		unbury()
		amount *= 2
	digging = 0.0
	throw_left = 0.0
	super.take_damage(amount, push, charge)
	if caught and not dead:
		change_state(State.REST, caught_stun)

func chip(amount: int, color: Color):
	if not buried:
		super.chip(amount, color)

func stun(seconds: float):
	if dead:
		return
	if buried:
		unbury()
	digging = 0.0
	super.stun(seconds)

# --- THE LID ---

func make_lid():
	# It lies on the floor with the blood and burrows, so the dark hides it too
	var holder := Juice.get_holder()
	if holder == null:
		return
	lid = Node2D.new()
	lid.position = global_position
	lid.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	lid.draw.connect(paint_lid)
	holder.add_child(lid)
	# The silk ignores the darkness, so you can always spot it
	silk = Node2D.new()
	silk.material = Juice.bright
	silk.draw.connect(paint_silk)
	lid.add_child(silk)

func paint_silk():
	# The lines reach exactly as far as it can feel you. Cross them and it wakes up
	var time := Time.get_ticks_msec() / 1000.0
	var color := Color("f4eee0").lerp(eye_shine, rattle)
	for i in 8:
		var way := Vector2.RIGHT.rotated(TAU * i / 8.0 + 0.3)
		var side := way.orthogonal()
		var start := way * 28.0
		var end := way * trip_range * (0.86 + 0.14 * (i % 2))
		# They hang loose, then pull tight and shiver when it feels something
		var sag := side * (7.0 * (1.0 - rattle) * (1.0 if i % 2 == 0 else -1.0) + 5.0 * rattle * randf_range(-1.0, 1.0))
		var points := PackedVector2Array([start, start.lerp(end, 0.35) + sag, start.lerp(end, 0.7) + sag * 0.6, end])
		silk.draw_polyline(points, Color(0, 0, 0, 0.35), 5.0)
		silk.draw_polyline(points, Color(color, 0.5 + 0.5 * rattle), 2.0)
		silk.draw_line(end - side * 5.0, end + side * 5.0, Color(color, 0.6), 3.0)
		# A glint slides down each line now and then
		var glint := fmod(time * 0.45 + i * 0.37, 1.0) * 2.0
		if glint < 1.0:
			Juice.dot(silk, end.lerp(start, glint), 3.0, Color(1, 1, 1, 0.9 * sin(PI * glint)))

func paint_lid():
	var room = Juice.get_room()
	var dirt := Color("54453a")
	var dark := Color("231a16")
	if room != null and "theme" in room:
		dirt = room.theme.high
		dark = room.theme.wall

	var shake := Vector2(randf_range(-2, 2), randf_range(-2, 2)) * rattle
	lid.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.75))
	Juice.dot(lid, Vector2.ZERO, 27.0, dark.lerp(dirt, 0.35))
	Juice.dot(lid, Vector2.ZERO, 24.0, Color(0.02, 0.02, 0.03))
	# The lid lifts as it wakes up, and you can see it looking at you
	var lift := Vector2(0, -11.0 * rattle) + shake
	if rattle > 0.3:
		for side: float in [-1.0, 1.0]:
			Juice.dot(lid, Vector2(6.0 * side, 14.0), 3.0, eye_shine)
	Juice.dot(lid, lift, 24.0, dirt.darkened(0.12))
	Juice.dot(lid, lift + Vector2(-2, -2), 20.0, dirt)
	for spot: Vector2 in [Vector2(-9, 3), Vector2(6, -8), Vector2(11, 6), Vector2(-3, 11)]:
		Juice.dot(lid, lift + spot, 3.0, dirt.darkened(0.2))

func _exit_tree():
	if is_instance_valid(lid):
		lid.queue_free()

func _draw():
	pass
