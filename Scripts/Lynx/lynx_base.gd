extends "res://Scripts/Enemies/jumping_spider.gd"
# What every part of the lynx boss shares: her settings, and the small helpers.
# It is one part of lynx_boss.gd. The parts stack up, and this one can use everything in the parts before it.

const Glue := preload("res://Scripts/Attacks/glue.gd")
const Swarm := preload("res://Scripts/Enemies/swarm.gd")
const Bramble := preload("res://Scripts/Lynx/bramble.gd")
const Decoy := preload("res://Scripts/Lynx/decoy.gd")
const EggSac := preload("res://Scripts/Lynx/egg_sac.gd")
const LEAF := Color("8cd858")
const WHIRL := 0.36        # how long one spin takes

@export var turn_speed := 5.0
@export var guard := 7             # heavy hits it takes to stun her
@export var stun_time := 1.7
@export var attack_gap := 0.55
@export var tough := 0.6          # how much of each hit gets through while her guard is up
@export var swat_range := 150.0
@export var keep_back := 250.0     # how far away she likes to stay
@export var hide_time := 0.6
@export var stalk_time := 1.5
@export var spray_time := 1.7
@export var spray_wide := 0.75     # how far the venom sweeps to each side

# What she does, in order, over and over, in each phase
const PLANS := [
	["ambush", "spray", "bloom", "ambush", "thorns"],
	["brood", "pounce", "bloom", "spray", "thorns", "pounce", "bloom"],
	["ambush", "bloom", "spray", "pounce", "brood", "ambush", "thorns", "pounce"],
]

var mode := "walk"
var mode_left := 0.0
var attack_wait := 1.0
var attacks := 0
var cracks := 0
var phase := 1
var boss := false          # waves.gd turns this on for the real fight
var full_health := 0
var sac                    # egg_sac.gd, if there is one

var planned := false
var pounces_left := 0
var hopping := false       # jumping away from you, not at you
var too_close := 0.0
var bramble_wait := 2.0
var shot_wait := 0.0
var shots := 0
var spray_from := 0.0
var spray_side := 1.0
var prick_wait := 1.0      # until she flicks a few thorns while she walks
var bloom_side := 1.0
var bloom_angle := 0.0
var whirl_from := 0.0

var seen := 1.0            # 1 is out in the open, and 0 is one with the moss
var lit := 1.0             # 0 before the fight starts

# --- HELPERS ---

func set_mode(new_mode: String, seconds: float):
	mode = new_mode
	mode_left = seconds
	if mode != "air" and state != State.CREEP:
		change_state(State.CREEP, 0.0)

func stop(delta: float):
	velocity = velocity.move_toward(Vector2.ZERO, 2200.0 * delta)

func turn_to(way: Vector2, speed: float, delta: float):
	$Body.rotation = rotate_toward($Body.rotation, way.angle(), speed * delta)

func more(count: int) -> int:
	# Harder settings get more bullets
	return int(count * [0.75, 1.0, 1.25][clampi(int(Juice.settings.difficulty), 0, 2)])

func thin() -> float:
	# Easier settings leave more time between shots
	return [1.35, 1.0, 0.82][clampi(int(Juice.settings.difficulty), 0, 2)]

func is_hidden() -> bool:
	return mode in ["hide", "stalk"]

func keep_inside(spot: Vector2, margin: float) -> Vector2:
	var room = Juice.get_room()
	if room == null or not "half" in room:
		return spot
	var limit: Vector2 = room.half - Vector2(margin, margin)
	return spot.clamp(-limit, limit)
