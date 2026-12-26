extends "res://Scripts/Player/player_looks.gd"
# Getting hit, dying, and getting stuck in glue.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SPRINT ---

func is_invincible() -> bool:
	return dodge_left > 0.0 or is_spin_safe() or slam_left > 0.0 or rip_left > 0.0 \
			or (perfect and lunge_left > 0.0 and move == "charge")

func on_kill():
	dodge_wait = 0.0
	focus = minf(focus + FOCUS_KILL, AIM_LIMIT)
	if $Body/Egg.ignored <= 0:
		get_tree().call_group("style", "on_kill")
	$Body/Egg.add_kill()
	get_tree().call_group("upgrades", "on_kill")
	get_tree().call_group("menus", "on_kill")

# --- HEALTH ---

func take_hit(amount: int, push: Vector2) -> bool:
	if health > 0 and dodge_left > 0.0:
		close_call()
	if health <= 0 or is_invincible() or Time.get_ticks_msec() < safe_until:
		return false
	if counter_left > 0.0:
		riposte()
		return false
	safe_until = Time.get_ticks_msec() + 1000
	health = maxi(health - amount, 0)
	hits_taken += 1
	end_aim()
	get_tree().call_group("style", "on_hurt")
	get_tree().call_group("items", "on_hurt")
	charging = false
	lunge_left = 0.0
	velocity = push
	Juice.play("hit", 0.6)
	Juice.shake(0.7)
	Juice.burst(global_position, push.normalized(), 14, rest_color, 40.0, 1.0)

	if health <= 0:
		var items = get_tree().get_first_node_in_group("items")
		if items == null or not items.use_spare_skin():
			die()
			return true
		# Leave the old skin behind and keep fighting
		health = mini(3, max_health)
		safe_until = Time.get_ticks_msec() + 2000
		Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 2.0)
		Juice.ring(global_position, 260.0, EYE_SHINE)
		Juice.shake(1.0)
		Juice.play("kill", 0.6)
		get_tree().call_group("run", "show_banner", "Spare Skin!", "That was close", 1.8)

	Juice.freeze(0.1)
	var blink := create_tween().set_loops(5)
	blink.tween_property($Body, "modulate:a", 0.3, 0.1)
	blink.tween_property($Body, "modulate:a", 1.0, 0.1)
	return true

func die():
	set_physics_process(false)
	queue_redraw()
	Juice.shake(1.0)
	Juice.hush()
	Juice.play("player_death", 1.0, 0.0, true)
	Juice.play("player_squish", 1.0, 0.0, true)
	await Juice.freeze(0.25)
	$Body.hide()
	Juice.corpse($Body, Vector2.ZERO, $Body/Legs.leg_color, $Body/Legs.outline_color, 2.0)
	Juice.burst(global_position, Vector2.RIGHT, 45, rest_color, 180.0, 1.3)
	await get_tree().create_timer(0.8).timeout
	get_tree().call_group("menus", "show_death")

# --- GLUE ---

var puddle_until := 0  # standing in a puddle.gd

func get_glued(seconds: float):
	if counter_left > 0.0:
		riposte()
		return
	glued_until = Time.get_ticks_msec() + int(seconds * 1000.0)
