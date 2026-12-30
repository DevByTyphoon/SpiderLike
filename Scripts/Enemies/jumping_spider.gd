extends CharacterBody2D

const Flair := preload("res://Scripts/Body/flair.gd")
const Room := preload("res://Scripts/Misc/room.gd")
const EnemyActing := preload("res://Scripts/Misc/enemy_acting.gd")
const Views := preload("res://Scripts/Body/views.gd")

enum State { CREEP, CROUCH, LEAP, REST }

@export var max_health := 3
@export var creep_speed := 110.0
@export var leap_range := 300.0
@export var crouch_time := 0.5
@export var lock_time := 0.2
@export var leap_time := 0.42
@export var leap_far := 340.0
@export var leap_high := 90.0
@export var land_radius := 56.0
@export var rest_time := 0.7

@onready var sprite: Node2D = $Body/Look
var normal_color := Color("d0342c")
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_rotation := sprite.rotation
@onready var health := max_health

var player: Node2D
var state := State.CREEP
var state_left := 0.0
var flash_left := 0.0
var ghost_wait := 0.0
var step_time := 0.0
var dead := false

var eye_spots := [Vector2(9.5, -3.5), Vector2(9.5, 3.5)]
var eye_shine := Color("ff5040")
var flair: Node2D
var acts := "jumper"      # which set of poses it uses in enemy_acting.gd
var acting
var size_speed := Vector2.ZERO
var body_size := randf_range(0.92, 1.1)
var strafe := 1.0 if randf() < 0.5 else -1.0
var rising := RISE_TIME
var drip_wait := 0.0
var champion := false
# Every stun in a row works less, so nothing can be stunned forever
var resist := 1.0
var packs := true  # joins in on pack attacks
var pack_offset := Vector2.ZERO
# Mini bosses. They can't be stunned or interrupted until their guard breaks
var elite := false
var elite_full := 1
var elite_guard := 4
var elite_cracks := 0
var elite_phase := 1     # 2 once they're below half health
var elite_broken := false

# Big enemies change these
var heavy := false       # webs pull you to it, not it to you
var girth := 0.0         # extra size, for things that hit by distance
var shadow_size := 24.0
var bulk := 1            # how much each point of extra health counts
var buried := false  # hiding under a trapdoor
var height := 0.0
var leap_from := Vector2.ZERO
var leap_to := Vector2.ZERO
var marker

const RISE_TIME := 0.4

func _ready():
	add_to_group("enemies")
	material = Juice.bright
	collision_layer = 2
	collision_mask = 7
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	$HitArea.collision_layer = 0
	$HitArea.collision_mask = 1
	set_circle($CollisionShape2D, 16.0)
	set_circle($HitArea/CollisionShape2D, 18.0)
	$Body/Fangs.position = Vector2(24, 0)
	$Body/Fangs.tint = Color("ff4030")

	sprite.material = Juice.flash_paint()
	for part in sprite.get_children():
		part.use_parent_material = true

	flair = Flair.new()
	$Body.add_child(flair)
	flair.setup(sprite, eye_spots, eye_shine, true)
	acting = EnemyActing.new(self, acts)
	if Views.ART.has(acts):
		var art: Array = Views.ART[acts]
		add_view("rise", art[0] + " Rise.png", art[1])
		add_view("dive", art[0] + " Dive.png")
		add_view("belly", art[0] + " Belly.png")
	if "acting" in $Body/Legs:
		$Body/Legs.acting = acting
	$Body.scale = Vector2(0.15, 0.15)
	elite_full = max_health
	creep_speed *= randf_range(0.88, 1.12)

	# Champions are big, tough, glow, and drop a pile of webs
	if champion:
		max_health += 5
		health = max_health
		body_size = 1.55
		extra_leaps += 1
		land_radius *= 1.3
		set_circle($CollisionShape2D, 25.0)
		set_circle($HitArea/CollisionShape2D, 28.0)
		$Body.add_child(Room.light(eye_shine, 1.3, 1.1))

