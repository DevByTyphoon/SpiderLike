extends "res://Scripts/Player/player_move.gd"
# How he looks and sounds: footsteps, stretching, glowing eyes.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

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

var twist := 0.0
var kick := 0.0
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
