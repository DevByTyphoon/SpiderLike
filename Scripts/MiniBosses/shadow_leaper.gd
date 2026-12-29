extends Node2D
# A shadow copy that Regius throws at you. It lands just as hard as he does.

var from := Vector2.ZERO
var to := Vector2.ZERO
var wait := 0.2         # hangs on him until he leaps
var leap_time := 0.35
var radius := 60.0
var peel := Vector2.ZERO   # where it steps out to before it leaps

# It borrows his body and his legs
const EnemyActing := preload("res://Scripts/Misc/enemy_acting.gd")
var look: Node2D
var sprite: Node2D
var legs: Node2D
var acting

# enemy_acting.gd reads these to pick a pose
var velocity := Vector2.ZERO
var creep_speed := 200.0
var crouch_time := 0.2
var state := 1             # 1 = crouching, 2 = leaping
var state_left := 0.0
var rest_scale := Vector2.ONE
var rest_position := Vector2.ZERO
var rest_rotation := 0.0
var time := 0.0
# Shadows don't do stunts or get stunned, but enemy_acting.gd still asks
var hip_squash := Vector2.ONE
var kick_size := 1.6
var flopping := false
var flop_age := 0.0
var kicking := false
var tuck := 0.0
var flare := 0.0

func _ready():
	add_to_group("shots")
	z_index = 2
	position = from
	crouch_time = wait
	state_left = wait
	if sprite != null:
		sprite.name = "Look"
		sprite.position = rest_position
		sprite.scale = rest_scale
		sprite.rotation = rest_rotation
		look = Node2D.new()
		look.rotation = (to - from).angle()
		look.modulate = Color(0.75, 0.35, 1.3, 0.0)
		look.add_child(legs)
		look.add_child(sprite)
		acting = EnemyActing.new(self, "jumper")
		legs.acting = acting
		add_child(look)
	reset_physics_interpolation()

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	time += delta
	var flown := clampf((time - wait) / leap_time, 0.0, 1.0)
	# Peels off him first, then leaps
	var out := clampf(time / maxf(wait, 0.01), 0.0, 1.0)
	position = (from + peel * smoothstep(0.0, 1.0, out)).lerp(to, flown)
	if look != null:
		state = 2 if flown > 0.0 else 1
		state_left = leap_time * (1.0 - flown) if flown > 0.0 else wait - time
		acting.update(delta)
		sprite.scale = rest_scale * acting.size * (Vector2(1.35, 0.7) if state == 2 else Vector2(0.8, 1.2))
		sprite.position = rest_position + acting.move
		sprite.rotation = rest_rotation + acting.turn
		look.position = Vector2(0, -90.0 * sin(PI * flown))
		look.modulate.a = 0.75 if flown > 0.0 else 0.6 * out
	if flown < 1.0:
		return
	Juice.land(position)
	Juice.fire_ring(position, 8, 170.0, 2, randf() * TAU, 0.0, 3.0)
	var player = get_tree().get_first_node_in_group("player")
	if player != null and player.height <= 0.0:
		var away: Vector2 = player.global_position - position
		if away.length() < radius:
			player.take_hit(1, away.normalized() * 500.0)
	queue_free()