func rise(delta) -> bool:
	# Climbing out of the burrow. It can't do anything until it's out
	if rising <= 0.0:
		return false
	rising -= delta
	var out := clampf(1.0 - rising / RISE_TIME, 0.0, 1.0)
	$Body.scale = Vector2.ONE * body_size * maxf(out + sin(out * PI) * 0.25, 0.15)
	velocity = Vector2.ZERO
	return true

func set_circle(shape: CollisionShape2D, radius: float):
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	shape.position = Vector2.ZERO

func wear(picture: String) -> bool:
	# Puts on its own art, if it's been drawn yet
	var found := true
	for part: String in ["Abdomen", "Head"]:
		var file := "%s %s.png" % [picture, part]
		if ResourceLoader.exists(file):
			sprite.get_node(part).texture = load(file)
		else:
			found = false
	return found

# --- OTHER VIEWS ---
# Extra pictures for when it isn't flat on the ground, like diving, rearing up, or hanging.
# show_view("dive") swaps to one, and show_view("") goes back to normal

var views := {}                  # name -> [picture, where its eyes are]
var view := ""
var view_picture: Sprite2D
var hip_squash := Vector2.ONE    # pulls the tops of the legs in, to match the picture

func add_view(view_name: String, file: String, eyes := []):
	if not ResourceLoader.exists(file):
		return
	if view_picture == null:
		view_picture = Sprite2D.new()
		view_picture.use_parent_material = true
		view_picture.visible = false
		sprite.add_child(view_picture)
	views[view_name] = [load(file), eyes]

func show_view(view_name: String, squash := Vector2.ONE):
	if not views.has(view_name):
		view_name = ""
		squash = Vector2.ONE
	hip_squash = squash
	if view_name == view:
		return
	view = view_name
	var flat := view == ""
	sprite.get_node("Abdomen").visible = flat
	sprite.get_node("Head").visible = flat
	if view_picture != null:
		view_picture.visible = not flat
		if not flat:
			view_picture.texture = views[view][0]
	flair.eyes = eye_spots if flat else views[view][1]

func set_tint(color: Color, amount: float):
	sprite.material.set_shader_parameter("tint", color)
	sprite.material.set_shader_parameter("amount", amount)

func _physics_process(delta):
	if dead:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)

	if rise(delta):
		return
	state_left -= delta
	var to_player := player.global_position - global_position
	var forward := Vector2.RIGHT.rotated($Body.rotation)

	match state:
		State.CREEP:
			face(to_player, delta)
			var goal := to_player.normalized()
			if to_player.length() < 150.0:
				goal *= -0.5
			if to_player.length() < 280.0:
				goal += to_player.normalized().orthogonal() * strafe * 0.7
			goal = (goal + spread_out()).limit_length(1.0)
			velocity = velocity.move_toward(goal * creep_speed, 1500.0 * delta)
			if to_player.length() < leap_range and can_leap():
				leaps_left = extra_leaps
				change_state(State.CROUCH, maxf(crouch_time * (1.0 - 0.07 * Juice.heat), lock_time + 0.05))
		State.CROUCH:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left > lock_time:
				face(to_player + player.velocity * aim_ahead, delta)
			elif state_left > 0.0:
				if not $Body/Fangs.is_open:
					$Body/Fangs.open_wide(0.5)
					plan_leap()
			else:
				leap_from = global_position
				change_state(State.LEAP, leap_time)
				Juice.play("swing", 0.7)
				Juice.shake(0.2)
				Juice.burst(global_position, -forward, 14, Color.LIGHT_GRAY, 25.0, 0.8)
		State.LEAP:
			velocity = (leap_to - leap_from) / leap_time
			# It sails over you at the top of the arc, and only hits when it's low
			if height < leap_high * 0.5:
				for body in $HitArea.get_overlapping_bodies():
					if body.has_method("take_hit"):
						chomp(body, forward)
			if state_left <= 0.0:
				velocity = forward * 80.0
				if player.global_position.distance_to(global_position) < land_radius:
					chomp(player, (player.global_position - global_position).normalized())
				close_fangs()
				Juice.land(global_position)
				Juice.shake(0.15)
				splash_bullets()
				sprite.scale = rest_scale * Vector2(0.75, 1.35)
				if state != State.LEAP:
					pass  # it got countered on landing, so it stays stunned
				elif leaps_left > 0:
					leaps_left -= 1
					change_state(State.CROUCH, lock_time + 0.2)
				else:
					change_state(State.REST, rest_time * (1.0 - 0.1 * Juice.heat))
		State.REST:
			velocity = velocity.move_toward(Vector2.ZERO, 2500.0 * delta)
			if state_left <= 0.0:
				change_state(State.CREEP, 0.0)

	move_and_slide()
	update_look(delta)
	queue_redraw()

