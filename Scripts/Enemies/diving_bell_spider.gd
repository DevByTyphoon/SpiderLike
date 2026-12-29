extends "res://Scripts/Enemies/jumping_spider.gd"
# Lives inside a bubble of air. Nothing can hurt it until the bubble pops.
#   A few light hits wear the bubble down. One heavy hit pops it right away
#   Popping it throws bullets everywhere, except back at whoever popped it
#   Without a bubble it panics and runs, then stops to blow a new one. Get it before then
# Its only attack is blowing a cloud of slow bubbles at you.

const PICTURE := "res://Assets/Sprites/Enemies/Diving Bell Spider/Diving Bell Spider"
const BUBBLE := "res://Assets/Sprites/Enemies/Diving Bell Spider/Diving Bell Bubble.png"
const AIR := Color("b4ecff")
const WARN := Color("e070ff")

@export var full_bubble := 3       # light hits it takes to pop
@export var aim_time := 0.6
@export var blow_time := 0.8
@export var blow_wait := 2.4
@export var blow_wide := 0.6       # how far the bubbles spread to each side
@export var bare_time := 3.5       # how long it runs before it tries to blow a new one
@export var grow_time := 1.4

var bubble := 0          # light hits left. 0 means there isn't one
var shell: Sprite2D
var shell_size := 0.0
var shell_speed := 0.0
var shell_flash := 0.0
var time := randf() * 10.0

var aim_left := 0.0
var blow_left := 0.0
var drop_wait := 0.0
var reload_left := randf_range(0.8, 1.8)
var bare_left := 0.0
var tumble := 0.0        # how far around it has rolled inside the bubble
var lazy_wait := randf_range(1.0, 4.0)
var grow_left := 0.0
var circle_side := 1.0 if randf() < 0.5 else -1.0

func _init():
	acts = "bell"
	max_health = 2
	creep_speed = 95.0
	packs = false
	shadow_size = 30.0
	normal_color = Color("c47a48")
	eye_spots = [Vector2(8.5, -2.5), Vector2(8.5, 2.5), Vector2(6.5, -3.5), Vector2(6.5, 3.5)]
	eye_shine = Color("d8f8ff")

func _ready():
	super()
	wear(PICTURE)
	if champion:
		full_bubble += 2
	shell = Sprite2D.new()
	shell.texture = load(BUBBLE)
	shell.material = Juice.bright
	shell.visible = false
	add_child(shell)
	fill_bubble()

func fill_bubble():
	bubble = full_bubble
	girth = 14.0   # hits reach it from further away, since the bubble is wide

func lose_bubble():
	bubble = 0
	girth = 0.0
	grow_left = 0.0
	shell_size = 0.0
	shell_speed = 0.0
	shell.visible = false

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	time += delta
	if rise(delta):
		update_shell(delta)
		return
	state_left -= delta
	reload_left -= delta
	bare_left -= delta
	var to_player := player.global_position - global_position

	if state == State.REST:
		aim_left = 0.0
		blow_left = 0.0
		grow_left = 0.0
		# A bubble bounces away further than a spider does
		velocity = velocity.move_toward(Vector2.ZERO, (1200.0 if bubble > 0 else 2500.0) * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif grow_left > 0.0:
		grow(delta)
	elif bubble <= 0:
		run_away(to_player, delta)
	elif blow_left > 0.0:
		blow(delta)
	elif aim_left > 0.0:
		aim_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
		if aim_left > lock_time:
			face(to_player, delta)
		elif aim_left <= 0.0:
			blow_left = blow_time
			drop_wait = 0.0
	else:
		drift(to_player, delta)

	move_and_slide()
	update_look(delta)
	update_shell(delta)
	queue_redraw()

# --- WITH A BUBBLE ---

func drift(to_player: Vector2, delta: float):
	face(to_player, delta)
	var distance := to_player.length()
	var push := 0.0
	if distance > 330.0:
		push = 1.0
	elif distance < 210.0:
		push = -0.8
	var toward := to_player.normalized()
	var goal := toward * push + toward.orthogonal() * circle_side * 0.6 + spread_out()
	velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed, 700.0 * delta)
	if reload_left <= 0.0 and distance < 520.0:
		aim_left = aim_time * (1.0 - 0.06 * Juice.heat)

