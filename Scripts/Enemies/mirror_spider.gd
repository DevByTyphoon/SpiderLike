extends "res://Scripts/Enemies/jumping_spider.gd"
# The patches on its back are mirrors. They're big when it feels safe, and tiny when it's scared.
#   Shiny = it's meant to reflect bristles. bristle.gd asks is_shiny() to find out
#   Dull  = for a moment after it attacks or gets hurt
# It scurries and freezes, then fires beams of light that bounce off the walls.
# The whole path lights up first, so you can see where every bounce goes.

const Beam := preload("res://Scripts/Attacks/beam.gd")
const PICTURE := "res://Assets/Sprites/Enemies/Mirror Spider/Mirror Spider"
const GLOW := Color("f49cff")

@export var aim_time := 1.0
@export var beam_wait := 2.6
@export var fan := 0.38           # how far apart the beams are
@export var dull_time := 2.2      # how long its mirrors stay small

var aim_left := 0.0
var fired := 9.0         # seconds since it last fired
var reload_left := randf_range(1.0, 2.2)
var dull_left := 0.0
var shine := 1.0         # 1 = big mirrors, 0 = tiny ones
var scurry_left := 0.0
var freeze_left := randf_range(0.0, 0.5)
var scurry_way := Vector2.ZERO
var paths := []

var shiny_picture: Texture2D
var dull_picture: Texture2D
var sparkles: Node2D
var sparkle_spot := Vector2.ZERO
var sparkle_left := 0.0
var glint_left := 0.0

func _init():
	acts = "mirror"
	max_health = 3
	creep_speed = 210.0
	packs = false
	normal_color = Color("c5c29c")
	eye_spots = [Vector2(9.5, -1.5), Vector2(9.5, 1.5), Vector2(11.5, -1.5), Vector2(11.5, 1.5)]
	eye_shine = Color("ffffff")

func _ready():
	super()
	wear(PICTURE)
	shiny_picture = sprite.get_node("Abdomen").texture
	dull_picture = shiny_picture
	if ResourceLoader.exists(PICTURE + " Abdomen Dull.png"):
		dull_picture = load(PICTURE + " Abdomen Dull.png")
	sparkles = Node2D.new()
	sparkles.material = Juice.bright
	sparkles.draw.connect(paint_sparkle)
	$Body/Look/Abdomen.add_child(sparkles)

# --- THE MIRRORS ---

func is_shiny() -> bool:
	return dull_left <= 0.0 and shine > 0.5 and not dead

func glint():
	# Call this when something bounces off
	glint_left = 0.14
	sprite.scale = rest_scale * Vector2(0.85, 1.2)
	Juice.play("enemy_hit", 2.0, -5.0)
	Juice.burst(global_position, player.global_position - global_position if player else Vector2.UP, 5, Color("e8f8ff"), 50.0, 0.6)

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if is_shiny():
		dull_left = dull_time
	super(amount, push, charge)

# --- EVERY FRAME ---

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	if rise(delta):
		return
	state_left -= delta
	reload_left -= delta
	dull_left -= delta
	fired += delta
	var to_player := player.global_position - global_position

	if state == State.REST:
		aim_left = 0.0
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif aim_left > 0.0:
		aim(to_player, delta)
	else:
		scurry(to_player, delta)

	move_and_slide()
	update_look(delta)
	update_mirrors(delta)
	queue_redraw()

func scurry(to_player: Vector2, delta: float):
	# Quick little dashes, with a dead stop in between
	face(to_player, delta)
	if scurry_left > 0.0:
		scurry_left -= delta
		velocity = velocity.move_toward(scurry_way * creep_speed, 3000.0 * delta)
		if scurry_left <= 0.0:
			freeze_left = randf_range(0.25, 0.6)
		return
	freeze_left -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 3000.0 * delta)
	if freeze_left > 0.0:
		return
	if reload_left <= 0.0 and to_player.length() < 620.0:
		aim_left = aim_time * (1.0 - 0.05 * Juice.heat)
		Juice.play("swing", 2.2, -9.0)
		return
	var push := 0.0
	if to_player.length() > 380.0:
		push = 1.0
	elif to_player.length() < 240.0:
		push = -1.0
	var toward := to_player.normalized()
	if randf() < 0.35:
		strafe = -strafe
	scurry_way = (toward * push + toward.orthogonal() * strafe * 0.8 + spread_out()).limit_length(1.0)
	scurry_left = randf_range(0.2, 0.42)

func aim(to_player: Vector2, delta: float):
	aim_left -= delta
	velocity = velocity.move_toward(Vector2.ZERO, 3000.0 * delta)
	# The paths stop following you a moment before it fires
	if aim_left > lock_time + 0.15 or paths.is_empty():
		face(to_player, delta * 0.8)
		plan_beams()
	if aim_left <= 0.0:
		fire_beams()

