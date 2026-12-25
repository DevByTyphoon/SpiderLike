extends "res://Scripts/jumping_spider.gd"

const Glue := preload("res://Scripts/glue.gd")
const GREEN := Color("a8d060")

@export var spit_time := 0.7
@export var spit_wait := 2.4
@export var glue_speed := 420.0

var aim_left := 0.0
var reload_left := randf_range(0.8, 2.0)
var circle_side := 1.0 if randf() < 0.5 else -1.0

func _init():
	max_health = 2
	normal_color = GREEN
	eye_spots = [Vector2(10.5, -4), Vector2(10.5, 4)]
	eye_shine = Color("f2ffc4")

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
	var to_player := player.global_position - global_position
	var distance := to_player.length()

	if state == State.REST:
		aim_left = 0.0
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif aim_left > 0.0:
		aim_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if aim_left > lock_time:
			face(to_player + player.velocity * distance / glue_speed * 0.6, delta)
		elif aim_left <= 0.0:
			spit()
	else:
		face(to_player, delta)
		var push := 0.0
		if distance > 420.0:
			push = 1.0
		elif distance < 280.0:
			push = -1.0
		var toward := to_player.normalized()
		var goal := toward * push + toward.orthogonal() * circle_side * 0.6 + spread_out()
		velocity = velocity.move_toward(goal.limit_length(1.0) * creep_speed, 1500.0 * delta)
		if reload_left <= 0.0 and distance < 520.0:
			aim_left = spit_time

	move_and_slide()
	update_look(delta)

	# The head swells up with glue before it spits
	var glow := 1.0 - aim_left / spit_time if aim_left > 0.0 else 0.0
	flair.anger = glow
	$Body/Look/Head.scale = Vector2.ONE * (1.0 + 0.22 * glow)
	if flash_left <= 0.0:
		set_tint(Color("f2ffc4"), 0.6 * glow)
	queue_redraw()

func spit():
	reload_left = spit_wait * randf_range(0.8, 1.3)
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	var glue := Glue.new()
	glue.direction = forward
	glue.speed = glue_speed
	glue.position = global_position + forward * 30.0
	get_tree().current_scene.add_child(glue)
	velocity = -forward * 220.0
	sprite.scale = rest_scale * Vector2(0.65, 1.3)
	Juice.play("swing", 0.6)
	Juice.burst(glue.position, forward, 8, Color("d8e8b0"), 25.0, 0.6)

func is_deadly() -> bool:
	return false

func _draw():
	if aim_left <= 0.0 or dead:
		return
	var reach := 260.0 * (1.0 - aim_left / spit_time)
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	var color := Color.WHITE if aim_left <= lock_time else GREEN
	var spot := 34.0
	while spot < reach:
		Juice.dot(self, forward * spot, 3.0, color)
		spot += 18.0