func blow(delta: float):
	# A messy cloud of slow bubbles, all at different speeds, so it fills the space between you
	blow_left -= delta
	drop_wait -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
	if drop_wait <= 0.0:
		drop_wait = [0.1, 0.07, 0.05][clampi(int(Juice.settings.difficulty), 0, 2)]
		var way := Vector2.RIGHT.rotated($Body.rotation + randf_range(-blow_wide, blow_wide))
		Juice.fire(global_position + way * 46.0, way * randf_range(90.0, 230.0), 2, 0.0, 5.0)
		Juice.play("swing", randf_range(1.7, 2.1), -12.0)
	if blow_left <= 0.0:
		reload_left = blow_wait * randf_range(0.8, 1.25) * (1.0 - 0.08 * Juice.heat)

func pop(push: Vector2):
	lose_bubble()
	get_tree().call_group("style", "on_move", "pop")
	bare_left = bare_time
	aim_left = 0.0
	blow_left = 0.0
	change_state(State.REST, 0.8)
	start_flop()
	tumble = 0.0
	velocity = push * 0.4
	flash_left = 0.1
	Juice.ring(global_position, 95.0, AIR)
	Juice.burst(global_position, Vector2.UP, 18, AIR, 180.0, 0.9)
	Juice.play("kill", 1.5, -4.0)
	Juice.shake(0.3)
	Juice.freeze(0.05)
	
	# It bursts away from whoever popped it, so getting in close is safe
	var count: int = [9, 13, 17][clampi(int(Juice.settings.difficulty), 0, 2)]
	if champion:
		count += 6
	var start := randf() * TAU
	for i in count:
		var way := Vector2.RIGHT.rotated(start + TAU * i / count)
		if push != Vector2.ZERO and way.dot(-push.normalized()) > 0.6:
			continue
		Juice.fire(global_position + way * 44.0, way * 150.0, 2, 0.0, 4.0)

# --- WITHOUT ONE ---

func run_away(to_player: Vector2, delta: float):
	var away := -to_player.normalized()
	var goal := away + away.orthogonal() * circle_side * 0.5 + spread_out()
	# Turns away from the walls, so it doesn't get stuck in a corner
	var room = Juice.get_room()
	if room != null and "half" in room:
		var edge: Vector2 = global_position / room.half
		if absf(edge.x) > 0.8:
			goal.x -= signf(edge.x) * 1.4
		if absf(edge.y) > 0.75:
			goal.y -= signf(edge.y) * 1.4
	goal = goal.limit_length(1.0)
	face(goal, delta)
	velocity = velocity.move_toward(goal * creep_speed * 1.7, 1500.0 * delta)
	if bare_left <= 0.0:
		grow_left = grow_time

func grow(delta: float):
	grow_left -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
	if grow_left <= 0.0:
		grow_left = 0.0
		fill_bubble()
		shell_speed = 4.0
		reload_left = maxf(reload_left, 0.8)
		Juice.ring(global_position, 60.0, AIR)
		Juice.play("swing", 0.7)

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	if bubble <= 0 or amount >= 100:
		# Hitting it while it's blowing a new bubble ruins it
		lose_bubble()
		bare_left = maxf(bare_left, 1.6)
		super(amount, push, charge)
		return

	var heavy_hit: bool = push.length() >= 500.0 or charge >= 0.2
	bubble = 0 if heavy_hit else maxi(bubble - int(amount), 0)
	if bubble <= 0:
		pop(push)
		return
	change_state(State.REST, 0.3)
	velocity = push
	shell_flash = 0.08
	shell_speed = -5.0
	Juice.burst(global_position - push.normalized() * 40.0, -push.normalized(), 6, AIR, 45.0, 0.6)
	Juice.play("enemy_hit", 1.7, -4.0)
	Juice.freeze(0.03)

