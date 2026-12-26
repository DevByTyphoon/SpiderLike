extends "res://Scripts/Room/room_life.gd"
# Decides where boulders, sticky webs, cocoons, and mushrooms go.
# It is one part of room.gd. The parts stack up, and this one can use everything in the parts before it.

# --- WHAT'S IN THE ROOM ---

func add_boulder(spot: Vector2, radius: float):
	if absf(spot.x) > half.x - radius * 0.6 or absf(spot.y) > half.y - radius * 0.6:
		return
	for side in doors:
		if spot.distance_to(door_spot(side)) < radius + 190.0:
			return
	boulders.append([spot, radius])

func place_boulders():
	var random := new_random(70)
	match cell.layout:
		"pillars":
			var across := 3 if size.x > 1500 else 2
			var down := 3 if size.y > 1200 else 2
			for x in across:
				for y in down:
					var spot := Vector2(lerpf(-0.5, 0.5, x / (across - 1.0)), lerpf(-0.45, 0.45, y / (down - 1.0))) * half
					add_boulder(spot, random.randf_range(40.0, 56.0))
		"center":
			add_boulder(Vector2.ZERO, 66.0)
			for i in 3:
				add_boulder(Vector2.RIGHT.rotated(TAU * i / 3.0 + random.randf()) * 88.0, random.randf_range(34.0, 48.0))
		"corners":
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				add_boulder(corner * half * 0.58, random.randf_range(52.0, 70.0))
		"scatter":
			for i in int(8 * area()) + 2:
				add_boulder(spot_inside(random, 120.0), random.randf_range(26.0, 58.0))
		"wall":
			# A broken wall down the middle of the longer side
			var flip := size.y > size.x
			var long := half.x if flip else half.y
			var step := -long + 40.0
			while step < long:
				if absf(step) > 110.0 and absf(step) < long - 100.0:
					var spot := Vector2(step, random.randf_range(-14, 14)) if flip else Vector2(random.randf_range(-14, 14), step)
					add_boulder(spot, random.randf_range(36.0, 46.0))
				step += 62.0
		"ring":
			for i in 8:
				var way := Vector2.RIGHT.rotated(TAU * (i + 0.5) / 8.0)
				add_boulder(way * half * 0.52, random.randf_range(30.0, 42.0))

func place_sticky_webs():
	var random := new_random(80)
	if cell.type != "fight" or random.randf() > 0.4:
		return
	for i in 2 + int(area() * 2.0):
		var spot := spot_inside(random, 150.0)
		if is_clear(spot, 60.0):
			sticky.append([spot, random.randf_range(70.0, 115.0)])

func place_ice():
	var random := new_random(100)
	if theme.name != "Cold Hollow" or cell.type != "fight":
		return
	for i in 3 + int(area() * 3.0):
		var spot := spot_inside(random, 150.0)
		if is_clear(spot, 60.0):
			ice.append([spot, random.randf_range(130.0, 220.0)])

func make_cocoons():
	# Break them open for webs. Broken ones stay broken when you come back
	var random := new_random(90)
	if cell.type != "fight":
		return
	for i in 2 + int(area() * 4.0):
		var spot := spot_inside(random, 55.0)
		var angle := random.randf() * TAU
		if i in cell.broken or not is_clear(spot, 40.0):
			continue
		var near_door := false
		for side in doors:
			near_door = near_door or spot.distance_to(door_spot(side)) < 170.0
		if near_door:
			continue
		var cocoon := Cocoon.new()
		cocoon.position = spot
		cocoon.angle = angle
		cocoon.broken.connect(func(): cell.broken.append(i))
		add_child(cocoon)

func make_mushrooms():
	var random := new_random(50)
	for i in 3 + int(area() * 3.0):
		var spot := spot_inside(random, 70.0)
		if i % 2 == 0:
			spot.y = signf(spot.y) * (half.y - 50.0)
		if not is_clear(spot, 20.0) or mushrooms.size() >= 7:
			continue
		mushrooms.append(spot)
		if art:
			add_child(light(art.look.lamp, 1.7, 0.4, spot))
		else:
			add_child(light(theme.glow, 1.7, 0.6, spot))
	add_painter("Mushrooms", paint_mushrooms).material = Juice.bright
