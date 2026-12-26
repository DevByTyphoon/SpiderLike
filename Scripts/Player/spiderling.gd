extends CharacterBody2D

enum State { FOLLOW, HUNT, LUNGE, BACK_OFF }

const LEASH := 420.0

var mother: Node2D
var prey: Node2D
var health := 2
var state := State.FOLLOW
var state_left := 0.0
var bite_wait := randf_range(0.3, 1.5)
var safe_left := 1.0
var aim := Vector2.RIGHT
var offset := Vector2.ZERO
var offset_left := 0.0
var circle_side := 1.0 if randf() < 0.5 else -1.0
var time := randf() * 10.0
var just_born := true
var baby_health := 2
var baby_rest := 1.0

func _ready():
	add_to_group("babies")
	z_index = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = 1 | 4
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	add_collision_exception_with(mother.get_parent())

func _physics_process(delta):
	if delta <= 0.0:
		return
	time += delta
	state_left -= delta
	bite_wait -= delta
	safe_left -= delta
	catch_up()

	if prey != null and (not is_instance_valid(prey) or prey.dead or prey.buried):
		prey = null

	match state:
		State.FOLLOW:
			follow(delta)
		State.HUNT:
			hunt(delta)
		State.LUNGE:
			velocity = aim * 560.0
			if prey and global_position.distance_to(prey.global_position) < 22.0:
				prey.take_nibble(aim * 120.0)
				back_off()
			elif state_left <= 0.0:
				back_off()
		State.BACK_OFF:
			velocity = velocity.move_toward(-aim * 120.0, 3000.0 * delta)
			if state_left <= 0.0:
				state = State.HUNT

	move_and_slide()
	check_danger()
	modulate.a = 0.4 if safe_left > 0.0 and sin(time * 40.0) > 0.0 else 1.0
	queue_redraw()

# --- BRAIN ---

func follow(delta):
	prey = find_prey()
	if prey:
		state = State.HUNT
		return
	offset_left -= delta
	if offset_left <= 0.0:
		offset_left = randf_range(0.8, 2.2)
		offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(50.0, 120.0)
	var to_spot := mother.global_position + offset - global_position
	var speed := clampf(to_spot.length() * 5.0, 0.0, 400.0)
	steer(to_spot.normalized() * speed, delta)
	if velocity.length() > 20.0:
		turn_to(velocity, delta)

func hunt(delta):
	if prey == null or global_position.distance_to(mother.global_position) > LEASH:
		prey = null
		state = State.FOLLOW
		return
	var to_prey := prey.global_position - global_position
	var distance := to_prey.length()
	aim = to_prey.normalized()
	turn_to(aim, delta)

	if bite_wait <= 0.0 and distance < 90.0:
		state = State.LUNGE
		state_left = 0.18
		Juice.play("swing", 2.0, -16.0)
		return

	# Close in, then circle and wait for an opening
	var push := 0.0
	if distance > 80.0:
		push = 1.0
	elif distance < 60.0:
		push = -0.8
	var goal := aim * push + aim.orthogonal() * circle_side * 0.7
	steer(goal.limit_length(1.0) * 300.0, delta)

func back_off():
	state = State.BACK_OFF
	state_left = 0.25
	bite_wait = randf_range(2.5, 4.0) * mother.get_node("Egg").baby_rest
	if randf() < 0.4:
		circle_side *= -1.0

func find_prey() -> Node2D:
	var best: Node2D = null
	var best_distance := 340.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.dead or enemy.buried or not enemy.has_method("take_nibble"):
			continue
		if enemy.global_position.distance_to(mother.global_position) > LEASH:
			continue
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best

# --- MOVING ---

func steer(goal: Vector2, delta: float):
	for other in get_tree().get_nodes_in_group("babies"):
		var away: Vector2 = global_position - other.global_position
		if other != self and away.length() < 26.0:
			goal += away.normalized() * 120.0
	velocity = velocity.move_toward(goal, 2200.0 * delta)

func turn_to(direction: Vector2, delta: float):
	rotation = lerp_angle(rotation, direction.angle(), 1.0 - exp(-18.0 * delta))

func arrive(spot: Vector2):
	# Follow the player through a door
	global_position = spot + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(10.0, 40.0)
	velocity = Vector2.ZERO
	prey = null
	state = State.FOLLOW
	just_born = true
	reset_physics_interpolation()

func catch_up():
	# Hatched inside a wall, or left behind in the last room
	var stuck := just_born and test_move(global_transform, Vector2.ZERO)
	just_born = false
	if stuck or global_position.distance_to(mother.global_position) > 700.0:
		global_position = mother.global_position
		velocity = Vector2.RIGHT.rotated(randf() * TAU) * 200.0
		prey = null
		state = State.FOLLOW
		reset_physics_interpolation()

# --- HEALTH ---

func check_danger():
	if safe_left > 0.0:
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("is_deadly") and enemy.is_deadly():
			if global_position.distance_to(enemy.global_position) < 26.0:
				hurt(enemy.velocity.normalized())
				return

func hurt(direction: Vector2):
	health -= 1
	safe_left = 0.8
	Juice.play("hit", 2.0, -10.0)
	if health <= 0:
		die()
		return
	aim = -direction
	velocity = direction * 400.0
	state = State.BACK_OFF
	state_left = 0.3
	Juice.burst(global_position, direction, 4, Color("c08a56"), 40.0, 0.5)

func die():
	Juice.burst(global_position, Vector2.UP, 10, Color("c08a56"), 180.0, 0.6)
	queue_free()

# --- LOOKS ---

func _draw():
	var dark := Color("302117")
	var wiggle := 0.25 if velocity.length() > 20.0 else 0.03
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var angle := (0.6 + i * 0.6 + sin(time * 30.0 + i * 2.0) * wiggle) * side
			draw_line(Vector2(2, 0), Vector2(2, 0) + Vector2.RIGHT.rotated(angle) * 13.0, dark, 2.0)
	Juice.dot(self, Vector2(-5, 0), 7.0, dark)
	Juice.dot(self, Vector2(4, 0), 6.0, dark)
	Juice.dot(self, Vector2(-5, 0), 5.0, Color("c08a56"))
	Juice.dot(self, Vector2(4, 0), 4.0, Color("8a5418"))
	draw_rect(Rect2(6, -4, 2, 2), Color.WHITE)
	draw_rect(Rect2(6, 2, 2, 2), Color.WHITE)
