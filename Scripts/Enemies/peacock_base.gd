extends "res://Scripts/Enemies/brain_base.gd"
# The peacock spider's body: his fan, his dance, and cheering on his friends.
# His brain is in peacock_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only he can do:
#   cheer()          everyone inside his rings gets faster and tougher, until he's stunned or gone
#   calm_down()      takes all of that back
#   cheer_range      how big his rings are
#   snap_fan()       flicks his fan open for a second, with a flash
#   fan              how open it is, from 0.0 to 1.0
#
# Acts with their own animation:
#   "dance"   opens his fan, waves his legs, and the rings show up by themselves

const PICTURE := "res://Assets/Sprites/Enemies/Peacock Spider/Peacock Spider"
const RAINBOW := [Color("ff5a4a"), Color("ffd24a"), Color("5ae8f0"), Color("b07aff")]

@export var cheer_range := 210.0

var fan := 0.0
var fan_speed := 0.0
var snap_left := 0.0
var time := randf() * 10.0
var friends := []
var spark_wait := 0.0
var fan_picture: Sprite2D

func _init():
	super()
	acts = "peacock"
	max_health = 3
	creep_speed = 130.0
	shadow_size = 24.0
	normal_color = Color("5c7cc8")
	eye_spots = [Vector2(9.5, -2.5), Vector2(9.5, 2.5), Vector2(7.5, -7.5), Vector2(7.5, 7.5)]
	eye_shine = Color("6af0ff")

func _ready():
	super()
	wear(PICTURE)
	fan_picture = Sprite2D.new()
	fan_picture.texture = load(PICTURE + " Fan.png")
	fan_picture.use_parent_material = true
	fan_picture.visible = false
	sprite.add_child(fan_picture)
	sprite.move_child(fan_picture, 1)   # over his back end, and under his head

# --- THINGS THE BRAIN CAN DO ---

func cheer():
	for enemy in Juice.get_enemies():
		if not is_instance_valid(enemy) or enemy == self or enemy.dead or enemy.has_meta("boosted") or not ("creep_speed" in enemy):
			continue
		if ("elite" in enemy and enemy.elite) or enemy.global_position.distance_to(global_position) > cheer_range:
			continue
		enemy.set_meta("boosted", true)   # jumping_spider.gd checks this when it gets hit
		enemy.creep_speed *= 1.4
		friends.append(enemy)
		Juice.ring(enemy.global_position, 44.0, RAINBOW.pick_random())
	Juice.play("rank_up", 1.4, -8.0)

func calm_down():
	for enemy in friends:
		if is_instance_valid(enemy) and enemy.has_meta("boosted"):
			enemy.remove_meta("boosted")
			enemy.creep_speed /= 1.4
	friends.clear()

func snap_fan():
	snap_left = 0.5
	fan_speed = 16.0
	sparkle(16)
	Juice.play("swing", 1.6)

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	super(amount, push, charge)
	if dead:
		calm_down()

func start_flop():
	super()
	calm_down()

func _exit_tree():
	calm_down()

# --- EVERY FRAME ---

func is_dancing() -> bool:
	return act == "dance" and state != State.REST

func sparkle(count: int):
	for i in count:
		Juice.ember(global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(10.0, 46.0), RAINBOW.pick_random())

func after_look(delta: float):
	time += delta
	snap_left -= delta
	var goal := 1.0 if (is_dancing() or snap_left > 0.0) else 0.0
	if state == State.REST:
		goal = 0.0
	fan_speed += ((goal - fan) * 210.0 - fan_speed * 15.0) * delta
	fan = maxf(fan + fan_speed * delta, 0.0)
	var open := fan > 0.1
	fan_picture.visible = open and view == ""
	sprite.get_node("Abdomen").visible = not open and view == ""
	if open:
		# It shakes so fast that it shimmers
		var shake := 0.05 * sin(time * 46.0) if is_dancing() else 0.0
		fan_picture.scale = Vector2(lerpf(0.75, 1.0, minf(fan, 1.0)), fan * (1.0 + shake))
		fan_picture.rotation = 0.17 * sin(time * 9.0) if is_dancing() else 0.0
		fan_picture.modulate = Color.WHITE.lerp(RAINBOW[int(time * 7.0) % 4].lightened(0.55), 0.3)

	spark_wait -= delta
	if spark_wait <= 0.0:
		spark_wait = 0.13
		if is_dancing():
			sparkle(1)
		for enemy in friends:
			if is_instance_valid(enemy) and randf() < 0.5:
				Juice.ember(enemy.global_position + Vector2(randf_range(-18, 18), randf_range(-18, 8)), RAINBOW.pick_random())

func show_stun(age: float, left: float, _delta: float):
	# So embarrassed. Blushes bright pink and hides his face
	show_view("")
	var much := minf(age / 0.2, 1.0) * minf(left / 0.25, 1.0)
	$Body.scale *= 1.0 - 0.12 * much
	acting.yaw = 0.35 * much
	if flash_left <= 0.0:
		set_tint(Color("ff5a90"), 0.42 * much)

func _draw():
	if dead:
		return
	paint_stars()
	if fan < 0.35 or not is_dancing():
		return
	# Rings go out on every beat
	for i in 4:
		var part := fposmod(time * 0.85 + i / 4.0, 1.0)
		draw_arc(Vector2.ZERO, 34.0 + (cheer_range - 34.0) * part, 0.0, TAU, 48, Color(RAINBOW[i], 0.55 * (1.0 - part) * minf(fan, 1.0)), 5.0)
	draw_arc(Vector2.ZERO, cheer_range, 0.0, TAU, 48, Color(1, 1, 1, 0.13), 2.0)

# --- THE SHOW ---

func get_show() -> Array:
	return [["walk", 1.6], ["dance", 3.2], ["walk", 1.4], ["snap", 0.7]]

func show_act(which: String, _to_player: Vector2):
	if which == "snap":
		snap_fan()
