extends Node2D
# Something on the floor: a "web" (money) or a "heart".

var kind := "web"
var run
var player
var speed := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(120.0, 260.0)
var age := 0.0
var time := randf() * 10.0
var coming := false

func _ready():
	add_to_group("pickups")
	material = Juice.bright
	player = get_tree().get_first_node_in_group("player")

func _physics_process(delta):
	if delta <= 0.0 or player == null or player.health <= 0:
		return
	age += delta
	time += delta
	var gap: Vector2 = player.global_position - position
	var wanted: bool = kind == "web" or player.health < player.max_health
	var reach := 130.0
	if run.items.has("hoarder") or run.room_is_clear:
		reach = 5000.0 if kind == "web" else 130.0
	coming = age > 0.45 and wanted and (coming or gap.length() < reach)
	if coming:
		speed = speed.move_toward(gap.normalized() * 900.0, 4200.0 * delta)
	else:
		speed = speed.move_toward(Vector2.ZERO, 700.0 * delta)
	position += speed * delta
	if not coming:
		position = position.clamp(-run.room.half + Vector2(26, 26), run.room.half - Vector2(26, 26))
	if coming and gap.length() < 34.0:
		run.collect(kind)
		queue_free()
	queue_redraw()

func _draw():
	var hop := Vector2(0, -absf(sin(time * 4.0)) * 5.0)
	if kind == "heart":
		var color := Color("e8283c")
		for side: float in [-1.0, 1.0]:
			Juice.dot(self, hop + Vector2(6.0 * side, -4), 10.0, Color("140e0e"))
		draw_colored_polygon(PackedVector2Array([hop + Vector2(-16, 0), hop + Vector2(16, 0), hop + Vector2(0, 19)]), Color("140e0e"))
		for side: float in [-1.0, 1.0]:
			Juice.dot(self, hop + Vector2(6.0 * side, -4), 7.0, color)
		draw_colored_polygon(PackedVector2Array([hop + Vector2(-12, 0), hop + Vector2(12, 0), hop + Vector2(0, 14)]), color)
		Juice.dot(self, hop + Vector2(-7, -6), 2.5, Color.WHITE)
	else:
		Juice.dot(self, hop, 9.0, Color("1a2826"))
		Juice.dot(self, hop, 7.0, Color("d8f4ee"))
		draw_arc(hop, 4.0, time, time + 4.0, 10, Color("60d8c8"), 2.0)
