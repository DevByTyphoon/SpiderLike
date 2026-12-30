extends "res://Scripts/Enemies/brain_base.gd"
# The slingshot spider's body: stretching its web, flying, and bouncing off everything.
# Its brain is in slingshot_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only it can do:
#   set_sling(way)    puts up its web, pointing that way
#   aim_sling(way)    turns the web while it's loaded
#   launch()          lets go!
#   flying            true while it's in the air
#   bounces           how many walls it has hit on this flight
#   bounced()         runs by itself every time it hits a wall
#   landed()          runs by itself when it stops
#   has_sling         true while its web is up. Hit it then, and it fires off backward
#
# Acts with their own animation:
#   "pull"   leans back and stretches the web. The line shows where it'll go

const PICTURE := "res://Assets/Sprites/Enemies/Slingshot Spider/Slingshot Spider"
const Beam := preload("res://Scripts/Attacks/beam.gd")
const SILK := Color("dcd4ea")
const GOLD := Color("ffd24a")

@export var fly_speed := 880.0
@export var most_bounces := 3

var has_sling := false
var sling_way := Vector2.RIGHT
var pulled := 0.0          # how far back it is, from 0 to 1
var twang := 0.0           # the empty web wobbling, after it lets go
var twang_at := Vector2.ZERO
var twang_way := Vector2.RIGHT
var flying := false
var fly_way := Vector2.RIGHT
var fly_left := 0.0
var bounces := 0
var squash := 0.0
var squash_way := Vector2.RIGHT
var time := 0.0

func _init():
	super()
	acts = "sling"
	max_health = 3
	creep_speed = 140.0
	shadow_size = 22.0
	normal_color = Color("2a9080")
	eye_spots = [Vector2(6.5, -1.5), Vector2(6.5, 1.5), Vector2(5.5, -3.5), Vector2(5.5, 3.5)]
	eye_shine = Color("fff4b0")

func _ready():
	super()
	wear(PICTURE)

# --- THINGS THE BRAIN CAN DO ---

func set_sling(way: Vector2):
	has_sling = true
	sling_way = way.normalized() if way.length() > 0.1 else Vector2.RIGHT
	$Body.rotation = sling_way.angle()
	Juice.play("swing", 1.9, -8.0)

func aim_sling(way: Vector2, delta := 0.016):
	if has_sling and way.length() > 0.1:
		sling_way = Vector2.RIGHT.rotated(lerp_angle(sling_way.angle(), way.angle(), 1.0 - exp(-7.0 * delta)))
		$Body.rotation = sling_way.angle()

func launch():
	if not has_sling:
		return
	twang = 1.0
	twang_at = global_position
	twang_way = sling_way
	has_sling = false
	flying = true
	fly_way = sling_way
	fly_left = 2.2
	bounces = 0
	pulled = 0.0
	Juice.play("swing", 0.8, 3.0)
	Juice.shake(0.35)
	Juice.burst(global_position, -fly_way, 14, SILK, 30.0, 1.0)

func bounced():
	pass

func landed():
	pass

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	var loaded := has_sling and pulled > 0.25
	has_sling = false
	flying = false
	super(amount, push, charge)
	if loaded and not dead:
		# You cut its line, so it goes flying the wrong way
		twang = 1.0
		twang_at = global_position
		twang_way = sling_way
		velocity = -sling_way * 950.0
		daze(1.7)

# --- EVERY FRAME ---

func is_busy() -> bool:
	return flying

