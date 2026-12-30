extends "res://Scripts/Enemies/slingshot_base.gd"
# The slingshot spider's brain: get in position, pull back, let go.
# Everything it can do is listed at the top of slingshot_base.gd and brain_base.gd.

const PULL_TIME := 1.0
const LOCK_TIME := 0.22    # it stops aiming this long before it launches

func think(to_player: Vector2, delta: float):
	match act:
		"walk":
			face(to_player, delta)
			# Likes to stay about this far away, moving sideways
			var goal := to_player.normalized().orthogonal() * strafe
			if to_player.length() > 330.0:
				goal += to_player.normalized()
			elif to_player.length() < 220.0:
				goal -= to_player.normalized()
			walk(goal, creep_speed, delta)
			if act_left <= 0.0:
				set_sling(to_player)
				start("pull", PULL_TIME)
		"pull":
			stop(delta)
			if not has_sling:
				start("walk", 0.8)   # you broke it
				return
			if act_left > LOCK_TIME:
				aim_sling(to_player, delta)
			if act_left <= 0.0:
				start("fly", 3.0)
				launch()
		"fly":
			# The brain is paused while it flies, so getting here means it stopped early
			stop(delta)
			start("walk", 1.0)

func bounced():
	Juice.fire_ring(global_position, 6, 150.0, 3, randf() * TAU)

func landed():
	strafe = -strafe
	start("walk", randf_range(1.2, 2.0))
