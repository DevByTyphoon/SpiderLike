extends "res://Scripts/Enemies/spitting_spider.gd"
# RATTLEJAW, the Living Machine Gun.
#
#   gun   = a long burst that follows you. Keep running, he turns slower than you
#   hops  = three quick hops, with a ring of venom on every landing
#   wheel = spins on the spot and sprays in every direction

const GunEffects := preload("res://Scripts/MiniBosses/gun_effects.gd")
const PLAN := ["gun", "hops", "gun", "wheel"]

var act := ""
var act_left := 0.0
var attacks := 0
var attack_wait := 1.0
var shot_wait := 0.0
var shots := 0
var hops := 0
var wheel_angle := 0.0
var effects

func _init():
	acts = "rattlejaw"
	kick_size = 1.6
	elite = true
	heavy = true
	packs = false
	girth = 12.0
	shadow_size = 36.0
	max_health = 24
	creep_speed = 150.0
	leap_time = 0.36
	leap_high = 90.0
	lock_time = 0.18
	rest_time = 1.5
	normal_color = Color("d8e040")
	eye_spots = [Vector2(8, -7), Vector2(8, 7)]
	eye_shine = Color("ffffa0")

func _ready():
	super()
	body_size = 1.0  # his own art is already this big
	set_circle($CollisionShape2D, 28.0)
	add_effects.call_deferred()

func _physics_process(delta: float):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	if rise(delta):
		return
	state_left -= delta
	act_left -= delta
	var to_player := player.global_position - global_position

	if state == State.REST:
		# Overheated
		act = ""
		hops = 0
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
			attack_wait = 0.6
	elif state == State.LEAP:
		velocity = (leap_to - leap_from) / leap_time
		if state_left <= 0.0:
			land_hop()
	else:
		match act:
			"gun_wind":
				stand(delta)
				face(to_player, delta * 1.5)
				if act_left <= 0.0:
					act = "gun"
					act_left = 2.4 if elite_phase == 1 else 3.1
			"gun":
				gun(to_player, delta)
			"wheel_wind":
				stand(delta)
				if act_left <= 0.0:
					act = "wheel"
					act_left = 2.2
					wheel_angle = randf() * TAU
			"wheel":
				wheel(delta)
			_:
				keep_away(to_player, delta)

	move_and_slide()
	update_look(delta)
	var firing := act in ["gun", "wheel"]
	flair.anger = maxf(flair.anger, 1.0 if act != "" else 0.35 * elite_phase)
	$Body/Look/Head.scale = Vector2.ONE * (1.0 + (randf_range(0.12, 0.35) if firing else 0.0))
	if firing:
		sprite.position += Vector2(randf_range(-2, 1), randf_range(-1, 1))
	queue_redraw()

func add_effects():
	effects = GunEffects.new()
	effects.gun = self
	get_tree().current_scene.add_child(effects)

func show_shot(both: bool):
	if is_instance_valid(effects):
		effects.fired(0 if shots % 2 == 0 else 1, both)

func stand(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)

func keep_away(to_player: Vector2, delta: float):
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * circle_side * 0.8
	if to_player.length() > 420.0:
		goal += toward
	elif to_player.length() < 300.0:
		goal -= toward
	velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed, 1500.0 * delta)
	attack_wait -= delta
	if attack_wait > 0.0:
		return
	var next: String = PLAN[attacks % PLAN.size()]
	attacks += 1
	shot_wait = 0.0
	match next:
		"gun":
			act = "gun_wind"
			act_left = 0.65
			Juice.play("kill", 0.8, -6.0)
		"wheel":
			act = "wheel_wind"
			act_left = 0.55
			Juice.ring(global_position, 100.0, Color("e0f060"))
		"hops":
			hops = 3 if elite_phase == 1 else 5
			next_hop()

# --- THE GUN ---

func gun(to_player: Vector2, delta: float):
	stand(delta)
	# He can't turn as fast as you can run, so circle him
	$Body.rotation = rotate_toward($Body.rotation, to_player.angle(), 1.25 * delta)
	shot_wait -= delta
	if shot_wait <= 0.0:
		shot_wait = 0.05
		shots += 1
		var angle: float = $Body.rotation + randf_range(-0.07, 0.07)
		# Left barrel, right barrel, left barrel, right barrel
		bullet(angle, 350.0, 9.0 if shots % 2 == 0 else -9.0)
		show_shot(false)
		if elite_phase == 2 and shots % 2 == 0:
			# A second barrel, off to both sides
			bullet($Body.rotation + 0.38, 290.0)
			bullet($Body.rotation - 0.38, 290.0)
		if shots % 14 == 0:
			shoot(angle, true, 0.9)
		if shots % 2 == 0:
			Juice.play("swing", 1.9, -11.0)
		Juice.shake(0.05)
	if act_left <= 0.0:
		change_state(State.REST, rest_time)

