extends Node2D
# The wolf spider's real fangs. They open and close with whatever he's doing.

const DARK := Color("22160e")
const BROWN := Color("7a461c")
const BONE := Color("d8c49c")
const RED := Color("aa221e")

var acting
var look: Node2D
var rest_scale := Vector2.ONE

func _ready():
	material = Juice.bright

func _process(_delta):
	queue_redraw()

func _draw():
	if acting == null or look == null:
		return
	var fade := look.modulate.a
	var open: float = acting.jaw
	var bone := BONE.lerp(RED, clampf(acting.blood, 0.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var root := place(Vector2(29, 4 * side))
		var bend := place(Vector2(36, (5.0 + 8.0 * open) * side))
		var tip := place(Vector2(42.0 - 3.0 * open, (2.0 + 7.0 * open) * side))
		draw_line(root, bend, Color(DARK, fade), 7.0)
		draw_line(bend, tip, Color(DARK, fade), 5.0)
		draw_line(root, bend, Color(BROWN, fade), 3.0)
		draw_line(bend, tip, Color(bone, fade), 2.0)

func place(spot: Vector2) -> Vector2:
	# Follows the head as it squashes, leans, and turns
	var turned := Vector2(16, 0) + (spot - Vector2(16, 0)).rotated(acting.head)
	return look.position + (turned * look.scale / rest_scale).rotated(look.rotation)