func change_state(new_state: State, time: float):
	state = new_state
	if new_state != State.REST:
		elite_broken = false
	state_left = time
	collision_mask = 1 if state == State.LEAP else 7
	if state != State.LEAP and is_instance_valid(marker):
		marker.queue_free()

func plan_leap():
	# Pick a landing spot, mark it on the floor, and stick to it
	var way: Vector2 = player.global_position + player.velocity * aim_ahead + pack_offset - global_position
	pack_offset = Vector2.ZERO
	if way.length() < 1.0:
		way = Vector2.RIGHT.rotated($Body.rotation)
	leap_to = global_position + way.normalized() * clampf(way.length(), 110.0, leap_far)
	var room = Juice.get_room()
	if room != null and "half" in room:
		var limit: Vector2 = room.half - Vector2(30, 30)
		leap_to = leap_to.clamp(-limit, limit)
	$Body.rotation = (leap_to - global_position).angle()
	marker = Juice.landing_mark(leap_to, land_radius, lock_time + leap_time)

func chomp(body, direction: Vector2):
	if body.take_hit(2 if champion else 1, direction * 600.0):
		$Body/Fangs.blood = 1.0
		$Body/Fangs.snap_shut()

func face(direction: Vector2, delta: float):
	$Body.rotation = lerp_angle($Body.rotation, direction.angle(), 1.0 - exp(-12.0 * delta))

func close_fangs():
	if $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()

# --- LOOKS ---

func paint_stars():
	if stars_left <= 0.0:
		return
	for i in 3:
		var turn := Time.get_ticks_msec() * 0.007 + TAU * i / 3.0
		var spot := (Vector2(0, -32) + Vector2(cos(turn) * 22.0, sin(turn) * 8.0)) * kick_size
		Juice.dot(self, spot, 4.5, Color("2a1c10"))
		Juice.dot(self, spot, 2.5, Color("ffe27a"))

func _draw():
	if not dead:
		paint_stars()
	if state != State.CROUCH or dead:
		return
	var ready_amount := clampf(1.0 - state_left / crouch_time, 0.0, 1.0)
	var direction := Vector2.RIGHT.rotated($Body.rotation)
	var distance := leap_far * 0.7 * ready_amount
	if state_left <= lock_time:
		distance = leap_to.distance_to(global_position)
	var color := Color.WHITE if state_left <= lock_time else Color.RED
	var spot := 14.0
	while spot < distance:
		Juice.dot(self, direction * spot, 3.0, color)
		spot += 14.0

func update_look(delta):
	acting.update(delta)
	var speed := minf(velocity.length() / creep_speed, 1.0)
	var shape := Vector2.ONE
	var tremble := Vector2.ZERO
	if state == State.CROUCH:
		shape = Vector2(0.7, 1.3)
		tremble = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.0
	elif state == State.LEAP:
		shape = Vector2(1.5, 0.6)
	# A spring, so it overshoots a little. Anything that sets the scale gives it a shove
	shape *= acting.size
	size_speed += ((rest_scale * shape - sprite.scale) * maxf(acting.stiff, 260.0) - size_speed * maxf(acting.damp, 20.0)) * delta
	sprite.scale += size_speed * delta
	sprite.position = rest_position + tremble + acting.move

	step_time += delta * speed
	sprite.rotation = rest_rotation + sin(step_time * 25.0) * 0.05 * speed + acting.turn + acting.yaw

	flash_left -= delta
	var about_to_leap := state == State.CROUCH and state_left <= lock_time
	set_tint(Color.WHITE, 0.85 if flash_left > 0.0 or about_to_leap else 0.0)

	ghost_wait -= delta
	if state == State.LEAP and ghost_wait <= 0.0:
		ghost_wait = 0.03
		Juice.ghost(sprite)

	# Leaps arc through the air, while the shadow stays on the ground
	if state == State.LEAP:
		height = leap_high * sin(PI * clampf(1.0 - state_left / leap_time, 0.0, 1.0))
	else:
		height = move_toward(height, 0.0, 700.0 * delta)
	$Body.position = Vector2(0, -height - acting.hop)
	$Body.scale = Vector2.ONE * body_size * (1.0 + 0.5 * height / leap_high)
	$Body.z_index = 2 if height > 10.0 else 0

	resist = move_toward(resist, 1.0, 0.25 * delta)
	flair.head_turn = acting.head
	flair.tail = acting.tail
	flair.swell = acting.swell
	# At the top two ranks their eyes burn, so you know they're angry
	flair.anger = maxf(Juice.heat - 2, 0) * 0.22
	if state == State.CROUCH:
		flair.anger = maxf(flair.anger, clampf(1.0 - state_left / crouch_time, 0.0, 1.0))

	drip_wait -= delta
	if health == 1 and max_health > 1 and drip_wait <= 0.0 and velocity.length() > 20.0:
		drip_wait = 0.25
		Juice.drip(global_position, normal_color)
	run_stunts(delta)

