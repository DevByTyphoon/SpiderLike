extends CharacterBody2D

@export var max_speed := 300.0
@export var accel := 3000.0
@export var friction := 3600.0
@export var turn_accel := 6000.0

@export var dodge_speed := 1100.0
@export var dodge_time := 0.2
@export var dodge_cooldown := 0.45

@export var bite_damage := 1
@export var bite_time := 0.1
@export var bite_cooldown := 0.3
@export var bite_buffer := 0.1
@export var lunge_speed := 350.0

@export var tap_time := 0.15
@export var charge_time := 0.6
@export var charged_damage := 3
@export var charged_lunge_speed := 1100.0

@onready var sprite: Node2D = $Body/Look
var rest_color := Color("c08a56")
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_rotation := sprite.rotation
var ghost_wait := 0.0
var dust_wait := 0.0
var step_time := 0.0

var bite_left := 0.0
var cooldown_left := 0.0
var buffer_left := 0.0
var lunge_left := 0.0
var already_hit := []

var charging := false
var held_time := 0.0
var charge := 0.0
var current_damage := 1

var dodge_left := 0.0
var dodge_wait := 0.0
var dodge_buffer := 0.0
var dodge_direction := Vector2.RIGHT

func _ready():
	add_to_group("player")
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

func set_tint(color: Color, amount: float):
	sprite.material.set_shader_parameter("tint", color)
	sprite.material.set_shader_parameter("amount", amount)

func _physics_process(delta):
	lunge_left -= delta
	recover_left -= delta
	update_dodge(delta)

	var input := Input.get_vector("left", "right", "up", "down")
	if lunge_left > 0.0 or recover_left > 0.0:
		input = Vector2.ZERO

	var top_speed := max_speed
	if charging and get_charge() > 0.0:
		top_speed = max_speed * charge_move
	top_speed *= $Body/Egg.speed_factor()
	if Time.get_ticks_msec() < glued_until:
		top_speed *= 0.25
	if dodge_left > 0.0:
		velocity = dodge_direction * lerpf(max_speed, dodge_speed, dodge_left / dodge_time)
	else:
		var rate := accel
		if input == Vector2.ZERO:
			rate = friction
		elif input.dot(velocity) < 0:
			rate = turn_accel
		velocity = velocity.move_toward(input * top_speed, rate * delta)
	move_and_slide()

	if lunge_left <= 0.0 and dodge_left <= 0.0:
		var target := (get_global_mouse_position() - global_position).angle()
		$Body.rotation = lerp_angle($Body.rotation, target, 1.0 - exp(-25.0 * delta))

	update_bite(delta)
	update_look(delta)
	queue_redraw()

# --- DODGE ---

func update_dodge(delta):
	dodge_wait -= delta
	dodge_buffer -= delta
	if dodge_left > 0.0:
		dodge_left -= delta
		if dodge_left <= 0.0:
			velocity = dodge_direction * max_speed

	if Input.is_action_just_pressed("dodge"):
		dodge_buffer = 0.1
	if dodge_buffer > 0.0 and dodge_wait <= 0.0 and lunge_left <= 0.0 and recover_left <= 0.0:
		start_dodge()

func start_dodge():
	glued_until = 0
	dodge_buffer = 0.0
	dodge_left = dodge_time
	dodge_wait = dodge_cooldown
	charging = false
	dodge_direction = Input.get_vector("left", "right", "up", "down").normalized()
	if dodge_direction == Vector2.ZERO:
		dodge_direction = Vector2.RIGHT.rotated($Body.rotation)
	$Body.rotation = dodge_direction.angle()
	sprite.scale = rest_scale * stretch_along(dodge_direction, 0.5)
	Juice.play("swing", 1.6, -6.0)
	Juice.burst(global_position, -dodge_direction, 12, Color.LIGHT_GRAY, 25.0, 0.6)
	Juice.shake(0.25)

func is_invincible() -> bool:
	return dodge_left > 0.0

func on_kill():
	dodge_wait = 0.0
	$Body/Egg.add_kill()
	get_tree().call_group("upgrades", "on_kill")

# --- BITE ---

func update_bite(delta):
	cooldown_left -= delta
	buffer_left -= delta
	bite_left -= delta

	if Input.is_action_just_pressed("bite") and recover_left <= 0.0:
		charging = true
		held_time = 0.0
	if charging:
		held_time += delta
		if Input.is_action_just_released("bite"):
			charging = false
			charge = get_charge()
			buffer_left = bite_buffer

	if buffer_left > 0.0 and cooldown_left <= 0.0:
		start_bite()

	if bite_left > 0.0:
		for body in $Body/BiteArea.get_overlapping_bodies():
			if body.has_method("take_damage") and body not in already_hit:
				already_hit.append(body)
				var push := Vector2.RIGHT.rotated($Body.rotation) * lerpf(300.0, 700.0, charge)
				body.take_damage(current_damage, push, charge)
				$Body/Fangs.snap_shut()
	elif $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()
		recover_left = miss_penalty
		charging = false

