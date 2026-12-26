extends Node2D
# Everything that comes off Rattlejaw's gun: flashes, empty shells, hot barrels, and smoke.

const BRASS := Color("d0be40")
const DARK := Color("18180a")
const FLASH := Color("c8ff50")
const TIPS := [Vector2(46, -10), Vector2(46, 10)]
const MOST_SHELLS := 70

var gun                  # Rattlejaw
var heat := 0.0
var flash := 0.0
var side := 0
var both := false
var shells := []         # [spot, speed, turn, height, rise]
var smoke := []          # [spot, speed, age]
var smoke_wait := 0.0

func _ready():
	add_to_group("shots")   # so it gets cleaned up when you leave the room
	material = Juice.bright
	z_index = 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func fired(which: int, all: bool):
	side = which
	both = all
	flash = 1.0
	heat = minf(heat + 0.022, 1.0)
	var body: Node2D = gun.get_node("Body")
	var out := body.global_transform.y.normalized() * (1.0 if which == 1 else -1.0)
	shells.append([body.to_global(Vector2(10, 14 if which == 1 else -14)), out * randf_range(70, 160) - body.global_transform.x * randf_range(10, 60), randf() * TAU, 6.0, randf_range(150, 230)])
	if shells.size() > MOST_SHELLS:
		shells.pop_front()

func _physics_process(delta: float):
	if delta <= 0.0:
		return
	flash = maxf(flash - delta * 14.0, 0.0)
	heat = maxf(heat - delta * 0.16, 0.0)
	for shell in shells:
		if shell[3] <= 0.0 and shell[4] == 0.0:
			continue   # lying on the floor
		shell[0] += shell[1] * delta
		shell[2] += 14.0 * delta
		shell[3] += shell[4] * delta
		shell[4] -= 900.0 * delta
		if shell[3] <= 0.0:
			shell[3] = 0.0
			shell[1] *= 0.5
			shell[4] = absf(shell[4]) * 0.4 if absf(shell[4]) > 70.0 else 0.0

	var alive: bool = is_instance_valid(gun) and not gun.dead
	smoke_wait -= delta
	if alive and heat > 0.35 and gun.act == "" and smoke_wait <= 0.0:
		smoke_wait = 0.07
		var tip: Vector2 = TIPS.pick_random()
		smoke.append([gun.get_node("Body").to_global(tip), Vector2(randf_range(-14, 14), randf_range(-60, -30)), 0.0])
	for puff in smoke:
		puff[0] += puff[1] * delta
		puff[2] += delta
	smoke = smoke.filter(func(puff): return puff[2] < 0.9)
	queue_redraw()

func _draw():
	for shell in shells:
		var spot: Vector2 = to_local(shell[0]) - Vector2(0, shell[3])
		var along := Vector2.RIGHT.rotated(shell[2]) * 5.0
		draw_line(spot - along, spot + along, DARK, 7.0)
		draw_line(spot - along * 0.7, spot + along * 0.7, BRASS, 3.0)
	for puff in smoke:
		var left: float = 1.0 - puff[2] / 0.9
		Juice.dot(self, to_local(puff[0]), 6.0 + 12.0 * (1.0 - left), Color(0.75, 0.8, 0.7, 0.35 * left))
	if not is_instance_valid(gun) or gun.dead:
		return
	var body: Node2D = gun.get_node("Body")
	for i in 2:
		if heat > 0.05:
			for far: float in [0.0, 7.0]:
				Juice.dot(self, to_local(body.to_global(TIPS[i] - Vector2(4.0 + far, 0))), 5.0, Color(1.0, 0.35, 0.12, 0.55 * heat))
		if flash > 0.0 and (both or i == side):
			var tip := to_local(body.to_global(TIPS[i] + Vector2(8, 0)))
			var way := body.global_transform.x.normalized()
			for k in 6:
				var ray := way.rotated(TAU * k / 6.0) * (30.0 if k == 0 else 13.0) * flash
				draw_line(tip, tip + ray, FLASH, 5.0)
			Juice.dot(self, tip, 8.0 * flash, Color("fcffd0"))
