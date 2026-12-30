extends "res://Scripts/Enemies/bolas_base.gd"
# The bolas spider's brain: waddle over, swing, throw, reel you in, bite.
# Everything it can do is listed at the top of bolas_base.gd and brain_base.gd.

const SWING_TIME := 1.7
const REEL_TIME := 1.8
const LEAD := 0.25         # how far ahead of you it aims, in seconds
const DRIP_TIME := 0.24    # glue flies off the ball this often

var drip_left := 0.0

func think(to_player: Vector2, delta: float):
	face(to_player, delta)
	match act:
		"walk":
			walk(to_player, creep_speed, delta)
			if act_left <= 0.0 and ball_ready() and to_player.length() < 340.0:
				start("swing", SWING_TIME)
		"swing":
			walk(to_player, creep_speed * 0.5, delta)
			drip_glue(delta)
			if act_left <= 0.0:
				start("throw", 1.1)
				throw_ball(to_player + player.velocity * LEAD)
		"throw":
			stop(delta)
			if act_left <= 0.0:
				start("walk", 1.4)
		"reel":
			stop(delta)
			reel(delta)
			if not caught:
				start("walk", 1.6)   # you got loose
			elif bite_near(74.0) or act_left <= 0.0:
				let_go()
				start("walk", 1.8)

func drip_glue(delta: float):
	# Drops fly off the way the ball is moving, but only once it's really going
	drip_left -= delta
	if ball != "swing" or progress() < 0.35 or drip_left > 0.0:
		return
	drip_left = DRIP_TIME
	var out := Vector2.RIGHT.rotated(swing_angle)
	Juice.fire(ball_at, (out + out.orthogonal() * -swing_side).normalized() * 150.0, 0, 0.0, 4.0)

func caught_you():
	start("reel", REEL_TIME)
