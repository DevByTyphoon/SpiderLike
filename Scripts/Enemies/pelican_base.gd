extends "res://Scripts/Enemies/brain_base.gd"
# The pelican spider's body: that neck, those jaws, and stabbing you from across the room.
# Its brain is in pelican_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only it can do:
#   stab()          shoots its neck out in a straight line. Aim with face() first
#   stabbing()      true until its neck is all the way back in
#   stab_far        how far it can reach
#   stab_close      closer than this, and it can't hit you
#   stab_hit()      runs by itself when it gets you
#   stab_out()      runs by itself when its neck is all the way out
#   neck_tip()      where the end of its jaws is right now
#   kick_away()     shoves you back if you're close. Tells you if it worked
#   kick_range      how close that is
#
# Acts with their own animation:
#   "aim"   pulls its neck back like a snake, opens its jaws, and shows a line
#   "rear"  lifts its front legs. A kick is coming
#   "kick"  both front legs shoot out

const ROOT := "res://Assets/Sprites/Enemies/Pelican Spider/Pelican Spider"
const OUT_TIME := 0.1
const HOLD_TIME := 0.2
const BACK_TIME := 0.5
const REST_NECK := 15.0            # how long its neck is when it's relaxed, in pixels of the picture

@export var stab_far := 265.0
@export var stab_close := 78.0
@export var kick_range := 100.0
@export var kick_power := 900.0

var stab_time := 9.0       # seconds since it started
var hit_done := false
var neck := REST_NECK
var neck_speed := 0.0
var bend := 0.0            # how much the neck curves
var look_side := 0.0       # which way its head is turned
var look_goal := 0.0
var look_wait := 1.0
var gape := 0.0            # how open its jaws are
var time := randf() * 10.0
var neck_node: Node2D
var neck_picture: Texture2D
var skull_picture: Texture2D
var jaw_picture: Texture2D

func _init():
	super()
	acts = "pelican"
	max_health = 3
	creep_speed = 100.0
	shadow_size = 28.0
	normal_color = Color("cc743c")
	eye_spots = []
	body_size *= 1.1
	eye_shine = Color("fff0a0")

func _ready():
	super()
	wear(ROOT)
	neck_picture = load(ROOT + " Neck.png")
	skull_picture = load(ROOT + " Skull.png")
	jaw_picture = load(ROOT + " Jaw.png")
	neck_node = Node2D.new()
	neck_node.use_parent_material = true
	neck_node.draw.connect(paint_neck)
	sprite.add_child(neck_node)

# --- THINGS THE BRAIN CAN DO ---

func stab():
	if stabbing():
		return
	stab_time = 0.0
	hit_done = false
	gape = 1.0
	Juice.play("swing", 1.2, 2.0)
	Juice.shake(0.15)

func stabbing() -> bool:
	return stab_time < OUT_TIME + HOLD_TIME + BACK_TIME

func stab_hit():
	pass

func stab_out():
	pass

func kick_away() -> bool:
	# It doesn't hurt. It just puts you right where the stab can reach
	var way := Vector2.RIGHT.rotated($Body.rotation)
	Juice.play("swing", 0.75, 2.0)
	Juice.streaks(global_position + way * 30.0, way, kick_range * 0.8, Color("ffd9a0"))
	var gap: Vector2 = player.global_position - global_position
	if gap.length() > kick_range or player.height > 0.0 or player.health <= 0:
		return false
	if player.counter_left > 0.0:
		player.take_hit(1, way * 100.0)   # you were ready for it
		return false
	if player.is_invincible():
		return false
	player.velocity = (gap.normalized() if gap.length() > 1.0 else way) * kick_power
	Juice.play("hit", 0.7)
	Juice.shake(0.45)
	Juice.freeze(0.05)
	Juice.burst(player.global_position, gap.normalized(), 14, Color("ffd9a0"), 40.0, 1.1)
	return true

func neck_tip() -> Vector2:
	return global_position + Vector2.RIGHT.rotated($Body.rotation) * (neck + 30.0) * rest_scale.x * body_size

# --- EVERY FRAME ---

