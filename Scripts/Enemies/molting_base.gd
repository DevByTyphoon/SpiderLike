extends "res://Scripts/Enemies/brain_base.gd"
# The molting spider's body: his three sizes, crawling out of his own back, and hiding in his old shells.
# His brain is in molting_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only he can do:
#   stage                 1 = big and armored, 2 = faster, 3 = tiny and frantic
#   is_soft()             true right after he molts. He takes double damage
#   molt()                climbs out of his shell, and goes to the next stage
#   shell_broke()         runs by itself when his shell is out of health. It should molt()
#   find_shell()          the closest empty shell, or null if there isn't one
#   hide_in(some_shell)   climbs inside it. Nothing can hit him in there
#   inside                true while he's in one
#   burst_out()           jumps out of it, and bites you if you're close
#
# Acts with their own animation:
#   "wind"     drops his head and rattles all his plates
#   "charge"   puts his head down and rams

const Shell := preload("res://Scripts/Attacks/shell.gd")
const ROOT := "res://Assets/Sprites/Enemies/Molting Spider/Molting Spider "
const SIZES := [1.35, 1.12, 0.95]
const SPEEDS := [95.0, 155.0, 235.0]
const COLORS := [Color("cf8a50"), Color("ee7a3c"), Color("e8303a")]
const EYES := [
	[Vector2(6.5, -1.5), Vector2(6.5, 1.5), Vector2(5.5, -3.5), Vector2(5.5, 3.5)],
	[Vector2(4.5, -1.5), Vector2(4.5, 1.5), Vector2(3.5, -3.5), Vector2(3.5, 3.5)],
	[Vector2(4.5, -1.5), Vector2(4.5, 1.5), Vector2(4.5, -3.5), Vector2(4.5, 3.5)],
]
const MOLT_TIME := 0.95
const SOFT_TIME := 2.0

var stage := 1
var soft_left := 0.0
var molting := 0.0         # counts down while he climbs out
var inside := false
var shell = null
var popped := 9.0          # seconds since he burst out of a shell
var base_size := 1.0
var quick := 1.0
var stage_health := 1
var pictures := {}         # keeps them all loaded
var stomp := 0.0

func _init():
	super()
	acts = "molting"
	max_health = 1
	creep_speed = 100.0
	shadow_size = 34.0
	normal_color = COLORS[0]
	eye_spots = EYES[0]
	eye_shine = Color("ffd070")

func _ready():
	super()
	quick = creep_speed / 100.0
	base_size = 1.25 if champion else 1.0
	stage_health = max_health
	for kind: String in ["1", "2", "3", "Soft"]:
		pictures[kind] = [load(ROOT + kind + " Abdomen.png"), load(ROOT + kind + " Head.png"), load(ROOT + kind + " Legs.png")]
	set_stage(1)
	dress("1")

func dress(kind: String):
	var set_of: Array = pictures[kind]
	sprite.get_node("Abdomen").texture = set_of[0]
	sprite.get_node("Head").texture = set_of[1]
	$Body/Legs.sheet = set_of[2]

func set_stage(new_stage: int):
	stage = new_stage
	health = maxi(stage_health + 2 - stage, 1)
	max_health = health
	creep_speed = SPEEDS[stage - 1] * quick
	body_size = SIZES[stage - 1] * base_size
	shadow_size = 25.0 * body_size
	normal_color = COLORS[stage - 1]
	eye_spots = EYES[stage - 1]
	flair.eyes = eye_spots
	set_circle($CollisionShape2D, 17.0 * body_size)

# --- THINGS THE BRAIN CAN DO ---

func is_soft() -> bool:
	return soft_left > 0.0

func shell_broke():
	molt()

func molt():
	if stage >= 3 or molting > 0.0:
		return
	var old := Shell.new()
	old.maker = self
	old.size = body_size
	old.angle = $Body.rotation
	old.position = global_position
	var holder = Juice.get_holder()
	if holder == null:
		holder = get_tree().current_scene
	holder.add_child.call_deferred(old)
	change_state(State.CREEP, 0.0)   # even a stun can't stop this
	flopping = false
	molting = MOLT_TIME
	soft_left = MOLT_TIME + SOFT_TIME
	set_stage(stage + 1)
	dress("Soft")
	close_fangs()
	Juice.ring(global_position, 90.0, Color("ffe4c0"))
	Juice.play("kill", 1.3, -5.0)
	Juice.shake(0.35)
	Juice.freeze(0.08)

func find_shell():
	var best = null
	var far := 99999.0
	for one in get_tree().get_nodes_in_group("shells"):
		if one.guest != null or one.opening > 0.0:
			continue
		var gap: float = one.global_position.distance_to(global_position)
		if gap < far:
			far = gap
			best = one
	return best

func hide_in(some_shell) -> bool:
	if inside or molting > 0.0 or some_shell == null or not is_instance_valid(some_shell) or some_shell.guest != null:
		return false
	inside = true
	buried = true
	shell = some_shell
	shell.guest = self
	shell.wobble = 0.7
	global_position = shell.global_position
	$Body.rotation = shell.angle
	velocity = Vector2.ZERO
	collision_layer = 0
	$Body.visible = false
	Juice.play("swing", 0.6, -6.0)
	return true

