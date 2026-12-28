extends Node2D
# A bolt of light. It follows a path that was already worked out, bouncing off walls and boulders.
# mirror_spider.gd makes the path and shows it to you before it fires.

const SPEED := 950.0
const TAIL := 150.0      # how long the streak is
const REACH := 13.0      # how close it has to get to hurt you

var path := PackedVector2Array()
var gone := 0.0          # how far along the path the front is
var total := 0.0
var bounce_at := []      # how far along each corner is
var bounces := 0
var player

static func plan(from: Vector2, way: Vector2, count: int, room) -> PackedVector2Array:
	# Works out every corner ahead of time
	var points := PackedVector2Array([from])
	if room == null or not ("half" in room):
		points.append(from + way * 900.0)   # the test scene has no walls to bounce off
		return points
	var limit: Vector2 = room.half - Vector2(12, 12)
	var spot := from.clamp(-limit, limit)
	for i in count + 1:
		var far := 9000.0
		var normal := Vector2.ZERO
		if absf(way.x) > 0.001:
			var across := (signf(way.x) * limit.x - spot.x) / way.x
			if across < far:
				far = across
				normal = Vector2(-signf(way.x), 0)
		if absf(way.y) > 0.001:
			var down := (signf(way.y) * limit.y - spot.y) / way.y
			if down < far:
				far = down
				normal = Vector2(0, -signf(way.y))
		for rock: Array in room.boulders:
			var middle: Vector2 = rock[0]
			var radius: float = rock[1]
			var gap := middle - spot
			var along := gap.dot(way)
			var off := gap.length_squared() - along * along
			if along <= 0.0 or off >= radius * radius:
				continue
			var hit := along - sqrt(radius * radius - off)
			if hit > 0.5 and hit < far:
				far = hit
				normal = (spot + way * hit - middle).normalized()
		spot += way * maxf(far, 0.0)
		points.append(spot)
		if normal == Vector2.ZERO:
			break
		way = way.bounce(normal)
	return points

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	material = Juice.bright
	z_index = 4
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
		bounce_at.append(total)

func spot_at(far: float) -> Vector2:
	far = clampf(far, 0.0, total)
	for i in range(1, path.size()):
		var long := path[i].distance_to(path[i - 1])
		if far <= long:
			return path[i - 1].move_toward(path[i], far)
		far -= long
	return path[path.size() - 1]

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	var before := spot_at(gone)
	gone += SPEED * delta
	var after := spot_at(gone)
	if bounces < bounce_at.size() and gone >= bounce_at[bounces]:
		after = path[bounces + 1]
		bounces += 1
		Juice.burst(after, before - after, 7, Color("f0fcff"), 60.0, 0.7)
		Juice.play("swing", 1.9, -12.0)
	if gone > total + TAIL:
		queue_free()
		return
	if gone < total and player != null and player.height <= 0.0 and player.health > 0:
		var near := Geometry2D.get_closest_point_to_segment(player.global_position, before, after)
		if near.distance_to(player.global_position) < REACH:
			if player.take_hit(1, (after - before).normalized() * 260.0):
				queue_free()
				return
	queue_redraw()

func _draw():
	var back := maxf(gone - TAIL, 0.0)
	var front := minf(gone, total)
	if front - back < 2.0:
		return
	# Every corner between the tail and the front, so the streak bends around them
	var line := PackedVector2Array([spot_at(back)])
	for corner: float in bounce_at:
		if corner > back + 1.0 and corner < front - 1.0:
			line.append(spot_at(corner))
	line.append(spot_at(front))
	draw_polyline(line, Color(0.75, 0.25, 0.9, 0.55), 15.0)
	draw_polyline(line, Color("ffa8f4"), 8.0)
	draw_polyline(line, Color.WHITE, 4.0)
	Juice.dot(self, line[line.size() - 1], 9.0, Color("ffa8f4"))
	Juice.dot(self, line[line.size() - 1], 5.0, Color.WHITE)
