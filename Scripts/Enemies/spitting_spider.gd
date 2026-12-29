extends "res://Scripts/Enemies/jumping_spider.gd"
# Keeps its distance and spits venom glue. Two attacks:
#   volley = three blobs in a fan, aimed at where you're going
#   stream = a zigzag spray that sweeps across you, just like the real thing
# Get close and it hops away, then shoots while you're catching up.

const Glue := preload("res://Scripts/Attacks/glue.gd")
const GREEN := Color("a8d060")

@export var spit_time := 0.55
@export var spit_wait := 1.9
@export var glue_speed := 520.0
@export var stream_time := 0.75
@export var stream_wide := 0.55   # how far the spray swings to each side
@export var hop_range := 175.0
@export var hop_wait := 2.6

var aim_left := 0.0
var reload_left := randf_range(0.6, 1.6)
var circle_side := 1.0 if randf() < 0.5 else -1.0
var attack := "volley"
var stream_left := 0.0
var drop_wait := 0.0
var stream_angle := 0.0
var hop_left := randf_range(0.5, 1.5)

func _init():
	acts = "spitter"
	max_health = 3
	leap_time = 0.34
	leap_high = 60.0
	packs = false
	normal_color = GREEN
	eye_spots = [Vector2(10.5, -4), Vector2(10.5, 4)]
	eye_shine = Color("f2ffc4")

func _physics_process(delta):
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
	reload_left -= delta
	hop_left -= delta
	var to_player := player.global_position - global_position
	var distance := to_player.length()

	if state == State.REST:
		aim_left = 0.0
		stream_left = 0.0
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif state == State.LEAP:
		velocity = (leap_to - leap_from) / leap_time
		if state_left <= 0.0:
			velocity = Vector2.ZERO
			change_state(State.CREEP, 0.0)
			Juice.land(global_position)
			sprite.scale = rest_scale * Vector2(0.75, 1.35)
			# Chasing it down gets you shot
			reload_left = minf(reload_left, 0.1)
	elif stream_left > 0.0:
		stream(delta)
	elif aim_left > 0.0:
		aim_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if aim_left > lock_time:
			# It aims at where you'll be, not where you are
			face(to_player + player.velocity * distance / glue_speed * 0.85, delta * 1.6)
		elif aim_left <= 0.0:
			spit()
	elif distance < hop_range and hop_left <= 0.0:
		hop(to_player)
	else:
		face(to_player, delta)
		var push := 0.0
		if distance > 440.0:
			push = 1.0
		elif distance < 300.0:
			push = -1.0
		var toward := to_player.normalized()
		var goal := toward * push + toward.orthogonal() * circle_side * 0.7 + spread_out()
		velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed * 1.25, 1500.0 * delta)
		if reload_left <= 0.0 and distance < 560.0:
			attack = "stream" if randf() < 0.4 and distance < 420.0 else "volley"
			aim_left = spit_time * (1.0 - 0.06 * Juice.heat)

	move_and_slide()
	update_look(delta)

	# The head swells up with glue before it spits
	var glow := 1.0 - aim_left / spit_time if aim_left > 0.0 else 0.0
	if stream_left > 0.0:
		glow = 1.0
	flair.anger = maxf(flair.anger, glow)
	$Body/Look/Head.scale = Vector2.ONE * (1.0 + (0.7 * glow * glow + 0.07 * glow * sin(aim_left * 60.0 + stream_left * 70.0)))
	if flash_left <= 0.0:
		set_tint(Color("f2ffc4"), 0.6 * glow)
	queue_redraw()

# --- ATTACKS ---

func spit():
	reload_left = spit_wait * randf_range(0.8, 1.25) * (1.0 - 0.08 * Juice.heat)
	if attack == "stream":
		stream_left = stream_time
		stream_angle = $Body.rotation
		drop_wait = 0.0
		return
	# One blob of glue in the middle of a wide fan of venom
	shoot($Body.rotation, true, 1.0)
	for i in range(1, 4):
		for side: float in [-1.0, 1.0]:
			spray($Body.rotation + 0.2 * i * side, 300.0 - 18.0 * i)
	velocity = -Vector2.RIGHT.rotated($Body.rotation) * 260.0
	sprite.scale = rest_scale * Vector2(0.65, 1.3)
	Juice.play("swing", 0.6)