func body_step(delta: float):
	time += delta
	stab_time += delta
	look_wait -= delta
	if look_wait <= 0.0:
		# Snaps its head around like a bird
		look_wait = randf_range(0.35, 1.1)
		look_goal = randf_range(-0.6, 0.6)
	if state == State.REST:
		stab_time = 9.0
	var goal := REST_NECK + 2.0 * absf(sin(time * 6.0)) * minf(velocity.length() / 80.0, 1.0)
	var bend_goal := 0.0
	var gape_goal := 0.06 + 0.05 * sin(time * 2.0)
	var stiff := 320.0
	var damp := 20.0
	if stabbing():
		velocity = velocity.move_toward(Vector2.ZERO, 3000.0 * delta)
		look_goal = 0.0
		var reach := stab_far / (rest_scale.x * body_size) - 30.0
		if stab_time < OUT_TIME + HOLD_TIME:
			neck = lerpf(neck, reach, 1.0 - exp(-38.0 * delta))
			neck_speed = 0.0
			gape_goal = 0.0 if stab_time > OUT_TIME else 1.0
			if stab_time > OUT_TIME and gape > 0.5:
				gape = 0.45
				Juice.play("bite", 1.3, -2.0)
				stab_out()
			check_stab()
		else:
			# Comes back slowly, all loose and wobbly
			var back := (stab_time - OUT_TIME - HOLD_TIME) / BACK_TIME
			neck = lerpf(reach, REST_NECK, smoothstep(0.0, 1.0, back))
			bend_goal = 9.0 * sin(back * PI * 3.0) * (1.0 - back)
			neck_speed = 0.0
		stiff = 0.0
	elif state == State.REST:
		goal = 25.0
		gape_goal = 0.8
		look_goal = 0.0
	elif act in ["aim", "rear"]:
		# Coils up like a snake
		var ready_amount := progress()
		goal = lerpf(REST_NECK, 7.0, ready_amount)
		bend_goal = 8.0 * ready_amount
		gape_goal = smoothstep(0.1, 0.7, ready_amount)
		look_goal = 0.0
	if stiff > 0.0:
		neck_speed += ((goal - neck) * stiff - neck_speed * damp) * delta
		neck += neck_speed * delta
	bend = lerpf(bend, bend_goal, 1.0 - exp(-14.0 * delta))
	gape = lerpf(gape, gape_goal, 1.0 - exp(-(30.0 if stabbing() else 9.0) * delta))
	look_side = lerpf(look_side, look_goal, 1.0 - exp(-22.0 * delta))
	neck_node.queue_redraw()

func check_stab():
	if hit_done or player.height > 0.0:
		return
	var way := Vector2.RIGHT.rotated($Body.rotation)
	var gap: Vector2 = player.global_position - global_position
	var along := gap.dot(way)
	var reach := (neck + 30.0) * rest_scale.x * body_size
	if along > stab_close and along < reach + 10.0 and absf(gap.cross(way)) < 21.0:
		if player.take_hit(2 if champion else 1, way * 750.0):
			hit_done = true
			Juice.burst(player.global_position, way, 12, Color("e8342a"), 40.0, 1.0)
			stab_hit()

func paint_neck():
	# A chain of little pieces along a curve, then the skull, then the two jaws
	var from := Vector2(8, 0)
	var limp := 0.0
	if state == State.REST:
		limp = 1.0
	var count := maxi(int(ceilf(maxf(neck, 4.0) / 4.5)), 2)
	var spots := []
	for i in count + 1:
		var part := i / float(count)
		var spot := from + Vector2(neck * part, bend * sin(PI * part * 1.6) + look_side * 5.0 * part * part)
		if limp > 0.0:
			# Flops around like a wet noodle
			spot.y += 12.0 * part * sin(time * 5.0 - part * 2.6)
		spots.append(spot)
	for i in count:
		var gap: Vector2 = spots[i + 1] - spots[i]
		neck_node.draw_set_transform(spots[i], gap.angle(), Vector2((gap.length() + 1.4) / 6.0, 1.0))
		neck_node.draw_texture(neck_picture, Vector2(0, -5))
	var last: Vector2 = spots[count]
	var turn: float = (last - spots[count - 1]).angle() + look_side * 0.7
	for side: float in [1.0, -1.0]:
		var hinge := last + Vector2(5, 0).rotated(turn)
		neck_node.draw_set_transform(hinge, turn + side * (0.62 * gape - 0.06), Vector2(1.0, side))
		neck_node.draw_texture(jaw_picture, Vector2(-1, -10))
	neck_node.draw_set_transform(last, turn)
	neck_node.draw_texture(skull_picture, Vector2(-3, -9))
	neck_node.draw_set_transform(Vector2.ZERO)

func show_stun(age: float, left: float, _delta: float):
	# Its neck goes completely limp. paint_neck() does the flopping
	show_view("")
	var much := minf(age / 0.2, 1.0) * minf(left / 0.2, 1.0)
	acting.yaw = 0.14 * sin(age * 5.0) * much
	$Body.scale *= Vector2(1.0 - 0.05 * much, 1.0 + 0.07 * much)

func _draw():
	if dead:
		return
	paint_stars()
	if act == "rear" and state != State.REST:
		# Get out of this circle
		draw_arc(Vector2.ZERO, kick_range, 0.0, TAU, 40, Color(1.0, 0.85, 0.6, 0.15 + 0.5 * progress()), 3.0)
	if act != "aim" or state == State.REST or stabbing():
		return
	var way := Vector2.RIGHT.rotated($Body.rotation)
	var ready_amount := progress()
	var locked := act_left < 0.22
	var color := Color(1, 1, 1, 0.85) if locked else Color(1.0, 0.4, 0.25, 0.15 + 0.5 * ready_amount)
	draw_line(way * stab_close, way * stab_far, color, 4.0 if locked else 2.0)
	var side := way.orthogonal() * 13.0
	draw_line(way * stab_far - side, way * stab_far + side, color, 3.0)
	draw_line(way * stab_close - side * 0.6, way * stab_close + side * 0.6, color, 3.0)

# --- THE SHOW ---

func get_show() -> Array:
	return [["walk", 1.5], ["aim", 0.9], ["stab", 1.0]]

func show_act(which: String, _to_player: Vector2):
	if which == "stab":
		stab()

func show_off(to_player: Vector2, delta: float):
	super(to_player, delta)
	if act == "aim" and act_left > 0.22:
		face(to_player, delta)
