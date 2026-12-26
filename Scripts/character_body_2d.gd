extends CharacterBody2D

const Flair := preload("res://Scripts/flair.gd")
const Acting := preload("res://Scripts/acting.gd")
const Jaws := preload("res://Scripts/jaws.gd")
const EYE_SHINE := Color("c8ffd8")
const GOLD := Color("ffd24a")

@export var max_speed := 300.0
@export var accel := 3000.0
@export var friction := 3600.0
@export var turn_accel := 6000.0

@export var dodge_speed := 1100.0
@export var dodge_time := 0.2
@export var dodge_cooldown := 0.45

@export var bite_damage := 1
@export var bite_time := 0.1
@export var bite_cooldown := 0.3

@export var tap_time := 0.15
@export var charge_time := 0.6
@export var charged_damage := 3
@export var lunge_near := 150.0
@export var lunge_far := 340.0

@onready var sprite: Node2D = $Body/Look
var rest_color := Color("c08a56")
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_rotation := sprite.rotation
var ghost_wait := 0.0
var dust_wait := 0.0
var step_time := 0.0

var bite_left := 0.0
var cooldown_left := 0.0
var buffer_left := 0.0
var lunge_left := 0.0
var already_hit := []

var charging := false
var held_time := 0.0
var charge := 0.0
var current_damage := 1

var dodge_left := 0.0
var dodge_wait := 0.0
var dodge_buffer := 0.0
var dodge_direction := Vector2.RIGHT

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
# All eight feet tap one after another, in two groups of four like a real spider:
# trrrp-trrrp-trrrp. It follows the ground you cover, so the speed always matches

const TAP_GAP := 8.0           # ground covered between two feet in a group
const GROUP_GAP := 20.0        # ground covered between the two groups
const TAP_PITCH := 0.07        # how much each tap changes at random
const TAP_VOLUME := -9.0       # quiet, because there are a lot of them

# Each foot always sounds like itself: [which recording, pitch, volume]
const FEET := [
	[0, 1.22, -1.0], [1, 1.0, 0.0], [2, 1.1, -2.0], [1, 0.84, 1.0],
	[2, 1.28, -1.0], [0, 1.04, 0.0], [1, 1.14, -2.0], [0, 0.88, 1.0],
]
var feet: AudioStreamPlayer
var taps := []
var next_foot := 0
var until_tap := 0.0

func make_feet():
	# One player that can overlap lots of short sounds, so this costs very little
	var stream := AudioStreamPolyphonic.new()
	stream.polyphony = 16
	feet = AudioStreamPlayer.new()
	feet.stream = stream
	add_child(feet)

func update_steps(delta):
	# Only walking counts, not dodges, lunges, or jumps
	if velocity.length() < 40.0 or dodge_left > 0.0 or is_busy() or height > 0.0:
		return
	until_tap -= velocity.length() * delta
	if until_tap > 0.0:
		return
	tap(next_foot)
	next_foot = (next_foot + 1) % 8
	until_tap = (GROUP_GAP if next_foot % 4 == 0 else TAP_GAP) * randf_range(0.8, 1.2)

func tap(foot: int):
	if not feet.playing:
		feet.play()
		taps.clear()
	var voices := feet.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if voices == null:
		return
	# Cut off old taps to make room, since the recordings have silence at the end
	if taps.size() >= 12:
		voices.stop_stream(taps.pop_front())
	var info: Array = FEET[foot]
	var version: Array = Juice.sounds["step"][info[0]]
	var pitch: float = version[3] * info[1] * randf_range(1.0 - TAP_PITCH, 1.0 + TAP_PITCH)
	var volume: float = version[1] + info[2] + TAP_VOLUME + randf_range(-1.5, 1.5)
	taps.append(voices.play_stream(version[0], version[2], volume, pitch))

func set_tint(color: Color, amount: float):
	sprite.material.set_shader_parameter("tint", color)
	sprite.material.set_shader_parameter("amount", amount)

func _physics_process(delta):
	time_since_close -= delta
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
var from_sprint := 0.0            # just stopped sprinting, so attacks still count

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

func is_invincible() -> bool:
	return dodge_left > 0.0 or is_spin_safe() or slam_left > 0.0 or rip_left > 0.0 \
			or (perfect and lunge_left > 0.0 and move == "charge")

func on_kill():
	dodge_wait = 0.0
	focus = minf(focus + FOCUS_KILL, AIM_LIMIT)
	if $Body/Egg.ignored <= 0:
		get_tree().call_group("style", "on_kill")
	$Body/Egg.add_kill()
	get_tree().call_group("upgrades", "on_kill")
	get_tree().call_group("menus", "on_kill")

