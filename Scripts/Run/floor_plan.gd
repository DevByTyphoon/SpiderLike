extends RefCounted
# Draws up one floor: which rooms exist, how big they are, and how they connect.

const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

# [name, size, how often it shows up, waves of enemies]
const SHAPES := [
	["small", Vector2(960, 700), 3, 1],
	["medium", Vector2(1300, 860), 4, 2],
	["long hall", Vector2(1900, 680), 2, 2],
	["tall hall", Vector2(860, 1300), 2, 2],
	["large", Vector2(1800, 1160), 2, 3],
]
const LAYOUTS := ["open", "pillars", "center", "corners", "scatter", "wall", "ring"]

var cells := {}

func _init(floor_number: int):
	var wanted := mini(9 + floor_number, 15)
	# Some tries come out too stringy or too clumpy, so keep going until one fits
	for attempt in 300:
		grow(wanted)
		if cells.size() == wanted and dead_ends().size() >= 4:
			break
	give_rooms_jobs()
	place_elite(floor_number)
	# The floors go around in a circle: Mossy Den, Old Burrow, Cold Hollow, The Nest.
	# Some of them have an owner. An empty one just has the way down
	var owner: String = ["lynx", "hollowfang", "", ""][(floor_number - 1) % 4]
	if owner != "":
		for cell in cells.values():
			if cell.type == "boss":
				cell.boss = owner
				cell.cleared = false

func place_elite(floor_number: int):
	# One mini boss per floor, in a normal room that isn't right next to the start
	var steps := steps_from_start()
	var rooms := cells.values().filter(func(cell): return cell.type == "fight" and steps[cell.spot] >= 2)
	if rooms.is_empty():
		return
	var cell: Dictionary = rooms.pick_random()
	cell.type = "elite"
	cell.shape = "medium"
	cell.size = Vector2(1300, 880)
	cell.waves = 2
	cell.layout = ["open", "corners", "pillars"].pick_random()
	cell.boss = ["regius", "rattlejaw", "hive"].pick_random() if floor_number == 1 else ["regius", "rattlejaw", "landlord", "hive"].pick_random()

func grow(wanted: int):
	cells = {Vector2i.ZERO: new_cell(Vector2i.ZERO)}
	var to_visit: Array[Vector2i] = [Vector2i.ZERO]
	while not to_visit.is_empty() and cells.size() < wanted:
		var spot: Vector2i = to_visit.pop_front()
		var sides := SIDES.duplicate()
		sides.shuffle()
		for side in sides:
			var next: Vector2i = spot + side
			# Never touching two rooms means no loops, which leaves lots of dead ends
			if cells.size() >= wanted or cells.has(next) or neighbors(next).size() > 1:
				continue
			if randf() < 0.5:
				cells[next] = new_cell(next)
				to_visit.append(next)
		if to_visit.is_empty() and cells.size() < wanted:
			to_visit.append(cells.keys().pick_random())
			if randf() < 0.05:
				return

func new_cell(spot: Vector2i) -> Dictionary:
	return {
		"spot": spot, "type": "fight", "shape": "medium", "size": Vector2(1300, 860), "waves": 2,
		"layout": "open", "seed": randi(), "seen": false, "visited": false, "cleared": false,
		"offers": [], "broken": [], "boss": "",
	}

func neighbors(spot: Vector2i) -> Dictionary:
	var found := {}
	for side in SIDES:
		if cells.has(spot + side):
			found[side] = cells[spot + side]
	return found

func dead_ends() -> Array:
	return cells.keys().filter(func(spot): return spot != Vector2i.ZERO and neighbors(spot).size() == 1)

func steps_from_start() -> Dictionary:
	var steps := {Vector2i.ZERO: 0}
	var to_visit: Array[Vector2i] = [Vector2i.ZERO]
	while not to_visit.is_empty():
		var spot: Vector2i = to_visit.pop_front()
		for side in neighbors(spot):
			if not steps.has(spot + side):
				steps[spot + side] = steps[spot] + 1
				to_visit.append(spot + side)
	return steps

func give_rooms_jobs():
	var steps := steps_from_start()
	var ends := dead_ends()
	ends.shuffle()
	ends.sort_custom(func(a, b): return steps[a] > steps[b])

	# The boss waits in the dead end farthest away
	var jobs := ["boss", "item", "shop", "item"]
	for i in mini(jobs.size(), ends.size()):
		cells[ends[i]].type = jobs[i]
	cells[Vector2i.ZERO].type = "start"

	for cell in cells.values():
		match cell.type:
			"fight":
				shape_fight(cell)
			"boss":
				cell.shape = "arena"
				cell.size = Vector2(1700, 1200)
				cell.layout = "corners"
				cell.cleared = true
			_:
				cell.shape = "small"
				cell.size = Vector2(900, 640)
				cell.cleared = true

func shape_fight(cell: Dictionary):
	var total := 0
	for shape in SHAPES:
		total += shape[2]
	var pick := randi() % total
	for shape in SHAPES:
		pick -= shape[2]
		if pick < 0:
			cell.shape = shape[0]
			# Same shapes, but never exactly the same size twice
			var stretch := Vector2(randf_range(0.92, 1.12), randf_range(0.92, 1.12))
			cell.size = (shape[1] * stretch / 4.0).round() * 4.0
			cell.waves = shape[3]
			break
	cell.layout = LAYOUTS.pick_random()

func reveal_around(spot: Vector2i):
	cells[spot].visited = true
	cells[spot].seen = true
	for cell in neighbors(spot).values():
		cell.seen = true

func reveal_all():
	for cell in cells.values():
		cell.seen = true
