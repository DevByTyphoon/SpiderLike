extends "res://Scripts/Player/player_aim.gd"
# Bites, lunges, and the big charged bite.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SPRINT ---

var from_sprint := 0.0            # just stopped sprinting, so attacks still count

# --- ATTACKS ---
# Every quick attack is one row in this table:
#   extra  = damage on top of bite_damage      big  = size of the slash and hitbox
#   push   = how far it knocks enemies back    lunge = how fast it throws you forward
#   time   = how long it can hit               wait = time before the next attack
const MOVES := {
	"bite": {"extra": 0, "big": 1.0, "push": 260.0, "lunge": 380.0, "time": 0.1, "wait": 0.2, "twist": 9.0},
	"snap": {"extra": 0, "big": 1.1, "push": 260.0, "lunge": 420.0, "time": 0.1, "wait": 0.2, "twist": -9.0},
	"crunch": {"extra": 1, "big": 1.7, "push": 750.0, "lunge": 640.0, "time": 0.14, "wait": 0.36, "twist": 0.0},
	"rip": {"extra": 1, "big": 1.5, "push": 220.0, "lunge": 1250.0, "time": 0.2, "wait": 0.24, "twist": 5.0},
}
const PERFECT_TIME := 0.16
const CHAIN := ["bite", "snap", "crunch"]
var perfect_left := 0.0

func update_bite(delta):
	cooldown_left -= delta
	buffer_left -= delta
	charge_buffer -= delta
	bite_left -= delta
	rip_left -= delta
	after_dodge -= delta
	combo_left -= delta
	momentum_left -= delta
	if combo_left <= 0.0:
		combo = 0

	# Pressing attacks right away. Keep holding and it charges a big one
	if Input.is_action_just_pressed("bite") and recover_left <= 0.0 and aiming == "":
		buffer_left = 0.18
		charging = true
		held_time = 0.0
		perfect_left = 0.0
		charge_need = charge_time * (0.4 if momentum_left > 0.0 else 1.0)
	if charging:
		var before := get_charge()
		held_time += delta
		perfect_left -= delta
		if before < 1.0 and get_charge() >= 1.0:
			perfect_left = PERFECT_TIME
		if not Input.is_action_pressed("bite"):
			charging = false
			if get_charge() > 0.0:
				charge = get_charge()
				charge_buffer = 0.2

	var ready_to_bite: bool = cooldown_left <= 0.0 and not is_busy() and not $Body/Fangs.is_open
	if ready_to_bite and charge_buffer > 0.0:
		start_charged_bite()
	elif ready_to_bite and buffer_left > 0.0:
		if dodge_left > 0.0 or after_dodge > 0.0 or from_sprint > 0.0:
			start_move("rip")
		else:
			start_move(CHAIN[combo])

	if bite_left > 0.0:
		for body in $Body/BiteArea.get_overlapping_bodies():
			if body.has_method("take_damage") and body not in already_hit:
				already_hit.append(body)
				var forward := Vector2.RIGHT.rotated($Body.rotation)
				body.take_damage(current_damage, forward * move_push, charge)
				$Body/Fangs.snap_shut()
				# Cocoons can be bitten too, but only enemies count for the rest
				if not body.is_in_group("enemies"):
					continue
				$Body/Fangs.blood = 1.0
				get_tree().call_group("style", "on_move", move)
				get_tree().call_group("items", "on_hit", body)
				acting.on_bite_hit(move)
				if move in ["charge", "zip"]:
					Juice.play("bite", 0.75, 2.0)
					on_lunge_hit()
				if move == "crunch" and not crunched:
					crunched = true
					Juice.shake(0.6)
					if rank >= 2 or quake:
						shockwave(global_position + forward * 60.0, 150.0, 1)
	elif $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()
		recover_left = miss_penalty
		charging = false