# --- ATTACKS ---
# Every quick attack is one row in this table:
#   extra  = damage on top of bite_damage      big  = size of the slash and hitbox
#   push   = how far it knocks enemies back    lunge = how fast it throws you forward
#   time   = how long it can hit               wait = time before the next attack
const MOVES := {
	"bite": {"extra": 0, "big": 1.0, "push": 260.0, "lunge": 380.0, "time": 0.1, "wait": 0.2, "twist": 9.0},
	"snap": {"extra": 0, "big": 1.1, "push": 260.0, "lunge": 420.0, "time": 0.1, "wait": 0.2, "twist": -9.0},
	"crunch": {"extra": 1, "big": 1.7, "push": 750.0, "lunge": 640.0, "time": 0.14, "wait": 0.36, "twist": 0.0},
	"rip": {"extra": 1, "big": 1.5, "push": 220.0, "lunge": 1250.0, "time": 0.2, "wait": 0.24, "twist": 5.0},
}
const PERFECT_TIME := 0.16
const CHAIN := ["bite", "snap", "crunch"]

var move := ""
var move_push := 300.0
var combo := 0
var combo_left := 0.0
var after_dodge := 0.0
var rip_left := 0.0
var charge_buffer := 0.0

var lunge_way := Vector2.RIGHT
var lunge_total := 0.2
var lunge_pace := 0.0
var lunge_hit := false
var perfect := false
var perfect_left := 0.0
var momentum_left := 0.0
var charge_need := 0.6

func update_bite(delta):
	cooldown_left -= delta
	buffer_left -= delta
	charge_buffer -= delta
	bite_left -= delta
	rip_left -= delta
	after_dodge -= delta
	combo_left -= delta
	momentum_left -= delta
	if combo_left <= 0.0:
		combo = 0

	# Pressing attacks right away. Keep holding and it charges a big one
	if Input.is_action_just_pressed("bite") and recover_left <= 0.0 and aiming == "":
		buffer_left = 0.18
		charging = true
		held_time = 0.0
		perfect_left = 0.0
		charge_need = charge_time * (0.4 if momentum_left > 0.0 else 1.0)
	if charging:
		var before := get_charge()
		held_time += delta
		perfect_left -= delta
		if before < 1.0 and get_charge() >= 1.0:
			perfect_left = PERFECT_TIME
		if not Input.is_action_pressed("bite"):
			charging = false
			if get_charge() > 0.0:
				charge = get_charge()
				charge_buffer = 0.2

	var ready_to_bite: bool = cooldown_left <= 0.0 and not is_busy() and not $Body/Fangs.is_open
	if ready_to_bite and charge_buffer > 0.0:
		start_charged_bite()
	elif ready_to_bite and buffer_left > 0.0:
		if dodge_left > 0.0 or after_dodge > 0.0 or from_sprint > 0.0:
			start_move("rip")
		else:
			start_move(CHAIN[combo])

	if bite_left > 0.0:
		for body in $Body/BiteArea.get_overlapping_bodies():
			if body.has_method("take_damage") and body not in already_hit:
				already_hit.append(body)
				var forward := Vector2.RIGHT.rotated($Body.rotation)
				body.take_damage(current_damage, forward * move_push, charge)
				$Body/Fangs.snap_shut()
				# Cocoons can be bitten too, but only enemies count for the rest
				if not body.is_in_group("enemies"):
					continue
				$Body/Fangs.blood = 1.0
				get_tree().call_group("style", "on_move", move)
				get_tree().call_group("items", "on_hit", body)
				acting.on_bite_hit(move)
				if move in ["charge", "zip"]:
					Juice.play("bite", 0.75, 2.0)
					on_lunge_hit()
				if move == "crunch" and not crunched:
					crunched = true
					Juice.shake(0.6)
					if rank >= 2 or quake:
						shockwave(global_position + forward * 60.0, 150.0, 1)
	elif $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()
		recover_left = miss_penalty
		charging = false

func start_move(new_move: String):
	stop_moving()
	var info: Dictionary = MOVES[new_move]
	move = new_move
	charge = 0.0
	buffer_left = 0.0
	crunched = false
	already_hit.clear()
	current_damage = bite_damage + int(info.extra) + extra()
	move_push = info.push
	bite_left = info.time
	cooldown_left = info.wait * (bite_cooldown / 0.3) * style_speed
	$Body/BiteArea.scale = Vector2.ONE * info.big

	$Body.rotation = aim_at_enemy()
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	velocity = velocity * 0.35 + forward * info.lunge
	after_dodge = 0.0
	dodge_left = 0.0

	if new_move == "rip":
		velocity = forward * info.lunge
		rip_left = info.time + 0.05
		lunge_left = 0.16
		combo = 1
	else:
		combo = (combo + 1) % CHAIN.size()
	combo_left = 0.65

	# Body language: twist one way, then the other, then throw everything in
	twist_speed = info.twist * 1.7
	kick_speed = 160.0 * info.big
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = signf(info.twist) if new_move != "rip" else 0.0
	$Body/Fangs.rotation = info.twist * 0.035
	$Body/Fangs.open_wide((info.big - 1.0) / 0.7)
	$Body/Fangs.snap_shut()
	if new_move == "crunch":
		sprite.scale = rest_scale * Vector2(1.6, 0.65)
		Juice.play("swing", 0.75, -10.0)
		Juice.play("bite", 0.7, 2.0)
	else:
		sprite.scale = rest_scale * Vector2(1.3, 0.8)
		Juice.play("swing", 1.2, -14.0)
		Juice.play("bite", {"bite": 1.0, "snap": 1.12, "rip": 0.85}[new_move])

