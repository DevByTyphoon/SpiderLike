extends CharacterBody2D

@export var max_speed := 300.0
@export var accel := 3000.0
@export var friction := 3600.0
@export var turn_accel := 6000.0

@export var bite_damage := 1
@export var bite_time := 0.1
@export var bite_cooldown := 0.3
@export var bite_buffer := 0.1
@export var lunge_speed := 350.0

@export var tap_time := 0.15
@export var charge_time := 0.6
@export var charged_damage := 3
@export var charged_lunge_speed := 1100.0

@onready var sprite: Polygon2D = $Body/Polygon2D
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_color := sprite.color
var ghost_wait := 0.0

var bite_left := 0.0
var cooldown_left := 0.0
var buffer_left := 0.0
var lunge_left := 0.0
var already_hit := []

var charging := false
var held_time := 0.0
var charge := 0.0
var current_damage := 1

func _physics_process(delta):
	lunge_left -= delta
	var input := Input.get_vector("left", "right", "up", "down")
	if lunge_left > 0.0:
		input = Vector2.ZERO

	var rate := accel
	if input == Vector2.ZERO:
		rate = friction
	elif input.dot(velocity) < 0:
		rate = turn_accel
	velocity = velocity.move_toward(input * max_speed, rate * delta)
	move_and_slide()

	if lunge_left <= 0.0:
		var target := (get_global_mouse_position() - global_position).angle()
		$Body.rotation = lerp_angle($Body.rotation, target, 1.0 - exp(-25.0 * delta))

	update_bite(delta)
	update_look(delta)
	queue_redraw()

func update_bite(delta):
	cooldown_left -= delta
	buffer_left -= delta
	bite_left -= delta

	if Input.is_action_just_pressed("bite"):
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

func start_bite():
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
	else:
		velocity += direction * lunge_speed

	$Body/Fangs.open_wide(charge)
	if charge <= 0.0:
		$Body/Fangs.snap_shut()

func get_charge() -> float:
	return clampf((held_time - tap_time) / charge_time, 0.0, 1.0)

func get_lunge_speed(amount: float) -> float:
	return lerpf(lunge_speed, charged_lunge_speed, amount)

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

func update_look(delta):
	var amount := get_charge() if charging else 0.0
	var shape := Vector2.ONE.lerp(Vector2(0.7, 1.25), amount)
	if lunge_left > 0.0:
		shape = Vector2(1.4, 0.7)
	sprite.scale = sprite.scale.lerp(rest_scale * shape, 1.0 - exp(-20.0 * delta))

	var tremble := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * 2.5
	sprite.position = rest_position + tremble
	sprite.color = Color.WHITE if amount >= 1.0 else rest_color

	ghost_wait -= delta
	if lunge_left > 0.0 and ghost_wait <= 0.0:
		ghost_wait = 0.03
		Juice.ghost(sprite)
