extends StaticBody2D
# A wrapped-up snack. Hit it to see what's inside.

signal broken

var angle := 0.0
var dead := false
var state_left := 0.0
var wobble := 0.0

func _ready():
	add_to_group("breakables")
	# Layer 2 so bites can find it, and the rock layer so nobody walks through it
	collision_layer = 2 | 4
	collision_mask = 0
	var circle := CircleShape2D.new()
	circle.radius = 17.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)

func take_damage(_amount, push := Vector2.ZERO, _charge := 0.0):
	if dead:
		return
	dead = true
	broken.emit()
	Juice.burst(global_position, push.normalized(), 18, Color("e8dcc0"), 70.0, 0.9)
	Juice.play("hit", 1.7, -8.0)
	Juice.shake(0.15)
	get_tree().call_group("run", "on_cocoon_broken", global_position)
	queue_free()

func _draw():
	var room = get_parent()
	if "art" in room and room.art != null:
		room.art.put(self, "cocoon%d" % (int(angle / (PI / 4.0)) % 4), Vector2.ZERO)
		return
	var cream := Color("e8dcc0")
	draw_set_transform(Vector2(3, 7), angle, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, 23.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, angle, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, 24.0, cream.darkened(0.6))
	draw_circle(Vector2(0, -1), 20.0, cream.darkened(0.25))
	draw_circle(Vector2(-3, -7), 11.0, cream.darkened(0.05))
	for x in [-13.0, -5.0, 3.0, 11.0]:
		draw_line(Vector2(x, -16), Vector2(x + 5.0, 16), cream.darkened(0.45), 2.0)