func start_charged_bite():
	stop_moving()
	move = "charge"
	perfect = perfect_left > 0.0
	perfect_left = 0.0
	charge_buffer = 0.0
	buffer_left = 0.0
	already_hit.clear()
	lunge_hit = false
	current_damage = roundi(lerpf(bite_damage, charged_damage, charge)) + extra()
	if perfect:
		current_damage += 2
		get_tree().call_group("items", "on_perfect")
	move_push = lerpf(300.0, 700.0, charge)
	cooldown_left = 0.1
	$Body/BiteArea.scale = Vector2.ONE * lerpf(1.1, 1.6, charge)

	$Body.rotation = aim_at_enemy(get_lunge_distance() + 80.0, 14.0)
	lunge_way = Vector2.RIGHT.rotated($Body.rotation)
	lunge_total = lerpf(0.16, 0.26, charge)
	lunge_left = lunge_total
	lunge_pace = get_lunge_distance() / lunge_total
	bite_left = lunge_total + 0.03
	combo = 2
	combo_left = lunge_left + 0.7

	Juice.play("swing", 0.6 if perfect else 0.8, -4.0)
	Juice.shake(0.7 if perfect else 0.35)
	Juice.burst(global_position, -lunge_way, 24, Color.LIGHT_GRAY, 28.0, 1.4)
	Juice.streaks(global_position, lunge_way, get_lunge_distance(), GOLD if perfect else rank_color)
	if perfect:
		Juice.ring(global_position, 90.0, GOLD)
		Juice.play("kill", 1.8, -6.0)
	sprite.scale = rest_scale * Vector2(lerpf(1.3, 1.9, charge), lerpf(0.8, 0.5, charge))
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	$Body/Fangs.rotation = 0.0
	$Body/Fangs.open_wide(charge)

func on_lunge_hit():
	# Landing it opens you up to act right away, and the next charge is quick
	lunge_hit = true
	momentum_left = 1.4
	dodge_wait = 0.0
	Juice.shake(0.5)

func get_lunge_distance() -> float:
	return lerpf(lunge_near, lunge_far, charge) * (1.25 if perfect_left > 0.0 or perfect else 1.0)

# Everything that has to be cut short before a new move can start
func stop_moving():
	lunge_left = 0.0
	dodge_left = 0.0
	bite_left = 0.0
	after_dodge = 0.0
	if $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()

func is_busy() -> bool:
	return (recover_left > 0.0 or slam_left > 0.0 or sweep_left > 0.0 or counter_left > 0.0
			or swinging or (lunge_left > 0.0 and not lunge_hit))

func aim_at_enemy(far := 190.0, degrees := 32.0) -> float:
	# If you're aiming close to an enemy, bend the attack toward it
	var aim := (get_global_mouse_position() - global_position).angle()
	var best := deg_to_rad(degrees)
	var result := aim
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var way: Vector2 = enemy.global_position - global_position
		var off := absf(angle_difference(aim, way.angle()))
		if way.length() < far and off < best and not enemy.dead and not enemy.buried:
			best = off
			result = way.angle()
	return result

func shockwave(spot: Vector2, radius: float, damage: int):
	Juice.ring(spot, radius, rank_color)
	Juice.burst(spot, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.9)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var away: Vector2 = enemy.global_position - spot
		if away.length() < radius and not enemy.dead and enemy not in already_hit:
			enemy.take_damage(damage, away.normalized() * 500.0, 0.2)

func get_charge() -> float:
	return clampf((held_time - tap_time) / charge_need, 0.0, 1.0)

# --- SPIN ATTACKS ---
# Sweep = spin in place.  Dodge, sweep = Cyclone.  Bite, bite, sweep = Slam.

@export var sweep_radius := 155.0
@export var sweep_cooldown := 1.0
@export var sweep_stun := 0.9
@export var slam_radius := 200.0
const SLAM_TIME := 0.46

