extends StaticBody2D
# An empty shell the molting spider left behind. It stops bullets, it breaks into sharp pieces,
# and sometimes it isn't empty.

const LegArt := preload("res://Scripts/Body/leg_art.gd")
const ROOT := "res://Assets/Sprites/Enemies/Molting Spider/Molting Spider Shell"
const MOST := 8

var maker
var guest = null         # who's hiding inside
var size := 1.35
var angle := 0.0
var toughness := 3
var time := randf() * 10.0
var opening := 0.9       # it tears open while he climbs out
var wobble := 0.0
var broken := false

var look: Node2D
var abdomen: Sprite2D
var head: Sprite2D
var legs: Node2D
var eyes: Node2D
var leg_sheet: Texture2D
var split: Texture2D
var leg_points := []

func _ready():
	add_to_group("breakables")
	add_to_group("shells")
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	collision_layer = 2
	collision_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var circle := CircleShape2D.new()
	circle.radius = 19.0 * size
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	if is_instance_valid(maker):
		add_collision_exception_with(maker)

	leg_sheet = load(ROOT + " Legs.png")
	split = load(ROOT + " Split.png")
	look = Node2D.new()
	look.rotation = angle
	look.scale = Vector2(size, size)
	add_child(look)
	plan_legs()
	legs = Node2D.new()
	legs.draw.connect(paint_legs)
	look.add_child(legs)
	abdomen = add_part(" Abdomen.png")
	head = add_part(" Head.png")
	eyes = Node2D.new()
	eyes.material = Juice.bright
	eyes.draw.connect(paint_eyes)
	look.add_child(eyes)

	# Too many of them would fill the room, so the oldest empty one crumbles
	var all := get_tree().get_nodes_in_group("shells")
	if all.size() > MOST:
		for old in all:
			if old != self and old.guest == null:
				old.crumble()
				break

func add_part(file: String) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = load(ROOT + file)
	part.scale = Vector2(1.7, 1.7)
	look.add_child(part)
	return part

func plan_legs():
	# The legs never move again, so this only gets worked out once
	var style: Dictionary = LegArt.STYLES["Molting"]
	for n in 8:
		var i := n % 4
		var side := -1.0 if n < 4 else 1.0
		var hip := Vector2(style.hips[i], style.width * side) * float(style.size)
		var turn := deg_to_rad(style.angles[i]) * side
		var reach: float = style.reaches[i] * style.size
		var foot := hip + Vector2.RIGHT.rotated(turn) * reach
		var gap := foot - hip
		var segment := reach * 0.62
		var half := gap.length() / 2.0
		var arch := sqrt(maxf(segment * segment - half * half, 0.0)) * 0.5
		var out: Vector2 = gap.normalized().orthogonal() * -arch * float(style.bends[i]) * side
		leg_points.append([hip, hip + gap * float(style.knee) + out * 1.25, hip + gap * float(style.ankle) + out * 0.75, foot])

func paint_legs():
	for n: int in LegArt.ORDER:
		LegArt.paint_leg(legs, leg_sheet, LegArt.STYLES["Molting"], n, leg_points[n], 1.0)
	legs.draw_set_transform(Vector2.ZERO)

func paint_eyes():
	# If you look closely, somebody's looking back
	if guest == null or fmod(time, 3.1) < 0.16:
		return
	var glow := 0.45 + 0.3 * sin(time * 2.0)
	for side: float in [-1.0, 1.0]:
		for spot: Vector2 in [Vector2(6.5, 1.5), Vector2(5.5, 3.5)]:
			Juice.dot(eyes, Vector2(spot.x, spot.y * side) * 1.7, 2.0, Color(1.0, 0.82, 0.45, glow))

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	time += delta
	if opening > 0.0:
		opening -= delta
		look.scale = Vector2(size, size) * (1.0 + 0.05 * sin(opening * 50.0))
		if opening < 0.62 and head.texture != split:
			head.texture = split
			Juice.burst(global_position, Vector2.UP, 10, Color("d6c096"), 180.0, 0.6)
			Juice.play("hit", 1.4, -5.0)
		return
	wobble = move_toward(wobble, 0.0, delta * 3.0)
	look.rotation = angle + 0.12 * wobble * sin(time * 45.0)
	# An empty one is perfectly still
	var breath := 0.025 * sin(time * 3.2) if guest != null else 0.0
	look.scale = Vector2(size, size) * (1.0 + breath)
	eyes.queue_redraw()

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if broken or opening > 0.3:
		return
	toughness -= int(amount)
	wobble = 1.0
	Juice.play("hit", 1.3, -6.0)
	Juice.burst(global_position, push.normalized(), 6, Color("d6c096"), 60.0, 0.6)
	if toughness <= 0 or push.length() >= 390.0 or charge >= 0.2:
		smash(push)

func smash(push: Vector2):
	# Breaks into sharp pieces that hurt other spiders. If he's in there, out he comes
	if broken:
		return
	var who = guest
	Juice.fire_ring(global_position, 10, 460.0, 4, randf() * TAU, 0.0, 0.8)
	crumble()
	if who != null and is_instance_valid(who):
		who.knocked_out(push)

func crumble():
	if broken:
		return
	broken = true
	guest = null
	remove_from_group("shells")
	for i in 3:
		Juice.burst(global_position, Vector2.RIGHT.rotated(TAU * i / 3.0), 9, Color("bca27a"), 70.0, 0.9)
	Juice.play("slam", 1.7, -7.0)
	queue_free()
