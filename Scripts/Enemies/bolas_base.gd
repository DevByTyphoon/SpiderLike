extends "res://Scripts/Enemies/brain_base.gd"
# The bolas spider's body: the ball of glue, swinging it, throwing it, and reeling you in.
# Its brain is in bolas_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only it can do:
#   throw_ball(way)   lets the ball fly that way. It comes back by itself
#   ball_ready()      true when the ball is back in its hand
#   caught            true while you're stuck to it
#   caught_you()      runs by itself when the ball sticks to you
#   reel(delta)       pulls you closer. Call it every frame while you're caught
#   let_go()          drops you
# A dodge gets you loose, and so does hitting it hard.
#
# Acts with their own animation:
#   "swing"   whirls the ball around, faster and faster. It hurts to touch
#   "reel"    pulls the string in, hand over hand

const PICTURE := "res://Assets/Sprites/Enemies/Bolas Spider/Bolas Spider"
const BALL := "res://Assets/Sprites/Enemies/Bolas Spider/Bolas Ball.png"
const SILK := Color("f4eedc")

@export var swing_size := 108.0    # how far out the ball swings
@export var throw_far := 440.0
@export var throw_speed := 780.0
@export var reel_speed := 270.0

var ball := "hand"          # "hand", "swing", "out", "stuck", or "back"
var ball_at := Vector2.ZERO
var ball_speed := Vector2.ZERO
var ball_way := Vector2.RIGHT
var ball_gone := 0.0
var swing_angle := 0.0
var swing_side := 1.0 if randf() < 0.5 else -1.0
var caught := false
var threw := 9.0            # seconds since it threw
var time := randf() * 10.0
var ball_node: Node2D
var ball_picture: Texture2D

func _init():
	super()
	acts = "bolas"
	max_health = 5
	creep_speed = 80.0
	shadow_size = 40.0
	girth = 8.0
	normal_color = Color("ceb0a4")
	eye_spots = [Vector2(10.5, -1.5), Vector2(10.5, 1.5), Vector2(9.5, -3.5), Vector2(9.5, 3.5)]
	eye_shine = Color("ffe0f0")

func _ready():
	super()
	wear(PICTURE)
	set_circle($CollisionShape2D, 24.0 * (1.5 if champion else 1.0))
	ball_picture = load(BALL)
	ball_at = global_position
	ball_node = Node2D.new()
	ball_node.z_index = 2
	ball_node.material = Juice.bright
	ball_node.draw.connect(paint_ball)
	add_child(ball_node)

# --- THINGS THE BRAIN CAN DO ---

func ball_ready() -> bool:
	return ball in ["hand", "swing"]

func throw_ball(way: Vector2):
	if not ball_ready():
		return
	ball = "out"
	ball_way = way.normalized() if way.length() > 0.1 else Vector2.RIGHT
	ball_gone = 0.0
	threw = 0.0
	ball_at = global_position + ball_way * 60.0
	Juice.play("swing", 0.6, 3.0)
	Juice.shake(0.2)

func caught_you():
	pass

func reel(delta: float):
	if not caught:
		return
	var gap: Vector2 = global_position - player.global_position
	if gap.length() > 62.0:
		player.move_and_collide(gap.normalized() * reel_speed * delta)

func let_go():
	if caught:
		Juice.burst(ball_at, Vector2.UP, 12, Color("ffd268"), 180.0, 0.8)
	caught = false
	if ball in ["stuck", "out"]:
		ball = "back"

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if push.length() >= 500.0 or charge >= 0.2:
		let_go()
	super(amount, push, charge)
	if dead:
		caught = false
		ball_node.visible = false

# --- EVERY FRAME ---

func get_hand() -> Vector2:
	# The tip of its front leg, wherever that is right now
	var all: Array = $Body/Legs.legs
	return all[4].foot if all.size() > 4 else global_position