var sweep_wait := 0.0
var sweep_buffer := 0.0
var sweep_left := 0.0
var sweep_time := 0.3
var sweep_turns := 1.0
var sweep_move := "sweep"
var sweep_hit := []
var hits_reset := false
var spin := 0.0
var slam_left := 0.0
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
	if quake:
		get_tree().create_timer(0.18).timeout.connect(func(): shockwave(global_position, slam_radius * 1.5, 1 + extra()))
	if raining:
		raining = false
		for i in 28:
			shoot_hair(Vector2.RIGHT.rotated(TAU * i / 28.0), "rain", 0.36)
		Juice.play("hit", 1.4)

func hit_around(radius: float, damage: int, stun: float, name_of_move: String):
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.dead or enemy in sweep_hit:
			continue
		var away: Vector2 = enemy.global_position - global_position
		if away.length() < radius + 16.0 + enemy.girth:
			sweep_hit.append(enemy)
			enemy.take_damage(damage, away.normalized() * 800.0, 0.5)
			enemy.daze(stun)
			get_tree().call_group("items", "on_hit", enemy)
			if name_of_move != "":
				get_tree().call_group("style", "on_move", name_of_move)
	# Spins and Slams cut through bullets. A Counter sends them back
	Juice.wipe_bullets(global_position, radius + 24.0, name_of_move == "")
	for glob in get_tree().get_nodes_in_group("globs"):
		var way: Vector2 = glob.global_position - global_position
		if way.length() < radius + 16.0:
			glob.reflect(way)
	for cocoon in get_tree().get_nodes_in_group("breakables"):
		var out: Vector2 = cocoon.global_position - global_position
		if out.length() < radius + 16.0:
			cocoon.take_damage(damage, out.normalized() * 400.0)

# --- MORE MOVES ---
# Web (Q) yanks an enemy to you.  Bristles (F) is a shotgun blast of hairs.
# Counter (Space) blocks one hit and throws it back.

const Web := preload("res://Scripts/web.gd")
const Bristle := preload("res://Scripts/bristle.gd")
const Abilities := preload("res://Scripts/abilities.gd")
const KEYS := {"web": KEY_Q, "bristles": KEY_F, "counter": KEY_SPACE}
const COUNTER_TIME := 0.32

@export var web_cooldown := 1.6
@export var bristle_cooldown := 2.2
@export var bristle_count := 9
@export var counter_cooldown := 1.5

var web_wait := 0.0
var bristle_wait := 0.0
var counter_wait := 0.0
var counter_left := 0.0
var wanted := ""
var wanted_left := 0.0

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

# --- AIMING ---
# Tap Q or F to fire right away. Hold to slow time and aim, then let go.

const AIM_AFTER := 0.12  # hold longer than this and it counts as aiming
const AIM_LIMIT := 1.5   # real seconds of slow motion before it fires by itself
const FOCUS_TIME := 0.7  # how long bristles take to squeeze into a tight cone
const WEB_REACH := 680.0

var aiming := ""
var aim_time := 0.0

# Slow motion runs on focus. It refills slowly, and faster when you kill
const FOCUS_REFILL := 0.14
const FOCUS_KILL := 0.12
var focus := AIM_LIMIT

func start_aim(what: String):
	aiming = what
	aim_time = 0.0
	charging = false
	buffer_left = 0.0
	charge_buffer = 0.0
	update_aim()

func end_aim():
	aiming = ""
	Juice.stop_aim()

func update_aim():
	if is_busy():
		# Starting a spin while you aim bristles turns it into a Storm
		var storm: bool = aiming == "bristles" and sweep_left > 0.0 and not storming
		end_aim()
		if storm:
			start_storm()
		return

	# This counts real time, so the slow motion doesn't stretch it
	var was_aimed := aim_time >= AIM_AFTER
	aim_time += 1.0 / Engine.physics_ticks_per_second
	var aimed := aim_time >= AIM_AFTER
	if aimed:
		$Body.rotation = get_aim()
		if focus > 0.0:
			focus -= 1.0 / Engine.physics_ticks_per_second
			Juice.aim()
		else:
			Juice.stop_aim()
		if not was_aimed:
			Juice.play("swing", 0.45, -8.0)

	if Input.is_action_pressed(aiming) and not Input.is_action_just_pressed("bite") and aim_time < AIM_LIMIT:
		return
	var what := aiming
	end_aim()
	if what == "web":
		shoot_web(aimed)
	else:
		shoot_bristles(aimed)

func get_aim() -> float:
	return (get_global_mouse_position() - global_position).angle()

func get_focus() -> float:
	return clampf((aim_time - AIM_AFTER) / FOCUS_TIME, 0.0, 1.0)

func bristle_spread(focus: float) -> float:
	return lerpf(0.45, 0.13, focus)

func bristle_life(focus: float) -> float:
	return lerpf(0.24, 0.46, focus)

