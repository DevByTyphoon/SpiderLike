extends "res://Scripts/Enemies/swarm.gd"
# The Hive Mind's colony. Same little spiders, but much smarter with her in charge.
#
#   wheel   = spokes that spin around her while she walks at you
#   wall    = a marching line with one gap in it
#   cage    = they surround you and take turns shooting inward
#   scatter = they spread out, then every one of them bursts into bullets

const ORDERS := ["gather", "wheel_up", "wheel", "gather", "wall_up", "wall", "gather", "cage_up", "cage", "gather", "scatter_up", "scatter"]
const LENGTHS := {"gather": 0.9, "wheel_up": 0.9, "wheel": 4.2, "wall_up": 0.95, "wall": 1.4, "cage_up": 0.95, "cage": 2.2, "scatter_up": 1.05, "scatter": 0.8}
const PINK := Color("ff7ab8")
const WALL_SPEED := 470.0
const SLOT := 52.0         # space between spiders in the wall
const GAP := 75.0          # how far each half of the wall moves over to leave a gap

var queen
var smart := false         # she's below half health
var gap_slot := 4
var marches := 0
var pops := 0
var turn_way := 1.0
var seed_angle := 0.0

func alive() -> int:
	var total := 0
	for one in members:
		if is_instance_valid(one) and not one.dead:
			total += 1
	return total

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	members = members.filter(func(one): return is_instance_valid(one) and not one.dead)
	if members.is_empty():
		queue_free()
		return
	time += delta
	mode_left -= delta
	flash = maxf(flash - delta * 4.0, 0.0)
	queue_redraw()

	# Without her they have no idea what to do, so they pop one by one
	if not is_instance_valid(queen) or queen.dead:
		mode = "lost"
		shot_wait -= delta
		if shot_wait <= 0.0:
			shot_wait = 0.06
			members[0].take_damage(1)
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return

	var target: Vector2 = player.global_position
	var home: Vector2 = queen.global_position
	match mode:
		"gather", "wheel_up":
			middle = home
		"wheel":
			middle = home
			spin += turn_way * (1.35 if smart else 1.1) * delta
			shot_wait -= delta
			if shot_wait <= 0.0:
				shot_wait = 0.3
				shoot_tips()
		"wall_up":
			if mode_left > 0.25:
				way = (target - home).normalized()
			middle = home + way * 70.0
		"wall":
			shot_wait -= delta
			if smart and shot_wait <= 0.0:
				shot_wait = 99.0
				# A second wall, made of bullets, with the same gap
				for one in members:
					Juice.fire(one.global_position, way * 190.0, 2, 0.0, 4.0)
		"cage_up":
			spin += 1.2 * delta
			ring_middle = target
		"cage":
			spin += 0.7 * delta
			ring_middle = ring_middle.lerp(target, 1.0 - exp(-1.3 * delta))
			shot_wait -= delta
			if shot_wait <= 0.14 and shot_wait + delta > 0.14:
				flash = 1.0
			if shot_wait <= 0.0:
				shot_wait = 0.42
				volley()
		"scatter_up":
			if mode_left <= 0.4:
				flash = maxf(flash, 0.5 + 0.5 * sin(time * 45.0))
		"scatter":
			shot_wait -= delta
			if shot_wait <= 0.0 and pops > 0:
				pops -= 1
				shot_wait = 0.5
				pop_all()
	if mode_left <= 0.0:
		next_mode()

func next_mode():
	if mode == "wall" and smart and marches < 2:
		# Below half health the wall turns around and comes back
		step -= 2
	step = (step + 1) % ORDERS.size()
	mode = ORDERS[step]
	mode_left = LENGTHS[mode]
	match mode:
		"gather":
			marches = 0
			if smart:
				mode_left = 0.6
		"wheel_up":
			spin = (player.global_position - queen.global_position).angle() + PI / 2.0
			turn_way = 1.0 if randf() < 0.5 else -1.0
			Juice.play("swing", 0.7, -4.0)
		"wheel":
			shot_wait = 0.2
			flash = 1.0
			Juice.play("swing", 0.5)
		"wall_up":
			marches += 1
			gap_slot = clampi(int(members.size() / 2.0) + randi_range(-2, 2), 1, maxi(members.size() - 1, 1))
			Juice.play("hit", 1.6, -6.0)
		"wall":
			shot_wait = 0.35
			flash = 1.0
			Juice.play("swing", 1.1)
			Juice.shake(0.3)
		"cage_up":
			spin = randf() * TAU
			Juice.play("swing", 1.8, -8.0)
		"cage":
			shot_wait = 0.3
			volleys = 0
		"scatter_up":
			seed_angle = randf() * TAU
			ring_middle = player.global_position
			Juice.play("swing", 1.4, -6.0)
		"scatter":
			shot_wait = 0.0
			pops = 2 if smart else 1

func get_arms() -> int:
	return 3 if smart else 2

func shoot_tips():
	# Only the spider at the end of each spoke shoots
	var home: Vector2 = queen.global_position
	for i in range(maxi(members.size() - get_arms(), 0), members.size()):
		var out: Vector2 = (members[i].global_position - home).normalized()
		Juice.fire(members[i].global_position + out * 12.0, out * 150.0, 1, 0.0, 4.0)
	Juice.play("swing", 2.0, -14.0)