func start_move(new_move: String):
	stop_moving()
	var info: Dictionary = MOVES[new_move]
	move = new_move
	charge = 0.0
	buffer_left = 0.0
	crunched = false
	already_hit.clear()
	current_damage = bite_damage + int(info.extra) + extra()
	move_push = info.push
	bite_left = info.time
	cooldown_left = info.wait * (bite_cooldown / 0.3) * style_speed
	$Body/BiteArea.scale = Vector2.ONE * info.big

	$Body.rotation = aim_at_enemy()
	var forward := Vector2.RIGHT.rotated($Body.rotation)
	velocity = velocity * 0.35 + forward * info.lunge
	after_dodge = 0.0
	dodge_left = 0.0

	if new_move == "rip":
		velocity = forward * info.lunge
		rip_left = info.time + 0.05
		lunge_left = 0.16
		combo = 1
	else:
		combo = (combo + 1) % CHAIN.size()
	combo_left = 0.65

	# Body language: twist one way, then the other, then throw everything in
	twist_speed = info.twist * 1.7
	kick_speed = 160.0 * info.big
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = signf(info.twist) if new_move != "rip" else 0.0
	$Body/Fangs.rotation = info.twist * 0.035
	$Body/Fangs.open_wide((info.big - 1.0) / 0.7)
	$Body/Fangs.snap_shut()
	if new_move == "crunch":
		sprite.scale = rest_scale * Vector2(1.6, 0.65)
		Juice.play("swing", 0.75, -10.0)
		Juice.play("bite", 0.7, 2.0)
	else:
		sprite.scale = rest_scale * Vector2(1.3, 0.8)
		Juice.play("swing", 1.2, -14.0)
		Juice.play("bite", {"bite": 1.0, "snap": 1.12, "rip": 0.85}[new_move])

func start_charged_bite():
	stop_moving()
	move = "charge"
	perfect = perfect_left > 0.0
	perfect_left = 0.0
	charge_buffer = 0.0
	buffer_left = 0.0
	already_hit.clear()
	lunge_hit = false
	current_damage = roundi(lerpf(bite_damage, charged_damage, charge)) + extra()
	if perfect:
		current_damage += 2
		get_tree().call_group("items", "on_perfect")
	move_push = lerpf(300.0, 700.0, charge)
	cooldown_left = 0.1
	$Body/BiteArea.scale = Vector2.ONE * lerpf(1.1, 1.6, charge)

	$Body.rotation = aim_at_enemy(get_lunge_distance() + 80.0, 14.0)
	lunge_way = Vector2.RIGHT.rotated($Body.rotation)
	lunge_total = lerpf(0.16, 0.26, charge)
	lunge_left = lunge_total
	lunge_pace = get_lunge_distance() / lunge_total
	bite_left = lunge_total + 0.03
	combo = 2
	combo_left = lunge_left + 0.7

	Juice.play("swing", 0.6 if perfect else 0.8, -4.0)
	Juice.shake(0.7 if perfect else 0.35)
	Juice.burst(global_position, -lunge_way, 24, Color.LIGHT_GRAY, 28.0, 1.4)
	Juice.streaks(global_position, lunge_way, get_lunge_distance(), GOLD if perfect else rank_color)
	if perfect:
		Juice.ring(global_position, 90.0, GOLD)
		Juice.play("kill", 1.8, -6.0)
	sprite.scale = rest_scale * Vector2(lerpf(1.3, 1.9, charge), lerpf(0.8, 0.5, charge))
	$Body/Legs.strike = 1.0
	$Body/Legs.strike_side = 0.0
	$Body/Fangs.rotation = 0.0
	$Body/Fangs.open_wide(charge)

func on_lunge_hit():
	# Landing it opens you up to act right away, and the next charge is quick
	lunge_hit = true
	momentum_left = 1.4
	dodge_wait = 0.0
	Juice.shake(0.5)

func get_lunge_distance() -> float:
	return lerpf(lunge_near, lunge_far, charge) * (1.25 if perfect_left > 0.0 or perfect else 1.0)

# --- LOOKS ---

var twist_speed := 0.0

# --- CHARGE COSTS ---

@export var charge_move := 0.35
@export var miss_penalty := 0.3
