extends Node2D
# A strand of silk. It flies out, grabs the first enemy, and drags it back.

const SPEED := 1500.0
const PULL := 1000.0
const GRIP := 0.14
const SWING_TIME := 0.8
const SWING_SIZE := 165.0

# Aimed webs go farther and faster
var far := 460.0
var speed := SPEED

var owner_spider
var way := Vector2.RIGHT
var prey
var going_back := false
var time := 0.0

var held := 0.0
var swing_left := 0.0
var swing_from := 0.0
var swing_hit := []

func _ready():
	material = Juice.bright
	add_to_group("shots")
	z_index = 1

func _physics_process(delta):
	if not is_instance_valid(owner_spider):
		queue_free()
		return
	time += delta
	var home: Vector2 = owner_spider.global_position
	if swing_left > 0.0:
		swing(home, delta)
	elif prey != null:
		held += delta
		pull(home)
	elif going_back:
		position = position.move_toward(home, SPEED * 1.3 * delta)
		if position.distance_to(home) < 30.0:
			queue_free()
	else:
		position += way * speed * delta
		look_for_prey()
		if position.distance_to(home) > far or hit_wall():
			going_back = true
	queue_redraw()

func look_for_prey():
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.dead or enemy.global_position.distance_to(position) > 34.0 + enemy.girth:
			continue
		if "above" in enemy and enemy.above:
			continue   # up on the ceiling, out of reach
		enemy.take_damage(owner_spider.web_damage, Vector2.ZERO, 0.0)
		get_tree().call_group("items", "on_hit", enemy)
		get_tree().call_group("style", "on_move", "web")
		if enemy.dead:
			going_back = true
		else:
			prey = enemy
			time = 0.0
			Juice.play("hit", 1.6, -4.0)
		return

func pull(home: Vector2):
	if not is_instance_valid(prey) or prey.dead or time > 1.2:
		prey = null
		going_back = true
		return
	var gap: Vector2 = home - prey.global_position
	position = prey.global_position
	# Too big to move, so it pulls you in instead
	if prey.heavy:
		if held >= GRIP and not owner_spider.is_busy():
			owner_spider.start_zip()
		return
	prey.state_left = 0.5
	# It hangs for a moment first, so you have time to mix in another move
	if held < GRIP:
		prey.velocity = Vector2.ZERO
		return
	if gap.length() < 85.0:
		owner_spider.on_yank(prey)
		queue_free()
		return
	prey.velocity = gap.normalized() * PULL

func is_holding() -> bool:
	return prey != null and swing_left <= 0.0 and is_instance_valid(prey) and not prey.dead

func start_swing():
	if prey.heavy:
		owner_spider.start_zip()
		return
	swing_left = SWING_TIME
	swing_from = (prey.global_position - owner_spider.global_position).angle()
	swing_hit = [prey]
	owner_spider.swinging = true
	Juice.play("swing", 0.5)
	Juice.shake(0.4)

func swing(home: Vector2, delta: float):
	if not is_instance_valid(prey) or prey.dead:
		let_go()
		return
	swing_left -= delta
	var progress := clampf(1.0 - swing_left / SWING_TIME, 0.0, 1.0)
	var angle := swing_from + TAU * 2.0 * progress * progress * (1.8 - 0.8 * progress)
	var out := Vector2.RIGHT.rotated(angle)
	var spot := home + out * SWING_SIZE
	var room = Juice.get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(24, 24)
		spot = spot.clamp(-limit, limit)
	prey.velocity = Vector2.ZERO
	prey.state_left = 0.5
	prey.global_position = spot
	position = spot
	owner_spider.get_node("Body").rotation = angle

	# Whoever you're swinging is the weapon
	var along := out.orthogonal() * -1.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy in swing_hit or enemy.dead:
			continue
		if enemy.global_position.distance_to(spot) < 62.0:
			swing_hit.append(enemy)
			enemy.take_damage(owner_spider.bite_damage + 1, along * 850.0, 0.4)
			enemy.state_left = 1.0
			get_tree().call_group("style", "on_move", "wrecker")

	if swing_left <= 0.0:
		prey.take_damage(owner_spider.bite_damage + 1, along * 1300.0, 0.5)
		prey.state_left = 0.9
		Juice.play("kill", 0.8)
		Juice.shake(0.6)
		let_go()

func let_go():
	owner_spider.combo = 2
	owner_spider.combo_left = 0.9
	queue_free()

func _exit_tree():
	if is_instance_valid(owner_spider):
		owner_spider.swinging = false

func hit_wall() -> bool:
	var room = Juice.get_room()
	if room == null or not "half" in room:
		return false
	return absf(position.x) > room.half.x or absf(position.y) > room.half.y

func _draw():
	if not is_instance_valid(owner_spider):
		return
	var silk := Color("f4eee0")
	var home := to_local(owner_spider.global_position)
	var side := home.normalized().orthogonal()
	var points := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		# The strand wobbles, and pulls tight once it has caught something
		var wave := sin(t * 14.0 - time * 50.0) * sin(PI * t) * (3.0 if prey else 9.0)
		points.append(home * t + side * wave)
	draw_polyline(points, silk.darkened(0.45), 7.0)
	draw_polyline(points, silk, 3.0)
	for i in 6:
		var spoke := Vector2.RIGHT.rotated(TAU * i / 6.0 + time * 4.0) * 15.0
		draw_line(Vector2.ZERO, spoke, silk, 3.0)
	draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 12, silk, 2.0)
