extends "res://Scripts/Lynx/lynx_base.gd"
# Everything she does to you: ambushes, venom, thorns, and calling her babies.
# It is one part of lynx_boss.gd. The parts stack up, and this one can use everything in the parts before it.

# --- PICKING ONE ---

func next_attack():
	var plan: Array = PLANS[phase - 1]
	var next: String = plan[attacks % plan.size()]
	attacks += 1
	match next:
		"ambush":
			set_mode("hide", hide_time)
			if phase == 3:
				add_decoys()
			Juice.play("swing", 1.6, -8.0)
			Juice.burst(global_position, Vector2.UP, 14, LEAF, 180.0, 0.7)
		"pounce":
			pounces_left = 2
			start_pounce(crouch_time)
		"bloom":
			shot_wait = 0.35
			set_mode("bloom", 2.3 + 0.7 * phase)
			Juice.play("kill", 1.4, -8.0)
		"spray":
			start_spray()
		"thorns":
			set_mode("wind_thorns", 0.7)
			Juice.play("kill", 0.9, -8.0)
		"brood":
			start_brood()

# --- AMBUSH ---

func stalk(to_player: Vector2, delta: float):
	# Circles you, hidden. The moss rustles, and you can see her eyes
	face(to_player, delta)
	var toward := to_player.normalized()
	var goal := toward.orthogonal() * strafe
	if to_player.length() > keep_back + 40.0:
		goal += toward
	elif to_player.length() < keep_back - 40.0:
		goal -= toward
	velocity = velocity.move_toward(goal.normalized() * creep_speed * 2.1, 1800.0 * delta)
	shot_wait -= delta
	if shot_wait <= 0.0:
		shot_wait = 0.13 * thin()
		Juice.burst(global_position, Vector2.UP, 3, LEAF, 180.0, 0.4)
		# Seeds hang in the air behind her, so you can see where she's been
		Juice.fire(global_position, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(8.0, 30.0), 3, 0.0, 3.4)
	if mode_left <= 0.0:
		pounces_left = 0
		start_pounce(crouch_time)

func add_decoys():
	# Which eyes are hers? They're spread out evenly around you
	var count: int = [1, 2, 3][clampi(int(Juice.settings.difficulty), 0, 2)]
	for i in count:
		var decoy := Decoy.new()
		decoy.mother = self
		decoy.turn = TAU * (i + 1) / (count + 1.0)
		decoy.position = global_position
		get_tree().current_scene.add_child(decoy)

func start_pounce(seconds: float):
	planned = false
	hopping = false
	set_mode("wind_pounce", maxf(seconds, lock_time + 0.05))
	$Body/Fangs.open_wide(0.8)
	Juice.play("swing", 0.6)

func aim_pounce():
	var way: Vector2 = player.global_position + player.velocity * 0.42 - global_position
	leap_to = keep_inside(global_position + way.limit_length(leap_far), 50.0)
	if way.length() > 1.0:
		$Body.rotation = way.angle()
	marker = Juice.landing_mark(leap_to, land_radius, lock_time + leap_time)

func hop_away():
	# You got too close, so she springs back out of reach
	var away: Vector2 = (global_position - player.global_position).normalized()
	leap_to = keep_inside(global_position + away.rotated(randf_range(-0.7, 0.7)) * 300.0, 60.0)
	hopping = true
	leap()

func leap():
	leap_from = global_position
	mode = "air"
	mode_left = leap_time
	change_state(State.LEAP, leap_time)
	Juice.play("swing", 0.7)
	Juice.shake(0.2)
	Juice.burst(global_position, Vector2.UP, 16, LEAF, 180.0, 0.9)