func wheel(delta: float):
	stand(delta)
	wheel_angle += 1.9 * circle_side * delta
	$Body.rotation = wheel_angle
	shot_wait -= delta
	if shot_wait <= 0.0:
		shot_wait = 0.075
		shots += 1
		Juice.fire_ring(global_position, 4 if elite_phase == 1 else 6, 215.0, 3, wheel_angle, 0.0, 6.0, 34.0)
		show_shot(true)
		if shots % 2 == 0:
			Juice.play("swing", 1.7, -12.0)
	if act_left <= 0.0:
		circle_side = -circle_side
		change_state(State.REST, rest_time)

func bullet(angle: float, pace: float, aside := 0.0):
	var way := Vector2.RIGHT.rotated(angle)
	Juice.fire(global_position + way * 48.0 + way.orthogonal() * aside, way * pace, 3, 0.0, 6.0)

# --- HOPPING ---

func next_hop():
	hops -= 1
	leap_from = global_position
	var room = Juice.get_room()
	leap_to = player.global_position + Vector2.RIGHT.rotated(randf() * TAU) * 250.0
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(60, 60)
		leap_to = leap_to.clamp(-limit, limit)
	Juice.landing_mark(leap_to, 50.0, leap_time)
	change_state(State.LEAP, leap_time)
	Juice.play("swing", 0.8)

func land_hop():
	velocity = Vector2.ZERO
	Juice.land(global_position)
	Juice.shake(0.25)
	Juice.play("slam", 1.5, -8.0)
	Juice.fire_ring(global_position, 16, 190.0, 3, randf() * TAU, 0.0, 6.0)
	sprite.scale = rest_scale * Vector2(0.75, 1.35)
	var away: Vector2 = player.global_position - global_position
	if away.length() < 50.0 and player.height <= 0.0:
		player.take_hit(1, away.normalized() * 500.0)
	if state != State.LEAP:
		return
	if hops > 0:
		next_hop()
	else:
		change_state(State.REST, rest_time * 0.7)

func _draw():
	if dead or act != "gun_wind":
		return
	# The line shows where the burst starts
	var way := Vector2.RIGHT.rotated($Body.rotation)
	var ready_amount := 1.0 - act_left / 0.65
	draw_line(way * 44.0, way * 700.0, Color(0.9, 1.0, 0.3, 0.15 + 0.5 * ready_amount), 3.0 + 5.0 * ready_amount)

# --- STUNTS ---

# He's a machine. Nothing about him bends

var misfire := 0.0
var misfire_wait := 0.0

func stunts(_delta: float):
	if state == State.LEAP:
		# Goes straight up like a piston, and comes straight down
		var flown := clampf(1.0 - state_left / leap_time, 0.0, 1.0)
		$Body.scale *= Vector2(1.0, 1.0) * (1.0 + 0.12 * sin(PI * flown))
		tuck = 0.8 * sin(PI * flown)
	elif act == "gun_wind":
		# Ka-chunk, ka-chunk, ka-chunk. Locks into place one notch at a time
		var notch := floorf(3.0 * clampf(1.0 - act_left / 0.65, 0.0, 0.99))
		$Body/Look/Head.position.x = -2.0 * notch
		sprite.position += Vector2.LEFT.rotated(0.0) * 4.0 * notch
	elif act == "gun":
		$Body/Look/Head.position.x = move_toward($Body/Look/Head.position.x, 3.0, 1.2)
	elif act == "wheel_wind":
		# Ratchets backward, click, click, click
		var clicks := floorf(5.0 * clampf(1.0 - act_left / 0.55, 0.0, 0.99))
		acting.yaw = -0.3 * clicks * circle_side
	else:
		$Body/Look/Head.position.x = move_toward($Body/Look/Head.position.x, 0.0, 0.5)

func show_stun(age: float, left: float, delta: float):
	# The engine dies. It keeps trying to start again
	show_view("")
	misfire -= delta
	misfire_wait -= delta
	if misfire_wait <= 0.0:
		misfire_wait = randf_range(0.28, 0.5)
		misfire = 0.1
		var nose: Vector2 = global_position + Vector2.RIGHT.rotated($Body.rotation) * 50.0
		Juice.burst(nose, Vector2.UP, 7, Color("6a6a5c"), 60.0, 0.8)
		Juice.play("hit", randf_range(0.5, 0.7), -9.0)
	$Body/Look/Head.position.x = lerpf($Body/Look/Head.position.x, -4.0, 0.1)
	acting.yaw = 0.1 * minf(age * 3.0, 1.0) * minf(left / 0.2, 1.0)
	if misfire > 0.0:
		$Body.position.y -= 7.0
