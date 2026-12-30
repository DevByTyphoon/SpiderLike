extends "res://Scripts/Enemies/brain_base.gd"
# The dewdrop spider's body: sneaking, stealing your webs, and getting away with it.
# Its brain is in dewdrop_spider.gd. The top of brain_base.gd lists what every brain can use.
#
# What only it can do:
#   can_steal()       true if it's close enough, and you have any webs
#   steal()           grabs some and stuffs them in its bag
#   carrying          how many of your webs it has
#   escape()          climbs away on a thread. If it makes it, your webs are gone
#   get_away_spot()   a good place to run to, far from you
# Kill it and you get them all back, and two more.
#
# Acts with their own animation:
#   "sneak"   tiptoes, and turns nearly see-through
#   "run"     legs so fast they blur, with the bag bouncing behind it

const PICTURE := "res://Assets/Sprites/Enemies/Dewdrop Spider/Dewdrop Spider"
const BAG := "res://Assets/Sprites/Enemies/Dewdrop Spider/Web Bundle.png"
const SHINE := Color("e8f2fa")
const LEAVE_TIME := 0.9

@export var most_webs := 4         # how many it can carry
@export var steal_range := 38.0

var carrying := 0
var leaving := 0.0
var seen := 1.0
var time := randf() * 10.0
var bag_at := Vector2.ZERO
var bag_speed := Vector2.ZERO
var bag_pop := 0.0
var trail_wait := 0.0
var bag_node: Node2D
var bag_picture: Texture2D

func _init():
	super()
	acts = "dewdrop"
	max_health = 1
	body_size *= 1.2
	creep_speed = 170.0
	shadow_size = 15.0
	normal_color = SHINE
	eye_spots = [Vector2(2.5, -1.5), Vector2(2.5, 1.5)]
	eye_shine = Color("ff5a8a")

func _ready():
	super()
	wear(PICTURE)
	bag_picture = load(BAG)
	bag_at = global_position
	bag_node = Node2D.new()
	bag_node.material = Juice.bright
	bag_node.draw.connect(paint_bag)
	add_child(bag_node)

# --- THINGS THE BRAIN CAN DO ---

func get_run():
	return get_tree().get_first_node_in_group("run")

func can_steal() -> bool:
	var run = get_run()
	if carrying > 0 or player == null or player.height > 0.0 or run == null or run.webs <= 0:
		return false
	return player.global_position.distance_to(global_position) < steal_range

func steal() -> bool:
	if not can_steal():
		return false
	var run = get_run()
	carrying = mini(run.webs, most_webs)
	run.webs -= carrying
	bag_at = player.global_position
	bag_pop = 1.0
	Juice.play("cant_afford", 1.3)
	Juice.shake(0.25)
	Juice.burst(player.global_position, Vector2.UP, 14, SHINE, 180.0, 0.9)
	return true

func escape():
	if leaving <= 0.0:
		leaving = LEAVE_TIME
		velocity = Vector2.ZERO
		Juice.play("swing", 1.8)

func get_away_spot() -> Vector2:
	# Whichever corner is the furthest from you
	var best := global_position
	var far := -1.0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var spot := keep_inside(corner * 9000.0, 70.0)
		if absf(spot.x) > 5000.0:
			spot = global_position - (player.global_position - global_position).normalized() * 400.0
		var gap := spot.distance_to(player.global_position) - spot.distance_to(global_position) * 0.35
		if gap > far:
			far = gap
			best = spot
	return best

# --- GETTING HIT ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	leaving = 0.0
	super(amount, push, charge)
	if dead:
		bag_node.visible = false
		var run = get_run()
		if run != null and run.has_method("drop"):
			for i in (carrying + 2 if carrying > 0 else 0):
				run.drop("web", global_position)
		carrying = 0

# --- EVERY FRAME ---

func is_busy() -> bool:
	return leaving > 0.0

