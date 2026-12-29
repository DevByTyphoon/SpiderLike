extends "res://Scripts/Lynx/lynx_attacks.gd"
# Getting hit, breaking her guard, losing her eggs, and dying.
# It is one part of lynx_boss.gd. The parts stack up, and this one can use everything in the parts before it.

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead or mode == "asleep":
		return
	var hard := push.length() >= 500.0 or charge >= 0.2
	if mode == "stunned":
		amount += 1
	else:
		# Her guard soaks up some of it. Break it to really hurt her
		amount = maxi(roundi(amount * tough), 1)
	health -= amount
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	Juice.play("enemy_hit", 0.85 if hard else 1.05)
	Juice.burst(global_position - push.normalized() * 20.0, -push.normalized(), 14 if hard else 6, normal_color, 35.0, 1.1)
	if health <= 0:
		die()
		return
	Juice.shake(0.35 if hard else 0.15)
	Juice.freeze(0.05)
	var part := float(health) / full_health
	if mode != "air" and phase < 3 and part <= [0.65, 0.33][phase - 1]:
		if phase == 1:
			hatch_eggs()
		else:
			get_angry()
		return
	if is_hidden():
		# You found her. That throws her off
		cracks += 1
		seen = 0.6
		Juice.ring(global_position, 90.0, Color.WHITE)
		finish_attack(1.2)
	if hard and mode != "stunned":
		velocity += push * 0.2
		cracks += 1
		if cracks >= guard:
			break_guard()

func on_own_venom():
	# glue.gd calls this when you knock her venom back into her face
	if not dead and mode in ["wind_spray", "spray"]:
		break_guard()

func break_guard():
	cracks = 0
	guard += 2  # tougher every time
	if is_instance_valid(marker):
		marker.queue_free()
	close_fangs()
	set_mode("stunned", stun_time)
	# Only the bullets close to you go away. The rest are still coming
	Juice.wipe_bullets(global_position, 300.0)
	Juice.shake(0.9)
	Juice.freeze(0.12)
	Juice.play("kill", 0.7)
	Juice.ring(global_position, 180.0, Color("ffd24a"))
	get_tree().call_group("run", "show_banner", "Guard Broken!", "Hit her while she's down", 1.2)

func wake_from_stun():
	# She snaps awake swinging, so don't be standing there
	Juice.fire_ring(global_position, more(20), 250.0, 1, randf() * TAU, 0.0, 6.0, 40.0)
	Juice.play("kill", 1.1, -4.0)
	swat()
	attack_wait = 0.0

func next_phase():
	phase += 1
	cracks = 0
	attacks = 0
	attack_wait = 0.2
	bramble_wait = 1.2
	close_fangs()
	if is_instance_valid(marker):
		marker.queue_free()
	roar()

func get_angry():
	next_phase()
	get_tree().call_group("run", "show_banner", "", "Her eyes are everywhere", 1.6)

func hatch_eggs():
	next_phase()
	if is_instance_valid(sac):
		sac.hatch()
	get_tree().call_group("run", "show_banner", "", "The eggs are hatching", 1.6)

func get_bar() -> Dictionary:
	return {
		"left": float(health) / full_health, "notches": [0.33, 0.65],
		"color": [Color("6cc040"), Color("e8b030"), Color("ff4828")][phase - 1],
		"guard": guard, "whole": 0 if mode == "stunned" else maxi(guard - cracks, 0),
	}

func daze(_seconds: float):
	pass  # too big to stun. Breaking her guard is the only way

func stun(_seconds: float):
	if not dead and not mode in ["stunned", "asleep"]:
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
	$Body/Look.modulate = Color.WHITE
	if is_instance_valid(marker):
		marker.queue_free()
	Juice.shake(1.0)
	Juice.play("enemy_death", 0.7, 3.0)
	await Juice.freeze(0.2)
	for i in 3:
		Juice.burst(global_position, Vector2.RIGHT.rotated(TAU * i / 3.0), 30, normal_color, 60.0, 1.6)
	Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 1.6)
	Juice.ring(global_position, 260.0, Color.WHITE)
	Juice.last_kill = global_position
	get_tree().call_group("player", "on_kill")
	get_tree().call_group("run", "on_enemy_dead", global_position, true)
	get_tree().call_group("run", "on_boss_dead", global_position)
	queue_free()

func is_deadly() -> bool:
	return false

func is_committed() -> bool:
	return false
