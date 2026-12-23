extends CharacterBody2D

@export var max_speed := 300.0
@export var accel := 3000
@export var friction := 3600
@export var turn_accel := 6000

func _physics_process(delta):
	var input := Input.get_vector("left", "right", "up", "down")
	var rate := accel
	if input == Vector2.ZERO:
		rate = friction
	elif input.dot(velocity) < 0:
		rate = turn_accel
	velocity = velocity.move_toward(input * max_speed, rate * delta)
	move_and_slide()
	var target := (get_global_mouse_position() - global_position).angle()
	$Body.rotation = lerp_angle($Body.rotation, target, 1.0 - exp(-25.0 * delta))
