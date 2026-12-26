extends "res://Scripts/Hollowfang/hollowfang_hurt.gd"
# Walking and pouncing.
# It is one part of goliath_birdeater.gd. The parts stack up, and this one can use everything in the parts before it.

# --- THINKING ---

func walk(to_player: Vector2, delta: float):
	var distance := to_player.length()
	turn_to(to_player, turn_speed * (1.5 if angry else 1.0), delta)
	var goal := Vector2.RIGHT.rotated($Body.rotation) if distance > 95.0 else Vector2.ZERO
	velocity = velocity.move_toward((goal + spread_out() * 0.3).limit_length(1.0) * creep_speed * (1.35 if angry else 1.0), 700.0 * delta)

	# You can hear it coming
	thud_wait -= delta * velocity.length() / 95.0
	if thud_wait <= 0.0:
		thud_wait = 0.42
		Juice.play("slam", 0.55, -16.0)
		Juice.shake(0.08)

	var off := absf(angle_difference($Body.rotation, to_player.angle()))
	if off > 1.8 and distance < 215.0:
		behind_time += delta
	else:
		behind_time = maxf(behind_time - delta * 2.0, 0.0)
	if behind_time > 0.35 and kick_wait <= 0.0:
		behind_time = 0.0
		set_mode("wind_kick", 0.4)
		return

	attack_wait -= delta
	if attack_wait > 0.0:
		return
	if distance < swipe_range - 15.0 and off < 0.9 and (not swiped or phase > 1):
		swiped = true
		set_mode("wind_swipe", swipe_time * (0.8 if angry else 1.0))
		$Body/Fangs.open_wide(1.0)
	else:
		swiped = false
		var plan: Array = PLANS[phase - 1]
		var next: String = plan[attacks % plan.size()]
		attacks += 1
		match next:
			"pounce":
				pounces_left = phase
				start_pounce(crouch_time * (0.8 if angry else 1.0))
			"hiss":
				set_mode("wind_hiss", 0.8)
				Juice.play("kill", 0.35, -2.0)
			_:
				start_cast(next)

# --- ATTACKS ---

func start_pounce(seconds: float):
	planned = false
	set_mode("wind_pounce", maxf(seconds, lock_time + 0.05))
	Juice.play("swing", 0.35)

func aim_pounce():
	var way: Vector2 = player.global_position + player.velocity * 0.45 - global_position
	leap_to = global_position + way.limit_length(leap_far)
	var room = Juice.get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(60, 60)
		leap_to = leap_to.clamp(-limit, limit)
	if way.length() > 1.0:
		$Body.rotation = way.angle()
	marker = Juice.landing_mark(leap_to, land_radius, lock_time + leap_time)

func pounce():
	leap_from = global_position
	mode = "air"
	mode_left = leap_time
	change_state(State.LEAP, leap_time)
	Juice.play("swing", 0.45, 2.0)
	Juice.shake(0.4)
	Juice.burst(global_position, Vector2.UP, 26, Color.LIGHT_GRAY, 180.0, 1.1)

func land():
	velocity = Vector2.ZERO
	height = 0.0
	sprite.scale = rest_scale * Vector2(0.74, 1.3)
	Juice.shake(1.0)
	Juice.play("slam", 0.75, 2.0)
	Juice.crack(global_position, land_radius)
	Juice.ring(global_position, land_radius, Color.WHITE)
	Juice.burst(global_position, Vector2.UP, 40, Color.LIGHT_GRAY, 180.0, 1.5)
	var away: Vector2 = player.global_position - global_position
	if away.length() < land_radius and player.height <= 0.0:
		player.take_hit(2, away.normalized() * 850.0)
	for baby in get_tree().get_nodes_in_group("babies"):
		var out: Vector2 = baby.global_position - global_position
		if out.length() < land_radius:
			baby.hurt(out.normalized())
	if mode != "air":
		return  # a Counter broke its guard on landing

	if smash_boulders():
		break_guard()
		return
	shake_ceiling()
	Juice.fire_ring(global_position, 20 + 4 * phase, 225.0, 0, randf() * TAU, 0.0, 7.0, 60.0)
	if phase >= 2:
		Juice.fire_ring(global_position, 14, 130.0, 1, randf() * TAU, 0.0, 7.0, 60.0)
		var fissure := Fissure.new()
		fissure.position = global_position
		get_tree().current_scene.add_child(fissure)
	if pounces_left > 0:
		pounces_left -= 1
		start_pounce(lock_time + 0.18)
	else:
		attack_wait = attack_gap * (0.6 if angry else 1.0)
		set_mode("rest", rest_time)
