extends "res://Scripts/Enemies/jumping_spider.gd"
# What every spider with its own brain file shares.
#
# Each of them comes in two files:
#   something_base.gd     the body: the art, the special moves, and getting hurt
#   something_spider.gd   the brain: what it does, and when. That's the fun part
#
# Every brain can use:
#   act, act_left            what it's doing right now, and how many seconds are left
#   start("aim", 0.8)        switches to doing something new, for that many seconds
#   progress()               how far along it is, from 0.0 to 1.0
#   face(way, delta)         turns to look somewhere
#   walk(way, speed, delta)  heads that way, without bumping into friends
#   stop(delta)              slows down until it's standing still
#   bite_near(40.0)          bites you if you're that close. Tells you if it worked
#   daze(1.5)                stuns it for that long
#
# Until there's a think() in the brain file, it shows off its animations, one after another.

var act := "walk"
var act_left := 1.0
var act_total := 1.0
var no_slide := false      # true while the body moves itself, like when it's flying
var showing := -1          # where it is in the show

func _init():
	packs = false

# --- THE BRAIN ---

func think(to_player: Vector2, delta: float):
	show_off(to_player, delta)   # the brain file replaces this

func start(new_act: String, seconds: float):
	act = new_act
	act_left = seconds
	act_total = maxf(seconds, 0.01)
	on_start(new_act)

func progress() -> float:
	return clampf(1.0 - act_left / act_total, 0.0, 1.0)

func walk(way: Vector2, speed: float, delta: float):
	var goal := way.normalized() + spread_out() * 0.5
	velocity = velocity.move_toward(goal.limit_length(1.0) * speed, 1400.0 * delta)

func stop(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 2200.0 * delta)

func bite_near(far: float) -> bool:
	if player == null or player.height > 0.0:
		return false
	var gap: Vector2 = player.global_position - global_position
	if gap.length() > far:
		return false
	if player.take_hit(2 if champion else 1, gap.normalized() * 600.0):
		$Body/Fangs.open_wide(0.4)
		$Body/Fangs.blood = 1.0
		$Body/Fangs.snap_shut()
		return true
	return false

func keep_inside(spot: Vector2, margin := 40.0) -> Vector2:
	var room = Juice.get_room()
	if room == null or not ("half" in room):
		return spot
	var limit: Vector2 = room.half - Vector2(margin, margin)
	return spot.clamp(-limit, limit)

# --- THE SHOW ---

func get_show() -> Array:
	return []   # each body lists its own: [["aim", 1.0], ["walk", 1.0]]

func show_off(to_player: Vector2, delta: float):
	var acts_to_show := get_show()
	if acts_to_show.is_empty():
		return
	if act == "walk":
		face(to_player, delta)
		walk(to_player if to_player.length() > 220.0 else to_player.orthogonal(), creep_speed * 0.7, delta)
	else:
		stop(delta)
	if act_left <= 0.0:
		showing = (showing + 1) % acts_to_show.size()
		start(acts_to_show[showing][0], acts_to_show[showing][1])
		show_act(act, to_player)

func show_act(_which: String, _to_player: Vector2):
	pass

# --- HOW THE BODY RUNS ---

func on_start(_new_act: String):
	pass

func is_busy() -> bool:
	return false   # true = the brain waits, because the body is in the middle of something

func body_step(_delta: float):
	pass   # before it moves

func after_look(_delta: float):
	pass   # after the normal look is worked out

func _physics_process(delta):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)
	if rise(delta):
		return
	state_left -= delta
	if state == State.REST:
		velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
		if state_left <= 0.0:
			change_state(State.CREEP, 0.0)
	elif not is_busy():
		act_left -= delta
		think(player.global_position - global_position, delta)
	no_slide = false
	body_step(delta)
	if dead:
		return
	if not no_slide:
		move_and_slide()
	update_look(delta)
	after_look(delta)
	queue_redraw()

func stunts(_delta: float):
	pass

func start_flop():
	# None of these have extra pictures, so show_stun() does it all
	flopping = true
	flop_age = 0.0

func is_committed() -> bool:
	return false

func is_deadly() -> bool:
	return false

func _draw():
	if not dead:
		paint_stars()
