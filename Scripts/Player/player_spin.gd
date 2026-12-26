extends "res://Scripts/Player/player_bite.gd"
# Spins, sweeps, and slams.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SPIN ATTACKS ---

# Sweep = spin in place.  Dodge, sweep = Cyclone.  Bite, bite, sweep = Slam.

@export var sweep_radius := 155.0
@export var sweep_cooldown := 1.0
@export var sweep_stun := 0.9
@export var slam_radius := 200.0
const SLAM_TIME := 0.46
var sweep_buffer := 0.0
var slam_way := Vector2.ZERO
var height := 0.0
var leap_high := 110.0

func update_sweep(delta):
	sweep_wait -= delta
	sweep_buffer -= delta
	if Input.is_action_just_pressed("sweep"):
		sweep_buffer = 0.18
	since_bristles += delta
	if sweep_buffer > 0.0 and has_catch():
		sweep_buffer = 0.0
		sweep_wait = sweep_cooldown * style_speed
		web_out.start_swing()
	elif sweep_buffer > 0.0 and sweep_wait <= 0.0 and not is_busy():
		sweep_buffer = 0.0
		if since_bristles < 0.2:
			start_sweep("sweep", 0.3, 1.0)
			start_storm()
		elif dodge_left > 0.0 or after_dodge > 0.0 or from_sprint > 0.0:
			if dodge_left <= 0.0 and after_dodge <= 0.0 and velocity.length() > 60.0:
				dodge_direction = velocity.normalized()
			start_sweep("cyclone", 0.55, 3.0)
		elif combo == 2 and combo_left > 0.0:
			start_slam()
		else:
			start_sweep("sweep", 0.3, 1.0)
	update_spin(delta)
	update_slam(delta)

func start_sweep(new_move: String, time: float, turns: float):
	stop_moving()
	sweep_move = new_move
	sweep_time = time
	sweep_left = time
	sweep_turns = turns
	sweep_wait = sweep_cooldown * style_speed + time - 0.3
	sweep_hit.clear()
	hits_reset = false
	storming = false
	charging = false
	if new_move == "cyclone":
		dodge_left = 0.0
		after_dodge = 0.0
	Juice.play("swing", 0.6)
	Juice.shake(0.35)
	Juice.ring(global_position, sweep_radius, rank_color)
	Juice.burst(global_position, Vector2.UP, 24, Color.LIGHT_GRAY, 180.0, 1.1)

func update_spin(delta):
	if sweep_left <= 0.0:
		return
	sweep_left -= delta
	var progress := clampf(1.0 - sweep_left / sweep_time, 0.0, 1.0)
	spin = TAU * sweep_turns * (1.0 - pow(1.0 - progress, 2.0))
	$Body/Legs.spin = spin
	$Body/Legs.stretch = 1.0 + 1.1 * minf(sin(PI * progress) * 1.6, 1.0)

	# The Cyclone is long enough to hit everything twice
	if (sweep_move == "cyclone" or storming) and progress > 0.5 and not hits_reset:
		hits_reset = true
		sweep_hit.clear()
		Juice.play("swing", 0.7)
	hit_around(sweep_radius, bite_damage + 1 + extra(), sweep_stun, sweep_move)
	if storming:
		update_storm(delta)

	if sweep_left <= 0.0:
		spin = 0.0
		storming = false
		$Body/Legs.spin = 0.0
		$Body/Legs.stretch = 0.0
		combo = 2
		combo_left = 0.7

func start_slam():
	stop_moving()
	slam_left = SLAM_TIME
	raining = false
	sweep_wait = sweep_cooldown * 1.2 * style_speed
	sweep_hit.clear()
	charging = false
	glued_until = 0
	combo = 0
	var way := get_global_mouse_position() - global_position
	slam_way = way.limit_length(190.0) / SLAM_TIME
	sprite.scale = rest_scale * Vector2(0.65, 1.4)
	Juice.play("swing", 0.5)
	Juice.burst(global_position, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.7)

func update_slam(delta):
	if slam_left > 0.0:
		slam_left -= delta
		var progress := clampf(1.0 - slam_left / SLAM_TIME, 0.0, 1.0)
		height = leap_high * sin(PI * pow(progress, 0.8))
		if slam_left <= 0.0:
			height = 0.0
			land_slam()
	# acting.gd rolls him over in the air
	$Body.position = Vector2(0, -height - acting.hop)
	$Body.scale = Vector2(1.0, acting.flip) * body_size * (1.0 + 0.5 * height / leap_high)
	$Body.z_index = 2 if height + acting.hop > 10.0 else 0
	# A Slam goes over boulders
	collision_mask = 1 if slam_left > 0.0 else 1 | 4

func land_slam():
	velocity = Vector2.ZERO
	sprite.scale = rest_scale * Vector2(1.5, 1.5)
	Juice.shake(1.0)
	Juice.freeze(0.08)
	Juice.play("slam")
	Juice.crack(global_position, slam_radius)
	Juice.ring(global_position, slam_radius, Color.WHITE)
	Juice.ring(global_position, slam_radius * 0.6, rank_color)
	Juice.burst(global_position, Vector2.UP, 40, Color.LIGHT_GRAY, 180.0, 1.5)
	hit_around(slam_radius, bite_damage + 2 + extra(), 1.2, "slam")
	hit_around(slam_radius, bite_damage + 2 + extra(), 1.2, "slam")
	smash_rocks()
	if quake:
		get_tree().create_timer(0.18).timeout.connect(func(): shockwave(global_position, slam_radius * 1.5, 1 + extra()))
	if raining:
		raining = false
		for i in 28:
			shoot_hair(Vector2.RIGHT.rotated(TAU * i / 28.0), "rain", 0.36)
		Juice.play("hit", 1.4)
