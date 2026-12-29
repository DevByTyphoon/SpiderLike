extends "res://Scripts/Enemies/jumping_spider.gd"
# Golden wheel spider. Curls up and cartwheels at you, bouncing off the walls
# and spraying sand. In real life they do this to escape wasps.
#
# Hit it hard while it's rolling, and it becomes YOUR bowling ball.

const FOLDER := "res://Assets/Sprites/Enemies/Wheel Spider/"
const GOLD := Color("e8e4b8")

@export var roll_speed := 460.0
@export var roll_time := 3.0
@export var curl_time := 0.6
@export var roll_wait := 1.6

var act := ""              # "", "curl", or "roll"
var act_left := 0.0
var wait_left := randf_range(0.5, 1.5)
var roll_way := Vector2.RIGHT
var bounces := 0
var spin_angle := 0.0
var skip_time := 0.0
var last_part := 0.0
var squash := 0.0
var was_rolling := false
var spray_wait := 0.0
var knocked := 0.0         # you hit it, so now it hurts other spiders
var knocked_down := []
var path := []             # where the roll is going to go
var ball: Node2D

func _init():
	acts = "wheel"
	max_health = 4
	packs = false
	creep_speed = 150.0
	normal_color = GOLD
	eye_spots = [Vector2(3.5, -1.5), Vector2(3.5, 1.5), Vector2(3.5, -3.5), Vector2(3.5, 3.5)]
	eye_shine = Color("e06000")  # orange, so it shows up on such a pale face

func _ready():
	super()
	if not wear(FOLDER + "Wheel Spider"):
		sprite.modulate = GOLD
	# The curled up version. Until there's a picture, it draws a simple wheel
	var picture := FOLDER + "Wheel Spider Rolled.png"
	if ResourceLoader.exists(picture):
		var rolled := Sprite2D.new()
		rolled.texture = load(picture)
		rolled.scale = rest_scale
		ball = rolled
	else:
		ball = Node2D.new()
		ball.draw.connect(paint_ball)
	ball.material = Juice.flash_paint()
	ball.visible = false
	$Body.add_child(ball)

func change_state(new_state: State, time: float):
	var rolled := act == "roll"
	if new_state != State.CREEP:
		uncurl()
	super.change_state(new_state, time)
	if rolled and new_state == State.REST:
		start_flop()

func uncurl():
	if act == "roll":
		# Out of the roll and very dizzy
		sprite.scale = rest_scale * Vector2(1.4, 0.65)
		was_rolling = true
	act = ""
	knocked = 0.0
	show_ball(false)

func show_ball(on: bool):
	if ball == null:
		return
	ball.visible = on
	ball.scale = rest_scale if ball is Sprite2D else Vector2.ONE
	sprite.visible = not on
	flair.visible = not on
	$Body/Legs.visible = not on
	$Body/Fangs.visible = not on

func _physics_process(delta: float):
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
	act_left -= delta
	var to_player := player.global_position - global_position

	if state == State.REST:
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			was_rolling = false
			change_state(State.CREEP, 0.0)
			wait_left = roll_wait * (1.0 - 0.1 * Juice.heat)
	elif act == "roll":
		roll(delta)
	elif act == "curl":
		curl(to_player, delta)
	else:
		creep(to_player, delta)

	if act != "roll":
		move_and_slide()
	update_look(delta)
	if act == "roll":
		# Squashes flat every time it touches the ground
		$Body.scale *= Vector2(1.0 + 0.32 * squash, 1.0 - 0.3 * squash)
	queue_redraw()

func creep(to_player: Vector2, delta: float):
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * strafe
	if to_player.length() > 380.0:
		goal += toward
	elif to_player.length() < 220.0:
		goal -= toward
	velocity = velocity.move_toward((goal + spread_out()).limit_length(1.0) * creep_speed, 1500.0 * delta)
	wait_left -= delta
	if wait_left <= 0.0:
		act = "curl"
		act_left = curl_time
		roll_way = toward
		Juice.play("swing", 0.6, -8.0)

