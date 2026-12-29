extends "res://Scripts/Hollowfang/hollowfang_bullets.gd"
# Getting hit, breaking his guard, and dying.
# It is one part of goliath_birdeater.gd. The parts stack up, and this one can use everything in the parts before it.

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead or mode == "asleep":
		return
	var hard := push.length() >= 500.0 or charge >= 0.2
	if mode == "stunned":
		amount += 1
	else:
		# His guard soaks up some of it. Break it to really hurt him
		amount = maxi(roundi(amount * tough), 1)
	health -= amount
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	Juice.play("enemy_hit", 0.75 if hard else 0.95)
	Juice.burst(global_position - push.normalized() * 30.0, -push.normalized(), 16 if hard else 7, normal_color, 35.0, 1.2)
	if health <= 0:
		die()
		return
	Juice.shake(0.4 if hard else 0.2)
	Juice.freeze(0.05)

	var part := float(health) / full_health
	var now := 3 if part <= 0.33 else (2 if part <= 0.66 else 1)
	if now > phase and mode != "air":
		enter_phase(now)
		return
	if hard and mode != "stunned":
		velocity += push * 0.12
		cracks += 1
		if cracks >= guard:
			break_guard()

func get_bar() -> Dictionary:
	return {
		"left": float(health) / full_health, "notches": [0.33, 0.66],
		"color": [Color("d85030"), Color("e83a28"), Color("ff2038")][phase - 1],
		"guard": guard, "whole": 0 if mode == "stunned" else guard - cracks,
	}

func break_guard():
	cracks = 0
	guard += 2  # tougher every time
	if is_instance_valid(marker):
		marker.queue_free()
	close_fangs()
	set_mode("stunned", stun_time)
	# Only the bullets close to you go away. The rest are still coming
	Juice.wipe_bullets(global_position, 340.0)
	Juice.shake(1.0)
	Juice.freeze(0.14)
	Juice.play("kill", 0.5)
	Juice.ring(global_position, 200.0, Color("ffd24a"))
	get_tree().call_group("run", "show_banner", "Guard Broken!", "Hit it while it's down", 1.2)

func wake_from_stun():
	# He gets up angry, and throws you off him
	Juice.fire_ring(global_position, 18 + 4 * phase, 235.0, 1, randf() * TAU, 0.0, 6.0, 62.0)
	Juice.ring(global_position, 230.0, Color("ff5030"))
	Juice.shake(0.7)
	Juice.play("kill", 0.4)
	var away: Vector2 = player.global_position - global_position
	if away.length() < 210.0 and player.dodge_left <= 0.0:
		player.velocity = away.normalized() * 900.0
	attack_wait = 0.0
	set_mode("walk", 0.0)

func daze(_seconds: float):
	pass  # too big to stun. Breaking its guard is the only way

func stun(_seconds: float):
	if not dead and mode != "stunned":
		break_guard()

func chip(amount: int, color: Color):
	if mode != "asleep":
		super.chip(amount, color)

func take_nibble(push: Vector2):
	if mode != "asleep":
		super.take_nibble(push)

func die():
	dead = true
	show_view("")
	queue_redraw()
	$CollisionShape2D.set_deferred("disabled", true)
	Juice.shake(1.0)
	Juice.play("enemy_death", 0.5, 4.0)
	await Juice.freeze(0.25)
	for i in 3:
		Juice.burst(global_position, Vector2.RIGHT.rotated(TAU * i / 3.0), 36, normal_color, 60.0, 1.8)
	Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 1.7)
	Juice.ring(global_position, 300.0, Color.WHITE)
	Juice.last_kill = global_position
	get_tree().call_group("player", "on_kill")
	get_tree().call_group("run", "on_enemy_dead", global_position, true)
	get_tree().call_group("run", "on_boss_dead", global_position)
	queue_free()

func is_deadly() -> bool:
	return false  # landing on babies is handled in land()

func is_committed() -> bool:
	return false
