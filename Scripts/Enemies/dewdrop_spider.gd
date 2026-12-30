extends "res://Scripts/Enemies/dewdrop_base.gd"
# The dewdrop spider's brain: sneak up, take your webs, and run.
# Everything it can do is listed at the top of dewdrop_base.gd and brain_base.gd.

const RUN_TIME := 4.0        # how long you have to catch it
const RUN_SPEED := 255.0     # you're a little faster

var goal_spot := Vector2.ZERO

func think(to_player: Vector2, delta: float):
	match act:
		"walk":
			face(to_player, delta)
			walk(to_player.orthogonal() * strafe, creep_speed * 0.7, delta)
			if act_left <= 0.0:
				start("sneak", 6.0)
		"sneak":
			face(to_player, delta)
			# Comes in from the side, so it's harder to notice
			var side := to_player.orthogonal() * strafe * (0.7 if to_player.length() > 130.0 else 0.0)
			walk(to_player + side, creep_speed * 0.85, delta)
			if steal():
				run_away(RUN_TIME)
			elif bite_near(30.0):
				run_away(1.5)   # your pockets were empty, so it bit you instead
			elif act_left <= 0.0:
				start("walk", 1.0)
		"run":
			var way := goal_spot - global_position
			if way.length() < 50.0:
				goal_spot = get_away_spot()
				way = -to_player
			face(way, delta)
			walk(way, RUN_SPEED, delta)
			if act_left <= 0.0:
				if carrying > 0:
					escape()
				else:
					start("walk", 1.0)

func run_away(seconds: float):
	goal_spot = get_away_spot()
	start("run", seconds)
