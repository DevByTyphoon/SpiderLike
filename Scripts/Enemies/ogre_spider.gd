extends "res://Scripts/Enemies/ogre_base.gd"

func think(to_player: Vector2, delta: float):
	match act:
		"stalk":
			stalk(to_player, delta)
		"aim":
			aim(delta)
		"drop":
			drop()
		"hang":
			hang(to_player, delta)
		"climb":
			climb()
			
# --- STATES ---

func stalk(to_player: Vector2, delta: float):
	face(to_player, delta)
	var goal := to_player.normalized() * stalk_speed
	velocity = velocity.move_toward(goal, 700.0 * delta)
	if to_player.length() < 30.0 or act_left <= 0.0:
		start("aim", 0.9)
func aim(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
	if act_left <= 0.0:
		throw_net()
		start("drop", 0.5)
func drop():
	velocity = Vector2.ZERO
	if act_left <= 0.0:
		come_down()
		start("hang", 2.5)
func hang(to_player: Vector2, delta: float):
	face(to_player, delta)
	velocity = velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
	if player.net_left > 0 and act_left < 1.3 and not fallen:
		bite_near(80.0)
	if act_left <= 0.0:
		climb_up()
		start("climb", 1.0)
func climb():
	velocity = Vector2.ZERO
	if act_left <= 0.0:
		start("stalk", 1.5)

# --- WHO GOT CAUGHT ---

func net_landed():
	# The net doesn't care who's under it. It can catch you, or his own friends
	if under_net(player):
		player.get_netted(6)
		if player.net_left > 0 and not player.has_meta("netted_before"):
			# Only explains it the first time
			player.set_meta("netted_before", true)
			get_tree().call_group("run", "show_banner", "Stuck!", "Click to chew your way out", 1.6)
	for enemy in Juice.get_enemies():
		if under_net(enemy) and not enemy.dead:
			enemy.daze(3.0)

func hit_above(push: Vector2):
	# Slams and spins push hard enough to shake him off the ceiling
	if push.length() < 600.0:
		return
	get_tree().call_group("style", "on_move", "hang")
	fall()
	daze(2.4)
	start("hang", 0.5)
