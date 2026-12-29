extends Node2D
# One sharp hair. Real tarantulas kick these at anything that bothers them.

const SPEED := 1050.0

var way := Vector2.RIGHT
var damage := 1
var color := Color.WHITE
var life := 0.24
var kind := "bristles"


func _ready():
	material = Juice.bright
	add_to_group("shots")
	rotation = way.angle()

func _physics_process(delta):
	if delta <= 0.0:
		return
	life -= delta
	position += way * SPEED * delta
	if life <= 0.0:
		queue_free()
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.dead and enemy.global_position.distance_to(position) < 24.0 + enemy.girth:
			if enemy.has_method("is_shiny") and enemy.is_shiny():
				Juice.fire(position, -way * 320.0, 0)
				enemy.glint()
				queue_free()
				return
			enemy.take_damage(damage, way * 420.0, 0.0)
			get_tree().call_group("style", "on_move", kind)
			get_tree().call_group("items", "on_hit", enemy)
			queue_free()
			return
	for cocoon in get_tree().get_nodes_in_group("breakables"):
		if cocoon.global_position.distance_to(position) < 24.0:
			cocoon.take_damage(damage, way * 300.0)
			queue_free()
			return

func _draw():
	draw_line(Vector2(-22, 0), Vector2(6, 0), Color(color, 0.45), 6.0)
	draw_line(Vector2(-14, 0), Vector2(8, 0), Color.WHITE, 3.0)