func land():
	velocity = Vector2.ZERO
	height = 0.0
	close_fangs()
	sprite.scale = rest_scale * Vector2(0.72, 1.35)
	Juice.land(global_position)
	if hopping:
		Juice.fire_ring(global_position, more(12), 190.0, 3, randf() * TAU, 0.0, 5.0, 40.0)
		attack_wait = minf(attack_wait, 0.3)
		set_mode("walk", 0.0)
		return
	Juice.shake(0.5)
	Juice.play("slam", 1.0)
	Juice.crack(global_position, land_radius)
	Juice.ring(global_position, land_radius, Color.WHITE)
	var away: Vector2 = player.global_position - global_position
	if away.length() < land_radius and player.height <= 0.0:
		player.take_hit(1 if int(Juice.settings.difficulty) == 0 else 2, away.normalized() * 750.0)
	if mode != "air":
		return  # a Counter broke her guard on landing
	smash_boulders()
	# A fast ring, and a slow one that curls in behind it
	Juice.fire_ring(global_position, more(14 + 4 * phase), 215.0, 1, randf() * TAU, 0.0, 6.0, 40.0)
	Juice.fire_ring(global_position, more(10 + 4 * phase), 120.0, 3, randf() * TAU, 0.35 * strafe, 6.0, 40.0)
	if pounces_left > 0:
		pounces_left -= 1
		start_pounce(lock_time + 0.25)
	else:
		finish_attack(1.0)

func smash_boulders():
	var room = Juice.get_room()
	if room == null or not "boulders" in room:
		return
	for rock in room.boulders.duplicate():
		if global_position.distance_to(rock[0]) < rock[1] + 24.0:
			room.smash_boulder(rock)

# --- VENOM ---

func start_spray():
	set_mode("wind_spray", 0.7)
	spray_side = -spray_side
	shot_wait = 0.0
	Juice.play("hit", 0.5, -4.0)

func spray(delta: float):
	# One long sweep across you. After her eggs hatch, it sweeps back again
	var progress := clampf(1.0 - mode_left / (spray_time * mini(phase, 2)), 0.0, 1.0)
	var part := progress * 2.0 if phase >= 2 else progress
	if part > 1.0:
		part = 2.0 - part
	var angle := spray_from + lerpf(-spray_wide, spray_wide, part) * spray_side
	$Body.rotation = lerp_angle($Body.rotation, angle, 1.0 - exp(-20.0 * delta))
	shot_wait -= delta
	if shot_wait > 0.0:
		return
	shot_wait = 0.13 * thin()
	shots += 1
	var way := Vector2.RIGHT.rotated(angle)
	var glob := Glue.new()
	glob.position = global_position + way * 62.0
	glob.direction = way
	glob.speed = 390.0
	glob.damage = 2          # what it does to her if you send it back
	glob.leaves_puddle = shots % 3 == 0
	get_tree().current_scene.add_child(glob)
	# Droplets spit out to both sides of the big ones
	for side: float in [-1.0, 1.0]:
		Juice.fire(glob.position, way.rotated(side * randf_range(0.2, 0.5)) * randf_range(210.0, 300.0), 3, 0.0, 5.0)
	Juice.play("swing", 1.5, -10.0)

# --- BLOOM ---

func bloom(delta: float):
	# Rings that curl one way, then the other, with a straight one mixed in
	shot_wait -= delta
	if shot_wait > 0.0:
		return
	shot_wait = 0.36 * thin()
	shots += 1
	bloom_side = -bloom_side
	bloom_angle += 0.29
	Juice.fire_ring(global_position, more(14 + 4 * phase), 155.0, 2, bloom_angle, 0.5 * bloom_side, 7.0, 46.0)
	if shots % 2 == 0:
		Juice.fire_ring(global_position, more(6 + 3 * phase), 240.0, 1, -bloom_angle, 0.0, 6.0, 46.0)
	Juice.play("swing", 1.7, -9.0)
	Juice.shake(0.1)

# --- WALKING ---

func prick(to_player: Vector2, delta: float):
	# She never just walks. A few thorns come your way the whole time
	prick_wait -= delta
	if prick_wait > 0.0:
		return
	prick_wait = (0.75 if phase == 1 else 0.6) * thin()
	var count := 3 if phase == 1 else 5
	for i in count:
		var way := Vector2.RIGHT.rotated(to_player.angle() + lerpf(-0.32, 0.32, i / (count - 1.0)))
		Juice.fire(global_position + way * 60.0, way * 250.0, 1, 0.0, 5.0)
	Juice.play("swing", 1.9, -10.0)

# --- WHEN YOU HUG HER ---

