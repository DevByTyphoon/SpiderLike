extends Node2D
# What every part of a room shares: its size, its colors, and the small helpers.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

const Pixels := preload("res://Scripts/Menus/pixels.gd")
const Cocoon := preload("res://Scripts/Room/cocoon.gd")
const DenArt := preload("res://Scripts/Room/den_art.gd")

const WALL := 80.0
const DOOR := 200.0
const DARKNESS := 0.72
const FAR := 800.0
const CREAM := Color("e8dcc0")
const ROCK_LAYER := 4

# What each kind of room looks like from the outside
const JOBS := {
	"start": {"color": Color("e8dcc0"), "icon": ""},
	"fight": {"color": Color("e8dcc0"), "icon": ""},
	"item": {"color": Color("ffd24a"), "icon": "star"},
	"shop": {"color": Color("60d8c8"), "icon": "web"},
	"boss": {"color": Color("ff4030"), "icon": "skull"},
	"elite": {"color": Color("c070ff"), "icon": "claw"},
}

const THEMES := [
	{"name": "Mossy Den", "low": Color("2f3d33"), "mid": Color("38493b"), "high": Color("435644"),
		"wall": Color("1b241e"), "rim": Color("56705a"), "glow": Color("9fe070")},
	{"name": "Old Burrow", "low": Color("3d3029"), "mid": Color("483a31"), "high": Color("54453a"),
		"wall": Color("231a16"), "rim": Color("7a6250"), "glow": Color("ffb060")},
	{"name": "Cold Hollow", "low": Color("2d3445"), "mid": Color("363f52"), "high": Color("414b61"),
		"wall": Color("181c28"), "rim": Color("5c6c8c"), "glow": Color("70c8ff")},
	{"name": "The Nest", "low": Color("3c2f40"), "mid": Color("483a4d"), "high": Color("55465b"),
		"wall": Color("221927"), "rim": Color("7a6284"), "glow": Color("e080ff")},
]

static var soft_circle: GradientTexture2D

var cell: Dictionary
var size := Vector2(1500, 1000)
var half := Vector2(750, 500)
var theme: Dictionary
var art               # den_art.gd, if this theme has a sheet of pixel art yet
var room_seed := 0
var time := 0.0
var shadows: Node2D
var arrows: Node2D
var life: Node2D
var under: Node2D     # the shadow below the ice
var mushrooms: Array[Vector2] = []

var doors := {}       # which side -> the room on the other side
var door_webs := {}   # which side -> the web blocking it
var is_open := false
var boulders := []    # [spot, radius]
var rock_bodies := [] # the solid part of each one, in the same order
var sticky := []      # [spot, radius]
var ice := []         # [spot, radius]
var player

# --- HELPERS ---

func add_painter(title: String, painter: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = title
	node.draw.connect(painter.bind(node))
	add_child(node)
	return node

static func light(color: Color, light_size: float, energy: float, spot := Vector2.ZERO) -> PointLight2D:
	if soft_circle == null:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(0, 0, 0, 0))
		soft_circle = GradientTexture2D.new()
		soft_circle.gradient = fade
		soft_circle.width = 256
		soft_circle.height = 256
		soft_circle.fill = GradientTexture2D.FILL_RADIAL
		soft_circle.fill_from = Vector2(0.5, 0.5)
		soft_circle.fill_to = Vector2(1.0, 0.5)
	var lamp := PointLight2D.new()
	lamp.texture = soft_circle
	lamp.texture_scale = light_size
	lamp.color = color
	lamp.energy = energy
	lamp.position = spot
	return lamp

func new_random(extra: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = room_seed + extra
	return random

func spot_inside(random: RandomNumberGenerator, margin: float) -> Vector2:
	return Vector2(
		random.randf_range(-half.x + margin, half.x - margin),
		random.randf_range(-half.y + margin, half.y - margin))

func area() -> float:
	return size.x * size.y / 1500000.0

func door_spot(side: Vector2i) -> Vector2:
	return half * Vector2(side)

func is_clear(spot: Vector2, room_for: float) -> bool:
	for rock in boulders:
		if spot.distance_to(rock[0]) < rock[1] + room_for:
			return false
	return true

func free_spot(away_from: Vector2, gap: float) -> Vector2:
	# A random open spot, not too close to the player
	var spot := Vector2.ZERO
	for attempt in 60:
		spot = Vector2(randf_range(-half.x + 80, half.x - 80), randf_range(-half.y + 80, half.y - 80))
		# Small rooms can't always manage the full distance, so ease off
		if is_clear(spot, 34.0) and spot.distance_to(away_from) > gap * (1.0 - attempt / 90.0):
			return spot
	return spot

func exit_side(spot: Vector2) -> Vector2i:
	# Which door this spot has walked out of, if any
	for side in doors:
		var out := Vector2(side)
		if (spot - door_spot(side)).dot(out) > 12.0:
			return side
	return Vector2i.ZERO