func chip(amount: int, color: Color):
	if bubble > 0:
		take_damage(amount)
	else:
		super(amount, color)

func stun(seconds: float):
	if bubble > 0:
		take_damage(1, Vector2.ZERO, 0.5)
	else:
		super(seconds)

func take_nibble(push: Vector2):
	if bubble > 0:
		take_damage(1, push)
	else:
		super(push)

func is_committed() -> bool:
	return false

func is_deadly() -> bool:
	return false

# --- LOOKS ---

func update_shell(delta: float):
	# The bubble is on a spring, so it wobbles when it's hit. It shrinks as it wears out
	var goal := 0.0
	if bubble > 0:
		goal = lerpf(0.72, 1.0, float(bubble) / full_bubble)
		if aim_left > 0.0:
			goal += 0.16 * (1.0 - aim_left / aim_time)
	elif grow_left > 0.0:
		goal = 0.85 * (1.0 - grow_left / grow_time)
	shell_speed += ((goal - shell_size) * 260.0 - shell_speed * 13.0) * delta
	shell_size = maxf(shell_size + shell_speed * delta, 0.0)
	shell_flash -= delta
	shell.visible = shell_size > 0.05 and (bubble > 0 or grow_left > 0.0)
	var out := clampf(1.0 - rising / RISE_TIME, 0.0, 1.0)
	var wobble := 0.035 * sin(time * 4.0) + clampf(shell_speed * 0.03, -0.15, 0.15)
	shell.scale = Vector2(1.0 + wobble, 1.0 - wobble) * 2.0 * shell_size * body_size * out
	shell.position = $Body.position
	shell.modulate = Color(3, 3, 3) if shell_flash > 0.0 else Color.WHITE

func _draw():
	if aim_left <= 0.0 or dead:
		return
	# Shows where the cloud is going to go
	var ready_amount := 1.0 - aim_left / aim_time
	var color := Color.WHITE if aim_left <= lock_time else WARN
	for side: float in [-1.0, 1.0]:
		var way := Vector2.RIGHT.rotated($Body.rotation + blow_wide * side)
		var spot := 54.0
		while spot < 230.0 * ready_amount:
			Juice.dot(self, way * spot, 3.0, color)
			spot += 18.0
	draw_arc(Vector2.ZERO, 54.0 + 176.0 * ready_amount, $Body.rotation - blow_wide, $Body.rotation + blow_wide, 14, Color(color, 0.7), 3.0)

# --- STUNTS ---

func stunts(delta: float):
	if bubble <= 0:
		if grow_left > 0.0:
			# They blow it with their back end. Really
			show_view("dive", Vector2(0.45, 1.0))
		return
	if aim_left > 0.0 or blow_left > 0.0:
		# acting_hollow.gd does the big breath, and the blowing
		tumble = 0.0
		return
	# Hit the bubble, and it goes around and around in there like a sock in a dryer
	lazy_wait -= delta
	if state == State.REST:
		tumble += delta * 3.4
	elif tumble > 0.0:
		var stop := ceilf(tumble)
		tumble = move_toward(tumble, stop, delta * 1.6)
		if tumble >= stop:
			tumble = 0.0
	elif lazy_wait <= 0.0:
		lazy_wait = randf_range(2.5, 5.0)
		tumble = 0.001
	if tumble > 0.0:
		show_flip(tumble)

func show_stun(age: float, left: float, _delta: float):
	# Curls up in a ball and shivers. That water is freezing
	show_view("")
	var much := minf(age / 0.2, 1.0) * minf(left / 0.2, 1.0)
	$Body.scale *= 1.0 - 0.14 * much
	if fmod(age, 0.3) < 0.02:
		Juice.burst(global_position, Vector2.UP, 2, AIR, 40.0, 0.4)
