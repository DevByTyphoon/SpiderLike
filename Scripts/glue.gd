extends Area2D

var direction := Vector2.RIGHT
var speed := 420.0
var life := 3.0
var victim: Node2D

func _ready():
	material = Juice.bright
	collision_layer = 0
	collision_mask = 1 | 4
	add_to_group("shots")
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	body_entered.connect(on_hit)

func _physics_process(delta):
	if victim:
		global_position = victim.global_position
		if Time.get_ticks_msec() > victim.glued_until:
			queue_free()
		return
	position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()

func on_hit(body):
	if victim:
		return
	Juice.burst(global_position, -direction, 8, Color("d8e8b0"), 60.0, 0.5)
	if not body.has_method("get_glued"):
		queue_free()
	elif not body.is_invincible():
		body.get_glued(1.2)
		victim = body
		Juice.play("hit", 0.5)
		queue_redraw()

func _draw():
	var goo := Color("d8e8b0")
	if victim:
		for i in 7:
			var spot := Vector2.RIGHT.rotated(TAU * i / 7.0) * (22.0 + (i % 3) * 7.0)
			draw_line(Vector2.ZERO, spot, goo, 4.0)
			Juice.dot(self, spot, 6.0, goo)
	else:
		Juice.dot(self, Vector2.ZERO, 10.0, Color("5a6b3a"))
		Juice.dot(self, Vector2.ZERO, 8.0, goo)