func plan_beams():
	paths.clear()
	var hard := clampi(int(Juice.settings.difficulty), 0, 2)
	var count: int = [1, 2, 3][hard]
	if champion:
		count += 2
	for i in count:
		var angle: float = $Body.rotation + (i - (count - 1) / 2.0) * fan
		var way := Vector2.RIGHT.rotated(angle)
		paths.append(Beam.plan(global_position + way * 26.0, way, [2, 3, 3][hard], Juice.get_room()))

func fire_beams():
	for path: PackedVector2Array in paths:
		var beam := Beam.new()
		beam.path = path
		get_tree().current_scene.add_child(beam)
	paths.clear()
	aim_left = 0.0
	fired = 0.0
	dull_left = dull_time
	reload_left = beam_wait * randf_range(0.85, 1.25) * (1.0 - 0.08 * Juice.heat)
	velocity = -Vector2.RIGHT.rotated($Body.rotation) * 200.0
	sprite.scale = rest_scale * Vector2(0.65, 1.35)
	Juice.play("swing", 1.4, -2.0)
	Juice.shake(0.2)

func is_committed() -> bool:
	return aim_left > 0.0 and aim_left <= lock_time

func is_deadly() -> bool:
	return false

# --- LOOKS ---

func update_mirrors(delta: float):
	shine = move_toward(shine, 0.0 if dull_left > 0.0 else 1.0, delta * 4.0)
	sprite.get_node("Abdomen").texture = shiny_picture if shine > 0.5 else dull_picture
	glint_left -= delta
	if glint_left > 0.0:
		set_tint(Color.WHITE, 0.8)
	elif aim_left > 0.0 and flash_left <= 0.0:
		# Gathers light until it's nearly white
		set_tint(Color("ffe0ff"), 0.6 * (1.0 - aim_left / aim_time))
	sparkle_left -= delta
	if sparkle_left < -0.25:
		sparkle_left = 0.22
		sparkle_spot = Vector2(randi_range(-12, -4), randi_range(-8, 7))
	sparkles.queue_redraw()

func paint_sparkle():
	# A little twinkle that hops around its back while the mirrors are out
	if sparkle_left <= 0.0 or shine <= 0.5 or dead:
		return
	var long := 1 if sparkle_left < 0.06 or sparkle_left > 0.16 else 2
	sparkles.draw_rect(Rect2(sparkle_spot - Vector2(long, 0), Vector2(long * 2 + 1, 1)), Color.WHITE)
	sparkles.draw_rect(Rect2(sparkle_spot - Vector2(0, long), Vector2(1, long * 2 + 1)), Color.WHITE)

func _draw():
	if aim_left <= 0.0 or dead or paths.is_empty():
		return
	var locked := aim_left <= lock_time + 0.15
	var ready_amount := clampf(1.0 - aim_left / aim_time, 0.0, 1.0)
	var color := Color(1, 1, 1, 0.85) if locked else Color(GLOW, 0.25 + 0.4 * ready_amount)
	for path: PackedVector2Array in paths:
		var line := PackedVector2Array()
		for spot in path:
			line.append(spot - global_position)
		draw_polyline(line, color, 4.0 if locked else 2.0)
		# A dot on every bounce
		for i in range(1, line.size() - 1):
			Juice.dot(self, line[i], 6.0, color)

# --- STUNTS ---

func stunts(_delta: float):
	if aim_left > 0.0 and aim_left < aim_time * 0.85:
		# Does a handstand, to point all its mirrors at the light
		var ready_amount := 1.0 - aim_left / aim_time
		show_view("dive", Vector2(0.45, 1.0))
		flare = 0.6
		$Body.scale *= 1.0 + 0.25 * ready_amount
		$Body.position.y -= 10.0 * ready_amount
	elif fired < 0.5 and state != State.REST:
		# Spins like a disco ball when it goes off
		var left := 1.0 - fired / 0.5
		acting.yaw = -TAU * 1.5 * left * left
		$Body.position.y -= 12.0 * sin(PI * left)

func show_stun(age: float, left: float, _delta: float):
	# Goes stiff and tips right over like a statue, then rocks until it's still
	var turn := 0.5
	if age < 0.3:
		turn = 0.5 * pow(age / 0.3, 3.0)
	elif left < 0.2:
		turn = 1.0 - 0.5 * left / 0.2
	else:
		var rock := 0.09 * exp(-4.0 * (age - 0.3)) * sin((age - 0.3) * 24.0)
		turn = 0.5 + rock
		if age < 0.33:
			Juice.burst(global_position, Vector2.UP, 3, Color("e8f8ff"), 180.0, 0.7)
	show_roll(turn)
	tuck = 0.0
	acting.yaw = 0.5 * minf(age / 0.3, 1.0) * minf(left / 0.2, 1.0)