func draw_aim():
	if aiming == "" or aim_time < AIM_AFTER:
		return
	var way := Vector2.RIGHT.rotated(get_aim())
	var color := Color("f4eee0") if aiming == "web" else GOLD
	if aiming == "web":
		draw_web_aim(way, color)
	else:
		# The cone shows exactly where the hairs will go
		var focus := get_focus()
		var spread := bristle_spread(focus)
		var reach := 36.0 + Bristle.SPEED * bristle_life(focus)
		var cone := PackedVector2Array([way * 36.0])
		for i in 13:
			cone.append(way.rotated(lerpf(-spread, spread, i / 12.0)) * reach)
		draw_colored_polygon(cone, Color(color, 0.1 + 0.14 * focus))
		cone.append(way * 36.0)
		draw_polyline(cone, Color(color, 0.5 + 0.5 * focus), 4.0)

	# This ring is how much slow motion you have left
	var left := clampf(focus / AIM_LIMIT, 0.0, 1.0)
	draw_arc(Vector2.ZERO, 58.0, -PI / 2.0, -PI / 2.0 + TAU * left, 32, color, 5.0)

func draw_web_aim(way: Vector2, color: Color):
	# Find the first enemy on the line
	var reach := WEB_REACH
	var target = null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var gap: Vector2 = enemy.global_position - global_position
		var along := gap.dot(way)
		if not enemy.dead and not enemy.buried and along > 20.0 and along < reach and absf(gap.cross(way)) < 28.0 + enemy.girth:
			reach = along
			target = enemy

	# Dashes slide along the line, and stop at the wall
	var room = Juice.get_room()
	var spot := 40.0 + fmod(Time.get_ticks_msec() * 0.15, 26.0)
	while spot < reach - 14.0:
		if room != null and "half" in room:
			var place: Vector2 = global_position + way * spot
			if absf(place.x) > room.half.x or absf(place.y) > room.half.y:
				break
		draw_line(way * spot, way * (spot + 13.0), Color(color, 0.8), 4.0)
		spot += 26.0
	if target != null:
		var middle: Vector2 = target.global_position - global_position
		draw_arc(middle, 34.0, 0.0, TAU, 24, GOLD, 5.0)
		Juice.dot(self, middle, 32.0, Color(GOLD, 0.15))

func shoot_web(aimed := false):
	web_wait = web_cooldown * style_speed
	charging = false
	$Body.rotation = get_aim() if aimed else aim_at_enemy(460.0, 24.0)
	var web := Web.new()
	if aimed:
		web.far = WEB_REACH
		web.speed = 2000.0
	web_out = web
	web.owner_spider = self
	web.way = Vector2.RIGHT.rotated($Body.rotation)
	web.position = global_position + web.way * 44.0
	get_tree().current_scene.add_child(web)
	kick_speed = -220.0
	sprite.scale = rest_scale * Vector2(0.8, 1.2)
	Juice.play("swing", 1.7, -4.0)

func on_yank(enemy):
	# It lands right in front of you, set up for a Crunch or a Slam
	combo = 2
	combo_left = 1.0
	enemy.velocity = Vector2.ZERO
	enemy.state_left = 0.9
	Juice.land(enemy.global_position)

func shoot_bristles(aimed := false):
	stop_moving()
	since_bristles = 0.0
	bristle_wait = bristle_cooldown * style_speed
	charging = false
	$Body.rotation = get_aim() if aimed else aim_at_enemy(240.0, 20.0)
	var focus := get_focus() if aimed else 0.0
	var wide := bristle_spread(focus)
	var life := bristle_life(focus)
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	for i in bristle_count:
		var spread := lerpf(-wide, wide, float(i) / maxi(bristle_count - 1, 1))
		shoot_hair(forward.rotated(spread + randf_range(-0.04, 0.04) * (1.0 - focus)), "bristles", life)
		if two_way:
			shoot_hair(-forward.rotated(spread), "bristles", life)
	# The blast throws you backward, so it's an attack and an escape
	velocity = -forward * 720.0
	kick_speed = -340.0
	sprite.scale = rest_scale * Vector2(0.6, 1.45)
	Juice.play("swing", 0.9)
	Juice.play("hit", 1.5, -6.0)
	Juice.shake(0.55)
	Juice.burst(global_position + forward * 40.0, forward, 18, Color.LIGHT_GRAY, 35.0, 1.2)

func shoot_hair(way: Vector2, kind: String, life: float):
	var hair := Bristle.new()
	hair.way = way
	hair.kind = kind
	hair.life = life
	hair.damage = 1 + extra()
	hair.color = rank_color
	hair.position = global_position + way * 36.0
	get_tree().current_scene.add_child(hair)

# --- MIXED MOVES ---
# Sweep + Bristles = Bristle Storm.   Slam + Bristles in the air = Needle Rain.
# Web + Sweep = Wrecking Ball.        Web + Dodge = Zip.

