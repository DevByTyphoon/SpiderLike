extends "res://Scripts/Enemies/trapdoor_spider.gd"
# THE LANDLORD. Every hole in the floor is his.
#
#   rush     = charges in a straight line. If he hits a wall or a boulder, he's stunned
#   eviction = stomps, and holes blow open all around you
#   dirt     = throws fans of dirt
#   chain    = dives, then bursts out from under you three times in a row

const Eruption := preload("res://Scripts/MiniBosses/eruption.gd")
const PLAN := ["rush", "eviction", "dirt", "rush", "chain", "eviction"]
const IN_A_ROW := 3
const RUSH_SPEED := 760.0

var act := ""
var act_left := 0.0
var knocks := 0
const KNOCKS := [0.61, 0.43]   # when each knock lands, counting down
var attacks := 0
var chaining := false
var bursts := 0
var rushes := 0
var rush_way := Vector2.RIGHT
var rush_hit := false
var shot_wait := 0.0
var shots := 0
var drop_left := 0.0

func _init():
	acts = "landlord"
	kick_size = 1.6
	door_size = 1.45
	elite = true
	heavy = true
	packs = false
	girth = 12.0
	shadow_size = 38.0
	max_health = 28
	creep_speed = 175.0
	patience = 0.6
	tunnel_speed = 460.0
	crouch_time = 0.46
	leap_time = 0.3
	leap_far = 300.0
	land_radius = 62.0
	rest_time = 0.9
	caught_stun = 1.8
	normal_color = Color("d8ccb4")
	eye_spots = [Vector2(10, -4), Vector2(10, 4)]
	eye_shine = Color("ffd24a")

func _ready():
	super()
	body_size = 1.0  # his own art is already this big
	set_circle($CollisionShape2D, 27.0)
	$Body/Fangs.position = Vector2(46, 0)
	$Body/Fangs.scale = Vector2(1.4, 1.4)
	wait_left = 0.8

func change_state(new_state: State, time: float):
	if new_state == State.REST:
		act = ""
		rushes = 0
	super.change_state(new_state, time)

func after_rest():
	# He only goes under when he chooses to
	if chaining:
		dive()
	else:
		change_state(State.CREEP, 0.0)
		roaming = true
		attack_wait = 0.55 if elite_phase == 1 else 0.3

func roam(delta: float):
	var to_player := player.global_position - global_position
	act_left -= delta
	match act:
		"rush_wind":
			stand(delta)
			if act_left > 0.2:
				face(to_player + player.velocity * 0.2, delta * 1.5)
				rush_way = Vector2.RIGHT.rotated($Body.rotation)
			if act_left <= 0.0:
				act = "rush"
				act_left = 1.5
				rush_hit = false
				$Body/Fangs.open_wide(1.0)
				Juice.play("swing", 0.5, 2.0)
		"rush":
			rush(delta)
		"stomp":
			stand(delta)
			# Knock, knock
			if act_left <= KNOCKS[mini(knocks, 1)] and knocks < 2:
				knocks += 1
				var knuckle: Vector2 = $Body.to_global(Vector2(82, 20))
				Juice.ring(knuckle, 34.0, Color("ffd24a"))
				Juice.play("slam", 1.9, -9.0)
				Juice.shake(0.2)
			if act_left <= 0.0:
				evict()
		"dirt":
			stand(delta)
			face(to_player, delta)
			shot_wait -= delta
			if shot_wait <= 0.0:
				shot_wait = 0.3
				shots += 1
				throw_dirt(8 + 2 * elite_phase + shots % 2, 0.85, 255.0)
			if act_left <= 0.0:
				change_state(State.REST, rest_time)
		_:
			circle_player(to_player, delta)
			attack_wait -= delta
			if attack_wait <= 0.0:
				start_attack()

func start_attack():
	var next: String = PLAN[attacks % PLAN.size()]
	attacks += 1
	match next:
		"rush":
			rushes = elite_phase
			start_rush(0.6)
		"eviction":
			act = "stomp"
			act_left = 0.8
			knocks = 0
		"dirt":
			act = "dirt"
			act_left = 1.25 if elite_phase == 1 else 1.85
			shot_wait = 0.35
		"chain":
			chaining = true
			bursts = 0
			dive()

func stand(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 2800.0 * delta)

# --- RUSH ---

func start_rush(wind: float):
	act = "rush_wind"
	act_left = wind
	Juice.play("hit", 0.7, -3.0)

func rush(delta: float):
	velocity = rush_way * RUSH_SPEED
	drop_left -= delta
	if drop_left <= 0.0:
		# He kicks dirt out to both sides as he runs
		drop_left = 0.07
		for side: float in [-1.0, 1.0]:
			Juice.fire(global_position, rush_way.orthogonal() * side * 120.0, 0, 0.0, 5.0)
		Juice.burst(global_position, -rush_way, 4, Color.LIGHT_GRAY, 40.0, 0.5)
	if not rush_hit and player.height <= 0.0 and player.global_position.distance_to(global_position + rush_way * 20.0) < 46.0:
		rush_hit = true
		chomp(player, rush_way)
		if state == State.REST:
			return  # a Counter stopped him cold

	# Did he run into something?
	var room = Juice.get_room()
	var crashed := act_left <= 0.0
	if room != null and "half" in room:
		var nose := global_position + rush_way * 34.0
		var stuck: bool = (absf(nose.x) > room.half.x and rush_way.x * nose.x > 0.0) or (absf(nose.y) > room.half.y and rush_way.y * nose.y > 0.0)
		for rock in room.boulders.duplicate():
			if nose.distance_to(rock[0]) < rock[1] + 12.0:
				room.smash_boulder(rock)
				stuck = true
		if stuck:
			crash()
			return
	if crashed:
		close_fangs()
		change_state(State.REST, rest_time)