func burst_out():
	if not inside:
		return
	var old = shell
	come_out()
	if is_instance_valid(old):
		old.crumble()
	popped = 0.0
	Juice.ring(global_position, 90.0, normal_color)
	Juice.play("kill", 1.1, -2.0)
	Juice.shake(0.45)
	if bite_near(80.0):
		get_tree().call_group("run", "show_banner", "", "This one's reserved", 1.1)

func knocked_out(push: Vector2):
	# shell.gd calls this when you smash the shell he's in
	come_out()
	velocity = push.limit_length(500.0) * 0.6
	get_tree().call_group("style", "on_move", "molts")
	Juice.freeze(0.08)
	Juice.shake(0.5)
	daze(2.4)

func come_out():
	inside = false
	buried = false
	shell = null
	collision_layer = 2
	collision_mask = 7
	$Body.visible = true

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead or inside:
		return
	if is_soft():
		amount *= 2
	elif stage == 1 and amount < 100:
		# His armor takes most of it
		amount = maxi(roundi(amount * 0.5), 1)
		Juice.play("hit", 0.7, -5.0)
	if stage < 3 and amount < 100 and health - amount <= 0:
		health = 1
		flash_left = 0.1
		velocity = push * 0.4
		Juice.burst(global_position, -push.normalized(), 14, normal_color, 60.0, 1.1)
		shell_broke()
		return
	super(amount, push, charge)

func chip(amount: int, color: Color):
	if inside:
		return
	if health <= amount and stage < 3:
		shell_broke()
		return
	super(amount, color)

func daze(seconds: float):
	if not inside:
		super(seconds)

func stun(seconds: float):
	if not inside:
		super(seconds)

func take_nibble(push: Vector2):
	if inside:
		return
	if health <= 1 and stage < 3:
		shell_broke()
		return
	super(push)

# --- EVERY FRAME ---

func is_busy() -> bool:
	return molting > 0.0

func body_step(delta: float):
	popped += delta
	if inside:
		if not is_instance_valid(shell):
			come_out()
		no_slide = true
		velocity = Vector2.ZERO
		return
	if molting > 0.0:
		molting -= delta
		# Pulls himself out of his own back, a little at a time
		var part := 1.0 - molting / MOLT_TIME
		velocity = Vector2.RIGHT.rotated($Body.rotation) * 95.0 * smoothstep(0.35, 0.8, part)
	if soft_left > 0.0:
		soft_left -= delta
		if soft_left <= 0.0:
			# His new shell sets, with a snap
			dress(str(stage))
			sprite.scale = rest_scale * Vector2(1.35, 0.75)
			Juice.ring(global_position, 60.0, normal_color)
			Juice.play("hit", 0.9)

func after_look(delta: float):
	if inside:
		return
	if molting > 0.0:
		var part := 1.0 - molting / MOLT_TIME
		var out := smoothstep(0.2, 0.85, part)
		$Body.scale *= 0.5 + 0.5 * out
		$Body.position.y -= 15.0 * sin(PI * out)
		$Body.modulate.a = smoothstep(0.18, 0.4, part)
		$Body.z_index = 2
		return
	$Body.modulate.a = 1.0
	if popped < 0.4:
		# Explodes out, legs first
		$Body.position.y -= 34.0 * sin(PI * popped / 0.4)
		$Body.scale *= 1.0 + 0.35 * sin(PI * popped / 0.4)
		$Body.z_index = 2
	if is_soft() and flash_left <= 0.0:
		# He's glistening, and he looks sore
		set_tint(Color("ff9ab0"), 0.12 + 0.1 * sin(soft_left * 9.0))
	if act == "charge" and state != State.REST and velocity.length() > 200.0:
		ghost_wait -= delta
		if ghost_wait <= 0.0:
			ghost_wait = 0.05
			Juice.ghost(sprite)
	# You can feel the big one walking
	if stage == 1 and velocity.length() > 40.0:
		stomp += delta * velocity.length()
		if stomp > 46.0:
			stomp = 0.0
			Juice.shake(0.05)
			Juice.play("slam", 1.5, -20.0)

func show_stun(age: float, left: float, _delta: float):
	# Pulls everything into his shell and spins, like a bowl somebody dropped
	show_view("")
	var total := age + left
	var slow := 1.0 - age / total
	acting.yaw = -22.0 * slow * slow
	var tip := 0.16 * slow * sin(age * 21.0)
	$Body.scale *= Vector2(1.0 + tip, 1.0 - tip)
	$Body.position += Vector2(5.0 * sin(age * 14.0), 3.0 * cos(age * 14.0)) * slow

# --- THE SHOW ---

func get_show() -> Array:
	return [["walk", 1.5], ["wind", 0.8], ["charge", 0.5], ["molt", 0.1], ["walk", 2.4], ["home", 1.6], ["hide", 2.2], ["pop", 0.8]]

func show_act(which: String, to_player: Vector2):
	match which:
		"charge":
			velocity = to_player.normalized() * 520.0
		"molt":
			molt()
		"hide":
			hide_in(find_shell())
		"pop":
			burst_out()

func show_off(to_player: Vector2, delta: float):
	super(to_player, delta)
	var goal = find_shell() if act == "home" else null
	if goal != null:
		var way: Vector2 = goal.global_position - global_position
		face(way, delta)
		if way.length() > 12.0:
			walk(way, 260.0, delta)