func body_step(delta: float):
	time += delta
	twang = move_toward(twang, 0.0, delta * 2.0)
	squash = move_toward(squash, 0.0, delta * 6.0)
	pulled = move_toward(pulled, progress() if act == "pull" and has_sling else 0.0, delta * 5.0)
	if state == State.REST:
		has_sling = false
		flying = false
	if not flying:
		return
	no_slide = true
	fly_left -= delta
	collision_mask = 1 | 4
	velocity = fly_way * fly_speed
	var hit := move_and_collide(velocity * delta)
	if hit != null:
		var normal := hit.get_normal()
		bounces += 1
		squash = 1.0
		squash_way = normal
		fly_way = fly_way.bounce(normal).normalized()
		Juice.play("slam", 1.7, -6.0)
		Juice.shake(0.22)
		Juice.burst(global_position, normal, 10, GOLD, 60.0, 0.9)
		if bounces > most_bounces:
			stop_flying()
			return
		bounced()
	ghost_wait -= delta
	if ghost_wait <= 0.0:
		ghost_wait = 0.025
		Juice.ghost(sprite)
	if player.height <= 0.0 and player.global_position.distance_to(global_position) < 36.0:
		player.take_hit(2 if champion else 1, fly_way * 650.0)
	if fly_left <= 0.0:
		stop_flying()

func stop_flying():
	flying = false
	velocity = fly_way * 160.0
	collision_mask = 7
	Juice.land(global_position)
	landed()

func after_look(_delta: float):
	if flying:
		$Body.rotation = fly_way.angle()
		$Body.scale *= Vector2(1.45, 0.7)
		$Body.z_index = 2
	if squash > 0.0:
		# Goes flat as a pancake against the wall
		$Body.scale *= Vector2(1.0 - 0.45 * squash, 1.0 + 0.5 * squash)
	if pulled > 0.0:
		var tight := pulled * pulled
		$Body.position -= sling_way * 38.0 * smoothstep(0.0, 1.0, pulled)
		$Body.position += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.6 * tight
		$Body.scale *= Vector2(1.0 + 0.16 * tight, 1.0 - 0.1 * tight)

func show_stun(age: float, left: float, _delta: float):
	# Boing, boing, boing. Like a spring that can't stop
	show_view("")
	var spring := exp(-1.1 * age) * minf(left / 0.2, 1.0)
	var beat := sin(age * 17.0)
	$Body.position.y -= 34.0 * absf(beat) * spring
	$Body.scale *= Vector2(1.0 - 0.3 * absf(beat) * spring, 1.0 + 0.34 * absf(beat) * spring)
	acting.yaw = age * 6.0 * spring

func _draw():
	if dead:
		return
	paint_stars()
	if has_sling:
		paint_web(global_position, sling_way, $Body.position, 0.9)
		if act == "pull":
			# Where it's going to go, bounces and all
			var path := Beam.plan(global_position, sling_way, mini(most_bounces, 2), Juice.get_room())
			var line := PackedVector2Array()
			for spot in path:
				line.append(spot - global_position)
			var locked := act_left < 0.22
			draw_polyline(line, Color(1, 1, 1, 0.8) if locked else Color(GOLD, 0.12 + 0.35 * pulled), 4.0 if locked else 2.0)
	elif twang > 0.0:
		paint_web(twang_at, twang_way, twang_at - global_position + twang_way * 46.0 * sin(twang * 40.0) * twang, twang)

func paint_web(from: Vector2, way: Vector2, hub: Vector2, fade: float):
	# A fan of silk, stretched from a wide end down to a single point
	var here := from - global_position
	var far := here + way * 104.0
	var side := way.orthogonal()
	var color := Color(SILK, fade)
	var ends := []
	for i in 7:
		ends.append(far + side * lerpf(-66.0, 66.0, i / 6.0) - way * 12.0 * absf(i - 3.0) / 3.0)
		draw_line(hub, ends[i], color, 2.0)
	for part: float in [0.45, 0.7, 1.0]:
		var line := PackedVector2Array()
		for spot: Vector2 in ends:
			line.append(hub.lerp(spot, part))
		draw_polyline(line, color, 2.0)

# --- THE SHOW ---

func get_show() -> Array:
	return [["walk", 1.5], ["pull", 1.3], ["fly", 0.2], ["walk", 1.0]]

func show_act(which: String, to_player: Vector2):
	if which == "pull":
		set_sling(to_player)
	elif which == "fly":
		launch()