func crash():
	close_fangs()
	velocity = -rush_way * 160.0
	Juice.shake(1.0)
	Juice.play("slam", 0.85, 2.0)
	Juice.freeze(0.06)
	Juice.burst(global_position + rush_way * 30.0, -rush_way, 30, Color.LIGHT_GRAY, 70.0, 1.4)
	Juice.fire_ring(global_position, 14 + 4 * elite_phase, 170.0, 1, randf() * TAU, 0.0, 6.0)
	rushes -= 1
	if rushes > 0:
		start_rush(0.45)
	else:
		# Head first into a wall. This is your big opening
		change_state(State.REST, 2.0)
		start_flop()

# --- EVICTION ---

func evict():
	Juice.shake(0.8)
	Juice.play("slam", 0.7)
	sprite.scale = rest_scale * Vector2(1.4, 0.7)
	Juice.crack(global_position, 90.0)
	var room = Juice.get_room()
	var count := 6 if elite_phase == 1 else 9
	for i in count:
		# The first is right where you're standing. The rest cut off your ways out
		var spot: Vector2 = player.global_position
		if i > 0:
			spot += Vector2.RIGHT.rotated(TAU * i / (count - 1.0) + randf_range(-0.3, 0.3)) * randf_range(120.0, 290.0)
		if room != null and "half" in room:
			var limit: Vector2 = room.half - Vector2(50, 50)
			spot = spot.clamp(-limit, limit)
		var hole := Eruption.new()
		hole.position = spot
		hole.time = -0.1 * i
		get_tree().current_scene.add_child(hole)
	change_state(State.REST, rest_time * 1.1)

# --- CHAIN ---

func dive():
	roaming = false
	act = ""
	change_state(State.CREEP, 0.0)
	home = global_position
	run_left = 1.0
	start_digging()
	digging = 0.26
	dig_total = 0.26

func burst_out():
	bursts += 1
	super.burst_out()
	Juice.fire_ring(global_position, 10 + 6 * elite_phase, 120.0, 1, randf() * TAU, 0.0, 6.0)

func fly():
	var was_flying := state == State.LEAP
	super.fly()
	if not was_flying or state != State.REST or elite_broken:
		return
	if chaining and bursts < IN_A_ROW:
		state_left = 0.12
	else:
		chaining = false
		state_left = 1.4

func tunnel(delta):
	super.tunnel(delta)
	if tunnel_left <= 0.0:
		return
	drop_left -= delta
	if drop_left <= 0.0:
		drop_left = 0.12
		var side := velocity.normalized().orthogonal()
		Juice.fire(global_position, side * 95.0, 0, 0.0, 5.0)
		Juice.fire(global_position, side * -95.0, 0, 0.0, 5.0)

func settle():
	super.settle()
	arming = 0.2
	wait_left = 0.2

func break_elite():
	chaining = false
	super.break_elite()

func _draw():
	if not dead:
		paint_stars()
	if dead or act != "rush_wind":
		return
	# The path he's about to take
	var ready_amount := clampf(1.0 - act_left / 0.6, 0.0, 1.0)
	var side := rush_way.orthogonal() * 26.0
	var far := rush_way * 900.0
	draw_colored_polygon(PackedVector2Array([side, far + side, far - side, -side]), Color(1.0, 0.3, 0.2, 0.08 + 0.2 * ready_amount))
	draw_line(side, far + side, Color(1.0, 0.35, 0.25, 0.7), 3.0)
	draw_line(-side, far - side, Color(1.0, 0.35, 0.25, 0.7), 3.0)

# --- STUNTS ---
# A grumpy old man. Slow to get going, and even slower to get back up

func stunts(_delta: float):
	if act == "stomp" and act_left < 0.42:
		# Hauls himself all the way up to bring both fists down
		show_view("rise", Vector2(0.7, 1.0))
		$Body.position.y -= 16.0 * clampf((0.42 - act_left) / 0.3, 0.0, 1.0)
		$Body.scale *= 1.0 + 0.14 * clampf((0.42 - act_left) / 0.3, 0.0, 1.0)
	elif act == "rush":
		# Barrels along, bouncing on his old knees
		$Body.position.y -= 9.0 * absf(sin(act_left * 26.0))
		acting.yaw = 0.06 * sin(act_left * 26.0)

func show_stun(age: float, left: float, _delta: float):
	# His legs give out and he drops in a heap. acting_hollow.gd gets him back up
	show_view("")
	if age < 0.2:
		$Body.position.y -= 14.0 * sin(PI * age / 0.2)
	elif left > 0.4:
		$Body.position.y += 4.0
	stars_left = 0.05 if left > 0.5 else 0.0
