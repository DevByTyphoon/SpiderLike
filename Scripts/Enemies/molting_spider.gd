extends "res://Scripts/Enemies/molting_base.gd"
# The molting spider's brain: fight, molt, hide, ambush.
# Everything he can do is listed at the top of molting_base.gd and brain_base.gd.

const WIND_TIME := [0.8, 0.6, 0.42]        # one for each stage
const CHARGE_SPEED := [500.0, 600.0, 680.0]
const CHARGES := [1, 1, 3]                 # how many in a row
const WAKE_RANGE := 100.0                  # how close you get before he bursts out

var charges_left := 0
var fights_left := 2     # charges before he goes to hide again

func think(to_player: Vector2, delta: float):
	match act:
		"walk":
			if is_soft():
				# Too soft to fight, so he runs for it
				face(-to_player, delta)
				walk(-to_player, creep_speed, delta)
				return
			face(to_player, delta)
			walk(to_player, creep_speed, delta)
			if act_left > 0.0:
				return
			if stage > 1 and fights_left <= 0 and find_shell() != null:
				start("home", 3.0)
			elif to_player.length() < 280.0:
				charges_left = CHARGES[stage - 1]
				start("wind", WIND_TIME[stage - 1])
		"wind":
			stop(delta)
			if act_left > 0.15:
				face(to_player, delta)   # after this he's locked in, so you can dodge
			if act_left <= 0.0:
				velocity = Vector2.RIGHT.rotated($Body.rotation) * CHARGE_SPEED[stage - 1]
				start("charge", 0.45)
				Juice.play("swing", 0.7)
		"charge":
			bite_near(46.0)
			if act_left <= 0.0:
				finish_charge()
		"home":
			go_home(delta)
		"hide":
			var waited := act_total - act_left
			if (waited > 0.7 and to_player.length() < WAKE_RANGE) or act_left <= 0.0:
				Juice.fire_ring(global_position, 10, 170.0, 1, randf() * TAU)
				burst_out()
				fights_left = 2
				start("walk", 0.8)

func finish_charge():
	charges_left -= 1
	if charges_left > 0:
		start("wind", 0.28)
		return
	fights_left -= 1
	# The heavier he is, the more he shakes loose when he stops
	Juice.fire_ring(global_position, [10, 7, 5][stage - 1], 150.0, 0, randf() * TAU)
	start("walk", 1.3)

func go_home(delta: float):
	# Runs to the closest empty shell, and climbs in
	var goal = find_shell()
	if goal == null or act_left <= 0.0:
		fights_left = 1
		start("walk", 0.5)
		return
	var way: Vector2 = goal.global_position - global_position
	face(way, delta)
	walk(way, maxf(creep_speed * 1.3, 230.0), delta)
	# Someone else's shell is solid to him, so he can't get as close to it
	var close := 26.0 if goal.maker == self else 60.0
	if way.length() < close and hide_in(goal):
		start("hide", randf_range(4.0, 6.0))

func shell_broke():
	if molting > 0.0:
		return
	molt()
	fights_left = 1
	Juice.fire_ring(global_position, 12, 140.0, 0, randf() * TAU)
	start("walk", 0.3)