var web_out
var swinging := false
var storming := false
var storm_wait := 0.0
var raining := false
var since_bristles := 9.0

func has_catch() -> bool:
	return is_instance_valid(web_out) and web_out.is_holding()

func start_storm():
	# A Cyclone keeps its dash. A plain sweep turns into a longer spin
	storming = true
	storm_wait = 0.0
	hits_reset = false
	bristle_wait = bristle_cooldown * 1.4 * style_speed
	if sweep_move == "sweep":
		sweep_time = 0.85
		sweep_left = 0.85
		sweep_turns = 4.0
		sweep_wait += 0.5
	Juice.calm(sweep_left + 0.1)
	Juice.shake(0.6)
	Juice.ring(global_position, 240.0, GOLD)
	Juice.play("kill", 1.6, -4.0)

func update_storm(delta):
	storm_wait -= delta
	if delta <= 0.0 or storm_wait > 0.0:
		return
	storm_wait = 0.035
	var way := Vector2.RIGHT.rotated($Body.rotation + spin + randf_range(-0.15, 0.15))
	shoot_hair(way, "storm", 0.3)
	shoot_hair(-way, "storm", 0.3)
	Juice.play("swing", 1.8, -14.0)

func start_zip():
	var prey = web_out.prey
	web_out.queue_free()
	web_out = null
	stop_moving()
	recover_left = 0.0
	glued_until = 0
	charging = false
	var gap: Vector2 = prey.global_position - global_position
	move = "zip"
	charge = 0.6
	perfect = false
	lunge_hit = false
	already_hit.clear()
	current_damage = bite_damage + 2 + extra()
	move_push = 550.0
	cooldown_left = 0.1
	$Body/BiteArea.scale = Vector2.ONE * 1.6
	$Body.rotation = gap.angle()
	lunge_way = gap.normalized()
	lunge_total = clampf(gap.length() / 1700.0, 0.08, 0.3)
	lunge_left = lunge_total
	lunge_pace = gap.length() / lunge_total
	bite_left = lunge_total + 0.05
	rip_left = lunge_total + 0.1
	combo = 2
	combo_left = lunge_total + 0.8
	prey.velocity = Vector2.ZERO
	prey.state_left = 0.8
	sprite.scale = rest_scale * Vector2(1.8, 0.55)
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	$Body/Fangs.rotation = 0.0
	$Body/Fangs.open_wide(0.6)
	Juice.streaks(global_position, lunge_way, gap.length(), Color("f4eee0"))
	Juice.shake(0.35)
	Juice.play("swing", 1.4, -2.0)

func start_counter():
	stop_moving()
	counter_wait = counter_cooldown * style_speed
	counter_left = COUNTER_TIME
	charging = false
	velocity *= 0.3
	sprite.scale = rest_scale * Vector2(0.75, 1.35)
	Juice.play("swing", 1.9, -8.0)

func riposte():
	counter_left = 0.0
	counter_wait = 0.3
	recover_left = 0.0
	dodge_wait = 0.0
	sweep_wait = 0.0
	safe_until = Time.get_ticks_msec() + 700
	combo = 2
	combo_left = 1.2
	momentum_left = 1.4
	sweep_hit.clear()
	sprite.scale = rest_scale * Vector2(1.7, 1.7)
	Juice.play("kill", 1.5)
	Juice.play("hit", 0.7)
	Juice.shake(0.9)
	Juice.freeze(0.16)
	Juice.ring(global_position, 210.0, Color.WHITE)
	Juice.ring(global_position, 130.0, GOLD)
	get_tree().call_group("style", "on_move", "counter")
	get_tree().call_group("items", "on_perfect")
	acting.on_riposte()
	hit_around(210.0, bite_damage + 2 + extra(), 1.4, "")

# --- STYLE POWERS ---
# style.gd fills these in every frame, based on your rank

var rank := 0
var rage := 0
var rank_color := Color("e8dcc0")
var style_speed := 1.0
var style_move := 1.0

# --- ITEM POWERS ---
# items.gd and room.gd change these

var kind := "wolf"
var bonus_damage := 0
var rush := 1.0
var rush_damage := 0
var ground_slow := 1.0
var body_size := 1.0
var web_damage := 1
var two_way := false
var quake := false
var crunched := false
var hits_taken := 0

func extra() -> int:
	return rage + bonus_damage + rush_damage

# --- LOOKS ---

