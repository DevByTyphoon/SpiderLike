extends "res://Scripts/Player/player_spin.gd"
# Dodging and sprinting.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- DODGE ---

func update_dodge(delta):
	dodge_wait -= delta
	dodge_buffer -= delta
	if dodge_left > 0.0:
		dodge_left -= delta
		if dodge_left <= 0.0:
			velocity = dodge_direction * max_speed
			after_dodge = 0.18

	if Input.is_action_just_pressed("dodge"):
		dodge_buffer = 0.18
	# You can dodge out of a missed lunge, but not out of the middle of a move
	var can_dodge: bool = not is_busy() or (recover_left > 0.0 and counter_wait <= 0.0)
	if dodge_buffer > 0.0 and has_catch():
		dodge_buffer = 0.0
		start_zip()
	elif dodge_buffer > 0.0 and dodge_wait <= 0.0 and can_dodge:
		if Time.get_ticks_msec() < glued_until:
			tear_free()
		else:
			start_dodge()

func tear_free():
	# Stuck in glue? Your first dodge only rips you loose
	glued_until = 0
	dodge_buffer = 0.0
	dodge_wait = 0.18
	sprite.scale = rest_scale * Vector2(1.4, 1.4)
	Juice.play("hit", 0.8, -4.0)
	Juice.burst(global_position, Vector2.UP, 14, Color("d8e8b0"), 180.0, 0.8)

func graze(count: int):
	# Bullets that just barely missed. They feed your style and your slow motion
	focus = minf(focus + 0.012 * count, AIM_LIMIT)
	get_tree().call_group("style", "on_graze", count)
	Juice.play("swing", 2.6, -20.0)

func close_call():
	# Dodging right through an attack is the most stylish thing you can do
	if time_since_close > 0.0:
		return
	time_since_close = 0.5
	Juice.ring(global_position, 90.0, GOLD)
	get_tree().call_group("style", "on_move", "close")

func start_dodge():
	end_aim()
	stop_moving()
	recover_left = 0.0
	glued_until = 0
	dodge_buffer = 0.0
	dodge_left = dodge_time
	dodge_wait = dodge_cooldown
	charging = false
	dodge_direction = Input.get_vector("left", "right", "up", "down").normalized()
	if dodge_direction == Vector2.ZERO:
		dodge_direction = Vector2.RIGHT.rotated($Body.rotation)
	$Body.rotation = dodge_direction.angle()
	sprite.scale = rest_scale * stretch_along(dodge_direction, 0.5)
	Juice.play("dash")
	Juice.burst(global_position, -dodge_direction, 12, Color.LIGHT_GRAY, 25.0, 0.6)
	Juice.shake(0.25)
	get_tree().call_group("items", "on_dodge")

# --- SPRINT ---

# Tap Shift to dodge. Keep holding it, and the dodge turns into a sprint.
# Biting out of a sprint is a Rip, and spinning out of one is a Cyclone.

const SPRINT_AFTER := 0.2   # how long you hold Shift before it starts

@export var sprint_speed := 1.6
@export var sprint_ramp := 0.22   # seconds to reach full speed

var sprinting := false
var sprint_time := 0.0
var dodge_held := 0.0

func update_sprint(input: Vector2, delta: float):
	from_sprint = maxf(from_sprint - delta, 0.0)
	dodge_held = dodge_held + delta if Input.is_action_pressed("dodge") else 0.0
	var now := Time.get_ticks_msec()
	var able: bool = dodge_held > SPRINT_AFTER and input != Vector2.ZERO and dodge_left <= 0.0 \
			and not is_busy() and lunge_left <= 0.0 and not charging and aiming == "" and now >= glued_until
	if able and not sprinting:
		sprinting = true
		sprint_time = 0.0
		acting.start_sprint()
		Juice.play("dash", 1.25, -7.0)
		Juice.shake(0.12)
		Juice.burst(global_position, -input, 14, Color.LIGHT_GRAY, 24.0, 0.9)
	elif sprinting and not able:
		sprinting = false
		# Letting go makes him dig in and slide. Attacking doesn't
		if velocity.length() > max_speed * 1.15 and not is_busy() and not charging and aiming == "":
			acting.brake = 0.34
			Juice.burst(global_position, velocity.normalized(), 12, Color.LIGHT_GRAY, 28.0, 0.8)
	if sprinting:
		sprint_time += delta
		from_sprint = 0.15

func get_sprint() -> float:
	return clampf(sprint_time / sprint_ramp, 0.0, 1.0) if sprinting else 0.0

# Only the start of a spin protects you, so timing it matters
const SPIN_SAFE := 0.2
var time_since_close := 0.0

func is_spin_safe() -> bool:
	return sweep_left > 0.0 and sweep_time - sweep_left < SPIN_SAFE
