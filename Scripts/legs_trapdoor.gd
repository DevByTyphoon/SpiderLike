extends "res://Scripts/legs.gd"
# Three-part legs with shading, red joints, and digging spines on the front four.

const RED := Color("4e1a10")
const SHADE := Color("3a211a")
const LIGHT := Color("7d4c34")
const SHINE := Color("a9714c")

func _init():
	# The stance: where each leg starts, points, how long it is, and how it bends
	hip_spots = [21.0, 14.0, 6.0, -1.0]
	angles = [27.0, 66.0, 112.0, 152.0]
	reaches = [58.0, 47.0, 47.0, 60.0]
	bends = [0.9, 0.55, -0.55, -0.9]

func _draw():
	var fade := 1.0
	var look := body.get_node_or_null("Look") as Node2D
	if look:
		fade = look.modulate.a
	var dark := Color(outline_color, fade)
	var main := Color(leg_color, fade)
	var red := Color(RED, fade)
	var shade := Color(SHADE, fade)
	var light := Color(LIGHT, fade)
	var shine := Color(SHINE, fade)

	var between := 1.0
	if get_tree().physics_interpolation:
		between = Engine.get_physics_interpolation_fraction()
	var to_local_spot := old_spot.interpolate_with(new_spot, between).affine_inverse()

	# Middle legs first, so the long front and back ones overlap them
	for i: int in [1, 2, 5, 6, 0, 3, 4, 7]:
		var leg: Dictionary = legs[i]
		var hip: Vector2 = leg.hip.rotated(spin)
		var foot: Vector2 = to_local_spot * (leg.foot as Vector2)
		var segment: float = leg.segment
		var bend: float = leg.bend
		var reach := foot - hip
		var half := reach.length() / 2.0
		var arch := sqrt(maxf(segment * segment - half * half, 0.0)) * 0.5
		arch += sin(PI * leg.step) * 8.0 * leg_size
		var out := reach.normalized().orthogonal() * -arch * bend
		var knee := hip + reach * 0.42 + out * 1.25
		var ankle := hip + reach * 0.8 + out * 0.75

		var front := i % 4 < 2
		var big := 1.1 if front else 1.0
		var thigh := thickness * big
		var shin := thickness * 0.77 * big
		var a := (knee - hip).normalized()
		var b := (ankle - knee).normalized()
		var c := (foot - ankle).normalized()

		# Outline
		draw_line(hip, knee + a * 2.0, dark, thigh + 4.0)
		draw_line(knee - b, ankle + b * 2.0, dark, shin + 4.0)
		draw_line(ankle, foot + c * 2.0, dark, 6.0)
		if front:
			for t: float in [0.35, 0.7]:
				var root := knee.lerp(ankle, t)
				for side: float in [-1.0, 1.0]:
					draw_line(root, root + b.orthogonal() * 7.0 * side + b * 4.0, dark, 2.0)

		# Color, then a lit edge along the front of the leg
		draw_line(hip, knee, main, thigh)
		draw_line(knee, ankle, main, shin)
		draw_line(ankle, foot, shade, 2.4)
		var edge := a.orthogonal() * (1.0 if a.orthogonal().x >= 0.0 else -1.0) * thigh * 0.3
		draw_line(hip.lerp(knee, 0.25) + edge, hip.lerp(knee, 0.75) + edge, shine, 2.0)
		edge = b.orthogonal() * (1.0 if b.orthogonal().x >= 0.0 else -1.0) * shin * 0.3
		draw_line(knee.lerp(ankle, 0.25) + edge, knee.lerp(ankle, 0.75) + edge, light, 2.0)

		# Red joints
		draw_line(hip.lerp(knee, 0.82), knee, red, thigh)
		draw_line(knee.lerp(ankle, 0.8), ankle, red, shin)
