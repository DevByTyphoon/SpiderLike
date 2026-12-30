extends Node2D
# Every bullet in the room lives in here, in plain lists instead of as separate
# nodes. That's what lets there be hundreds of them without any lag.
# Fire them with Juice.fire() and Juice.fire_ring().

enum { HAIR, BLOOD, PALE, VENOM, FRIEND }

const LIMIT := 800
const RADII := [8.0, 8.0, 11.0, 8.0, 9.0]
const HITBOX := 5.0    # how big you are to a bullet. The white dot shows it
const GRAZE := 30.0    # this close without getting hit scores style

var spots := PackedVector2Array()
var moves := PackedVector2Array()
var lives := PackedFloat32Array()
var turns := PackedFloat32Array()
var kinds := PackedByteArray()
var grazed := PackedByteArray()
var wipes := []        # [spot, radius, reflect]. Done at the start of the next step
var player
var tick := 0

func _ready():
	add_to_group("shots")
	material = Juice.bright
	z_index = 4
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func add(spot: Vector2, move: Vector2, kind: int, turn: float, life: float):
	if spots.size() >= LIMIT:
		return
	spots.append(spot)
	moves.append(move)
	lives.append(life)
	turns.append(turn)
	kinds.append(kind)
	grazed.append(0)

func remove(i: int):
	# The last one takes its place, so nothing has to shift over
	var last := spots.size() - 1
	spots[i] = spots[last]
	moves[i] = moves[last]
	lives[i] = lives[last]
	turns[i] = turns[last]
	kinds[i] = kinds[last]
	grazed[i] = grazed[last]
	spots.resize(last)
	moves.resize(last)
	lives.resize(last)
	turns.resize(last)
	kinds.resize(last)
	grazed.resize(last)

func do_wipes():
	for wipe in wipes:
		var middle: Vector2 = wipe[0]
		var far: float = wipe[1] * wipe[1]
		for i in range(spots.size() - 1, -1, -1):
			if kinds[i] == FRIEND or spots[i].distance_squared_to(middle) > far:
				continue
			if wipe[2]:
				# A Counter sends them back the way they came
				kinds[i] = FRIEND
				moves[i] = (spots[i] - middle).normalized() * 620.0
				turns[i] = 0.0
				lives[i] = 1.4
			else:
				if i % 9 == 0:
					Juice.ember(spots[i], Color("ffb070"))
				remove(i)
	wipes.clear()

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	do_wipes()
	if spots.is_empty():
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	tick += 1
	var wide := 2000.0
	var tall := 2000.0
	var rocks := []
	var room = Juice.get_room()
	if room != null and "half" in room:
		wide = room.half.x
		tall = room.half.y
		rocks = room.boulders
	# The molting spider's empty shells stop them too
	var shells := get_tree().get_nodes_in_group("shells")
	if not shells.is_empty():
		rocks = rocks.duplicate()
		for one in shells:
			rocks.append([one.global_position, 19.0 * one.size])

	var here: Vector2 = player.global_position
	# Bullets vanish at the walls. The test scene has no walls, so there they
	# vanish once they're far from you, wherever the fight has wandered off to
	var middle := here if room == null else Vector2.ZERO
	var grounded: bool = player.height <= 0.0 and player.health > 0
	var hurt := false
	var close := 0
	for i in range(spots.size() - 1, -1, -1):
		if i >= spots.size():
			continue
		var move := moves[i]
		if turns[i] != 0.0:
			move = move.rotated(turns[i] * delta)
			moves[i] = move
		var spot := spots[i] + move * delta
		spots[i] = spot
		lives[i] -= delta
		var kind := kinds[i]
		var gone := lives[i] <= 0.0 or absf(spot.x - middle.x) > wide or absf(spot.y - middle.y) > tall

		if kind == FRIEND:
			for enemy in Juice.get_enemies():
				if is_instance_valid(enemy) and not enemy.dead and not enemy.buried \
						and enemy.global_position.distance_to(spot) < 24.0 + enemy.girth:
					enemy.take_damage(1, move.normalized() * 300.0, 0.0)
					gone = true
					break
		elif grounded and not hurt:
			var gap := spot.distance_to(here)
			if gap < HITBOX + RADII[kind] * 0.7:
				# Dodges go right through, and take_hit knows about Counters
				if player.take_hit(1, move.normalized() * 220.0):
					hurt = true
					gone = true
			elif gap < GRAZE and grazed[i] == 0:
				grazed[i] = 1
				close += 1

		# Boulders stop them. Half get checked each step, which is plenty
		if not gone and i % 2 == tick % 2:
			for rock in rocks:
				if spot.distance_to(rock[0]) < rock[1]:
					gone = true
					break
		if gone:
			remove(i)

	if hurt:
		# A little breathing room, so one mistake isn't three
		wipes.append([here, 210.0, false])
	elif close > 0:
		player.graze(close)

func _process(_delta):
	queue_redraw()

func _draw():
	# How far we are between two physics steps, so they glide on any screen
	var behind := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second * Engine.time_scale
	var danger := false
	for i in spots.size():
		var kind := kinds[i]
		var radius: float = RADII[kind]
		danger = danger or kind != FRIEND
		draw_texture_rect(Juice.bullet_pictures[kind], Rect2(spots[i] - moves[i] * behind - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false)

	# Your real hitbox is tiny. Watch the dot, not the legs
	if danger and is_instance_valid(player) and player.health > 0 and player.height <= 0.0:
		var middle: Vector2 = player.global_position - player.velocity * behind
		Juice.dot(self, middle, HITBOX + 3.0, Color("d02040"))
		Juice.dot(self, middle, HITBOX, Color.WHITE)
