extends "res://Scripts/Player/player_health.gd"
# This is the main script. The rest of it is in the Player folder, and each part builds on the last:
#   player_base.gd       What every part of the player shares: its settings, and the small helpers.
#   player_combos.gd     Moves made by mixing two others: the bristle storm, the zip, and the Counter.
#   player_aim.gd        Aiming and shooting webs and bristles.
#   player_bite.gd       Bites, lunges, and the big charged bite.
#   player_spin.gd       Spins, sweeps, and slams.
#   player_move.gd       Dodging and sprinting.
#   player_looks.gd      How he looks and sounds: footsteps, stretching, glowing eyes.
#   player_health.gd     Getting hit, dying, and getting stuck in glue.

func _ready():
	add_to_group("player")
	collision_mask = 1 | 4
	add_keys()
	add_child(Abilities.new())
	material = Juice.bright
	sprite.material = Juice.flash_paint()
	for part in sprite.get_children():
		part.use_parent_material = true

	flair = Flair.new()
	$Body.add_child(flair)
	$Body/BiteArea/CollisionShape2D.shape.radius = 24.0
	flair.setup(sprite, [Vector2(13.5, -2.5), Vector2(13.5, 2.5)], EYE_SHINE, false)
	acting = Acting.new(self)
	$Body/Legs.acting = acting
	var jaws := Jaws.new()
	jaws.acting = acting
	jaws.look = sprite
	jaws.rest_scale = rest_scale
	$Body.add_child(jaws)
	make_feet()

# --- FOOTSTEPS ---

func _physics_process(delta):
	time_since_close -= delta
	if net_left > 0 and health > 0:
		struggle()
		update_look(delta)
		update_flair(delta)
		return
	if aiming == "":
		focus = minf(focus + FOCUS_REFILL * delta, AIM_LIMIT)
	lunge_left -= delta
	recover_left -= delta
	update_dodge(delta)

	var input := Input.get_vector("left", "right", "up", "down")
	if lunge_left > 0.0 or recover_left > 0.0:
		input = Vector2.ZERO

	update_sprint(input, delta)
	var top_speed := max_speed * lerpf(1.0, sprint_speed, get_sprint())
	if charging and get_charge() > 0.0:
		top_speed = max_speed * charge_move
	top_speed *= $Body/Egg.speed_factor() * style_move * ground_slow * rush
	if Time.get_ticks_msec() < glued_until:
		top_speed *= 0.2
	elif Time.get_ticks_msec() < puddle_until:
		top_speed *= 0.5
	if swinging:
		top_speed *= 0.5

	if slam_left > 0.0:
		velocity = slam_way
	elif lunge_left > 0.0 and move in ["charge", "zip"]:
		# Starts fast and brakes at the end, so it feels like a real pounce
		velocity = lunge_way * lunge_pace * lerpf(0.65, 1.35, lunge_left / lunge_total)
	elif sweep_left > 0.0 and sweep_move == "cyclone":
		velocity = velocity.lerp(dodge_direction * 520.0, 1.0 - exp(-12.0 * delta))
	elif dodge_left > 0.0:
		velocity = dodge_direction * lerpf(max_speed, dodge_speed, dodge_left / dodge_time)
	else:
		var rate := accel
		if input == Vector2.ZERO:
			rate = friction
		elif input.dot(velocity) < 0:
			rate = turn_accel
		if slippery:
			rate *= 0.12
		velocity = velocity.move_toward(input * top_speed, rate * delta)
	move_and_slide()
	update_steps(delta)

	if lunge_left <= 0.0 and dodge_left <= 0.0 and not swinging:
		var target := (get_global_mouse_position() - global_position).angle()
		var quick_turn := 25.0
		if sprinting and velocity.length() > 60.0:
			# He looks where he's running. Attacks still go toward your mouse
			target = velocity.angle()
			quick_turn = 16.0
		$Body.rotation = lerp_angle($Body.rotation, target, 1.0 - exp(-quick_turn * delta))

	update_bite(delta)
	update_sweep(delta)
	update_moves(delta)
	update_look(delta)
	update_flair(delta)
	queue_redraw()

# --- MORE MOVES ---

const Abilities := preload("res://Scripts/Player/abilities.gd")
const KEYS := {"web": KEY_Q, "bristles": KEY_F, "counter": KEY_SPACE}
var wanted := ""
var wanted_left := 0.0
var net_left := 0 
func add_keys():
	# Makes the buttons from code, so there's nothing to set up by hand
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = KEYS[action]
			InputMap.action_add_event(action, key)

func update_moves(delta):
	web_wait -= delta
	bristle_wait -= delta
	counter_wait -= delta
	wanted_left -= delta
	if counter_left > 0.0:
		counter_left -= delta
		$Body/Legs.strike = 1.0
		$Body/Legs.strike_side = 0.0
		if counter_left <= 0.0:
			recover_left = 0.22

	for action in KEYS:
		if Input.is_action_just_pressed(action):
			wanted = action
			wanted_left = 0.18

	# Bristles can also be mixed into a spin or a Slam that's already going
	if wanted_left > 0.0 and wanted == "bristles" and bristle_wait <= 0.0:
		if sweep_left > 0.0 and not storming:
			wanted_left = 0.0
			start_storm()
		elif slam_left > 0.0 and not raining:
			wanted_left = 0.0
			raining = true
			bristle_wait = bristle_cooldown * 1.2 * style_speed
			Juice.ring(global_position, 70.0, GOLD)
			Juice.play("swing", 1.6)

	if aiming != "":
		# Any other move that's ready takes over
		var waits := {"web": web_wait, "bristles": bristle_wait, "counter": counter_wait}
		if wanted_left > 0.0 and wanted != aiming and waits[wanted] <= 0.0:
			end_aim()
		else:
			update_aim()
			return

	if wanted_left <= 0.0 or is_busy():
		return
	if wanted == "web" and web_wait <= 0.0:
		wanted_left = 0.0
		start_aim("web")
	elif wanted == "bristles" and bristle_wait <= 0.0:
		wanted_left = 0.0
		start_aim("bristles")
	elif wanted == "counter" and counter_wait <= 0.0:
		wanted_left = 0.0
		start_counter()
func get_netted(bites:int):
	if net_left > 0 or dodge_left >0.0 or height > 0.0:
		return
	stop_moving()
	charging = false
	net_left = bites
func struggle():
	velocity = Vector2.ZERO
	if Input.is_action_just_pressed("bite"):
		net_left -= 1
		sprite.scale = rest_scale * Vector2(1.35, 0.75)
		Juice.shake(.2)
		Juice.play("hit", 1.6)
	if net_left <= 0:
		Juice.ring(global_position, 80.0, Color.WHITE)
