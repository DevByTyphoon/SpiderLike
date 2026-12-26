extends "res://Scripts/Player/player_base.gd"
# Moves made by mixing two others: the bristle storm, the zip, and the Counter.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- ATTACKS ---

var move := ""
var move_push := 300.0
var combo := 0
var combo_left := 0.0
var rip_left := 0.0

var lunge_way := Vector2.RIGHT
var lunge_total := 0.2
var lunge_pace := 0.0
var perfect := false
var momentum_left := 0.0

# --- SPIN ATTACKS ---

var sweep_wait := 0.0
var sweep_time := 0.3
var sweep_turns := 1.0
var sweep_move := "sweep"
var hits_reset := false
var spin := 0.0

# --- MORE MOVES ---

const COUNTER_TIME := 0.32
@export var bristle_cooldown := 2.2
@export var counter_cooldown := 1.5
var bristle_wait := 0.0
var counter_wait := 0.0

# --- MIXED MOVES ---

var storming := false
var storm_wait := 0.0
var raining := false
var since_bristles := 9.0

func start_storm():
	# A Cyclone keeps its dash. A plain sweep turns into a longer spin
	storming = true
	storm_wait = 0.0
	hits_reset = false
	bristle_wait = bristle_cooldown * 1.4 * style_speed
	if sweep_move == "sweep":
		sweep_time = 0.85
		sweep_left = 0.85
		sweep_turns = 4.0
		sweep_wait += 0.5
	Juice.calm(sweep_left + 0.1)
	Juice.shake(0.6)
	Juice.ring(global_position, 240.0, GOLD)
	Juice.play("kill", 1.6, -4.0)

func update_storm(delta):
	storm_wait -= delta
	if delta <= 0.0 or storm_wait > 0.0:
		return
	storm_wait = 0.035
	var way := Vector2.RIGHT.rotated($Body.rotation + spin + randf_range(-0.15, 0.15))
	shoot_hair(way, "storm", 0.3)
	shoot_hair(-way, "storm", 0.3)
	Juice.play("swing", 1.8, -14.0)

func start_zip():
	var prey = web_out.prey
	web_out.queue_free()
	web_out = null
	stop_moving()
	recover_left = 0.0
	glued_until = 0
	charging = false
	var gap: Vector2 = prey.global_position - global_position
	move = "zip"
	charge = 0.6
	perfect = false
	lunge_hit = false
	already_hit.clear()
	current_damage = bite_damage + 2 + extra()
	move_push = 550.0
	cooldown_left = 0.1
	$Body/BiteArea.scale = Vector2.ONE * 1.6
	$Body.rotation = gap.angle()
	lunge_way = gap.normalized()
	lunge_total = clampf(gap.length() / 1700.0, 0.08, 0.3)
	lunge_left = lunge_total
	lunge_pace = gap.length() / lunge_total
	bite_left = lunge_total + 0.05
	rip_left = lunge_total + 0.1
	combo = 2
	combo_left = lunge_total + 0.8
	prey.velocity = Vector2.ZERO
	prey.state_left = 0.8
	sprite.scale = rest_scale * Vector2(1.8, 0.55)
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	$Body/Fangs.rotation = 0.0
	$Body/Fangs.open_wide(0.6)
	Juice.streaks(global_position, lunge_way, gap.length(), Color("f4eee0"))
	Juice.shake(0.35)
	Juice.play("swing", 1.4, -2.0)

func start_counter():
	stop_moving()
	counter_wait = counter_cooldown * style_speed
	counter_left = COUNTER_TIME
	charging = false
	velocity *= 0.3
	sprite.scale = rest_scale * Vector2(0.75, 1.35)
	Juice.play("swing", 1.9, -8.0)

func riposte():
	counter_left = 0.0
	counter_wait = 0.3
	recover_left = 0.0
	dodge_wait = 0.0
	sweep_wait = 0.0
	safe_until = Time.get_ticks_msec() + 700
	combo = 2
	combo_left = 1.2
	momentum_left = 1.4
	sweep_hit.clear()
	sprite.scale = rest_scale * Vector2(1.7, 1.7)
	Juice.play("kill", 1.5)
	Juice.play("hit", 0.7)
	Juice.shake(0.9)
	Juice.freeze(0.16)
	Juice.ring(global_position, 210.0, Color.WHITE)
	Juice.ring(global_position, 130.0, GOLD)
	get_tree().call_group("style", "on_move", "counter")
	get_tree().call_group("items", "on_perfect")
	acting.on_riposte()
	hit_around(210.0, bite_damage + 2 + extra(), 1.4, "")

# --- LOOKS ---

var acting

# --- HEALTH ---

var safe_until := 0

# --- GLUE ---

var glued_until := 0
