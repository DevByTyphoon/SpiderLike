extends RefCounted
# What every spider shares: the springs, the feet, and small helpers.
# It is one part of enemy_acting.gd. The parts stack up, and this one can use everything in the parts before it.

# How each one moves: [stiffness, damping, waddle].
# Stiffer is snappier. Less damping is wobblier. Waddle is how much it rocks when it walks
const FEEL := {
	"jumper": [620.0, 25.0, 0.05],
	"spitter": [330.0, 17.0, 0.11],
	"trapdoor": [430.0, 24.0, 0.08],
	"wheel": [420.0, 18.0, 0.13],
	"cellar": [170.0, 9.0, 0.0],
	"bell": [240.0, 14.0, 0.06],
	"mirror": [560.0, 24.0, 0.08],
	"fishing": [320.0, 17.0, 0.07],
	"ogre": [190.0, 11.0, 0.0],
	"molting": [300.0, 18.0, 0.07],
	"peacock": [480.0, 20.0, 0.08],
	"sling": [560.0, 17.0, 0.06],
	"bolas": [170.0, 10.0, 0.13],
	"pelican": [360.0, 19.0, 0.03],
	"dewdrop": [640.0, 24.0, 0.07],
	"goliath": [150.0, 14.0, 0.0],
	"lynx": [440.0, 20.0, 0.07],
	"regius": [520.0, 22.0, 0.09],
	"rattlejaw": [460.0, 20.0, 0.08],
	"landlord": [280.0, 18.0, 0.1],
	"hive": [260.0, 16.0, 0.0],
}

var me
var kind := "jumper"
var stiff := 420.0
var damp := 22.0
var waddle := 0.08
var time := randf() * 10.0

var move := Vector2.ZERO
var move_speed := Vector2.ZERO
var size := Vector2.ONE
var turn := 0.0
var turn_speed := 0.0
var head := 0.0
var tail := 0.0
var tail_speed := 0.0
var swell := 1.0          # how big the abdomen is
var swell_speed := 0.0
var hop := 0.0
var yaw := 0.0            # spins the whole thing around. Stunts use this
var sway := Transform2D.IDENTITY   # keeps the tops of the legs on the body

# The goals. Poses change these
var to_move := Vector2.ZERO
var to_size := Vector2.ONE
var to_turn := 0.0
var to_head := 0.0
var to_tail := 0.0
var to_swell := 1.0

var pull := []
var shift := []
var hold := []

var walk := 0.0           # goes up as it covers ground
var walking := 0.0        # 0 = standing still, 1 = full speed
var was := ""             # what it was doing last frame
var since := 0.0          # and how long it's been doing this
var landed := 9.0         # seconds since it last hit the ground
var look_wait := 0.0
var look_at := 0.0
var count := 0            # for noticing shots
var limp := 9.0           # seconds since it emptied itself out
var beat := 0

# --- FEET ---

func feet(pair: int, stretch: Vector2, extra: Vector2, grip: float):
	# pair -1 means all of them. Y goes away from the body
	for n in 8:
		if pair == -1 or n % 4 == pair:
			pull[n] = stretch
			shift[n] = extra
			hold[n] = grip

func nudge(n: int, extra: Vector2):
	shift[n] = (shift[n] as Vector2) + extra

func place(n: int, x: float, y: float, grip: float):
	# Puts one foot at an exact spot around the body, wherever it used to stand
	pull[n] = Vector2.ZERO
	shift[n] = Vector2(x, y)
	hold[n] = grip

func place_pair(pair: int, x: float, y: float, grip: float):
	place(pair, x, y, grip)
	place(pair + 4, x, y, grip)

func shiver(amount: float) -> Vector2:
	return Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount

func foot(n: int, side: float, rest: Vector2) -> Vector2:
	# The leg scripts ask this where each foot belongs
	var extra: Vector2 = shift[n]
	return (rest * (pull[n] as Vector2) + Vector2(extra.x, extra.y * side)).rotated(yaw)

func sync_late():
	# Runs after everything else has moved the body
	var sprite: Node2D = me.sprite
	sway = Transform2D(sprite.rotation - me.rest_rotation, sprite.scale / me.rest_scale * me.hip_squash, 0.0, sprite.position - me.rest_position)

# --- EVERY FRAME ---

func now(doing: String) -> bool:
	# True on the first frame of something new
	if doing == was:
		return false
	was = doing
	since = 0.0
	beat = 0
	return true

func ease_in(amount: float) -> float:
	return smoothstep(0.0, 1.0, clampf(amount, 0.0, 1.0))

func glance_around(delta: float, far: float, quick: float):
	# Snaps his head from one thing to the next, like jumping spiders really do
	look_wait -= delta
	if look_wait <= 0.0:
		look_wait = randf_range(0.18, 0.7) * quick
		look_at = [0.0, far, -far, far * 0.4].pick_random()
	to_head = look_at
