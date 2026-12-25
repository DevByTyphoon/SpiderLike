extends Node2D

signal stepped

@export var step_time := 0.13
@export var leg_color := Color("8a5418")
@export var outline_color := Color("302117")
@export var leg_size := 1.0
@export var thickness := 4.0
@export var step_distance := 18.0
@export var hip_width := 7.0
@export var hairs := 3
@export var hair_length := 3.0

const HIPS: Array[float] = [24.0, 16.0, 6.0, -2.0]
const ANGLES: Array[float] = [32.0, 65.0, 115.0, 148.0]
const REACH: Array[float] = [46.0, 38.0, 38.0, 50.0]
const BENDS: Array[float] = [1.0, -0.35, 0.35, -1.0]

var legs := []
var spin := 0.0
var stretch := 0.0
var strike := 0.0
var strike_side := 0.0
var old_spot: Transform2D
var new_spot: Transform2D
@onready var body: Node2D = get_parent()

func _ready():
	top_level = false
	transform = Transform2D.IDENTITY
	z_index = 0
	show_behind_parent = true
	new_spot = body.global_transform
	old_spot = new_spot
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var hip := Vector2(HIPS[i], hip_width * side) * leg_size
			var angle := deg_to_rad(ANGLES[i]) * side
			var rest := hip + Vector2.RIGHT.rotated(angle) * REACH[i] * leg_size
			var foot := body.to_global(rest)
			legs.append({
				"hip": hip,
				"rest": rest,
				"foot": foot,
				"from": foot,
				"step": 1.0,
				"group": (i + (1 if side > 0.0 else 0)) % 2,
				"bend": BENDS[i] * side,
				"segment": REACH[i] * leg_size * 0.62,
			})

func _process(_delta):
	queue_redraw()

func _physics_process(delta):
	old_spot = new_spot
	new_spot = body.global_transform
	if delta <= 0.0:
		return

	# Spin attack: fling the legs out and whip them around
	if stretch > 0.0:
		for leg in legs:
			leg.step = 1.0
			leg.foot = body.to_global(leg.rest.rotated(spin) * stretch)
		return

	var move: Vector2 = (new_spot.origin - old_spot.origin) / delta
	if move.length() > 600.0:
		trail(delta)
	else:
		walk(move, delta)

	# Attacking: the front legs shoot out and grab (0 means both of them)
	if strike > 0.0:
		strike = maxf(strike - delta * 7.0, 0.0)
		for i in [0, 4]:
			var side := -1.0 if i == 0 else 1.0
			if strike_side == 0.0 or strike_side == side:
				var grab: Vector2 = body.to_global(Vector2(86, 13 * side) * leg_size)
				legs[i].foot = legs[i].foot.lerp(grab, smoothstep(0.0, 0.5, strike))
				legs[i].step = 1.0

func trail(delta):
	for leg in legs:
		var goal: Vector2 = body.to_global(leg.rest)
		leg.step = 1.0
		leg.foot = leg.foot.lerp(goal, 1.0 - exp(-30.0 * delta))
		leg.foot = goal + (leg.foot - goal).limit_length(50.0 * leg_size)

func walk(move: Vector2, delta: float):
	var landed := false
	var busy := [false, false]
	for leg in legs:
		if leg.step < 1.0:
			busy[leg.group] = true

	var limit := step_distance if move.length() > 20.0 else step_distance * 0.4
	for leg in legs:
		var goal: Vector2 = body.to_global(leg.rest) + move * step_time * 0.5
		var gap: float = goal.distance_to(leg.foot)
		var my_turn: bool = not busy[1 - leg.group]
		var hurry := gap > 60.0 * leg_size
		if leg.step >= 1.0 and gap > limit and (my_turn or hurry):
			leg.step = 0.0
			leg.from = leg.foot
			busy[leg.group] = true
		if leg.step < 1.0:
			var pace := 1.8 if hurry else 1.0
			leg.step = minf(leg.step + delta / step_time * pace, 1.0)
			leg.foot = leg.from.lerp(goal, smoothstep(0.0, 1.0, leg.step))
			landed = landed or leg.step >= 1.0
		leg.foot = goal + (leg.foot - goal).limit_length(70.0 * leg_size)
	if landed:
		stepped.emit()

func _draw():
	var fade := 1.0
	var look := body.get_node_or_null("Look") as Node2D
	if look:
		fade = look.modulate.a

	# Where the body appears on screen right now, between physics steps
	var between := 1.0
	if get_tree().physics_interpolation:
		between = Engine.get_physics_interpolation_fraction()
	var to_local_spot := old_spot.interpolate_with(new_spot, between).affine_inverse()

	for leg in legs:
		var hip: Vector2 = leg.hip.rotated(spin)
		var foot: Vector2 = to_local_spot * (leg.foot as Vector2)
		var segment: float = leg.segment
		var bend: float = leg.bend
		var reach := foot - hip
		var half := reach.length() / 2.0
		var height := sqrt(maxf(segment * segment - half * half, 0.0)) * 0.5
		height += sin(PI * leg.step) * 8.0 * leg_size
		var knee := hip + reach / 2.0 + reach.normalized().orthogonal() * -height * bend
		var dark := Color(outline_color, fade)
		var tip := foot + (foot - knee).normalized() * 2.0
		draw_hairs(hip, knee, dark)
		draw_hairs(knee, foot, dark)
		draw_leg(hip, knee, tip, dark, thickness + 4.0)
		draw_leg(hip, knee, foot, Color(leg_color, fade), thickness)

func draw_leg(hip: Vector2, knee: Vector2, foot: Vector2, color: Color, width: float):
	draw_line(hip, knee, color, width)
	draw_line(knee, foot, color, width)
	draw_circle(knee, width / 2.0, color)

func draw_hairs(start: Vector2, end: Vector2, color: Color):
	var along := (end - start).normalized()
	for i in hairs:
		var spot := start.lerp(end, (i + 0.7) / hairs)
		for side: float in [-1.0, 1.0]:
			var out := along.rotated(side)
			var root := spot + out * thickness / 2.0
			var point := spot + out * (thickness + hair_length)
			draw_line(root, point, color, 2.0)