func _draw():
	draw_aim()
	if counter_left > 0.0:
		var open := counter_left / COUNTER_TIME
		draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 32, Color(1, 1, 1, 0.35 + 0.6 * open), 5.0)
		Juice.dot(self, Vector2.ZERO, 60.0, Color(rank_color, 0.12))
	if not charging or get_charge() <= 0.0:
		return

	# Arrowheads run along the path, and get bigger toward the end
	var amount := get_charge()
	var distance := lerpf(lunge_near, lunge_far, amount) * (1.25 if perfect_left > 0.0 else 1.0)
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	var side := forward.orthogonal()
	var color := Color.WHITE.lerp(EYE_SHINE, amount)
	if perfect_left > 0.0:
		color = GOLD
	var slide := fmod(Time.get_ticks_msec() * 0.12, 30.0)
	var spot := 40.0 + slide
	while spot < distance - 12.0:
		var along := spot / distance
		var wide := 5.0 + 8.0 * along
		var tip := forward * (spot + wide)
		draw_polyline(PackedVector2Array([
			forward * spot + side * wide, tip, forward * spot - side * wide,
		]), Color(color, 0.25 + 0.65 * along), 4.0)
		spot += 30.0
	draw_arc(forward * distance, 18.0 + 5.0 * amount, 0.0, TAU, 20, color, 4.0)
	Juice.dot(self, forward * distance, 5.0, color)

	# A ring shuts around you. Let go right as it closes for a Perfect
	var closing := 70.0 - 40.0 * amount
	draw_arc(Vector2.ZERO, closing, 0.0, TAU, 28, Color(color, 0.25 + 0.5 * amount), 3.0)

func stretch_along(direction: Vector2, amount: float) -> Vector2:
	var local := direction.rotated(-$Body.rotation)
	var side := local.x * local.x - local.y * local.y
	return Vector2(1.0 + amount * side, 1.0 - amount * side)

var twist := 0.0
var twist_speed := 0.0
var kick := 0.0
var kick_speed := 0.0
var acting
var size_speed := Vector2.ZERO

func update_look(delta):
	acting.update(delta)
	# Two springs. An attack shoves them, and they swing back by themselves
	twist_speed += (-twist * 420.0 - twist_speed * 22.0) * delta
	twist += twist_speed * delta
	kick_speed += (-kick * 420.0 - kick_speed * 24.0) * delta
	kick += kick_speed * delta

	var speed := minf(velocity.length() / max_speed, 1.0)
	var amount := get_charge() if charging else 0.0

	# Shape
	var shape := stretch_along(velocity.normalized(), 0.15 * speed)
	if lunge_left > 0.0:
		shape = Vector2(1.4, 0.7)
	elif dodge_left > 0.0:
		shape = stretch_along(dodge_direction, 0.4)
	elif amount > 0.0:
		shape = Vector2.ONE.lerp(Vector2(0.7, 1.25), amount)
	# This one's a spring too. Anything that sets his scale gives it a shove
	shape *= acting.size
	shape += Vector2(0.035, -0.03) * sin(step_time * 70.0) * speed
	size_speed += ((rest_scale * shape - sprite.scale) * 460.0 - size_speed * 29.0) * delta
	sprite.scale += size_speed * delta

	# Scuttle and tremble
	step_time += delta * speed
	sprite.rotation = rest_rotation + spin + twist + acting.turn + sin(step_time * 35.0) * 0.07 * speed
	var tremble := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * 2.5
	var bounce := sin(step_time * 35.0 * 2.0) * 1.2 * speed
	sprite.position = rest_position + tremble + Vector2(kick + bounce, 0) + acting.move
	acting.sync(sprite, rest_scale, spin)

	# Color
	if recover_left > 0.0:
		set_tint(Color.BLACK, 0.5)
	elif amount >= 1.0:
		set_tint(GOLD if perfect_left > 0.0 else Color.WHITE, 0.8)
	elif rank == 4:
		set_tint(rank_color, 0.18 + 0.12 * sin(step_time * 20.0 + Time.get_ticks_msec() * 0.01))
	else:
		set_tint(Color.WHITE, 0.0)
	sprite.modulate.a = 0.4 if dodge_left > 0.0 else 1.0

	# Dust on hard turns
	dust_wait -= delta
	var input := Input.get_vector("left", "right", "up", "down")
	if input.dot(velocity) < 0.0 and dust_wait <= 0.0:
		dust_wait = 0.15
		Juice.burst(global_position, velocity.normalized(), 6, Color.LIGHT_GRAY, 30.0, 0.4)

	# Camera leans toward your aim and movement
	var aim := (get_global_mouse_position() - global_position) * 0.15
	var goal := (aim + velocity * lerpf(0.1, 0.2, get_sprint())).limit_length(lerpf(70.0, 115.0, get_sprint()))
	Juice.pull_back = lerpf(Juice.pull_back, get_sprint(), 1.0 - exp(-5.0 * delta))
	$Camera2D.position = $Camera2D.position.lerp(goal, 1.0 - exp(-6.0 * delta))

	# Ghost trail
	ghost_wait -= delta
	var quick := lunge_left > 0.0 or dodge_left > 0.0 or sweep_left > 0.0 or slam_left > 0.0
	if quick and ghost_wait <= 0.0:
		ghost_wait = 0.03
		Juice.ghost(sprite, rank_color if rank > 0 else Color.WHITE)
	elif (get_sprint() >= 1.0 or (rank == 4 and speed > 0.5)) and ghost_wait <= 0.0:
		ghost_wait = 0.07
		Juice.ghost(sprite, rank_color)

