extends CharacterBody2D
# One spider out of a colony. Dies in one hit, and never comes alone.
# It has no plan of its own. Everything it does comes from swarm.gd.

const PICTURE := "res://Assets/Sprites/Enemies/Social Spider/Social Spider.png"
const RUST := Color("c8502c")

# Other scripts expect every enemy to have these
var max_health := 1
var health := 1
var dead := false
var champion := false
var buried := false
var heavy := false
var packs := false
var girth := 0.0
var bulk := 0          # extra health doesn't count. They always die in one hit
var shadow_size := 10.0
var state := 0
var state_left := 0.0  # stunned while this is above zero
var height := 0.0
var leap_high := 1.0
var max_leapers := 0
var creep_speed := 330.0
var crouch_time := 0.5
var lock_time := 0.2
var rest_time := 0.5
var leap_time := 0.4

var swarm
var player
var rising := 0.35
var time := randf() * 10.0
var sprite: Sprite2D

func _ready():
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 1 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	sprite = Sprite2D.new()
	if ResourceLoader.exists(PICTURE):
		sprite.texture = load(PICTURE)
	sprite.hframes = 2
	sprite.scale = Vector2(0.2, 0.2)
	sprite.material = Juice.flash_paint()
	add_child(sprite)

func _physics_process(delta: float):
	if dead or delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		add_collision_exception_with(player)
	time += delta
	if rising > 0.0:
		rising -= delta
		sprite.scale = Vector2.ONE * 2.0 * clampf(1.0 - rising / 0.35, 0.1, 1.0)
		return
	if state_left > 0.0:
		state_left -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 1800.0 * delta)
		sprite.rotation += 9.0 * delta
		move_and_slide()
		return
	if not is_instance_valid(swarm):
		return

	var facing := velocity
	if swarm.is_charging():
		var wobble: Vector2 = swarm.way.orthogonal() * sin(time * 22.0) * 70.0
		velocity = swarm.way * swarm.get_rush_speed() + wobble
	else:
		var gap: Vector2 = swarm.spot_for(self) - global_position
		var pace: float = creep_speed * swarm.get_hurry()
		velocity = velocity.lerp(gap.normalized() * minf(pace, gap.length() * 8.0), 1.0 - exp(-10.0 * delta))
		var look: Vector2 = swarm.facing_for(self)
		if look != Vector2.ZERO:
			facing = look
	if swarm.is_dangerous() and player.height <= 0.0 and player.global_position.distance_to(global_position) < 25.0:
		player.take_hit(1, velocity.normalized() * 420.0)
	move_and_slide()

	if facing.length() > 1.0:
		sprite.rotation = lerp_angle(sprite.rotation, facing.angle(), 1.0 - exp(-16.0 * delta))
	if velocity.length() > 25.0:
		sprite.frame = int(time * 16.0) % 2
	sprite.material.set_shader_parameter("tint", Color.WHITE)
	sprite.material.set_shader_parameter("amount", 0.75 * swarm.flash)

# --- GETTING HIT ---

func take_damage(_amount, push := Vector2.ZERO, _charge := 0.0):
	if dead:
		return
	dead = true
	health = 0
	Juice.play("enemy_death", randf_range(1.6, 2.0), -8.0)
	Juice.burst(global_position, push.normalized() if push != Vector2.ZERO else Vector2.UP, 8, RUST, 45.0, 0.8)
	Juice.shake(0.1)
	if is_instance_valid(swarm):
		swarm.on_death(global_position, false)
	queue_free()

func chip(amount: int, _color: Color):
	take_damage(amount)

func take_nibble(push: Vector2):
	take_damage(1, push)

func daze(seconds: float):
	state_left = seconds

func stun(seconds: float):
	state_left = seconds

func is_deadly() -> bool:
	return not dead and is_instance_valid(swarm) and swarm.is_dangerous()