func stream(delta):
	stream_left -= delta
	drop_wait -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
	var progress := 1.0 - stream_left / stream_time
	$Body.rotation = stream_angle + sin(progress * TAU * 1.5) * stream_wide * circle_side
	if drop_wait <= 0.0:
		drop_wait = 0.06
		if randf() < 0.2:
			shoot($Body.rotation, true, 0.9)
		else:
			spray($Body.rotation, 290.0)
		Juice.play("swing", 1.5, -12.0)
	if stream_left <= 0.0:
		reload_left = maxf(reload_left, 0.9)

func shoot(angle: float, puddle: bool, pace: float):
	var way := Vector2.RIGHT.rotated(angle)
	var glue := Glue.new()
	glue.direction = way
	glue.speed = glue_speed * pace
	glue.life = 560.0 / glue.speed
	glue.leaves_puddle = puddle
	glue.position = global_position + way * 30.0
	get_tree().current_scene.add_child(glue)
	Juice.burst(glue.position, way, 4, Color("d8e8b0"), 25.0, 0.5)

func spray(angle: float, pace: float):
	var way := Vector2.RIGHT.rotated(angle)
	Juice.fire(global_position + way * 30.0, way * pace, 3, 0.0, 4.0)

func hop(to_player: Vector2):
	hop_left = hop_wait
	var away := -to_player.normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	leap_from = global_position
	leap_to = global_position + away * 250.0
	var room = Juice.get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(40, 40)
		leap_to = leap_to.clamp(-limit, limit)
		# Backed into a wall, it goes right over your head
		if leap_to.distance_to(global_position) < 130.0:
			leap_to = (player.global_position - away * 230.0).clamp(-limit, limit)
	$Body.rotation = to_player.angle()
	change_state(State.LEAP, leap_time)
	Juice.play("swing", 0.9)
	Juice.burst(global_position, -away, 10, Color.LIGHT_GRAY, 40.0, 0.7)

func is_deadly() -> bool:
	return false

func is_committed() -> bool:
	return stream_left > 0.0 or (aim_left > 0.0 and aim_left <= lock_time)

func _draw():
	if aim_left <= 0.0 or dead:
		return
	var ready_amount := 1.0 - aim_left / spit_time
	var color := Color.WHITE if aim_left <= lock_time else GREEN
	var turns := [-0.24, 0.0, 0.24] if attack == "volley" else [-stream_wide, stream_wide]
	for turn: float in turns:
		var way := Vector2.RIGHT.rotated($Body.rotation + turn)
		var spot := 34.0
		while spot < 280.0 * ready_amount:
			Juice.dot(self, way * spot, 3.0, color)
			spot += 18.0
	if attack == "stream":
		draw_arc(Vector2.ZERO, 34.0 + 246.0 * ready_amount, $Body.rotation - stream_wide, $Body.rotation + stream_wide, 14, Color(color, 0.7), 3.0)

# --- STUNTS ---

# It's basically a balloon full of glue, and it acts like one

var squirt_wait := 0.0

func stunts(delta: float):
	if state == State.LEAP:
		# Squirts itself backward, like letting go of a balloon
		var flown := clampf(1.0 - state_left / leap_time, 0.0, 1.0)
		$Body.scale *= Vector2(1.35 - 0.35 * flown, 0.78 + 0.22 * flown)
		squirt(delta, Vector2.RIGHT.rotated($Body.rotation), 1.0)
	# Its cheeks puff up while it aims, too. That's in _physics_process

func squirt(delta: float, way: Vector2, power: float):
	squirt_wait -= delta
	if squirt_wait <= 0.0:
		squirt_wait = 0.05
		Juice.burst($Body.global_position + way * 20.0, way, 3, GREEN, 25.0, 0.6 * power)

func show_stun(age: float, left: float, delta: float):
	# All the air comes out. It zips around in little loops, then blows itself back up
	show_view("")
	var air := 1.0 - smoothstep(0.0, 0.8, age / (age + left))
	acting.yaw = age * 13.0 * air + 2.0 * (1.0 - air)
	if left < 0.25:
		acting.yaw *= left / 0.25
	$Body.position += Vector2(26.0 * sin(age * 11.0), 17.0 * sin(age * 17.0 + 1.0)) * air
	var size := lerpf(0.6, 1.12, air)
	if left < 0.25:
		var pump := 1.0 - left / 0.25
		size = lerpf(size, 1.0, pump) + 0.28 * sin(PI * pump)
	$Body.scale *= size
	if air > 0.12:
		squirt(delta, Vector2.LEFT.rotated($Body.rotation + acting.yaw), air)
