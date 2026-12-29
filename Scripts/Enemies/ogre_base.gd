extends "res://Scripts/Enemies/jumping_spider.gd"
# The ogre-faced spider's body: its shadow, its thread, throwing the net, and falling.
# Its brain is in ogre_spider.gd.
#
# What the brain can use:
#   act, act_left            what it's doing right now, and how many seconds are left
#   start("aim", 0.9)        switches to doing something new, for that many seconds
#   above                    true while it's up on the ceiling. Nothing can hit it there
#   throw_net()              drops the net. When it lands, net_landed() runs
#   under_net(someone)       true if they're under the net
#   come_down()              slides down its thread and hangs there
#   climb_up()               goes back up to the ceiling
#   fall()                   loses its grip and lands on its back
#   daze(2.0)                stuns it for that long
#   bite_near(70.0)          bites you if you're that close
#   velocity, face(way, delta)
# While act is "aim", its shadow turns into the net by itself.

const PICTURE := "res://Assets/Sprites/Enemies/Ogre Spider/Ogre Spider"
const Net := preload("res://Scripts/Attacks/net.gd")
const EYES := Color("ffa840")
const HANG := 0.2                  # how high it hangs. 1 is the ceiling, 0 is the ground
const CEILING := 170.0

@export var stalk_speed := 210.0
@export var net_size := 66.0

var act := "stalk"
var act_left := 3.0
var act_total := 3.0
var above := true
var lift := 1.0
var lift_goal := 1.0
var lift_speed := 3.0
var fallen := false                # on its back
var net_spot := Vector2.ZERO
var time := randf() * 10.0
var blink := 2.0
var shade := 0.0                   # how dark its shadow is. It fades in and out
var glow: Node2D
var tumble := 0.0

func _init():
	acts = "ogre"
	floppy = false
	max_health = 4
	packs = false
	shadow_size = 24.0
	normal_color = Color("8a7462")
	eye_spots = [Vector2(9.5, -4.5), Vector2(9.5, 4.5)]
	eye_shine = Color("ffd880")

func _ready():
	super()
	wear(PICTURE)
	add_view("hang", PICTURE + " Hanging.png", [Vector2(6.5, -4.5), Vector2(6.5, 4.5)])
	add_view("fallen", PICTURE + " Fallen.png")
	glow = Node2D.new()
	glow.material = Juice.bright
	glow.z_index = 1
	glow.draw.connect(paint_eyes)
	add_child(glow)
	rising = 0.0
	go_above()

# --- THE BRAIN ---

func think(_to_player: Vector2, _delta: float):
	pass   # ogre_spider.gd fills these in

func net_landed():
	pass

func hit_above(_push: Vector2):
	pass   # something hit the ground right under it

# --- THINGS THE BRAIN CAN DO ---

func start(new_act: String, seconds: float):
	act = new_act
	act_left = seconds
	act_total = maxf(seconds, 0.01)
	if new_act == "aim":
		Juice.play("swing", 0.4, -6.0)

func throw_net():
	net_spot = global_position
	var net := Net.new()
	net.position = global_position
	net.radius = net_size
	net.on_land = net_landed
	get_tree().current_scene.add_child(net)
	Juice.play("swing", 0.9)

func under_net(who) -> bool:
	if who == null or not is_instance_valid(who) or who == self:
		return false
	if "buried" in who and who.buried:
		return false
	return who.global_position.distance_to(net_spot) < net_size

func come_down():
	if not above:
		return
	leave_ceiling()
	# Lands next to you, not on top of you
	var gap: Vector2 = global_position - player.global_position
	if gap.length() < 52.0:
		if gap.length() < 1.0:
			gap = Vector2.UP
		global_position = player.global_position + gap.normalized() * 52.0
	lift_goal = HANG
	lift_speed = 2.6

func climb_up():
	fallen = false
	tumble = 0.0
	lift_goal = 1.0
	lift_speed = 1.7
	Juice.play("swing", 1.3, -8.0)

func fall():
	if fallen:
		return
	leave_ceiling()
	fallen = true
	lift = minf(lift, 0.7)
	lift_goal = 0.0
	lift_speed = 4.5
	Juice.shake(0.3)

func bite_near(far: float) -> bool:
	if player == null or player.height > 0.0:
		return false
	var gap: Vector2 = player.global_position - global_position
	if gap.length() > far:
		return false
	if player.take_hit(2 if champion else 1, gap.normalized() * 300.0):
		$Body/Fangs.open_wide(0.4)
		$Body/Fangs.blood = 1.0
		$Body/Fangs.snap_shut()
		return true
	return false

# --- HOW THOSE WORK ---

func go_above():
	tumble = 0.0
	shade = 0.0
	above = true
	buried = true
	fallen = false
	collision_layer = 0
	collision_mask = 1   # boulders don't get in its way up there
	lift = 1.0
	lift_goal = 1.0
	close_fangs()

