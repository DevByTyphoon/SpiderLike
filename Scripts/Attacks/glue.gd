extends Area2D
# A blob of venom and glue. It hurts, and it sticks you to the floor.
# Spin or Counter to knock it back at them.

const Puddle := preload("res://Scripts/Attacks/puddle.gd")

var direction := Vector2.RIGHT
var speed := 520.0
var life := 1.6
var leaves_puddle := true
var victim: Node2D
var friendly := false
var damage := 3          # what it does to an enemy once you knock it back

func _ready():
	material = Juice.bright
	collision_layer = 0
	collision_mask = 1 | 4
	add_to_group("shots")
	add_to_group("globs")
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	body_entered.connect(on_hit)

func _physics_process(delta: float):
	if victim:
		global_position = victim.global_position
		if Time.get_ticks_msec() > victim.glued_until:
			queue_free()
		return
	position += direction * speed * delta
	life -= delta
	if friendly:
		hit_enemies()
	if life <= 0.0:
		splat()

func on_hit(body):
	if victim or friendly:
		return
	if not body.has_method("get_glued"):
		splat()
		return
	# A Counter knocks it back, and a dodge goes right through it
	if body.take_hit(1, direction * 180.0):
		if body.health <= 0:
			queue_free()
			return
		body.get_glued(1.1)
		victim = body
		Juice.burst(global_position, -direction, 8, Color("d8e8b0"), 60.0, 0.5)
		Juice.play("hit", 0.5)
		queue_redraw()

func splat():
	Juice.burst(global_position, -direction, 6, Color("d8e8b0"), 80.0, 0.4)
	if leaves_puddle and not friendly:
		var holder := Juice.get_holder()
		if holder != null:
			var puddle := Puddle.new()
			puddle.position = global_position
			holder.add_child.call_deferred(puddle)
	queue_free()

func reflect(way: Vector2):
	if friendly or victim:
		return
	friendly = true
	direction = way.normalized()
	speed *= 1.7
	life = 1.2
	Juice.play("hit", 1.6, -4.0)
	queue_redraw()

func hit_enemies():
	for enemy in Juice.get_enemies():
		if not is_instance_valid(enemy) or enemy.dead or enemy.buried:
			continue
		if enemy.global_position.distance_to(global_position) < 28.0 + enemy.girth:
			enemy.take_damage(damage, direction * 700.0, 0.4)
			if enemy.has_method("on_own_venom"):
				enemy.on_own_venom()
			get_tree().call_group("style", "on_move", "reflect")
			splat()
			return

func _draw():
	var goo := Color("d8e8b0")
	if victim:
		for i in 7:
			var spot := Vector2.RIGHT.rotated(TAU * i / 7.0) * (22.0 + (i % 3) * 7.0)
			draw_line(Vector2.ZERO, spot, goo, 4.0)
			Juice.dot(self, spot, 6.0, goo)
		return
	var edge := Color("5a6b3a")
	if friendly:
		goo = Color("ffe08a")
		edge = Color("a86a1c")
	for i in 3:
		Juice.dot(self, -direction * (9.0 + 8.0 * i), 7.0 - i * 2.0, Color(goo, 0.5 - i * 0.12))
	Juice.dot(self, Vector2.ZERO, 11.0, edge)
	Juice.dot(self, Vector2.ZERO, 8.0, goo)
	Juice.dot(self, Vector2(-2, -2), 3.0, Color.WHITE)
