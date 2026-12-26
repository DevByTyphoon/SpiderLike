extends "res://Scripts/Hollowfang/hollowfang_base.gd"
# His bullet patterns, hair clouds, swipes, and roars.
# It is one part of goliath_birdeater.gd. The parts stack up, and this one can use everything in the parts before it.

# --- BULLET PATTERNS ---

func cast(to_player: Vector2, delta: float):
	shot_wait -= delta
	if pattern == "fan":
		turn_to(to_player, turn_speed * 1.5, delta)
	if shot_wait > 0.0:
		return
	# Easier settings leave more room between shots
	var thin: float = [1.45, 1.0, 0.82][clampi(int(Juice.settings.difficulty), 0, 2)]
	shot_count += 1
	match pattern:
		"spiral":
			# Arms of hair that sweep around the room. From phase 2, a second set turns the other way
			shot_wait = 0.1 * thin
			cast_angle += 0.17 * cast_side
			Juice.fire_ring(global_position, 3 + phase, 185.0, 0, cast_angle, 0.0, 7.0, 62.0)
			if phase >= 2 and shot_count % 2 == 0:
				Juice.fire_ring(global_position, 3, 150.0, 1, -cast_angle * 1.3, 0.0, 7.0, 62.0)
		"fan":
			# Aimed right at you. Every other one is shifted, so standing still never works
			shot_wait = 0.42 * thin
			var count := 6 + phase * 2 + shot_count % 2
			for i in count:
				var way := Vector2.RIGHT.rotated(to_player.angle() + lerpf(-0.75, 0.75, i / (count - 1.0)))
				Juice.fire(global_position + way * 62.0, way * 275.0, 1)
		"flower":
			# Rings that curl, one way and then the other
			shot_wait = 0.42 * thin
			cast_side = -cast_side
			cast_angle += 0.31
			Juice.fire_ring(global_position, 14 + phase * 3, 165.0, 2, cast_angle, 0.45 * cast_side, 7.0, 62.0)
		"curtain":
			curtain(thin)
		"storm":
			# Hair rains in from every wall
			shot_wait = 0.075 * thin
			var half := get_half()
			for i in 3:
				var edge := Vector2.RIGHT.rotated(randf() * TAU)
				edge /= maxf(absf(edge.x), absf(edge.y))
				var spot := edge * (half - Vector2(6, 6))
				var goal: Vector2 = player.global_position + Vector2(randf_range(-380, 380), randf_range(-380, 380))
				Juice.fire(spot, (goal - spot).normalized() * randf_range(140.0, 220.0), i % 2)
	if shot_count % 3 == 0 or pattern in ["fan", "flower", "curtain"]:
		Juice.play("swing", 1.7, -13.0)

func snipe(to_player: Vector2, delta: float):
	# From phase 2 he also aims at you in the middle of his patterns
	if phase < 2 or mode != "cast" or pattern == "fan":
		return
	snipe_wait -= delta
	if snipe_wait > 0.0:
		return
	snipe_wait = (1.2 if phase == 2 else 0.85) * mercy()
	for i in 3:
		var way := Vector2.RIGHT.rotated(to_player.angle() + (i - 1) * 0.14)
		Juice.fire(global_position + way * 66.0, way * 330.0, 1, 0.0, 5.0)
	Juice.play("swing", 1.2, -6.0)

func watch_gap(to_player: Vector2, delta: float):
	# Standing on top of him while he fills the room used to be safe. Not anymore
	if mode != "cast" or to_player.length() > swipe_range - 20.0:
		hug_time = maxf(hug_time - delta, 0.0)
		return
	hug_time += delta
	if hug_time < [0.75, 0.55, 0.4][phase - 1] * mercy():
		return
	hug_time = 0.0
	if absf(angle_difference($Body.rotation, to_player.angle())) < 1.4:
		set_mode("wind_swipe", swipe_time * 0.8)
		$Body/Fangs.open_wide(1.0)
	else:
		set_mode("wind_kick", 0.35)

func shake_ceiling():
	# Every landing knows how to find you. Harder settings bring more of the roof down
	var count := maxi(roundi((1 + phase) / mercy()), 1)
	for i in count:
		var rock := Rockfall.new()
		var spot: Vector2 = player.global_position + player.velocity * 0.4
		if i > 0:
			spot += Vector2.RIGHT.rotated(randf() * TAU) * randf_range(90.0, 230.0)
		var half := get_half() - Vector2(40, 40)
		rock.position = spot.clamp(-half, half)
		rock.wait = 0.14 * i
		get_tree().current_scene.add_child(rock)

func curtain(thin: float):
	# Walls of hair with one gap, and the gap moves a little every time
	shot_wait = 0.68 * thin
	var half := get_half()
	var side := cast_side
	gap_at = clampf(gap_at + randf_range(-150.0, 150.0), -half.y + 110.0, half.y - 110.0)
	var y := -half.y + 20.0
	while y < half.y:
		if absf(y - gap_at) > 78.0:
			Juice.fire(Vector2(-side * (half.x - 6.0), y), Vector2(side * 235.0, 0), 2, 0.0, 9.0)
		y += 44.0

