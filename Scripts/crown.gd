extends Node2D
# Regius's crown. It floats over his head on a spring, so it trails behind
# when he moves, flies up when his guard breaks, and falls off when he dies.

const PICTURE := "res://Assets/Sprites/Enemies/Elites/Regius Crown.png"

@export var float_height := 46.0   # how far above his head it hovers
@export var sit_forward := 18.0    # how far toward his face it sits
@export var stiffness := 150.0     # lower = lazier, trails behind more
@export var damping := 13.0        # lower = wobblier

const REST := 20.0                 # how high its middle sits when it lies on the floor

var wearer
var speed := Vector2.ZERO
var time := 0.0
var sprite: Sprite2D

# Once it's off his head
var fallen := false
var lift := 0.0
var lift_speed := 0.0
var spin_speed := 0.0
var knock := 0.0
var was_broken := false

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	z_index = 3
	material = Juice.bright
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sprite = Sprite2D.new()
	sprite.use_parent_material = true
	sprite.scale = Vector2(2, 2)
	if ResourceLoader.exists(PICTURE):
		sprite.texture = load(PICTURE)
	add_child(sprite)
	if is_instance_valid(wearer):
		position = get_seat()

func get_seat() -> Vector2:
	var forward := Vector2.RIGHT.rotated(wearer.get_node("Body").rotation)
	return wearer.global_position + forward * sit_forward

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	time += delta
	if fallen:
		fall(delta)
		return
	if not is_instance_valid(wearer) or wearer.dead:
		drop()
		return

	# A spring pulls it to his head. The floor position trails, the height bobs
	speed += ((get_seat() - position) * stiffness - speed * damping) * delta
	position += speed * delta

	# His guard breaking knocks it into the air
	if wearer.elite_broken and not was_broken:
		knock = 260.0
		spin_speed = 14.0
	was_broken = wearer.elite_broken
	lift = maxf(lift + knock * delta, 0.0)
	knock -= 900.0 * delta
	if lift <= 0.0:
		knock = 0.0
		spin_speed = 0.0
	var bob := sin(time * 3.2) * 3.0
	sprite.position = Vector2(0, -wearer.height - float_height - lift - bob)

	# It leans into its own movement, and spins while it's in the air
	if lift > 0.0:
		sprite.rotation += spin_speed * delta
	else:
		sprite.rotation = lerp_angle(sprite.rotation, clampf(speed.x * 0.0011, -0.5, 0.5), 1.0 - exp(-10.0 * delta))

func bounce(amount: float):
	# Every landing pops it off his head for a moment
	if lift <= 0.0:
		knock = 190.0 * amount
		lift = 1.0
		spin_speed = randf_range(-2.4, 2.4) * amount

func drop():
	# Its king is dead
	fallen = true
	lift = -sprite.position.y
	lift_speed = 330.0
	speed = speed.limit_length(120.0) + Vector2.RIGHT.rotated(randf() * TAU) * 90.0
	spin_speed = 11.0 if speed.x > 0.0 else -11.0

func fall(delta: float):
	lift_speed -= 1100.0 * delta
	lift += lift_speed * delta
	position += speed * delta
	sprite.rotation += spin_speed * delta
	if lift <= REST:
		lift = REST
		if absf(lift_speed) < 110.0:
			# It comes to rest tipped on its side
			sprite.rotation = 0.35 * signf(spin_speed)
			sprite.position = Vector2(0, -REST)
			z_index = 0
			set_physics_process(false)
			return
		lift_speed = absf(lift_speed) * 0.5
		speed *= 0.55
		spin_speed *= 0.6
		Juice.play("hit", 2.4, -8.0)
		Juice.burst(position, Vector2.UP, 5, Color.LIGHT_GRAY, 180.0, 0.3)
	sprite.position = Vector2(0, -lift)