# --- STUNTS ---
# What makes each spider move like itself. None of it changes what hits you.
# stunts() is for its attacks, and show_stun() is for when it's stunned.
# Every spider has its own version of both. These are the pieces they can use:
#   show_flip(1.0)   head over heels. 1.0 is all the way around, and -1.0 is backward
#   show_roll(1.0)   sideways, like a barrel
#   show_rear()      rears up with its fangs out
#   show_view("dive", Vector2(0.45, 1.0))   back end up in the air
#   acting.yaw       spins the whole spider around, legs and all
#   start_flop()     starts show_stun(), until the stun is over

const KNOCK_TIME := 0.34

var tuck := 0.0          # 1 = legs pulled in tight
var flare := 0.0         # 1 = front legs thrown up in the air
var flopping := false
var flop_age := 0.0
var kicking := false
var knock_left := 0.0    # tumbling from a hard hit
var kick_size := 1.0     # bigger spiders kick bigger
var floppy := true
var stars_left := 0.0

func stunts(_delta: float):
	# The jumping spider hunts like a cat. Low to the ground, then one long stretch
	if state == State.CROUCH:
		var ready_amount := clampf(1.0 - state_left / maxf(crouch_time, 0.05), 0.0, 1.0)
		$Body.scale *= Vector2(1.0 - 0.12 * ready_amount, 1.0 + 0.1 * ready_amount)
	elif state == State.LEAP:
		var flown := clampf(1.0 - state_left / leap_time, 0.0, 1.0)
		$Body.scale *= Vector2(1.0 + 0.3 * sin(PI * flown), 1.0 - 0.14 * sin(PI * flown))
	elif state == State.REST and knock_left > 0.0:
		# A hard hit spins it around on the floor
		acting.yaw = TAU * pow(knock_left / KNOCK_TIME, 2.0)

func show_stun(age: float, left: float, _delta: float):
	# Staggers around, seeing stars. Every spider has its own version of this
	show_view("")
	var much := minf(age / 0.15, 1.0) * minf(left / 0.25, 1.0)
	acting.yaw = 0.55 * sin(age * 5.5) * much
	$Body.position += Vector2(9.0 * sin(age * 5.0), 6.0 * sin(age * 7.5)) * much
	stars_left = 0.05

func run_stunts(delta: float):
	tuck = 0.0
	flare = 0.0
	kicking = false
	acting.yaw = 0.0
	knock_left -= delta
	stars_left -= delta
	if dead or not floppy:
		return
	if flopping and state == State.REST and state_left > 0.0:
		flop_age += delta
		show_stun(flop_age, state_left, delta)
		return
	flopping = false
	show_view("")
	stunts(delta)

func start_flop():
	if floppy and views.has("belly"):
		flopping = true
		flop_age = 0.0

func show_rear():
	show_view("rise", Vector2(0.7, 1.0))
	flare = 1.0