func get_half() -> Vector2:
	var room = Juice.get_room()
	return room.half if room != null and "half" in room else Vector2(700, 480)

func start_cast(new_pattern: String):
	pattern = new_pattern
	shot_wait = 0.0
	shot_count = 0
	cast_angle = randf() * TAU
	cast_side = 1.0 if randf() < 0.5 else -1.0
	if pattern == "curtain":
		# It comes from the far side, and the first gap is near you
		cast_side = 1.0 if player.global_position.x > 0.0 else -1.0
		gap_at = player.global_position.y
	set_mode("wind_cast", 0.55)
	Juice.play("swing", 0.4)
	Juice.ring(global_position, 90.0, Color("ff8a3c"))

func smash_boulders() -> bool:
	# Stand near a boulder, dodge at the last second, and he hits it headfirst
	var room = Juice.get_room()
	if room == null or not room.has_method("smash_boulder"):
		return false
	var hit := false
	for rock in room.boulders.duplicate():
		if global_position.distance_to(rock[0]) < rock[1] + 62.0:
			room.smash_boulder(rock)
			hit = true
	return hit

func shed(delta):
	if phase < 3 or mode in ["stunned", "roar"]:
		return
	shed_wait -= delta
	if shed_wait > 0.0 or get_tree().get_nodes_in_group("clouds").size() >= 3:
		return
	shed_wait = 2.6
	var way := Vector2.RIGHT.rotated(randf() * TAU)
	var cloud := Cloud.new()
	cloud.position = player.global_position + way * randf_range(210.0, 300.0)
	cloud.drift = -way * 42.0
	cloud.life = 6.5
	get_tree().current_scene.add_child(cloud)

func wake_up():
	# The entrance. waves.gd calls this, then begin()
	var tween := create_tween().set_parallel()
	tween.tween_property($Body/Look, "modulate", Color.WHITE, 0.7)
	tween.tween_property($Body/Legs, "modulate", Color.WHITE, 0.7)

func roar():
	set_mode("roar", 1.0)
	Juice.wipe_bullets(global_position, 3000.0)
	Juice.ring(global_position, 300.0, Color("ffb070"))
	Juice.ring(global_position, 520.0, Color("ff5030"))
	Juice.shake(1.0)
	Juice.play("kill", 0.28, 4.0)
	Juice.burst(global_position, Vector2.UP, 30, Color.LIGHT_GRAY, 180.0, 1.4)

func enter_phase(number: int):
	phase = number
	angry = true
	cracks = 0
	close_fangs()
	if is_instance_valid(marker):
		marker.queue_free()
	roar()
	shed_wait = 0.6
	attacks = 0
	var words: String = ["", "The floor splits open", "His hair fills the air"][number - 1]
	get_tree().call_group("run", "show_banner", "", words, 1.6)

func swipe(to_player: Vector2):
	$Body/Fangs.snap_shut()
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	velocity = forward * 260.0
	Juice.play("slam", 1.1, -3.0)
	Juice.shake(0.45)
	Juice.burst(global_position + forward * 110.0, forward, 18, Color.LIGHT_GRAY, 60.0, 1.0)
	var off := absf(angle_difference($Body.rotation, to_player.angle()))
	attack_wait = attack_gap * (0.5 if angry else 0.8)
	set_mode("rest", rest_time * 0.45)
	# The swing throws hair out in front of him, so backing straight up isn't enough
	for i in 5 + 2 * phase:
		var way := forward.rotated(lerpf(-swipe_wide, swipe_wide, i / (4.0 + 2.0 * phase)))
		Juice.fire(global_position + way * 90.0, way * 240.0, 0, 0.0, 5.0)
	if to_player.length() < swipe_range and off < swipe_wide and player.height <= 0.0:
		player.take_hit(1, to_player.normalized() * 750.0)

func kick_hairs():
	kick_wait = 2.5
	var back := -Vector2.RIGHT.rotated($Body.rotation)
	var cloud := Cloud.new()
	cloud.position = global_position + back * 125.0
	get_tree().current_scene.add_child(cloud)
	Juice.play("swing", 1.3)
	Juice.burst(global_position + back * 40.0, back, 20, Color("c98a5c"), 45.0, 1.0)
	for i in 9:
		var way := back.rotated(lerpf(-0.8, 0.8, i / 8.0))
		Juice.fire(global_position + way * 80.0, way * 230.0, 0)
	set_mode("walk", 0.0)

func hiss(to_player: Vector2):
	Juice.ring(global_position, 260.0, Color("ffb070"))
	Juice.ring(global_position, 420.0, Color("ff5030"))
	Juice.shake(0.7)
	Juice.play("kill", 0.3, 2.0)
	if to_player.length() < 260.0 and player.dodge_left <= 0.0:
		player.velocity = to_player.normalized() * 700.0
	get_tree().call_group("run", "call_brood" if boss else "hurry_pack")
	attack_wait = 0.3
	set_mode("walk", 0.0)