# --- FLAIR ---

var flair: Node2D
var was_lunging := false
var was_full := false
var gather_wait := 0.0
var ember_wait := 0.0
var drip_wait := 0.0

func update_flair(delta):
	var amount := get_charge() if charging else 0.0
	flair.anger = maxf(amount, rank * 0.15)
	flair.head_turn = acting.head
	flair.tail = acting.tail
	flair.shine = EYE_SHINE.lerp(rank_color, minf(rank * 0.35, 1.0))

	# Embers rise off you at the top two ranks
	ember_wait -= delta
	if rank >= 3 and ember_wait <= 0.0:
		ember_wait = 0.12 if rank == 3 else 0.05
		Juice.ember(global_position, rank_color)

	# Light streams in while you charge, then pulses once at full power
	gather_wait -= delta
	if amount > 0.0 and amount < 1.0 and gather_wait <= 0.0:
		gather_wait = 0.04
		Juice.gather(global_position, EYE_SHINE)
	if amount >= 1.0 and not was_full:
		Juice.ring(global_position, 60.0, EYE_SHINE)
		Juice.play("swing", 2.0, -6.0)
	was_full = amount >= 1.0

	# Land with a thump at the end of a lunge
	if was_lunging and lunge_left <= 0.0:
		Juice.land(global_position)
		sprite.scale = rest_scale * Vector2(0.8, 1.25)
		if move in ["charge", "zip"]:
			velocity = velocity.limit_length(max_speed)
			perfect = false
	was_lunging = lunge_left > 0.0

	drip_wait -= delta
	if health == 1 and drip_wait <= 0.0 and velocity.length() > 20.0:
		drip_wait = 0.2
		Juice.drip(global_position, Color("a02830"))

func on_rank_up(new_rank: int):
	# style.gd calls this
	acting.rank_up(new_rank)

# --- HEALTH ---

@export var max_health := 5
@onready var health := max_health
var safe_until := 0

func take_hit(amount: int, push: Vector2) -> bool:
	if health > 0 and dodge_left > 0.0:
		close_call()
	if health <= 0 or is_invincible() or Time.get_ticks_msec() < safe_until:
		return false
	if counter_left > 0.0:
		riposte()
		return false
	safe_until = Time.get_ticks_msec() + 1000
	health = maxi(health - amount, 0)
	hits_taken += 1
	end_aim()
	get_tree().call_group("style", "on_hurt")
	get_tree().call_group("items", "on_hurt")
	charging = false
	lunge_left = 0.0
	velocity = push
	Juice.play("hit", 0.6)
	Juice.shake(0.7)
	Juice.burst(global_position, push.normalized(), 14, rest_color, 40.0, 1.0)

	if health <= 0:
		var items = get_tree().get_first_node_in_group("items")
		if items == null or not items.use_spare_skin():
			die()
			return true
		# Leave the old skin behind and keep fighting
		health = mini(3, max_health)
		safe_until = Time.get_ticks_msec() + 2000
		Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 2.0)
		Juice.ring(global_position, 260.0, EYE_SHINE)
		Juice.shake(1.0)
		Juice.play("kill", 0.6)
		get_tree().call_group("run", "show_banner", "Spare Skin!", "That was close", 1.8)

	Juice.freeze(0.1)
	var blink := create_tween().set_loops(5)
	blink.tween_property($Body, "modulate:a", 0.3, 0.1)
	blink.tween_property($Body, "modulate:a", 1.0, 0.1)
	return true

func die():
	set_physics_process(false)
	queue_redraw()
	Juice.shake(1.0)
	Juice.hush()
	Juice.play("player_death", 1.0, 0.0, true)
	Juice.play("player_squish", 1.0, 0.0, true)
	await Juice.freeze(0.25)
	$Body.hide()
	Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 2.0)
	Juice.burst(global_position, Vector2.RIGHT, 45, rest_color, 180.0, 1.3)
	await get_tree().create_timer(0.8).timeout
	get_tree().call_group("menus", "show_death")

# --- CHARGE COSTS ---

@export var charge_move := 0.35
@export var miss_penalty := 0.3
var recover_left := 0.0

# --- GLUE ---

var glued_until := 0
var puddle_until := 0  # standing in a puddle.gd

func get_glued(seconds: float):
	if counter_left > 0.0:
		riposte()
		return
	glued_until = Time.get_ticks_msec() + int(seconds * 1000.0)
