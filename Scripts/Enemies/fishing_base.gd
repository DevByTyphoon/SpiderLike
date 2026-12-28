extends "res://Scripts/Enemies/jumping_spider.gd"
# The fishing spider's body: its shadow under the ice, the cracks, the holes, and getting hurt.
# Its brain is in fishing_spider.gd, and that's the fun part.
#
# What the brain can use:
#   act, act_left            what it's doing right now, and how many seconds are left
#   start("crack", 0.8)      switches to doing something new, for that many seconds
#   break_out()              smashes up through the ice. Hurts you if you're on top of it
#   break_out(false)         the same, but it doesn't hurt you
#   daze(1.5)                stuns it for that long
#   dive()                   goes back under
#   bite_near(40.0)          bites you if you're that close. Tells you if it worked
#   face(way, delta)         turns to look at something
#   velocity                 how fast it's moving, and which way
#   under                    true while it's below the ice
# While act is "crack", cracks show up on the ice by themselves, and grow until time runs out.

const PICTURE := "res://Assets/Sprites/Enemies/Fishing Spider/Fishing Spider"
const IceHole := preload("res://Scripts/Attacks/ice_hole.gd")
const DEEP := Color(0.03, 0.11, 0.19, 0.5)   # what color it is under the ice
const FROST := Color("dcf6fc")

@export var swim_speed := 230.0
@export var break_size := 70.0     # how close you have to be to get hurt when it breaks out

var act := "swim"
var act_left := 3.0
var act_total := 3.0
var under := true
var broke := 9.0                   # seconds since it last broke through
var cracks := []

func _init():
	acts = "fishing"
	max_health = 4
	packs = false
	shadow_size = 32.0
	normal_color = Color("a6845c")
	eye_spots = [Vector2(8.5, -1.5), Vector2(8.5, 1.5), Vector2(9.5, -3.5), Vector2(9.5, 3.5)]
	eye_shine = Color("d8f8ff")

func _ready():
	super()
	wear(PICTURE)
	rising = 0.0
	go_under()

# --- THE BRAIN ---

func think(_to_player: Vector2, _delta: float):
	pass   # fishing_spider.gd fills this in

# --- THINGS THE BRAIN CAN DO ---

func start(new_act: String, seconds: float):
	act = new_act
	act_left = seconds
	act_total = maxf(seconds, 0.01)
	if new_act == "crack":
		make_cracks()
		Juice.play("hit", 0.5, -6.0)

func break_out(bites := true):
	if not under:
		return
	under = false
	buried = false
	broke = 0.0
	collision_layer = 2
	collision_mask = 7
	$Body.modulate = Color.WHITE
	$Body.z_index = 0
	sprite.scale = rest_scale * Vector2(1.5, 1.5)
	splash(1.0)
	Juice.ring(global_position, break_size + 20.0, FROST)
	Juice.play("kill", 0.7)
	Juice.shake(0.5)
	if bites and bite_near(break_size):
		player.velocity = (player.global_position - global_position).normalized() * 700.0

func dive():
	if under:
		return
	splash(0.7)
	go_under()
	Juice.play("swing", 0.5)

func bite_near(far: float) -> bool:
	if player == null or player.height > 0.0:
		return false
	var gap: Vector2 = player.global_position - global_position
	if gap.length() > far:
		return false
	return player.take_hit(2 if champion else 1, gap.normalized() * 600.0)

# --- HOW THOSE WORK ---

func go_under():
	under = true
	buried = true
	collision_layer = 0
	collision_mask = 1 | 4
	$Body.modulate = DEEP
	close_fangs()

func splash(big: float):
	Juice.burst(global_position, Vector2.UP, int(22 * big), FROST, 180.0, 1.1 * big)
	Juice.burst(global_position, Vector2.UP, int(12 * big), Color("5b98b9"), 180.0, 0.7 * big)
	var hole := IceHole.new()
	hole.position = global_position
	var holder = Juice.get_holder()
	if holder == null:
		holder = get_tree().current_scene
	holder.add_child(hole)

func make_cracks():
	# Jagged lines going out from the middle, each a list of points from 0 to 1
	cracks.clear()
	for i in 7:
		var angle := TAU * i / 7.0 + randf_range(-0.3, 0.3)
		var line := [Vector2.ZERO]
		for step in range(1, 6):
			angle += randf_range(-0.35, 0.35)
			line.append((line[step - 1] as Vector2) + Vector2.RIGHT.rotated(angle) * 0.2)
		cracks.append(line)

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	state_left -= delta
	broke += delta
	if state == State.REST:
		# Stunned. The brain waits until it's over
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	else:
		act_left -= delta
		think(player.global_position - global_position, delta)

	if under:
		collision_mask = 1 | 4
	move_and_slide()
	update_look(delta)
	if under:
		$Body.scale *= 1.15
		$Body.z_index = 0
	queue_redraw()

# --- GETTING HIT ---

func hit_under(_push: Vector2):
	pass   # something hit the ice right above it

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if under and amount < 100:
		hit_under(push)
		return
	super(amount, push, charge)

func chip(amount: int, color: Color):
	if not under:
		super(amount, color)

func stun(seconds: float):
	if not under:
		super(seconds)

func daze(seconds: float):
	if not under:
		super(seconds)

func take_nibble(push: Vector2):
	if not under:
		super(push)

func is_committed() -> bool:
	return false

func is_deadly() -> bool:
	return false

# --- LOOKS ---

func _draw():
	if dead or not under or act != "crack":
		return
	var ready_amount := clampf(1.0 - act_left / act_total, 0.0, 1.0)
	var color := Color.WHITE if act_left < 0.2 else FROST
	draw_arc(Vector2.ZERO, break_size, 0.0, TAU, 32, Color(color, 0.35 + 0.5 * ready_amount), 3.0)
	var jump := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.0 * ready_amount
	for line: Array in cracks:
		var shown := PackedVector2Array()
		for spot: Vector2 in line:
			if spot.length() <= ready_amount + 0.02:
				shown.append((spot * break_size + jump).round())
		if shown.size() > 1:
			draw_polyline(shown, Color("16293f"), 6.0)
			draw_polyline(shown, color, 3.0)
