extends CharacterBody2D
# What every part of the player shares: its settings, and the small helpers.
# It is one part of character_body_2d.gd. The parts stack up, and this one can use everything in the parts before it.

const Flair := preload("res://Scripts/Body/flair.gd")
const Acting := preload("res://Scripts/Player/acting.gd")
const Jaws := preload("res://Scripts/Player/jaws.gd")
const EYE_SHINE := Color("c8ffd8")
const GOLD := Color("ffd24a")

@export var max_speed := 300.0
@export var accel := 3000.0
@export var friction := 3600.0
@export var turn_accel := 6000.0

@export var dodge_speed := 1100.0
@export var dodge_time := 0.2
@export var dodge_cooldown := 0.45

@export var bite_damage := 1
@export var bite_time := 0.1
@export var bite_cooldown := 0.3

@export var tap_time := 0.15
@export var charge_time := 0.6
@export var charged_damage := 3
@export var lunge_near := 150.0
@export var lunge_far := 340.0

@onready var sprite: Node2D = $Body/Look
var rest_color := Color("c08a56")
@onready var rest_scale := sprite.scale
@onready var rest_position := sprite.position
@onready var rest_rotation := sprite.rotation
var ghost_wait := 0.0
var dust_wait := 0.0
var step_time := 0.0

var bite_left := 0.0
var cooldown_left := 0.0
var buffer_left := 0.0
var lunge_left := 0.0
var already_hit := []

var charging := false
var held_time := 0.0
var charge := 0.0
var current_damage := 1

var dodge_left := 0.0
var dodge_wait := 0.0
var dodge_buffer := 0.0
var dodge_direction := Vector2.RIGHT

# --- ATTACKS ---

var after_dodge := 0.0
var lunge_hit := false
var charge_need := 0.6

# --- SPIN ATTACKS ---

var sweep_left := 0.0
var sweep_hit := []
var slam_left := 0.0

# --- MORE MOVES ---

const Bristle := preload("res://Scripts/Attacks/bristle.gd")
var counter_left := 0.0

# --- MIXED MOVES ---
# Sweep + Bristles = Bristle Storm.   Slam + Bristles in the air = Needle Rain.
# Web + Sweep = Wrecking Ball.        Web + Dodge = Zip.

var web_out
var swinging := false

# --- STYLE POWERS ---
# style.gd fills these in every frame, based on your rank

var rank := 0
var rage := 0
var rank_color := Color("e8dcc0")
var style_speed := 1.0
var style_move := 1.0

# --- ITEM POWERS ---
# items.gd and room.gd change these

var kind := "wolf"
var bonus_damage := 0
var rush := 1.0
var rush_damage := 0
var ground_slow := 1.0
var slippery := false
var body_size := 1.0
var web_damage := 1
var two_way := false
var quake := false
var crunched := false
var hits_taken := 0

# --- CHARGE COSTS ---

var recover_left := 0.0

# --- HELPERS ---

func set_tint(color: Color, amount: float):
	sprite.material.set_shader_parameter("tint", color)
	sprite.material.set_shader_parameter("amount", amount)

# Everything that has to be cut short before a new move can start
func stop_moving():
	lunge_left = 0.0
	dodge_left = 0.0
	bite_left = 0.0
	after_dodge = 0.0
	if $Body/Fangs.is_open:
		$Body/Fangs.snap_shut()

func is_busy() -> bool:
	return (recover_left > 0.0 or slam_left > 0.0 or sweep_left > 0.0 or counter_left > 0.0
			or swinging or (lunge_left > 0.0 and not lunge_hit))

func aim_at_enemy(far := 190.0, degrees := 32.0) -> float:
	# If you're aiming close to an enemy, bend the attack toward it
	var aim := (get_global_mouse_position() - global_position).angle()
	var best := deg_to_rad(degrees)
	var result := aim
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var way: Vector2 = enemy.global_position - global_position
		var off := absf(angle_difference(aim, way.angle()))
		if way.length() < far and off < best and not enemy.dead and not enemy.buried:
			best = off
			result = way.angle()
	return result

func shockwave(spot: Vector2, radius: float, damage: int):
	Juice.ring(spot, radius, rank_color)
	Juice.burst(spot, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.9)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var away: Vector2 = enemy.global_position - spot
		if away.length() < radius and not enemy.dead and enemy not in already_hit:
			enemy.take_damage(damage, away.normalized() * 500.0, 0.2)

func get_charge() -> float:
	return clampf((held_time - tap_time) / charge_need, 0.0, 1.0)
func smash_rocks():
	var room = Juice.get_room()
	if room == null:
		return
	for rock in room.boulders.duplicate():
		if global_position.distance_to(rock[0]) < rock[1] + 30.0:
			room.smash_boulder(rock)
			Juice.fire_ring(rock[0], int(rock[1] / 3.0), 500.0, 4, 0.0, 0.0, 1.0)
			get_tree().call_group("style", "on_move", "shrapnel")
func hit_around(radius: float, damage: int, stun: float, name_of_move: String):
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.dead or enemy in sweep_hit:
			continue
		var away: Vector2 = enemy.global_position - global_position
		if away.length() < radius + 16.0 + enemy.girth:
			sweep_hit.append(enemy)
			enemy.take_damage(damage, away.normalized() * 800.0, 0.5)
			enemy.daze(stun)
			get_tree().call_group("items", "on_hit", enemy)
			if name_of_move != "":
				get_tree().call_group("style", "on_move", name_of_move)
	# Spins and Slams cut through bullets. A Counter sends them back
	Juice.wipe_bullets(global_position, radius + 24.0, name_of_move == "")
	for glob in get_tree().get_nodes_in_group("globs"):
		var way: Vector2 = glob.global_position - global_position
		if way.length() < radius + 16.0:
			glob.reflect(way)
	for cocoon in get_tree().get_nodes_in_group("breakables"):
		var out: Vector2 = cocoon.global_position - global_position
		if out.length() < radius + 16.0:
			cocoon.take_damage(damage, out.normalized() * 400.0)

func shoot_hair(way: Vector2, kind: String, life: float):
	var hair := Bristle.new()
	hair.way = way
	hair.kind = kind
	hair.life = life
	hair.damage = 1 + extra()
	hair.color = rank_color
	hair.position = global_position + way * 36.0
	get_tree().current_scene.add_child(hair)

func has_catch() -> bool:
	return is_instance_valid(web_out) and web_out.is_holding()

func extra() -> int:
	return rage + bonus_damage + rush_damage

func stretch_along(direction: Vector2, amount: float) -> Vector2:
	var local := direction.rotated(-$Body.rotation)
	var side := local.x * local.x - local.y * local.y
	return Vector2(1.0 + amount * side, 1.0 - amount * side)