func show_flip(turns: float):
	# The body gets shorter as it tips up, and a new picture takes over at each quarter
	var angle := fposmod(turns, 1.0) * TAU
	var flat := cos(angle)
	var steep := sin(angle)
	if absf(flat) > 0.7:
		show_view("" if flat > 0.0 else "belly")
		$Body.scale.x *= lerpf(0.72, 1.0, (absf(flat) - 0.7) / 0.3) * signf(flat)
	else:
		show_view("dive" if steep > 0.0 else "rise", Vector2(0.45, 1.0))
		$Body.scale *= lerpf(0.95, 1.12, (absf(steep) - 0.7) / 0.3)
	tuck = absf(sin(angle * 0.5))

func show_roll(turns: float):
	var flat := cos(fposmod(turns, 1.0) * TAU)
	show_view("" if flat > 0.0 else "belly")
	$Body.scale.y *= maxf(absf(flat), 0.3)
	tuck = 0.8 * (1.0 - absf(flat))

func show_flop(age: float, left: float):
	# Rolls onto its back, kicks, then flips itself over again just in time
	var turn := 0.5
	var high := 0.0
	if age < 0.22:
		turn = 0.5 * age / 0.22
		high = sin(PI * age / 0.22)
	elif left < 0.24:
		turn = 1.0 - 0.5 * left / 0.24
		high = sin(PI * left / 0.24)
	else:
		kicking = true
	show_roll(turn)
	$Body.position.y -= high * 26.0 * kick_size

# --- HEALTH ---

func take_damage(amount, push := Vector2.ZERO, charge := 0.0):
	if dead:
		return
	# A peacock spider is cheering for it, so it's tougher
	if has_meta("boosted"):
		amount = maxi(roundi(amount * 0.5), 1)
	health -= amount
	if elite and health > 0:
		take_elite_hit(push, charge)
		return

	# Quick bites and needles can't stop an attack that already started.
	# Crunches, spins, slams, lunges, and webs still can
	var light := push != Vector2.ZERO and push.length() < 500.0 and charge < 0.2
	if light and health > 0 and (is_committed() or has_meta("boosted")):
		flash_left = 0.06
		Juice.play("enemy_hit", 1.25, -3.0)
		Juice.burst(global_position, -push.normalized(), 5, normal_color, 30.0, 0.6)
		Juice.freeze(0.03)
		return

	velocity = push
	close_fangs()
	change_state(State.REST, 0.35)
	if push.length() >= 500.0 or charge >= 0.2:
		knock_left = KNOCK_TIME
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	sprite.scale = rest_scale * Vector2(0.6, 1.4)
	Juice.play("enemy_hit", lerpf(1.1, 0.75, charge))
	var count := int(lerpf(6.0, 26.0, charge))
	var spread := lerpf(30.0, 10.0, charge)
	var power := lerpf(0.6, 1.8, charge)
	Juice.burst(global_position, -push.normalized(), count, normal_color, spread, power)

	if health <= 0:
		dead = true
		show_view("")
		queue_redraw()
		$CollisionShape2D.set_deferred("disabled", true)
		Juice.shake(0.8)
		Juice.play("enemy_death", 0.65 if champion else 1.0)
		await Juice.freeze(0.12)
		Juice.burst(global_position, -push.normalized(), count + 15, normal_color, spread, power)
		Juice.corpse($Body, push, $Body/Legs.leg_color, $Body/Legs.outline_color)
		Juice.last_kill = global_position
		get_tree().call_group("player", "on_kill")
		get_tree().call_group("run", "on_enemy_dead", global_position, champion)
		queue_free()
	else:
		Juice.shake(0.3 + 0.1 * amount)
		Juice.freeze(0.04 + 0.01 * amount)
# --- SPACING ---

@export var personal_space := 90.0

func spread_out() -> Vector2:
	var push := Vector2.ZERO
	var here := global_position
	var near := personal_space * personal_space
	for other in Juice.get_enemies():
		if other == self or not is_instance_valid(other):
			continue
		var away: Vector2 = here - other.global_position
		if away.length_squared() < near:
			push += away.normalized() * (1.0 - away.length() / personal_space) * 1.5
	return push
# --- TURNS ---

@export var max_leapers := 2

