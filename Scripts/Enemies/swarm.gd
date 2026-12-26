extends Node2D
# The mind of a whole colony. Social spiders don't think for themselves:
# this decides what they all do, and tells each one where to stand.
#
#   gather = a churning ball that drifts around you
#   line   = they form an arrow, then "surge" straight through you
#   circle = they surround you, then all shoot inward

const SocialSpider := preload("res://Scripts/Enemies/social_spider.gd")
const PLAN := ["gather", "line", "surge", "gather", "circle", "shoot"]
const TIMES := {"gather": 1.5, "line": 0.65, "surge": 0.85, "circle": 0.95, "shoot": 1.5}
const RING := 190.0
const SURGE_SPEED := 640.0

@export var count := 9             # how many spiders are in the colony
@export var speed := 1.0           # 1 is normal. Deeper floors make them faster

var members := []
var player
var step := 0
var mode := "gather"
var mode_left := 1.8
var time := randf() * 10.0
var middle := Vector2.ZERO
var way := Vector2.RIGHT
var spin := 0.0
var ring_middle := Vector2.ZERO
var volleys := 0
var shot_wait := 0.0
var flash := 0.0
var kills := 0

func _ready():
	add_to_group("shots")
	material = Juice.bright
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("swarms")
	hatch()

func hatch():
	# They all pour out of the same hole, one after another
	middle = global_position
	for i in count:
		var one := SocialSpider.new()
		one.position = position + Vector2.RIGHT.rotated(TAU * i / count) * 12.0
		one.rising = 0.5 + 0.06 * i
		one.creep_speed *= speed
		one.swarm = self
		members.append(one)
		get_parent().add_child.call_deferred(one)

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	members = members.filter(func(one): return is_instance_valid(one) and not one.dead)
	if members.is_empty():
		queue_free()
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	time += delta
	mode_left -= delta
	flash = maxf(flash - delta * 4.0, 0.0)
	var target: Vector2 = player.global_position

	match mode:
		"gather":
			var goal := target + Vector2.RIGHT.rotated(time * 0.8) * 270.0
			middle = middle.move_toward(keep_inside(goal), 260.0 * delta)
		"line":
			if mode_left > 0.2:
				way = (target - middle).normalized()
		"circle":
			spin += 1.2 * delta
			ring_middle = target
		"shoot":
			# The ring only follows slowly, so you can break out of it
			spin += 0.7 * delta
			ring_middle = ring_middle.lerp(target, 1.0 - exp(-1.3 * delta))
			shot_wait -= delta
			if shot_wait <= 0.14 and shot_wait + delta > 0.14:
				flash = 1.0
			if shot_wait <= 0.0:
				shot_wait = 0.45
				volley()
	if mode_left <= 0.0:
		next_mode()
	queue_redraw()

func next_mode():
	if mode == "surge" or mode == "shoot":
		# Wherever they ended up is the new middle
		middle = Vector2.ZERO
		for one in members:
			middle += one.global_position
		middle /= members.size()
	step = (step + 1) % PLAN.size()
	mode = PLAN[step]
	mode_left = TIMES[mode]
	match mode:
		"line":
			Juice.play("hit", 2.4, -8.0)
		"surge":
			flash = 1.0
			Juice.play("swing", 1.3, -2.0)
		"circle":
			spin = randf() * TAU
			Juice.play("swing", 1.8, -8.0)
		"shoot":
			shot_wait = 0.3
			volleys = 0

func volley():
	# Half of them fire each time, so there's always a gap to slip through
	volleys += 1
	for i in members.size():
		if i % 2 != volleys % 2:
			continue
		var one = members[i]
		if one.state_left > 0.0 or one.rising > 0.0:
			continue
		var aim: Vector2 = (ring_middle - one.global_position).normalized()
		Juice.fire(one.global_position + aim * 14.0, aim * 165.0, 1, 0.0, 3.5)
	Juice.play("swing", 2.0, -10.0)

func spot_for(one) -> Vector2:
	var i := members.find(one)
	var total := members.size()
	match mode:
		"line":
			# Three across, in an arrowhead
			var row := int(i / 3.0)
			var aside := (i % 3) - 1
			return keep_inside(middle - way * (row * 28.0 + absi(aside) * 14.0) + way.orthogonal() * aside * 26.0)
		"circle", "shoot":
			return keep_inside(ring_middle + Vector2.RIGHT.rotated(spin + TAU * i / total) * RING)
	var turn := time * (2.6 if i % 2 == 0 else -2.1) + TAU * i / total
	return keep_inside(middle + Vector2.RIGHT.rotated(turn) * (30.0 + (i % 3) * 20.0))

func keep_inside(spot: Vector2) -> Vector2:
	var room = Juice.get_room()
	if room == null or not "half" in room:
		return spot
	var limit: Vector2 = room.half - Vector2(24, 24)
	return spot.clamp(-limit, limit)

# --- WHAT EACH SPIDER ASKS ---

func is_charging() -> bool:
	return mode == "surge"

func get_rush_speed() -> float:
	return SURGE_SPEED

func is_dangerous() -> bool:
	return mode == "surge"

func get_hurry() -> float:
	return 1.7 if mode in ["circle", "line"] else 1.0

func facing_for(one) -> Vector2:
	# ZERO means it just looks where it's going
	if mode == "line":
		return way
	if mode == "shoot":
		return player.global_position - one.global_position
	return Vector2.ZERO

func on_death(spot: Vector2, champion: bool):
	# They're tiny, so only every third one counts as a full kill
	kills += 1
	if kills % 3 != 0:
		return
	Juice.last_kill = spot
	get_tree().call_group("player", "on_kill")
	get_tree().call_group("run", "on_enemy_dead", spot, champion)

func _draw():
	if mode != "line":
		return
	# Where the surge is about to go
	var ready_amount := clampf(1.0 - mode_left / 0.65, 0.0, 1.0)
	var side := way.orthogonal() * 44.0
	var from := to_local(middle)
	var far := from + way * 620.0
	draw_colored_polygon(PackedVector2Array([from + side, far + side * 0.8, far - side * 0.8, from - side]), Color(1.0, 0.35, 0.2, 0.06 + 0.18 * ready_amount))
	for i in 3:
		var tip := from + way * (90.0 + 150.0 * i + 60.0 * ready_amount)
		draw_polyline(PackedVector2Array([tip - way * 22.0 + side * 0.5, tip, tip - way * 22.0 - side * 0.5]), Color(1.0, 0.5, 0.3, 0.3 + 0.6 * ready_amount), 5.0)
