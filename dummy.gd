extends CharacterBody2D

@export var max_health := 5
var health := 0
var start_position := Vector2.ZERO
var normal_color := Color.WHITE
var squash: Tween

func _ready():
	health = max_health
	start_position = global_position
	normal_color = $Polygon2D.color

func _physics_process(delta):
	velocity = velocity.move_toward(Vector2.ZERO, 2000.0 * delta)
	move_and_slide()

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	health -= amount
	velocity = push
	flash()
	Juice.play("hit", lerpf(1.1, 0.7, charge))
	var count := int(lerpf(6.0, 26.0, charge))
	var spread := lerpf(30.0, 10.0, charge)
	var power := lerpf(0.6, 1.8, charge)
	Juice.burst(global_position, -push.normalized(), count, normal_color, spread, power)

	if health <= 0:
		Juice.shake(0.8)
		Juice.play("kill")
		await Juice.freeze(0.12)
		Juice.burst(global_position, -push.normalized(), count + 15, normal_color, spread, power)
		die()
	else:
		Juice.shake(0.3 + 0.1 * amount)
		Juice.freeze(0.04 + 0.01 * amount)

func flash():
	$Polygon2D.color = Color.WHITE
	$Polygon2D.scale = Vector2(1.4, 0.6)
	if squash:
		squash.kill()
	squash = create_tween()
	squash.tween_property($Polygon2D, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.08).timeout
	$Polygon2D.color = normal_color

func die():
	get_tree().call_group("player", "on_kill")
	hide()
	$CollisionShape2D.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	global_position = start_position
	await get_tree().create_timer(1.0).timeout
	health = max_health
	$CollisionShape2D.set_deferred("disabled", false)
	show()