func curl(to_player: Vector2, delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
	if act_left > 0.22:
		roll_way = (to_player + player.velocity * 0.3).normalized()
		face(roll_way, delta * 1.5)
		plan_path()
	if act_left <= 0.0:
		act = "roll"
		act_left = roll_time
		bounces = 0
		spray_wait = 0.1
		path = []
		collision_mask = 1 | 4
		show_ball(true)
		Juice.play("swing", 0.9)
		Juice.shake(0.2)
		Juice.burst(global_position, -roll_way, 16, GOLD, 30.0, 1.0)

func plan_path():
	# The first stretch, and where it goes after one bounce
	path = [global_position]
	var from := global_position
	var way := roll_way
	var left := 900.0
	var ignore: Array[RID] = [get_rid(), (player as CollisionObject2D).get_rid()]
	for n in 2:
		var ask := PhysicsRayQueryParameters2D.create(from, from + way * left, 1 | 4, ignore)
		var hit := get_world_2d().direct_space_state.intersect_ray(ask)
		if hit.is_empty():
			path.append(from + way * left)
			return
		var normal: Vector2 = hit.normal
		var spot: Vector2 = hit.position + normal * 16.0
		path.append(spot)
		left -= from.distance_to(spot)
		if left < 40.0 or normal == Vector2.ZERO:
			return
		left = minf(left, 220.0)
		way = way.bounce(normal)
		from = spot

func roll(delta: float):
	var pace := roll_speed
	if knocked > 0.0:
		pace = 820.0
	velocity = roll_way * pace
	spin_angle += pace / 24.0 * delta * (1.0 if roll_way.x >= 0.0 else -1.0)
	$Body.rotation = 0.0
	ball.rotation = spin_angle
	# Skips along the ground like a stone. It only looks like it's in the air
	skip_time += delta
	var hop_part := fmod(skip_time, 0.42) / 0.42
	if hop_part < last_part:
		squash = 1.0
		Juice.burst(global_position, -roll_way, 3, Color.LIGHT_GRAY, 50.0, 0.4)
	last_part = hop_part
	squash = lerpf(squash, 0.0, 1.0 - exp(-14.0 * delta))
	ball.position = Vector2(0, -20.0 * 4.0 * hop_part * (1.0 - hop_part))
	ball.material.set_shader_parameter("tint", Color("ffd24a") if knocked > 0.0 else Color.WHITE)
	ball.material.set_shader_parameter("amount", 0.6 if knocked > 0.0 else (0.85 if flash_left > 0.0 else 0.0))

	var hit := move_and_collide(velocity * delta)
	if hit != null:
		bounce(hit.get_normal())
		if act != "roll":
			return

	ghost_wait -= delta
	if ghost_wait <= 0.0:
		ghost_wait = 0.05
		if ball is Sprite2D:
			Juice.ghost(ball)

	if knocked > 0.0:
		bowl()
		knocked -= delta
		if knocked <= 0.0:
			change_state(State.REST, 1.3)
		return

	if player.height <= 0.0 and player.global_position.distance_to(global_position) < 32.0 * body_size:
		player.take_hit(2 if champion else 1, roll_way * 600.0)
	spray_wait -= delta
	if spray_wait <= 0.0:
		# Sand flies off both sides of the wheel
		spray_wait = [0.26, 0.19, 0.14][clampi(int(Juice.settings.difficulty), 0, 2)]
		var out := Vector2.RIGHT.rotated(spin_angle * 0.35)
		Juice.fire(global_position + out * 18.0, out * 120.0, 0, 0.0, 2.6)
		Juice.fire(global_position - out * 18.0, -out * 120.0, 0, 0.0, 2.6)
	if act_left <= 0.0:
		change_state(State.REST, rest_time + 0.5)  # dizzy

func bounce(normal: Vector2):
	roll_way = roll_way.bounce(normal).normalized()
	bounces += 1
	Juice.shake(0.25)
	Juice.play("slam", 1.6, -8.0)
	Juice.burst(global_position, normal, 10, GOLD, 50.0, 0.8)
	if knocked > 0.0:
		return
	# Every bounce bends a little toward you, and throws out a ring
	var toward := (player.global_position - global_position).normalized()
	if toward.dot(normal) > 0.0:
		roll_way = roll_way.lerp(toward, 0.4).normalized()
	var count: int = [6, 8, 10][clampi(int(Juice.settings.difficulty), 0, 2)]
	Juice.fire_ring(global_position, count + (6 if champion else 0), 150.0, 0, randf() * TAU, 0.0, 3.0)
	if bounces >= 5:
		change_state(State.REST, rest_time + 0.5)

# --- BOWLING ---

func bowl():
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy == self or enemy.dead or enemy.buried or knocked_down.has(enemy):
			continue
		if enemy.global_position.distance_to(global_position) < 42.0 + enemy.girth:
			knocked_down.append(enemy)
			enemy.take_damage(3, roll_way * 750.0, 0.6)
			Juice.shake(0.4)

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	var hard := push.length() >= 500.0 or charge >= 0.2
	if not dead and act == "roll" and hard and health > amount:
		health -= amount
		roll_way = push.normalized()
		knocked = 0.9
		knocked_down = []
		act_left = 2.0
		flash_left = 0.08
		Juice.ring(global_position, 80.0, Color("ffd24a"))
		Juice.play("enemy_hit", 0.7)
		Juice.shake(0.6)
		Juice.freeze(0.07)
		return
	super.take_damage(amount, push, charge)

func is_committed() -> bool:
	return act == "roll" or (act == "curl" and act_left < 0.22)

func is_deadly() -> bool:
	return act == "roll" and knocked <= 0.0 and not dead

# --- LOOKS ---

func paint_ball():
	for i in 8:
		var out := Vector2.RIGHT.rotated(TAU * i / 8.0)
		ball.draw_line(out * 8.0, out * 23.0 + out.orthogonal() * 6.0, Color("2a1c10"), 7.0)
		ball.draw_line(out * 8.0, out * 22.0 + out.orthogonal() * 6.0, Color("c89040"), 3.0)
	Juice.dot(ball, Vector2.ZERO, 14.0, Color("2a1c10"))
	Juice.dot(ball, Vector2.ZERO, 12.0, GOLD)

func _draw():
	if not dead and state == State.REST and was_rolling and not ball.visible:
		# Seeing stars
		for i in 3:
			var turn := Time.get_ticks_msec() * 0.007 + TAU * i / 3.0
			var spot := Vector2(0, -34) + Vector2(cos(turn) * 24.0, sin(turn) * 8.0)
			Juice.dot(self, spot, 4.5, Color("2a1c10"))
			Juice.dot(self, spot, 2.5, Color("ffe27a"))
	if dead or act != "curl" or path.size() < 2:
		return
	var ready_amount := clampf(1.0 - act_left / curl_time, 0.0, 1.0)
	var locked := act_left <= 0.22
	for i in path.size() - 1:
		var from: Vector2 = to_local(path[i])
		var end: Vector2 = to_local(path[i + 1])
		var color := Color(1.0, 0.95, 0.7) if locked else Color(1.0, 0.7, 0.25)
		draw_line(from, end, Color(color, (0.1 + 0.25 * ready_amount) / (i + 1.0)), 30.0)

# --- STUNTS ---

var coin_turn := 0.0

func stunts(_delta: float):
	if act == "curl":
		# Tumbles on the spot, faster and faster, until it's a wheel
		var ready_amount := clampf(1.0 - act_left / curl_time, 0.0, 1.0)
		show_flip(ready_amount * ready_amount * 3.0)
		$Body.position.y -= 12.0 * absf(sin(ready_amount * ready_amount * 3.0 * PI))

func show_stun(age: float, left: float, delta: float):
	# Falls over like a coin. It wobbles around on its edge, faster and faster, until it's flat
	show_view("")
	if left < 0.3:
		show_ball(false)
		$Body.scale *= 1.0 + 0.3 * sin(PI * left / 0.3)
		return
	var part := clampf(age / maxf(age + left - 0.3, 0.05), 0.0, 1.0)
	show_ball(true)
	coin_turn += delta * lerpf(7.0, 34.0, part * part)
	ball.rotation = coin_turn
	ball.scale = rest_scale * Vector2(1.0, lerpf(0.32, 1.0, part))
	ball.position = Vector2(0, -14.0 * (1.0 - part)).rotated(coin_turn) * 0.6
	ball.material.set_shader_parameter("amount", 0.85 if flash_left > 0.0 else 0.0)
