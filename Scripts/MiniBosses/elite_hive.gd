extends "res://Scripts/Enemies/jumping_spider.gd"
# THE HIVE MIND. She's the brain, and the colony is her body.
# While any of them are alive, hitting her kills one of them instead.
# Kill them all, and her mind breaks. That's the only time you can hurt her.
# The attacks are in hive_swarm.gd

const HiveSwarm := preload("res://Scripts/MiniBosses/hive_swarm.gd")
const BROKEN_TIME := 4.2

var swarm
var colony := 10
var think_wait := 2.5
var broken_left := 0.0

func _init():
	acts = "hive"
	kick_size = 1.6
	elite = true
	heavy = true
	packs = false
	girth = 14.0
	shadow_size = 38.0
	max_health = 20
	creep_speed = 135.0
	normal_color = Color("ff7ab8")
	eye_spots = [Vector2(13.5, -2.5), Vector2(13.5, 2.5)]
	eye_shine = Color("80fff0")

func _ready():
	super()
	body_size = 1.0  # her own art is already this big
	set_circle($CollisionShape2D, 28.0)
	$Body/Fangs.position = Vector2(40, 0)
	collision_mask = 1 | 4

func change_state(new_state: State, time: float):
	super.change_state(new_state, time)
	# She walks right through her own colony
	collision_mask = 1 | 4

func is_guarded() -> bool:
	return is_instance_valid(swarm) and swarm.alive() > 0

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

	if state == State.REST:
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		broken_left = maxf(state_left, 0.0)
		if state_left <= 0.0:
			wake_up()
	else:
		if not is_instance_valid(swarm):
			hatch()
		walk(to_player, delta)
		think(to_player, delta)

	move_and_slide()
	update_look(delta)
	flair.anger = 0.0 if state == State.REST else (0.5 if elite_phase == 1 else 1.0)
	# Her brain glows while it's working, and goes dull when it isn't
	var glow: Color = Color(0.5, 0.45, 0.55) if state == State.REST else Color.WHITE * (1.1 + 0.15 * sin(swarm.time * 9.0 if is_instance_valid(swarm) else 0.0))
	glow.a = 1.0
	$Body/Look/Abdomen.modulate = $Body/Look/Abdomen.modulate.lerp(glow, 1.0 - exp(-8.0 * delta))
	queue_redraw()

func hatch():
	colony = [8, 10, 12][clampi(int(Juice.settings.difficulty), 0, 2)] + (3 if elite_phase == 2 else 0)
	swarm = HiveSwarm.new()
	swarm.queen = self
	swarm.smart = elite_phase == 2
	swarm.count = colony
	swarm.position = position
	swarm.speed = 1.05 if elite_phase == 1 else 1.2
	get_parent().add_child(swarm)
	think_wait = 2.5
	Juice.ring(global_position, 130.0, normal_color)
	Juice.play("kill", 1.3, -5.0)

func walk(to_player: Vector2, delta: float):
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * strafe * 0.7
	if is_instance_valid(swarm) and swarm.mode in ["wheel", "wheel_up"]:
		# The wheel only works if she brings it to you
		goal = toward if to_player.length() > 90.0 else Vector2.ZERO
	elif to_player.length() > 400.0:
		goal += toward
	elif to_player.length() < 260.0:
		goal -= toward
	velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed, 1200.0 * delta)

func think(to_player: Vector2, delta: float):
	# She throws a few thoughts of her own while the colony works
	think_wait -= delta
	if think_wait > 0.0 or not is_instance_valid(swarm) or swarm.mode.begins_with("scatter"):
		return
	if swarm.mode == "wheel":
		think_wait = 1.0
		Juice.fire_ring(global_position, 8 if elite_phase == 1 else 12, 125.0, 2, randf() * TAU, 0.0, 4.0, 36.0)
	else:
		think_wait = 2.2 if elite_phase == 1 else 1.6
		var side := 1 if elite_phase == 1 else 2
		for n in range(-side, side + 1):
			var way := to_player.normalized().rotated(n * 0.26)
			Juice.fire(global_position + way * 44.0, way * 225.0, 2, 0.0, 5.0)
	Juice.play("swing", 1.5, -8.0)

# --- HER MIND BREAKING ---

func on_lost():
	if not dead and state != State.REST and not is_guarded():
		break_elite()
		state_left = BROKEN_TIME if elite_phase == 1 else BROKEN_TIME - 0.6
		broken_left = state_left
		start_flop()

func wake_up():
	change_state(State.CREEP, 0.0)
	# Don't be standing next to her when she comes back
	Juice.fire_ring(global_position, 18 if elite_phase == 1 else 26, 185.0, 2, randf() * TAU, 0.0, 5.0, 30.0)
	Juice.ring(global_position, 200.0, normal_color)
	Juice.shake(0.5)
	hatch()

func absorb(amount: int):
	flash_left = 0.06
	Juice.play("enemy_hit", 1.5, -4.0)
	Juice.freeze(0.03)
	swarm.snap(clampi(amount, 1, 4))

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	if is_guarded():
		absorb(int(amount))
		return
	super.take_damage(amount, push, charge)

func stun(_seconds: float):
	if not dead and is_guarded():
		absorb(3)

func chip(amount: int, color: Color):
	if not dead and is_guarded():
		absorb(1)
		return
	super.chip(amount, color)

func take_nibble(push: Vector2):
	if not dead and is_guarded():
		absorb(1)
		return
	super.take_nibble(push)

func get_bar() -> Dictionary:
	# The gold pips are how many of the colony are left
	return {
		"left": float(health) / elite_full, "color": normal_color, "notches": [0.5],
		"guard": colony, "whole": swarm.alive() if is_instance_valid(swarm) else 0,
	}

func _draw():
	if dead or state != State.REST:
		return
	# How long until she wakes up
	draw_arc(Vector2.ZERO, 66.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(broken_left / BROKEN_TIME, 0.0, 1.0), 40, Color("ffd24a"), 4.0)

# --- STUNTS ---

# She doesn't walk. She's all brain, so she holds herself up with her mind

var floating := 0.0
var fall_speed := 0.0

func stunts(delta: float):
	var goal := 24.0 + 7.0 * sin(Time.get_ticks_msec() * 0.0021)
	if is_instance_valid(swarm) and swarm.mode.ends_with("_up"):
		# Rises up over all of them, and slowly turns
		goal = 56.0
		acting.yaw = 0.35 * sin(Time.get_ticks_msec() * 0.004)
	floating = lerpf(floating, goal, 1.0 - exp(-5.0 * delta))
	fall_speed = 0.0
	float_up()

func show_stun(_age: float, _left: float, delta: float):
	# Her mind breaks, and she drops like a rock
	show_view("")
	if floating > 0.0:
		fall_speed += 900.0 * delta
		floating -= fall_speed * delta
		if floating <= 0.0:
			floating = 0.0
			sprite.scale = rest_scale * Vector2(1.45, 1.45)
			Juice.land(global_position)
			Juice.shake(0.6)
			Juice.play("slam", 0.8)
	float_up()

func float_up():
	$Body.position.y -= floating
	$Body.scale *= 1.0 + floating * 0.0035
	$Body.z_index = 2 if floating > 12.0 else 0
	shadow_size = 38.0 - floating * 0.25