func pop_all():
	var amount: int = [5, 6, 8][clampi(int(Juice.settings.difficulty), 0, 2)]
	for one in members:
		if one.rising <= 0.0:
			Juice.fire_ring(one.global_position, amount, 125.0, 2, randf() * TAU, 0.0, 2.8)
	flash = 1.0
	Juice.shake(0.4)
	Juice.play("slam", 1.7, -6.0)

func spot_for(one) -> Vector2:
	var i := members.find(one)
	var total := members.size()
	match mode:
		"wheel_up", "wheel":
			var arms := get_arms()
			var out := 92.0 + 46.0 * int(float(i) / arms)
			return keep_inside(middle + Vector2.RIGHT.rotated(spin + TAU * (i % arms) / arms) * out)
		"wall_up", "wall":
			var aside := (i - (total - 1) / 2.0) * SLOT + (GAP if i >= gap_slot else -GAP)
			return keep_inside(middle + way.orthogonal() * aside)
		"cage_up", "cage":
			return keep_inside(ring_middle + Vector2.RIGHT.rotated(spin + TAU * i / total) * RING)
		"scatter_up", "scatter":
			return keep_inside(ring_middle + Vector2.RIGHT.rotated(seed_angle + 2.4 * i) * (110.0 + 270.0 * sqrt((i + 0.5) / total)))
	var turn := time * (2.6 if i % 2 == 0 else -2.1) + TAU * i / total
	return keep_inside(middle + Vector2.RIGHT.rotated(turn) * (75.0 + (i % 3) * 18.0))

func is_charging() -> bool:
	return mode == "wall"

func get_rush_speed() -> float:
	return WALL_SPEED

func is_dangerous() -> bool:
	return mode == "wall" or mode == "wheel"

func get_hurry() -> float:
	return 1.0 if mode in ["gather", "cage"] else 2.2

func facing_for(one) -> Vector2:
	if mode == "wall_up":
		return way
	if mode == "cage":
		return player.global_position - one.global_position
	return Vector2.ZERO

func snap(amount: int):
	# She got hit, so one of them takes it for her
	for n in amount:
		var left := members.filter(func(one): return is_instance_valid(one) and not one.dead)
		if left.is_empty():
			return
		var victim = left.pick_random()
		Juice.bolt(queen.global_position, victim.global_position)
		victim.take_damage(1)

func on_death(spot: Vector2, _champion: bool):
	# These don't drop webs, or you could farm them forever
	kills += 1
	if kills % 3 == 0:
		Juice.last_kill = spot
		get_tree().call_group("player", "on_kill")
	if is_instance_valid(queen) and not queen.dead:
		queen.on_lost()

func _draw():
	if not is_instance_valid(queen) or queen.dead:
		return
	var home := to_local(queen.global_position)
	# Every one of them is wired to her brain
	for i in members.size():
		var one = members[i]
		if not is_instance_valid(one) or one.dead:
			continue
		var end := to_local(one.global_position)
		var gap := end - home
		if gap.length() < 50.0:
			continue
		var start := home + gap.normalized() * 36.0
		draw_line(start, end, Color(PINK, 0.28 + 0.4 * flash), 2.0)
	for i in members.size():
		var one = members[i]
		if not is_instance_valid(one) or one.dead:
			continue
		# A thought, running down the wire
		var end := to_local(one.global_position)
		Juice.dot(self, home.lerp(end, fposmod(time * 1.6 + i * 0.37, 1.0)), 3.0, Color("ffd8e8"))

	if mode == "wheel_up":
		var ready_amount := clampf(1.0 - mode_left / 0.9, 0.0, 1.0)
		for arm in get_arms():
			var out := Vector2.RIGHT.rotated(spin + TAU * arm / get_arms())
			var long := 92.0 + 46.0 * ceilf(float(members.size()) / get_arms())
			draw_line(home + out * 60.0, home + out * long, Color(1.0, 0.35, 0.5, 0.15 + 0.4 * ready_amount), 20.0)
	elif mode == "wall_up":
		# Everywhere the wall is about to go. The dark strip is the gap
		var ready_amount := clampf(1.0 - mode_left / 0.95, 0.0, 1.0)
		var from := to_local(middle)
		var side := way.orthogonal()
		var total := members.size()
		var first := (0.0 - (total - 1) / 2.0) * SLOT - GAP - 26.0
		var last := (total - 1) / 2.0 * SLOT + GAP + 26.0
		var hole := (gap_slot - total / 2.0) * SLOT
		for part: Vector2 in [Vector2(first, hole - GAP), Vector2(hole + GAP, last)]:
			if part.y - part.x < 2.0:
				continue
			draw_colored_polygon(PackedVector2Array([from + side * part.x, from + side * part.y,
				from + side * part.y + way * 640.0, from + side * part.x + way * 640.0]), Color(1.0, 0.3, 0.45, 0.06 + 0.17 * ready_amount))
