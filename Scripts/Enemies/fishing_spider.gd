extends "res://Scripts/Enemies/fishing_base.gd"
# The fishing spider's brain.
# It swims under the ice, breaks through where you're standing, fights, and dives back down.
# Everything you can use in here is listed at the top of fishing_base.gd.
var dashes_left := 3
var dash_way := Vector2.RIGHT
func think(to_player: Vector2, delta: float):
	match act:
		"swim":
			swim(to_player, delta)
		"crack":
			crack()
		"windup":
			windup(to_player, delta)
		"dash":
			dash()
		"tired":
			tired(delta)
			
func swim(to_player: Vector2, delta: float):
	face(to_player, delta)
	var goal := to_player.normalized() * swim_speed
	velocity = velocity.move_toward(goal, 900.0 * delta)
	if to_player.length() < 40.0 or act_left <= 0.0:
		start("crack", 0.8)
		
func crack():
	velocity = Vector2.ZERO
	if act_left <= 0.0:
		break_out()
		Juice.fire_ring(global_position, 15, 100, 1)
		dashes_left = 3
		start("windup", 0.6)
		
func fight(to_player: Vector2, delta: float):
	face(to_player, delta)
	velocity = velocity.move_toward(Vector2.ZERO, 1500.0 * delta)
	if act_left <= 0.0:
		dive()
		start("swim", 4.0)
func windup(to_player: Vector2, delta: float):
	face(to_player, delta)
	velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
	if act_left < 0.2 and not $Body/Fangs.is_open:
		$Body/Fangs.open_wide(.5)
	if act_left <= 0.0:
		dash_way = to_player.normalized()
		start("dash", 0.35)
func dash():
	velocity = dash_way * 650.0
	bite_near(40.0)
	if act_left <= 0.0:
		close_fangs()
		dashes_left -=1
		if dashes_left > 0:
			start("windup", 0.45)
		else:
			Juice.fire_ring(global_position, 15, 100, 1)
			start("tired", 1.5)
func tired(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
	if act_left <= 0.0:
		dive()
		start("swim", 4.0)
func hit_under(push: Vector2):
	var webbed := push == Vector2.ZERO
	var slammed := push.length() > 600.0
	if webbed or slammed:
		get_tree().call_group("style", "on_move", "hooked")
		break_out(false)
		daze(1.5)
		start("tired", 1.0)