func can_leap() -> bool:
	var busy := 0
	for other in Juice.get_enemies():
		if is_instance_valid(other) and other != self and other.state in [State.CROUCH, State.LEAP]:
			busy += 1
	return busy < max_leapers + maxi(Juice.heat - 1, 0)
	
# --- HARD MODE ---

@export var aim_ahead := 0.4
@export var extra_leaps := 1
var leaps_left := 0

# --- BULLETS ---

func splash_bullets():
	# Every landing throws out a small ring. A pack leap makes them cross
	var count: int = [4, 6, 8][clampi(int(Juice.settings.difficulty), 0, 2)]
	if champion:
		count = 16
	Juice.fire_ring(global_position, count, 165.0, 1, randf() * TAU, 0.0, 2.4)

# --- MINI BOSSES ---

func take_elite_hit(push: Vector2, charge: float):
	var hard := push.length() >= 500.0 or charge >= 0.2
	flash_left = 0.08
	set_tint(Color.WHITE, 0.85)
	Juice.play("enemy_hit", 0.8 if hard else 1.0)
	Juice.burst(global_position, -push.normalized(), 14 if hard else 6, normal_color, 35.0, 1.1)
	Juice.shake(0.35 if hard else 0.15)
	Juice.freeze(0.05)
	if elite_phase == 1 and health <= elite_full / 2.0:
		elite_phase = 2
		Juice.ring(global_position, 260.0, normal_color)
		Juice.shake(0.8)
		Juice.play("kill", 0.5)
	if hard and not elite_broken:
		elite_cracks += 1
		if elite_cracks >= elite_guard:
			break_elite()

func break_elite():
	elite_cracks = 0
	elite_guard += 1
	close_fangs()
	change_state(State.REST, 1.9)
	start_flop()
	elite_broken = true
	Juice.wipe_bullets(global_position, 420.0)
	Juice.ring(global_position, 180.0, Color("ffd24a"))
	Juice.shake(0.8)
	Juice.freeze(0.12)
	Juice.play("kill", 0.6)

func get_bar() -> Dictionary:
	# What boss_bar.gd shows
	return {
		"left": float(health) / elite_full, "color": normal_color, "notches": [0.5],
		"guard": elite_guard, "whole": 0 if elite_broken else elite_guard - elite_cracks,
	}

# --- STAYING IN THE FIGHT ---

func is_committed() -> bool:
	return state == State.LEAP or (state == State.CROUCH and state_left <= lock_time)

func daze(seconds: float):
	# A stun from one of your moves
	if dead or elite:
		return
	if state != State.REST:
		change_state(State.REST, 0.0)
	# A short stun never cuts a longer one off early
	state_left = maxf(state_left, seconds * resist * (0.5 if champion else 1.0))
	if state_left > 0.6:
		start_flop()
	resist = maxf(resist * 0.5, 0.12)

func join_pack(delay: float, offset: Vector2):
	# waves.gd picks a few spiders to jump you from every side at once
	pack_offset = offset
	leaps_left = 0
	change_state(State.CROUCH, lock_time + 0.4 + delay)
	Juice.ring(global_position, 60.0, Color("ff3030"))

# --- ITEMS ---

func stun(seconds: float):
	if dead:
		return
	if elite:
		break_elite()
		return
	close_fangs()
	change_state(State.REST, seconds)
	if seconds > 0.6:
		start_flop()

func chip(amount: int, color: Color):
	# Damage from poison, zaps, and flies. It hurts without interrupting
	if dead:
		return
	if health <= amount:
		take_damage(amount, Vector2.ZERO, 0.0)
		return
	health -= amount
	flash_left = 0.06
	Juice.burst(global_position, Vector2.UP, 4, color, 180.0, 0.4)

# --- SPIDERLINGS ---

func is_deadly() -> bool:
	return state == State.LEAP and height < leap_high * 0.5 and not dead

func take_nibble(push: Vector2):
	if dead:
		return
	if health <= 1:
		get_tree().call_group("egg", "ignore_next_kill")
		take_damage(1, push)
		return
	health -= 1
	flash_left = 0.08
	Juice.play("hit", 1.8, -12.0)
	Juice.burst(global_position, push.normalized(), 4, normal_color, 40.0, 0.4)
