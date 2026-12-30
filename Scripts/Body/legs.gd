extends Node2D

const LegArt := preload("res://Scripts/Body/leg_art.gd")

# Untick this to go back to the simple legs. The settings below it are for those
@export var new_legs := true
@export_enum("Wolf", "Jumper", "Spitter", "Trapdoor", "Goliath", "Regius", "Landlord", "Hive", "Wheel", "Lynx", "Bell", "Mirror", "Fishing", "Ogre", "Molting", "Peacock", "Slingshot", "Bolas", "Pelican", "Dewdrop") var style: String = "Wolf"

@export var step_time := 0.13
@export var leg_color := Color("8a5418")
@export var outline_color := Color("302117")
@export var leg_size := 1.0
@export var thickness := 4.0
@export var step_distance := 18.0
@export var hip_width := 7.0
@export var hairs := 3
@export var hair_length := 3.0

# The stance. Other spiders can change these in _init()
var hip_spots: Array[float] = [24.0, 16.0, 6.0, -2.0]
var angles: Array[float] = [32.0, 65.0, 115.0, 148.0]
var reaches: Array[float] = [46.0, 38.0, 38.0, 50.0]
var bends: Array[float] = [1.0, -0.35, 0.35, -1.0]

var legs := []
var sheet: Texture2D
var look_info := {}
var acting            # acting.gd can pose the feet. Without one, they just walk
var whirl := 1.0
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
	if new_legs:
		use_new_legs()
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var hip := Vector2(hip_spots[i], hip_width * side) * leg_size
			var angle := deg_to_rad(angles[i]) * side
			var rest := hip + Vector2.RIGHT.rotated(angle) * reaches[i] * leg_size
			var foot := body.to_global(rest)
			legs.append({
				"n": i + (4 if side > 0.0 else 0),
				"side": side,
				"hip": hip,
				"rest": rest,
				"foot": foot,
				"from": foot,
				"step": 1.0,
				"group": (i + (1 if side > 0.0 else 0)) % 2,
				"bend": bends[i] * side,
				"segment": reaches[i] * leg_size * 0.62,
			})

func use_new_legs():
	# If the picture is missing, the simple legs stay
	sheet = LegArt.get_sheet(style)
	if sheet == null:
		return
	look_info = LegArt.STYLES[style]
	hip_spots.assign(look_info.hips)
	angles.assign(look_info.angles)
	reaches.assign(look_info.reaches)
	bends.assign(look_info.bends)
	leg_size = look_info.size
	hip_width = look_info.width
	leg_color = look_info.color
	outline_color = look_info.outline
	# These legs are longer, so spins don't need to stretch them as far
	whirl = 0.85

func _process(_delta):
	queue_redraw()

func _physics_process(delta):
	old_spot = new_spot
	new_spot = body.global_transform
	if delta <= 0.0:
		return
	if acting != null and acting.has_method("sync_late"):
		acting.sync_late()

	# Spin attack: fling the legs out and whip them around
	if stretch > 0.0:
		for leg in legs:
			leg.step = 1.0
			leg.foot = body.to_global(leg.rest.rotated(spin) * stretch * whirl)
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
		var goal: Vector2 = new_spot * get_rest(leg)
		leg.step = 1.0
		leg.foot = leg.foot.lerp(goal, 1.0 - exp(-30.0 * delta))
		leg.foot = goal + (leg.foot - goal).limit_length(50.0 * leg_size)

func get_rest(leg: Dictionary) -> Vector2:
	if acting == null:
		return leg.rest
	return acting.foot(leg.n, leg.side, leg.rest)

func walk(move: Vector2, delta: float):
	var busy := [false, false]
	for leg in legs:
		if leg.step < 1.0:
			busy[leg.group] = true

	var limit := step_distance if move.length() > 20.0 else step_distance * 0.4
	for leg in legs:
		# Some feet are held in a pose, and the others walk
		if acting != null and acting.hold[leg.n] > 0.0:
			leg.step = 1.0
			leg.foot = leg.foot.lerp(new_spot * get_rest(leg), 1.0 - exp(-acting.hold[leg.n] * delta))
			continue
		var goal: Vector2 = new_spot * get_rest(leg) + move * step_time * 0.5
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
		leg.foot = goal + (leg.foot - goal).limit_length(70.0 * leg_size)

func _draw():
	var fade := 1.0
	var look := body.get_node_or_null("Look") as Node2D
	if look:
		fade = look.modulate.a

	# Where the body appears on screen right now, between physics steps
	var between := 1.0
	if get_tree().physics_interpolation:
		between = Engine.get_physics_interpolation_fraction()
	# Halfway through a flip there is no in-between
	if old_spot.determinant() * new_spot.determinant() < 0.0:
		between = 1.0
	var to_local_spot := old_spot.interpolate_with(new_spot, between).affine_inverse()

	if sheet != null:
		draw_new(to_local_spot, fade)
		return

	# Work out every leg first, then draw all the outlines, then all the colors.
	# Drawing the same kind of thing in a row is much faster
	var dark := Color(outline_color, fade)
	var hips := PackedVector2Array()
	var knees := PackedVector2Array()
	var feet := PackedVector2Array()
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
		hips.append(hip)
		knees.append(knee)
		feet.append(foot)
		if hairs > 0:
			draw_hairs(hip, knee, dark)
			draw_hairs(knee, foot, dark)

	var tips := PackedVector2Array()
	for i in feet.size():
		tips.append(feet[i] + (feet[i] - knees[i]).normalized() * 2.0)
	draw_legs(hips, knees, tips, dark, thickness + 4.0)
	draw_legs(hips, knees, feet, Color(leg_color, fade), thickness)

func draw_new(to_local_spot: Transform2D, fade: float):
	for i: int in LegArt.ORDER:
		var leg: Dictionary = legs[i]
		var hip: Vector2 = leg.hip.rotated(spin)
		if acting != null:
			hip = acting.sway * hip
		var foot: Vector2 = to_local_spot * (leg.foot as Vector2)
		var segment: float = leg.segment
		var reach := foot - hip
		var half := reach.length() / 2.0
		var arch := sqrt(maxf(segment * segment - half * half, 0.0)) * 0.5
		arch += sin(PI * leg.step) * 8.0 * leg_size
		var out: Vector2 = reach.normalized().orthogonal() * -arch * leg.bend
		var knee: Vector2 = hip + reach * look_info.knee + out * 1.25
		var ankle: Vector2 = hip + reach * look_info.ankle + out * 0.75
		LegArt.paint_leg(self, sheet, look_info, i, [hip, knee, ankle, foot], fade)
	draw_set_transform(Vector2.ZERO)

func draw_legs(hips: PackedVector2Array, knees: PackedVector2Array, feet: PackedVector2Array, color: Color, width: float):
	for i in hips.size():
		draw_line(hips[i], knees[i], color, width)
		draw_line(knees[i], feet[i], color, width)
	for knee in knees:
		Juice.dot(self, knee, width / 2.0, color)

func draw_hairs(start: Vector2, end: Vector2, color: Color):
	var along := (end - start).normalized()
	for i in hairs:
		var spot := start.lerp(end, (i + 0.7) / hairs)
		for side: float in [-1.0, 1.0]:
			var out := along.rotated(side)
			var root := spot + out * thickness / 2.0
			var point := spot + out * (thickness + hair_length)
			draw_line(root, point, color, 2.0)
