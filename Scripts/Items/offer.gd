extends Node2D
# Something you can take by walking into it: an item on its pedestal, or
# something for sale. A price of 0 means it's free.

const Pixels := preload("res://Scripts/Menus/pixels.gd")

var info: Dictionary   # {"kind", "id", "price", "taken"} - kept by the floor plan
var run
var player
var time := randf() * 10.0
var nag_wait := 0.0
var tag: Label

func _ready():
	material = Juice.bright
	player = get_tree().get_first_node_in_group("player")
	tag = Label.new()
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(-150, 34)
	tag.size = Vector2(300, 60)
	tag.add_theme_font_size_override("font_size", 22)
	tag.add_theme_color_override("font_outline_color", Color("140e0e"))
	tag.add_theme_constant_override("outline_size", 8)
	add_child(tag)

func get_price() -> int:
	if run.items.has("coupon"):
		return int(ceil(info.price / 2.0))
	return info.price

func get_look() -> Array:
	match info.kind:
		"item":
			var item: Dictionary = run.items.ITEMS[info.id]
			return [item.name, item.icon, item.color]
		"heart":
			return ["Heal 2", "heart", Color("e8283c")]
	return ["Upgrade", "claw", Color("a8d060")]

func _physics_process(delta):
	time += delta
	nag_wait -= delta
	if player == null or player.health <= 0:
		return
	var price := get_price()
	var can_pay: bool = run.webs >= price
	tag.text = get_look()[0] + ("\n%d webs" % price if price > 0 else "")
	tag.modulate = Color.WHITE if can_pay else Color("ff8a80")
	if player.global_position.distance_to(global_position) < 46.0:
		if nag_wait > 0.0:
			pass  # already told you once
		elif can_pay:
			run.take_offer(self)
		else:
			nag_wait = 1.0
			run.show_banner("Not enough webs", "You need %d more" % (price - run.webs), 1.2)
			Juice.play("cant_afford", 1.0, 0.0, true)
	queue_redraw()

func _draw():
	var look := get_look()
	var color: Color = look[2]
	Juice.dot(self, Vector2(0, 20), 26.0, Color("140e0e"))
	Juice.dot(self, Vector2(0, 17), 23.0, Color("4a4048"))
	Juice.dot(self, Vector2(0, 13), 20.0, Color("6a5e66"))
	for i in 6:
		var way := Vector2.RIGHT.rotated(time * 0.7 + TAU * i / 6.0)
		draw_line(Vector2(0, -20) + way * 30.0, Vector2(0, -20) + way * (42.0 + 6.0 * sin(time * 4.0 + i)), Color(color, 0.45), 4.0)
	Pixels.draw_icon(self, look[1], Vector2(-20, -40 + sin(time * 2.6) * 5.0), 5.0, color)
