extends "res://Scripts/Enemies/jumping_spider.gd"
# REGIUS, the Crowned Leaper. A regal jumping spider that never stops jumping.
#
#   chain   = leap after leap after leap, with a ring of bullets on every landing
#   shadows = he and his shadows all leap at once and land around you

const Shadow := preload("res://Scripts/MiniBosses/shadow_leaper.gd")
const Crown := preload("res://Scripts/MiniBosses/crown.gd")
const PLAN := ["chain", "shadows"]

var attacks := 0
var attack_wait := 1.0
var chain := 0
var shadowing := false
var planned := false
var crown

func _init():
	acts = "regius"
	kick_size = 1.6
	elite = true
	heavy = true
	packs = false
	girth = 12.0
	shadow_size = 40.0
	max_health = 26
	creep_speed = 200.0
	crouch_time = 0.55
	lock_time = 0.18
	leap_time = 0.34
	leap_far = 430.0
	leap_high = 110.0
	land_radius = 66.0
	rest_time = 1.7
	normal_color = Color("b060ff")
	eye_spots = [Vector2(11.5, -4.5), Vector2(11.5, 4.5)]
	eye_shine = Color("90f0ff")

func _ready():
	super()
	body_size = 1.0  # his own art is already this big
	set_circle($CollisionShape2D, 28.0)
	$Body/Fangs.position = Vector2(46, 0)
	$Body/Fangs.scale = Vector2(1.4, 1.4)
	put_on_crown.call_deferred()

func put_on_crown():
	crown = Crown.new()
	crown.wearer = self
	get_tree().current_scene.add_child(crown)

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
	var to_player := player.global_position - global_position

	match state:
		State.CREEP:
			face(to_player, delta)
			var toward := to_player.normalized()
			var goal := toward.orthogonal() * strafe * 0.9
			if to_player.length() > 330.0:
				goal += toward
			elif to_player.length() < 220.0:
				goal -= toward
			velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed, 1600.0 * delta)
			attack_wait -= delta
			if attack_wait <= 0.0:
				start_attack()
		State.CROUCH:
			velocity = velocity.move_toward(Vector2.ZERO, 2800.0 * delta)
			if state_left > lock_time:
				face(to_player, delta * 1.5)
			elif not planned:
				planned = true
				plan_leap()
				if shadowing:
					send_shadows()
			if state_left <= 0.0:
				leap_from = global_position
				change_state(State.LEAP, leap_time)
				Juice.play("swing", 0.6)
				Juice.shake(0.2)
				Juice.burst(global_position, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.8)
		State.LEAP:
			velocity = (leap_to - leap_from) / leap_time
			if state_left <= 0.0:
				land()
		State.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left <= 0.0:
				change_state(State.CREEP, 0.0)
				attack_wait = 0.5
				strafe = -strafe

	move_and_slide()
	update_look(delta)
	flair.anger = maxf(flair.anger, 0.4 * elite_phase)
	queue_redraw()

func start_attack():
	var next: String = PLAN[attacks % PLAN.size()]
	attacks += 1
	planned = false
	shadowing = next == "shadows"
	if shadowing:
		chain = elite_phase - 1
		change_state(State.CROUCH, crouch_time + 0.2)
		Juice.play("kill", 0.7, -4.0)
		Juice.ring(global_position, 110.0, Color("c070ff"))
	else:
		chain = 4 if elite_phase == 1 else 6
		change_state(State.CROUCH, crouch_time)

func send_shadows():
	# He takes the spot you're standing on. The shadows close the circle around it
	var count := 4 if elite_phase == 1 else 6
	var turn := randf() * TAU
	for i in count:
		var shadow := Shadow.new()
		shadow.from = global_position
		shadow.to = leap_to + Vector2.RIGHT.rotated(turn + TAU * i / count) * (150.0 if elite_phase == 1 else 185.0)
		shadow.wait = lock_time
		shadow.leap_time = leap_time
		shadow.radius = 58.0
		shadow.sprite = sprite.duplicate() as Node2D
		shadow.legs = $Body/Legs.duplicate()
		shadow.rest_scale = rest_scale
		shadow.rest_position = rest_position
		shadow.rest_rotation = rest_rotation
		shadow.peel = Vector2.RIGHT.rotated(turn + TAU * i / count) * 46.0
		get_tree().current_scene.add_child(shadow)
		Juice.landing_mark(shadow.to, 58.0, lock_time + leap_time)

func land():
	velocity = velocity.normalized() * 60.0
	close_fangs()
	Juice.land(global_position)
	Juice.shake(0.35)
	Juice.play("slam", 1.35, -6.0)
	sprite.scale = rest_scale * Vector2(0.62, 1.5)
	if is_instance_valid(crown):
		crown.bounce(1.0 if chain > 0 else 1.6)
	var away: Vector2 = player.global_position - global_position
	if away.length() < land_radius and player.height <= 0.0:
		player.take_hit(1, away.normalized() * 650.0)
	if state != State.LEAP:
		return  # a Counter broke his guard
	if chain > 0:
		chain -= 1
		planned = false
		Juice.fire_ring(global_position, 10, 185.0, 2, randf() * TAU, 0.0, 6.0)
		change_state(State.CROUCH, lock_time + (0.14 if elite_phase == 1 else 0.07))
	else:
		# The last one hits hardest, and wears him out
		Juice.fire_ring(global_position, 22, 200.0, 2, randf() * TAU, 0.0, 6.0)
		Juice.shake(0.5)
		change_state(State.REST, rest_time)

func is_deadly() -> bool:
	return false

# --- STUNTS ---

# He's an acrobat, and the flips are all his

func stunts(_delta: float):
	if state == State.LEAP:
		# He saves the double for last
		var flown := smoothstep(0.05, 0.94, 1.0 - state_left / leap_time)
		show_flip(flown * (2.0 if chain == 0 else 1.0))
		$Body.scale *= 1.0 + (0.15 if chain == 0 else 0.0) * sin(PI * flown)
	elif state == State.REST and not elite_broken:
		# Takes a bow
		var bow := sin(PI * clampf(state_left / rest_time, 0.0, 1.0))
		$Body.scale *= Vector2(1.0 - 0.16 * bow, 1.0 + 0.08 * bow)

func show_stun(age: float, left: float, _delta: float):
	# Botches the landing. Straight onto his face, with his back end stuck up in the air
	var into := smoothstep(0.0, 0.18, age)
	if left < 0.25:
		into = left / 0.25
	show_view("dive" if into > 0.4 else "", Vector2(0.5, 1.0))
	$Body.position.y -= 8.0 * into
	acting.yaw = 0.12 * sin(age * 3.0) * into
	stars_left = 0.05