func start_bite():
	if dodge_left > 0.0:
		$Body.rotation = (get_global_mouse_position() - global_position).angle()
	Juice.play("swing", lerpf(1.2, 0.8, charge), -8.0)
	buffer_left = 0.0
	cooldown_left = bite_cooldown
	bite_left = bite_time
	already_hit.clear()
	current_damage = roundi(lerpf(bite_damage, charged_damage, charge))
	sprite.scale = rest_scale * Vector2(lerpf(1.25, 1.6, charge), lerpf(0.8, 0.6, charge))

	var direction := Vector2.RIGHT.rotated($Body.rotation)
	if charge > 0.0:
		var speed := get_lunge_speed(charge)
		velocity = direction * speed
		lunge_left = speed / friction
		bite_left = maxf(bite_time, lunge_left)
	elif dodge_left > 0.0:
		velocity = direction * lunge_speed * 2.0
	else:
		velocity += direction * lunge_speed
	dodge_left = 0.0

	$Body/Fangs.open_wide(charge)
	if charge <= 0.0:
		$Body/Fangs.snap_shut()

func get_charge() -> float:
	return clampf((held_time - tap_time) / charge_time, 0.0, 1.0)

func get_lunge_speed(amount: float) -> float:
	return lerpf(lunge_speed, charged_lunge_speed, amount)

# --- LOOKS ---

func _draw():
	if not charging or get_charge() <= 0.0:
		return
	var speed := get_lunge_speed(get_charge())
	var distance := speed * speed / (2.0 * friction)
	var direction := Vector2.RIGHT.rotated($Body.rotation)
	var spot := 14.0
	while spot < distance:
		draw_circle(direction * spot, 3.0, Color.WHITE)
		spot += 14.0
	draw_circle(direction * distance, 6.0, Color.WHITE)

func stretch_along(direction: Vector2, amount: float) -> Vector2:
	var local := direction.rotated(-$Body.rotation)
	var side := local.x * local.x - local.y * local.y
	return Vector2(1.0 + amount * side, 1.0 - amount * side)

func update_look(delta):
	var speed := minf(velocity.length() / max_speed, 1.0)
	var amount := get_charge() if charging else 0.0

	# Shape
	var shape := stretch_along(velocity.normalized(), 0.15 * speed)
	if lunge_left > 0.0:
		shape = Vector2(1.4, 0.7)
	elif dodge_left > 0.0:
		shape = stretch_along(dodge_direction, 0.4)
	elif amount > 0.0:
		shape = Vector2.ONE.lerp(Vector2(0.7, 1.25), amount)
	sprite.scale = sprite.scale.lerp(rest_scale * shape, 1.0 - exp(-20.0 * delta))

	# Scuttle and tremble
	step_time += delta * speed
	sprite.rotation = rest_rotation + sin(step_time * 35.0) * 0.04 * speed
	var tremble := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * 2.5
	sprite.position = rest_position + tremble

	# Color
	if recover_left > 0.0:
		set_tint(Color.BLACK, 0.5)
	elif amount >= 1.0:
		set_tint(Color.WHITE, 0.8)
	else:
		set_tint(Color.WHITE, 0.0)
	sprite.modulate.a = 0.4 if dodge_left > 0.0 else 1.0

	# Dust on hard turns
	dust_wait -= delta
	var input := Input.get_vector("left", "right", "up", "down")
	if input.dot(velocity) < 0.0 and dust_wait <= 0.0:
		dust_wait = 0.15
		Juice.burst(global_position, velocity.normalized(), 6, Color.LIGHT_GRAY, 30.0, 0.4)

	# Camera leans toward your aim and movement
	var aim := (get_global_mouse_position() - global_position) * 0.15
	var goal := (aim + velocity * 0.1).limit_length(70.0)
	$Camera2D.position = $Camera2D.position.lerp(goal, 1.0 - exp(-6.0 * delta))

	# Ghost trail
	ghost_wait -= delta
	if (lunge_left > 0.0 or dodge_left > 0.0) and ghost_wait <= 0.0:
		ghost_wait = 0.03
		Juice.ghost(sprite)
		
# --- HEALTH ---

@export var max_health := 5
@onready var health := max_health
var safe_until := 0

func take_hit(amount: int, push: Vector2) -> bool:
	if health <= 0 or is_invincible() or Time.get_ticks_msec() < safe_until:
		return false
	safe_until = Time.get_ticks_msec() + 1000
	health -= amount
	print("Player health: ", health)
	charging = false
	lunge_left = 0.0
	velocity = push
	Juice.play("hit", 0.6)
	Juice.shake(0.7)
	Juice.burst(global_position, push.normalized(), 14, rest_color, 40.0, 1.0)

	if health <= 0:
		die()
		return true

	Juice.freeze(0.1)
	var blink := create_tween().set_loops(5)
	blink.tween_property($Body, "modulate:a", 0.3, 0.1)
	blink.tween_property($Body, "modulate:a", 1.0, 0.1)
	return true

func die():
	set_physics_process(false)
	queue_redraw()
	Juice.shake(1.0)
	Juice.play("kill")
	await Juice.freeze(0.25)
	$Body.hide()
	Juice.burst(global_position, Vector2.RIGHT, 45, rest_color, 180.0, 1.3)
	await get_tree().create_timer(0.8).timeout
	get_tree().reload_current_scene()
	
# --- CHARGE COSTS ---

@export var charge_move := 0.35
@export var miss_penalty := 0.45
var recover_left := 0.0

# --- GLUE ---

var glued_until := 0

func get_glued(seconds: float):
	glued_until = Time.get_ticks_msec() + int(seconds * 1000.0)
