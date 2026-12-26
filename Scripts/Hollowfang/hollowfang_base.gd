extends "res://Scripts/Enemies/jumping_spider.gd"
# What every part of Hollowfang shares: his settings, and the small helpers.
# It is one part of goliath_birdeater.gd. The parts stack up, and this one can use everything in the parts before it.

const Fissure := preload("res://Scripts/Hollowfang/fissure.gd")
const Cloud := preload("res://Scripts/Hollowfang/hair_cloud.gd")
const Rockfall := preload("res://Scripts/Hollowfang/rockfall.gd")

@export var turn_speed := 2.1
@export var guard := 7            # heavy hits it takes to stun it
@export var stun_time := 1.8
@export var tough := 0.6          # how much of each hit gets through while his guard is up
@export var swipe_time := 0.45
@export var swipe_range := 185.0
@export var swipe_wide := 1.0
@export var attack_gap := 0.65

var mode := "walk"
var mode_left := 0.0
var attack_wait := 1.4
var kick_wait := 1.5
var behind_time := 0.0
var attacks := 0
var cracks := 0
var angry := false
var boss := false        # waves.gd turns this on for the real fight
var phase := 1
var shed_wait := 0.0
var hug_time := 0.0       # how long you've been standing on him
var snipe_wait := 1.0

# What he does, in order, over and over, in each phase
const PLANS := [
	["pounce", "spiral", "fan", "pounce", "flower", "hiss"],
	["pounce", "curtain", "spiral", "pounce", "fan", "flower", "hiss"],
	["storm", "pounce", "flower", "curtain", "pounce", "spiral", "fan"],
]
const CAST_TIMES := {"spiral": 3.0, "fan": 2.1, "flower": 2.8, "curtain": 3.4, "storm": 3.8}

var pattern := ""
var swiped := false     # never two swipes in a row, so you can't hug him forever
var shot_wait := 0.0
var shot_count := 0
var cast_angle := 0.0
var cast_side := 1.0
var gap_at := 0.0

var pounces_left := 0
var planned := false
var thud_wait := 0.0
var full_health := 0

# --- HELPERS ---

func mercy() -> float:
	# Easier settings leave more time between things
	return [1.4, 1.0, 0.8][clampi(int(Juice.settings.difficulty), 0, 2)]

func set_mode(new_mode: String, seconds: float):
	mode = new_mode
	mode_left = seconds
	if mode != "air" and state != State.CREEP:
		change_state(State.CREEP, 0.0)

func stop(delta):
	velocity = velocity.move_toward(Vector2.ZERO, 1800.0 * delta)

func turn_to(way: Vector2, speed: float, delta: float):
	$Body.rotation = rotate_toward($Body.rotation, way.angle(), speed * delta)
