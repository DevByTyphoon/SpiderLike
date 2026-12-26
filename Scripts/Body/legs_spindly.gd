extends Node2D

const LegArt := preload("res://Scripts/Body/leg_art.gd")

# Untick this to go back to the simple legs. The settings below it are for those
@export var new_legs := true
@export_enum("Wolf", "Jumper", "Spitter", "Trapdoor", "Rattlejaw", "Cellar") var style: String = "Spitter"

@export var leg_color := Color("93a84e")
@export var tip_color := Color("d3de8e")
@export var outline_color := Color("1c2016")
@export var leg_size := 1.0
@export var step_distance := 26.0
@export var step_time := 0.2

const HIPS: Array[Vector2] = [Vector2(20, 13), Vector2(13, 13), Vector2(5, 12), Vector2(-3, 9)]
const ANGLES: Array[float] = [36.0, 70.0, 110.0, 144.0]
const REACH: Array[float] = [96.0, 80.0, 80.0, 100.0]
const BENDS: Array[float] = [-0.8, -0.8, 0.8, 0.8]

var legs := []
var sheet: Texture2D
var look_info := {}
var acting            # enemy_acting.gd can pose the feet. Without one, they just walk
var old_spot: Transform2D
var new_spot: Transform2D
@onready var body: Node2D = get_parent()

func _ready():
	transform = Transform2D.IDENTITY
	show_behind_parent = true
	new_spot = body.global_transform
	old_spot = new_spot
	if new_legs:
		sheet = LegArt.get_sheet(style)
	if sheet != null:
		look_info = LegArt.STYLES[style]
		leg_size = look_info.size
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var hip := Vector2(HIPS[i].x, HIPS[i].y * side) * leg_size
			var angle := deg_to_rad(ANGLES[i]) * side
			var reach: float = REACH[i]
			var bend: float = BENDS[i]
			if sheet != null:
				hip = Vector2(look_info.hips[i], look_info.width * side) * leg_size
				angle = deg_to_rad(look_info.angles[i]) * side
				reach = look_info.reaches[i]
				bend = look_info.bends[i]
			var rest := hip + Vector2.RIGHT.rotated(angle) * reach * leg_size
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
				"bend": bend * side,
				"length": reach * leg_size * 1.2,
			})

func _process(_delta):
	queue_redraw()

func _physics_process(delta):
	old_spot = new_spot
	new_spot = body.global_transform
	if delta <= 0.0:
		return
	if acting != null:
		acting.sync_late()
	var move: Vector2 = (new_spot.origin - old_spot.origin) / delta
	if move.length() > 450.0:
		trail(delta)
	else:
		walk(move, delta)

func trail(delta):
	for leg in legs:
		var goal: Vector2 = new_spot * get_rest(leg)
		leg.step = 1.0
		leg.foot = leg.foot.lerp(goal, 1.0 - exp(-25.0 * delta))
		leg.foot = goal + (leg.foot - goal).limit_length(90.0 * leg_size)

func get_rest(leg: Dictionary) -> Vector2:
	if acting == null:
		return leg.rest
	return acting.foot(leg.n, leg.side, leg.rest)

func walk(move: Vector2, delta: float):
	var busy := [false, false]
	for leg in legs:
		if leg.step < 1.0:
			busy[leg.group] = true

	var limit := step_distance if move.length() > 20.0 else step_distance * 0.5
	for leg in legs:
		# Some feet are held in a pose, and the others walk
		if acting != null and acting.hold[leg.n] > 0.0:
			leg.step = 1.0
			leg.foot = leg.foot.lerp(new_spot * get_rest(leg), 1.0 - exp(-acting.hold[leg.n] * delta))
			continue
		var goal: Vector2 = new_spot * get_rest(leg) + move * step_time * 0.5
		var gap: float = goal.distance_to(leg.foot)
		var my_turn: bool = not busy[1 - leg.group]
		var hurry := gap > 80.0 * leg_size
		if leg.step >= 1.0 and gap > limit and (my_turn or hurry):
			leg.step = 0.0
			leg.from = leg.foot
			busy[leg.group] = true
		if leg.step < 1.0:
			var pace := 2.0 if hurry else 1.0
			leg.step = minf(leg.step + delta / step_time * pace, 1.0)
			leg.foot = leg.from.lerp(goal, smoothstep(0.0, 1.0, leg.step))
		leg.foot = goal + (leg.foot - goal).limit_length(90.0 * leg_size)

func _draw():
	var fade := 1.0
	var look := body.get_node_or_null("Look") as Node2D
	if look:
		fade = look.modulate.a
	var dark := Color(outline_color, fade)
	var main := Color(leg_color, fade)
	var light := Color(tip_color, fade)

	var between := 1.0
	if get_tree().physics_interpolation:
		between = Engine.get_physics_interpolation_fraction()
	var to_local_spot := old_spot.interpolate_with(new_spot, between).affine_inverse()

	if sheet != null:
		draw_new(to_local_spot, fade)
		return

	# All the outlines first, then all the colors, which is much faster
	var shapes := []
	for leg in legs:
		var hip: Vector2 = leg.hip
		var foot: Vector2 = to_local_spot * (leg.foot as Vector2)
		var full: float = leg.length / 2.0
		var bend: float = leg.bend
		var reach := foot - hip
		var half := reach.length() / 2.0
		var height := sqrt(maxf(full * full - half * half, 0.0))
		height += sin(PI * leg.step) * 10.0 * leg_size
		var out := reach.normalized().orthogonal() * -height * bend

		var knee := hip + reach * 0.3 + out
		var ankle := hip + reach * 0.68 + out * 0.62
		var tip := foot + (foot - ankle).normalized() * 2.0

		draw_line(hip, knee, dark, 8.0)
		draw_line(knee, ankle, dark, 6.0)
		draw_line(ankle, tip, dark, 6.0)
		shapes.append(PackedVector2Array([hip, knee, ankle, foot]))

	for shape: PackedVector2Array in shapes:
		Juice.dot(self, shape[1], 4.0, dark)
	for shape: PackedVector2Array in shapes:
		draw_line(shape[0], shape[1], main, 4.0)
		draw_line(shape[1], shape[2], main, 2.0)
		draw_line(shape[2], shape[3], light, 2.0)
	for shape: PackedVector2Array in shapes:
		Juice.dot(self, shape[1], 2.0, light)

func draw_new(to_local_spot: Transform2D, fade: float):
	for i: int in LegArt.ORDER:
		var leg: Dictionary = legs[i]
		var hip: Vector2 = leg.hip
		if acting != null:
			hip = acting.sway * hip
		var foot: Vector2 = to_local_spot * (leg.foot as Vector2)
		var full: float = leg.length / 2.0
		var reach := foot - hip
		var half := reach.length() / 2.0
		var arch := sqrt(maxf(full * full - half * half, 0.0))
		arch += sin(PI * leg.step) * 10.0 * leg_size
		var out: Vector2 = reach.normalized().orthogonal() * -arch * leg.bend
		var knee: Vector2 = hip + reach * look_info.knee + out
		var ankle: Vector2 = hip + reach * look_info.ankle + out * 0.62
		LegArt.paint_leg(self, sheet, look_info, i, [hip, knee, ankle, foot], fade)
	draw_set_transform(Vector2.ZERO)
