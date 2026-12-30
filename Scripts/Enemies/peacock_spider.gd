extends "res://Scripts/Enemies/peacock_base.gd"
# The peacock spider's brain: stay away from you, find his friends, and dance for them.
# Everything he can do is listed at the top of peacock_base.gd and brain_base.gd.

const DANCE_TIME := 3.6
const BEAT := 0.6          # seconds between rings of bullets
const SHY_RANGE := 210.0   # he backs up when you're closer than this

var beat_wait := 0.0
var beat_turn := 0.0

func think(to_player: Vector2, delta: float):
	match act:
		"walk":
			face(to_player, delta)
			if to_player.length() < SHY_RANGE:
				walk(-to_player + to_player.orthogonal() * strafe * 0.6, creep_speed, delta)
			else:
				walk(way_to_friends(to_player), creep_speed * 0.8, delta)
			if act_left <= 0.0:
				start("dance", DANCE_TIME)
				beat_wait = 0.7   # the fan opens first, so you get a warning
				Juice.play("swing", 1.5)
		"dance":
			face(to_player, delta)
			stop(delta)
			beat_wait -= delta
			if beat_wait <= 0.0:
				beat_wait = BEAT
				cheer()
				# Every ring is turned a bit from the last one, so the gaps move
				beat_turn += 0.26
				Juice.fire_ring(global_position, 9, 135.0, 2 if friends.is_empty() else 0, beat_turn)
			if act_left <= 0.0:
				calm_down()
				start("walk", randf_range(2.2, 3.2))

func way_to_friends(to_player: Vector2) -> Vector2:
	# The middle of everyone else. If he's alone, he circles you
	var middle := Vector2.ZERO
	var count := 0
	for enemy in Juice.get_enemies():
		if is_instance_valid(enemy) and enemy != self and not enemy.dead:
			middle += enemy.global_position
			count += 1
	if count == 0:
		return to_player.orthogonal() * strafe
	var way := middle / count - global_position
	return way if way.length() > 60.0 else to_player.orthogonal() * strafe

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	var caught_dancing := is_dancing()
	super(amount, push, charge)
	if caught_dancing and not dead:
		# Everybody saw that
		start("walk", 1.6)
		daze(2.3)