func body_step(delta: float):
	time += delta
	threw += delta
	if state == State.REST and ball in ["swing", "out", "stuck"]:
		caught = false
		ball = "back"
	var hand := get_hand()
	match ball:
		"hand", "swing":
			if act == "swing" and state != State.REST:
				if ball == "hand":
					ball = "swing"
					swing_angle = (ball_at - global_position).angle()
				# Faster and faster
				swing_angle += swing_side * lerpf(4.5, 12.0, progress()) * delta
				var size := swing_size * lerpf(0.55, 1.0, minf(progress() * 3.0, 1.0))
				ball_at = ball_at.lerp(global_position + Vector2.RIGHT.rotated(swing_angle) * size, 1.0 - exp(-26.0 * delta))
				if player.height <= 0.0 and player.global_position.distance_to(ball_at) < 25.0:
					player.take_hit(1, (player.global_position - global_position).normalized() * 500.0)
			else:
				# Just hangs from its hand, and bounces along
				ball = "hand"
				var goal := hand + Vector2(0, 24)
				ball_speed += ((goal - ball_at) * 130.0 - ball_speed * 9.0) * delta
				ball_at += ball_speed * delta
		"out":
			ball_at += ball_way * throw_speed * delta
			ball_gone += throw_speed * delta
			var loose: bool = player.height <= 0.0 and player.dodge_left <= 0.0 and player.health > 0
			if loose and player.global_position.distance_to(ball_at) < 27.0:
				ball = "stuck"
				caught = true
				Juice.play("hit", 0.6)
				Juice.shake(0.35)
				Juice.burst(ball_at, ball_way, 14, Color("ffd268"), 60.0, 1.0)
				caught_you()
			elif ball_gone > throw_far or keep_inside(ball_at, 8.0) != ball_at:
				ball = "back"
		"stuck":
			ball_at = player.global_position
			player.glued_until = Time.get_ticks_msec() + 80
			if player.dodge_left > 0.0 or player.health <= 0:
				let_go()
		"back":
			ball_at = ball_at.move_toward(hand + Vector2(0, 20), 820.0 * delta)
			if ball_at.distance_to(hand) < 34.0:
				ball = "hand"
				ball_speed = Vector2.ZERO
	ball_node.queue_redraw()

func paint_ball():
	if dead:
		return
	var hand := get_hand() - global_position
	var spot := ball_at - global_position
	var tight := ball in ["swing", "out", "stuck"]
	var sag := Vector2(0, 5.0 if tight else 12.0)
	var line := PackedVector2Array([hand, hand.lerp(spot, 0.5) + sag, spot])
	ball_node.draw_polyline(line, Color(0.1, 0.06, 0.12, 0.7), 5.0)
	ball_node.draw_polyline(line, SILK, 2.0)
	if ball == "swing":
		# A streak behind it, so you can see how fast it's going
		var from := swing_angle - swing_side * lerpf(0.4, 1.5, progress())
		ball_node.draw_arc(Vector2.ZERO, spot.length(), minf(from, swing_angle), maxf(from, swing_angle), 14, Color(1.0, 0.85, 0.45, 0.35), 11.0)
	var fat := 1.0 + 0.08 * sin(time * 11.0)
	var size := Vector2(34.0 * fat, 34.0 / fat)
	ball_node.draw_texture_rect(ball_picture, Rect2(spot - size / 2.0, size), false)

func show_stun(age: float, left: float, _delta: float):
	# He's so round that he just rocks back and forth like an egg
	show_view("")
	var much := exp(-0.9 * age) * minf(left / 0.2, 1.0)
	var rock := sin(age * 8.0)
	acting.yaw = 0.75 * rock * much
	$Body.position += Vector2(15.0 * rock, -7.0 * absf(rock)) * much
	$Body.scale *= Vector2(1.0 - 0.1 * absf(rock) * much, 1.0 + 0.1 * absf(rock) * much)
	stars_left = 0.05

# --- THE SHOW ---

func get_show() -> Array:
	return [["walk", 1.6], ["swing", 2.0], ["throw", 0.9], ["reel", 1.2], ["walk", 1.0]]

func show_act(which: String, to_player: Vector2):
	if which == "throw":
		throw_ball(to_player)
	elif which == "walk":
		let_go()

func show_off(to_player: Vector2, delta: float):
	super(to_player, delta)
	if act == "reel":
		reel(delta)
