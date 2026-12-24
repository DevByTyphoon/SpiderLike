extends CharacterBody2D

enum State { CREEP, CROUCH, LEAP, REST }

@export var max_health := 3
@export var creep_speed := 110.0
@export var leap_range := 220.0
@export var crouch_time := 0.5
@export var lock_time := 0.2
@export var leap_speed := 850.0
@export var leap_time := 0.3
@export var rest_time := 0.7

@onready var sprite: Node2D = $Body/Look
var normal_color := Color("d0342c")
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_rotation := sprite.rotation
@onready var health := max_health

var player: Node2D
var state := State.CREEP
var state_left := 0.0
var flash_left := 0.0
var ghost_wait := 0.0
var step_time := 0.0
var dead := false

func _ready():
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	$HitArea.collision_layer = 0
	$HitArea.collision_mask = 1
	set_circle($CollisionShape2D, 16.0)
	set_circle($HitArea/CollisionShape2D, 18.0)
	$Body/Fangs.position = Vector2(24, 0)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint.rgb, amount);
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	sprite.material = paint
	for part in sprite.get_children():
		part.use_parent_material = true

func set_circle(shape: CollisionShape2D, radius: float):
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	shape.position = Vector2.ZERO

func set_tint(color: Color, amount: float):
	sprite.material.set_shader_parameter("tint", color)
	sprite.material.set_shader_parameter("amount", amount)
func _physics_process(delta):
	if dead:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	state_left -= delta
	var to_player := player.global_position - global_position
	var forward := Vector2.RIGHT.rotated($Body.rotation)

	match state:
		State.CREEP:
			face(to_player, delta)
			var goal := to_player.normalized()
			if to_player.length() < 150.0:
				goal *= -0.5
			goal = (goal + spread_out()).limit_length(1.0)
			velocity = velocity.move_toward(goal * creep_speed, 1500.0 * delta)
			if to_player.length() < leap_range and can_leap():
				leaps_left = extra_leaps
				change_state(State.CROUCH, crouch_time)
		State.CROUCH:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left > lock_time:
				face(to_player + player.velocity * aim_ahead, delta)
			elif state_left > 0.0:
				if not $Body/Fangs.is_open:
					$Body/Fangs.open_wide(0.5)
			else:
				change_state(State.LEAP, leap_time)
				Juice.play("swing", 0.7)
				Juice.shake(0.2)
				Juice.burst(global_position, -forward, 14, Color.LIGHT_GRAY, 25.0, 0.8)
		State.LEAP:
			velocity = forward * leap_speed
			for body in $HitArea.get_overlapping_bodies():
				if body.has_method("take_hit"):
					if body.take_hit(1, forward * 600.0):
						$Body/Fangs.snap_shut()
			if state_left <= 0.0:
				velocity = forward * 150.0
				close_fangs()
				if leaps_left > 0:
					leaps_left -= 1
					change_state(State.CROUCH, lock_time + 0.2)
				else:
					change_state(State.REST, rest_time)
		State.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left <= 0.0:
				change_state(State.CREEP, 0.0)

	move_and_slide()
	update_look(delta)
	queue_redraw()
func change_state(new_state: State, time: float):
	state = new_state
	state_left = time
	collision_mask = 1 if state == State.LEAP else 3

func face(direction: Vector2, delta: float):
	$Body.rotation = lerp_angle($Body.rotation, direction.angle(), 1.0 - exp(-12.0 * delta))

func close_fangs():
	if $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()

# --- LOOKS ---

func _draw():
	if state != State.CROUCH or dead:
		return
	var ready_amount := clampf(1.0 - state_left / crouch_time, 0.0, 1.0)
	var distance := leap_speed * leap_time * ready_amount
	var direction := Vector2.RIGHT.rotated($Body.rotation)
	var color := Color.WHITE if state_left <= lock_time else Color.RED
	var spot := 14.0
	while spot < distance:
		draw_circle(direction * spot, 3.0, color)
		spot += 14.0
	draw_circle(direction * distance, 6.0, color)

func update_look(delta):
	var speed := minf(velocity.length() / creep_speed, 1.0)
	var shape := Vector2.ONE
	var tremble := Vector2.ZERO
	if state == State.CROUCH:
		shape = Vector2(0.7, 1.3)
		tremble = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.0
	elif state == State.LEAP:
		shape = Vector2(1.5, 0.6)
	sprite.scale = sprite.scale.lerp(rest_scale * shape, 1.0 - exp(-18.0 * delta))
	sprite.position = rest_position + tremble

	step_time += delta * speed
	sprite.rotation = rest_rotation + sin(step_time * 25.0) * 0.1 * speed

	flash_left -= delta
	var about_to_leap := state == State.CROUCH and state_left <= lock_time
	set_tint(Color.WHITE, 0.85 if flash_left > 0.0 or about_to_leap else 0.0)

	ghost_wait -= delta
	if state == State.LEAP and ghost_wait <= 0.0:
		ghost_wait = 0.03
		Juice.ghost(sprite)

# --- HEALTH ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	health -= amount
	print("Spider health: ", health)
	velocity = push
	close_fangs()
	change_state(State.REST, 0.35)
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	sprite.scale = rest_scale * Vector2(0.6, 1.4)
	Juice.play("hit", lerpf(1.1, 0.7, charge))
	var count := int(lerpf(6.0, 26.0, charge))
	var spread := lerpf(30.0, 10.0, charge)
	var power := lerpf(0.6, 1.8, charge)
	Juice.burst(global_position, -push.normalized(), count, normal_color, spread, power)

	if health <= 0:
		dead = true
		queue_redraw()
		$CollisionShape2D.set_deferred("disabled", true)
		Juice.shake(0.8)
		Juice.play("kill")
		await Juice.freeze(0.12)
		Juice.burst(global_position, -push.normalized(), count + 15, normal_color, spread, power)
		get_tree().call_group("player", "on_kill")
		queue_free()
	else:
		Juice.shake(0.3 + 0.1 * amount)
		Juice.freeze(0.04 + 0.01 * amount)
# --- SPACING ---

@export var personal_space := 90.0

func spread_out() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var away: Vector2 = global_position - other.global_position
		var closeness := 1.0 - away.length() / personal_space
		if closeness > 0.0:
			push += away.normalized() * closeness * 1.5
	return push
# --- TURNS ---

@export var max_leapers := 2

func can_leap() -> bool:
	var busy := 0
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != self and other.state in [State.CROUCH, State.LEAP]:
			busy += 1
	return busy < max_leapers
	
# --- HARD MODE ---

@export var aim_ahead := 0.25
@export var extra_leaps := 1
var leaps_left := 0

# --- SPIDERLINGS ---

func is_deadly() -> bool:
	return state == State.LEAP and not dead

func take_nibble(push: Vector2):
	if dead:
		return
	if health <= 1:
		get_tree().call_group("egg", "ignore_next_kill")
		take_damage(1, push)
		return
	health -= 1
	flash_left = 0.08
	Juice.play("hit", 1.8, -12.0)
	Juice.burst(global_position, push.normalized(), 4, normal_color, 40.0, 0.4)