func watch_gap(far: float, delta: float):
	# Standing on top of her isn't safe anymore. She'll swat you even in the middle of an attack
	if not mode in ["walk", "spray", "bloom", "wind_brood"]:
		too_close = 0.0
		return
	too_close = too_close + delta if far < swat_range - 25.0 else maxf(too_close - delta, 0.0)
	if too_close < [0.5, 0.38, 0.28][phase - 1] * thin():
		return
	too_close = 0.0
	if mode == "walk" and randf() < 0.3:
		hop_away()
		return
	set_mode("wind_swat", 0.34)
	Juice.play("swing", 0.9, -2.0)

func swat():
	set_mode("swat", 0.22)
	Juice.play("slam", 1.6, -4.0)
	Juice.shake(0.3)
	Juice.ring(global_position, swat_range, Color("f0ec62"))
	Juice.fire_ring(global_position, more(12), 210.0, 1, randf() * TAU, 0.0, 5.0, 60.0)
	var away: Vector2 = player.global_position - global_position
	if away.length() < swat_range and player.height <= 0.0:
		player.take_hit(1, away.normalized() * 950.0)

# --- BRAMBLES ---

func grow_brambles(delta: float):
	# After the eggs hatch, thorns come up under your feet the whole time. Keep moving
	if phase == 1 or mode in ["stunned", "roar", "asleep"]:
		return
	bramble_wait -= delta
	if bramble_wait > 0.0:
		return
	bramble_wait = [0.0, 1.5, 1.0][phase - 1] * thin()
	var bramble := Bramble.new()
	bramble.position = keep_inside(player.global_position + player.velocity * randf_range(0.2, 0.6), 30.0)
	get_tree().current_scene.add_child(bramble)

# --- THORNS ---

func slam_thorns():
	sprite.scale = rest_scale * Vector2(1.35, 0.7)
	Juice.shake(0.6)
	Juice.play("slam", 1.2)
	Juice.crack(global_position, 80.0)
	Juice.ring(global_position, 110.0, LEAF)
	throw_thorns()
	# Then she whips all the way around
	whirl_from = $Body.rotation
	shot_wait = 0.0
	set_mode("whirl", WHIRL)

func whirl(delta: float):
	var part := clampf(1.0 - mode_left / WHIRL, 0.0, 1.0)
	$Body.rotation = whirl_from + TAU * (1.0 - pow(1.0 - part, 2.4))
	shot_wait -= delta
	if shot_wait <= 0.0:
		shot_wait = 0.045 * thin()
		Juice.fire_ring(global_position, 3 + phase, 170.0 + 130.0 * part, 3, $Body.rotation, 0.0, 6.0, 50.0)

func throw_thorns():
	Juice.fire_ring(global_position, 75, 200.0, 3)
# --- HER BABIES ---

func start_brood():
	if not get_tree().get_nodes_in_group("swarms").is_empty():
		# They're still out there, so she jumps you instead
		pounces_left = 2
		start_pounce(crouch_time)
		return
	set_mode("wind_brood", 0.8)
	Juice.play("kill", 1.2, -6.0)

func call_babies():
	var swarm := Swarm.new()
	swarm.count = [5, 6, 8][clampi(int(Juice.settings.difficulty), 0, 2)]
	swarm.position = sac.global_position if is_instance_valid(sac) else global_position
	get_parent().add_child(swarm)
	get_tree().call_group("run", "introduce", "swarm")
	Juice.ring(global_position, 160.0, Color("c8502c"))
	finish_attack(0.8)

# --- BETWEEN ATTACKS ---

func finish_attack(tired: float):
	attack_wait = attack_gap * [1.0, 0.7, 0.35][phase - 1]
	set_mode("rest", rest_time * tired)

func roar():
	set_mode("roar", 1.0)
	Juice.wipe_bullets(global_position, 3000.0)
	Juice.ring(global_position, 260.0, LEAF)
	Juice.ring(global_position, 460.0, Color("ffe08a"))
	Juice.shake(0.9)
	Juice.play("kill", 0.55, 3.0)
	Juice.burst(global_position, Vector2.UP, 34, LEAF, 180.0, 1.4)
