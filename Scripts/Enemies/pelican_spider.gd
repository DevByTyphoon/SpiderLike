extends "res://Scripts/Enemies/pelican_base.gd"
# The pelican spider's brain: keep its distance, aim, stab. Get too close and it kicks you back.
# Everything it can do is listed at the top of pelican_base.gd and brain_base.gd.

func think(to_player: Vector2, delta: float):
	match act:
		"walk":
			if is_on_wall() and to_player.length() < 150.0:
				start("escape", 0.7)
			# Get to a good distance
			face(to_player, delta)
			if to_player.length() > 235.0:
				walk(to_player, creep_speed, delta)
			elif to_player.length() < 175.0:
				walk(-to_player, creep_speed, delta)
			else:
				# Just right, so it circles you
				walk(to_player.orthogonal() * strafe, creep_speed, delta)
			# Too close to stab, so get ready to kick
			if act_left <= 0.0 and to_player.length() < stab_close:
				start("rear", 0.38)
			if act_left <= 0.0 and to_player.length() < 265.0:
				start("aim", 0.55)
			if act_left <= 0.0 and to_player.length() > 265.0:
				start("walk", .8)
		"aim":
			# Stand still and line up the shot
			stop(delta)
			if act_left > 0.22:
				face(to_player, delta)
			if act_left <= 0.0:
				stab()
				start("stab", .4)
		"stab":
			# Wait for the neck to come back
			if act_left <= 0.0:
				start("walk", .8)
		"escape":
			var to_middle := -global_position.normalized()
			var sideways := to_player.normalized().orthogonal() * strafe
			face(to_player, delta)
			walk(to_middle + sideways, creep_speed * 2.0, delta)
			if act_left <= 0.0:
				start("walk", .8)
		"rear":
			stop(delta)
			face(to_player, delta)
			if act_left <= 0.0:
				if kick_away():
					start("kick", 0.22)
				else:
					# It missed, so this is your chance
					start("tired", 0.7)
		"kick":
			# You're flying back, and the stab is next
			stop(delta)
			face(to_player, delta)
			if act_left <= 0.0:
				start("aim", 0.5)
		"tired":
			stop(delta)
			if act_left <= 0.0:
				start("walk", .3)

func stab_out():
	# Its jaws snap shut and throw off a few bullets, so the end of the line isn't safe either
	Juice.fire_ring(neck_tip(), 5, 140.0, 1, $Body.rotation + PI / 5.0)