func leave_ceiling():
	above = false
	buried = false
	collision_layer = 2
	collision_mask = 7

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	time += delta
	blink -= delta
	if blink < -0.12:
		blink = randf_range(1.5, 4.0)
	state_left -= delta
	if state == State.REST:
		# Stunned. The brain waits until it's over
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	else:
		act_left -= delta
		think(player.global_position - global_position, delta)

	if above:
		collision_mask = 1
	move_and_slide()

	var was_up := lift
	lift = move_toward(lift, lift_goal, lift_speed * delta)
	if fallen and was_up > 0.0 and lift <= 0.0:
		# Splat
		sprite.scale = rest_scale * Vector2(1.5, 1.4)
		Juice.land(global_position)
		Juice.burst(global_position, Vector2.UP, 12, Color.LIGHT_GRAY, 180.0, 0.8)
		Juice.play("hit", 0.6)
	if not above and lift_goal >= 1.0 and lift >= 1.0:
		go_above()

	update_look(delta)
	show_height()
	queue_redraw()
	glow.queue_redraw()

func show_height():
	var swing := 0.09 * sin(time * 2.6)
	shade = move_toward(shade, 1.0 if above else 0.0, get_physics_process_delta_time() * 3.0)
	if above:
		# All you get to see is its shadow
		show_view("hang")
		$Body.visible = true
		$Body.rotation = PI / 2.0 + swing
		$Body.scale = Vector2.ONE * body_size * 1.35
		$Body.modulate = Color(0.03, 0.015, 0.01, 0.5 * shade)
		$Body.z_index = 0
		return
	if fallen and lift <= 0.0:
		show_view("fallen")
	else:
		show_view("hang")
		if fallen:
			tumble += 14.0 * get_physics_process_delta_time()
	$Body.rotation = PI / 2.0 + tumble + (0.0 if fallen else swing)
	$Body.position.y -= lift * CEILING
	$Body.scale *= 1.0 + 0.5 * lift
	# It fades into the dark on its way up
	$Body.modulate = Color(1, 1, 1, 1.0 - smoothstep(0.45, 0.95, lift))
	$Body.visible = lift < 0.97
	$Body.z_index = 2 if lift > 0.05 else 0

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if above and amount < 100:
		hit_above(push)
		return
	super(amount, push * (1.0 if fallen else 0.35), charge)

func chip(amount: int, color: Color):
	if not above:
		super(amount, color)

func stun(seconds: float):
	if not above:
		super(seconds)

func daze(seconds: float):
	if not above:
		super(seconds)

func take_nibble(push: Vector2):
	if not above:
		super(push)

func is_committed() -> bool:
	return false

func is_deadly() -> bool:
	return false

# --- LOOKS ---

func _draw():
	if dead:
		return
	var up := clampf((lift - HANG) / (1.0 - HANG), 0.0, 1.0)
	if up > 0.02:
		paint_shadow(up)
	# The thread it hangs from
	if not fallen and lift < 0.97:
		var top: Vector2 = $Body.position + Vector2(0, -260)
		var fade: float = 0.7 * $Body.modulate.a
		draw_line($Body.position, $Body.position + Vector2(0, -130), Color(0.93, 0.9, 0.83, fade), 2.0)
		draw_line($Body.position + Vector2(0, -130), top, Color(0.93, 0.9, 0.83, fade * 0.4), 2.0)

func get_aiming() -> float:
	return clampf(1.0 - act_left / act_total, 0.0, 1.0) if act == "aim" and above else 0.0

func paint_shadow(up: float):
	# The blur around its shadow. Lots of faint circles, one inside the other
	var aiming := get_aiming()
	var wide := lerpf(92.0, net_size + 8.0, aiming)
	for i in 7:
		Juice.dot(self, Vector2.ZERO, wide * (1.0 - i * 0.12), Color(0, 0, 0, (0.05 + 0.03 * aiming) * up))
	if not above or act == "drop":
		return
	# The net in its hands. When it aims, the net stretches out and comes right at you
	var spot := Vector2(0, 90.0 * (1.0 - smoothstep(0.0, 0.7, aiming)))
	var size := lerpf(26.0, net_size, aiming) + 20.0 * sin(PI * aiming)
	if aiming <= 0.0:
		draw_set_transform(spot)
		Net.paint_net(self, size, Color(0.03, 0.015, 0.01, 0.5 * shade), 2.0)
		draw_set_transform(Vector2.ZERO)
		return
	var color := Color.WHITE if act_left < 0.2 else Color(0.93, 0.87, 0.75)
	draw_arc(Vector2.ZERO, net_size, 0.0, TAU, 32, Color(color, 0.2 + 0.6 * aiming), 3.0)
	draw_set_transform(spot)
	Net.paint_net(self, size, Color(color, 0.2 + 0.55 * aiming), 2.0)
	draw_set_transform(Vector2.ZERO)

func paint_eyes():
	# Two big eyes in the dark
	if dead or not above or blink <= 0.0:
		return
	var aiming := get_aiming()
	for side: float in [-1.0, 1.0]:
		var spot: Vector2 = $Body.position + Vector2(13.2, 9.1 * side).rotated($Body.rotation)
		glow.draw_set_transform(Vector2.ZERO)
		Juice.dot(glow, spot, 15.0 + 5.0 * aiming, Color(EYES, 0.14 * shade))
		Juice.dot(glow, spot, 9.0 + 2.0 * aiming, Color(EYES, (0.35 + 0.35 * aiming) * shade))
		Juice.dot(glow, spot, 4.5, Color(1.0, 0.92, 0.7, (0.65 + 0.35 * aiming) * shade))