func body_step(delta: float):
	time += delta
	bag_pop = move_toward(bag_pop, 0.0, delta * 3.0)
	var goal := global_position + Vector2.LEFT.rotated($Body.rotation) * 40.0
	bag_speed += ((goal - bag_at) * 240.0 - bag_speed * 13.0) * delta
	bag_at += bag_speed * delta
	if leaving > 0.0:
		velocity = Vector2.ZERO
		leaving -= delta
		if leaving <= 0.0:
			# Gone, and so are your webs
			dead = true
			Juice.burst(global_position, Vector2.UP, 10, SHINE, 60.0, 0.8)
			queue_free()
			return
	var goal_seen := 0.26 if act == "sneak" and state != State.REST and leaving <= 0.0 else 1.0
	seen = move_toward(seen, goal_seen, delta * 3.0)
	trail_wait -= delta
	if carrying > 0 and trail_wait <= 0.0 and velocity.length() > 60.0:
		trail_wait = 0.06
		Juice.ember(bag_at + Vector2(randf_range(-9, 9), randf_range(-9, 9)), SHINE)
	bag_node.queue_redraw()

func after_look(_delta: float):
	$Body.modulate.a = seen
	if leaving > 0.0:
		# Up and away
		var part := 1.0 - leaving / LEAVE_TIME
		var up := part * part
		$Body.position.y -= 230.0 * up
		$Body.scale *= 1.0 + 0.5 * up
		$Body.modulate.a = 1.0 - smoothstep(0.5, 1.0, part)
		$Body.z_index = 3
	elif act == "sneak" and velocity.length() > 15.0:
		# Every step is way too careful
		$Body.position.y -= 6.0 * absf(sin(time * 7.0))
	if act == "run" and velocity.length() > 60.0:
		$Body.scale *= Vector2(1.14, 0.9)

func paint_bag():
	if carrying <= 0 or dead:
		return
	var lift := Vector2.ZERO
	var fade := 1.0
	if leaving > 0.0:
		var part := 1.0 - leaving / LEAVE_TIME
		lift = Vector2(0, -230.0 * part * part)
		fade = 1.0 - smoothstep(0.5, 1.0, part)
	var spot := bag_at - global_position + lift
	spot.y -= 5.0 * absf(sin(time * 19.0)) * minf(velocity.length() / 120.0, 1.0)
	bag_node.draw_line($Body.position, spot, Color(SHINE, 0.9 * fade), 2.0)
	if leaving > 0.0:
		bag_node.draw_line($Body.position, $Body.position + Vector2(0, -300), Color(SHINE, 0.7 * fade), 2.0)
	var size := Vector2.ONE * (26.0 + 4.5 * carrying) * (1.0 + 0.5 * bag_pop)
	bag_node.draw_texture_rect(bag_picture, Rect2(spot - size / 2.0, size), false, Color(1, 1, 1, fade))

func show_stun(age: float, left: float, _delta: float):
	# Wobbles like a drop of water that just landed
	show_view("")
	var much := exp(-1.6 * age) * minf(left / 0.2, 1.0) + 0.18
	var wave := sin(age * 25.0)
	$Body.scale *= Vector2(1.0 + 0.36 * wave * much, 1.0 - 0.36 * wave * much)
	if age < 0.03:
		Juice.burst(global_position, Vector2.UP, 9, SHINE, 180.0, 0.7)

# --- THE SHOW ---

func get_show() -> Array:
	return [["sneak", 2.4], ["steal", 0.4], ["run", 1.8], ["walk", 1.0]]

func show_act(which: String, _to_player: Vector2):
	if which == "steal":
		# Only pretending, so it doesn't take anything
		carrying = 0 if carrying > 0 else 3
		bag_pop = 1.0

func show_off(to_player: Vector2, delta: float):
	super(to_player, delta)
	if act == "sneak":
		face(to_player, delta)
		walk(to_player, 60.0, delta)
	elif act == "run":
		face(-to_player, delta)
		walk(to_player.orthogonal() - to_player * 0.4, 260.0, delta)
