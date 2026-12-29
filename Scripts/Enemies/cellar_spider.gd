extends "res://Scripts/Enemies/jumping_spider.gd"
# Cellar spider, the daddy long legs from your basement. Shakes until it's a blur,
# then lets out big rings of bullets. Slow and fragile, so get to it fast.
#
#   pulse = rings that go straight out, each one filling the last one's gaps
#   weave = two rings that curve opposite ways and cross each other

const FOLDER := "res://Assets/Sprites/Enemies/Cellar Spider/"
const PALE := Color("cfc4a4")

@export var hum_time := 0.95
@export var hum_wait := 2.4

var act := ""              # "", "hum", or "pulse"
var act_left := 0.0
var wait_left := randf_range(0.6, 1.8)
var weaving := false
var pulses := 0
var pulse_wait := 0.0
var ring_angle := 0.0
var whirl := 0.0           # how many times it has spun around
var blur := 0.0            # 0 = still, 1 = you can barely see it
var time := randf() * 10.0

func _init():
	acts = "cellar"
	max_health = 3
	packs = false
	creep_speed = 85.0
	normal_color = PALE
	eye_spots = [Vector2(8, -3), Vector2(8, 3)]
	eye_shine = Color("ffe0ff")

func _ready():
	super()
	if not wear(FOLDER + "Cellar Spider"):
		sprite.modulate = PALE

func change_state(new_state: State, left: float):
	if new_state != State.CREEP:
		act = ""
	super.change_state(new_state, left)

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
	time += delta
	state_left -= delta
	act_left -= delta
	var to_player := player.global_position - global_position

	if state == State.REST:
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif act == "hum":
		velocity = velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
		if act_left <= 0.0:
			act = "pulse"
			pulses = (2 if weaving else 3) + (1 if champion else 0)
			pulse_wait = 0.0
			ring_angle = randf() * TAU
	elif act == "pulse":
		velocity = Vector2.ZERO
		pulse_wait -= delta
		if pulse_wait <= 0.0:
			pulse()
	else:
		creep(to_player, delta)

	move_and_slide()
	update_look(delta)

	# The blur
	blur = move_toward(blur, 1.0 if act != "" else 0.0, delta * (1.4 if act != "" else 4.0))
	if blur > 0.0:
		var shake := Vector2(sin(time * 95.0), cos(time * 77.0)) * 7.0 * blur
		sprite.position += shake
		if ghost_wait <= 0.0:
			ghost_wait = 0.05
			Juice.ghost(sprite, Color(1, 1, 1, 1))
	sprite.modulate.a = 1.0 - 0.6 * blur
	queue_redraw()

func creep(to_player: Vector2, delta: float):
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * strafe * 0.7
	if to_player.length() > 430.0:
		goal += toward
	elif to_player.length() < 320.0:
		goal -= toward
	velocity = velocity.move_toward((goal + spread_out()).limit_length(1.0) * creep_speed, 1000.0 * delta)
	wait_left -= delta
	if wait_left <= 0.0:
		wait_left = hum_wait * (1.0 - 0.1 * Juice.heat)
		weaving = not weaving
		act = "hum"
		act_left = hum_time
		Juice.play("swing", 2.2, -8.0)

func pulse():
	pulses -= 1
	var count: int = [16, 20, 26][clampi(int(Juice.settings.difficulty), 0, 2)]
	if weaving:
		pulse_wait = 0.6
		Juice.fire_ring(global_position, count - 4, 135.0, 2, ring_angle, 0.45, 5.0)
		Juice.fire_ring(global_position, count - 4, 135.0, 2, ring_angle, -0.45, 5.0)
	else:
		pulse_wait = 0.38
		Juice.fire_ring(global_position, count, 160.0, 2, ring_angle, 0.0, 5.0)
	ring_angle += PI / count
	Juice.ring(global_position, 90.0, PALE)
	Juice.play("hit", 0.8, -6.0)
	Juice.shake(0.12)
	if pulses <= 0:
		change_state(State.REST, rest_time)
		start_flop()   # so dizzy it falls over

func is_committed() -> bool:
	# Quick bites can't stop the shaking, but a heavy hit can
	return act != ""

func is_deadly() -> bool:
	return false

func _draw():
	if dead or blur <= 0.05:
		return
	# Sound waves, getting tighter as it gets ready
	for i in 3:
		var beat := fposmod(time * 2.5 + i / 3.0, 1.0)
		draw_arc(Vector2.ZERO, 30.0 + 45.0 * beat, 0.0, TAU, 28, Color(0.85, 0.7, 1.0, (1.0 - beat) * 0.6 * blur), 3.0)

# --- STUNTS ---

func stunts(delta: float):
	# Real ones do this. Their feet stay put, and the body swings around so fast you can't see it
	if act == "hum":
		var ready_amount := clampf(1.0 - act_left / hum_time, 0.0, 1.0)
		whirl += delta * (2.0 + 5.0 * ready_amount)
		sprite.position += Vector2(8.0 + 26.0 * ready_amount, 0).rotated(whirl * TAU)
		height_swing(ready_amount)
	elif act == "pulse":
		# Drops, and springs back up with every ring
		var drop := clampf(pulse_wait / 0.38, 0.0, 1.0)
		$Body.position.y -= 26.0 * sin(PI * drop)
		$Body.scale *= 1.0 + 0.3 * sin(PI * drop)

func height_swing(amount: float):
	$Body.position.y -= 7.0 * amount * absf(sin(whirl * TAU))

func show_stun(age: float, left: float, _delta: float):
	# Tied itself in a knot. acting_hollow.gd does the legs
	show_view("")
	var down := minf(age / 0.12, 1.0) * minf(left / 0.2, 1.0)
	$Body.scale *= Vector2(1.0 + 0.1 * down, 1.0 - 0.12 * down)
	$Body.position.y += 5.0 * down
