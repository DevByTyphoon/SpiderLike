extends CanvasLayer
# The row of buttons at the bottom. Each one refills as its move comes back.

const BOX := 26.0
const GAP := 6.0

var player
var row: Node2D
var was_ready := {}
var pop := {}

func _ready():
	add_to_group("hud")
	player = get_parent()
	row = Node2D.new()
	row.draw.connect(paint)
	add_child(row)

func _process(delta):
	for key in pop:
		pop[key] = move_toward(pop[key], 0.0, delta * 4.0)
	row.visible = player.health > 0
	row.queue_redraw()

func paint():
	# [button, name, time left, full time]
	var moves := [
		["RMB", "Sweep", player.sweep_wait, player.sweep_cooldown],
		["Shift", "Dodge", player.dodge_wait, player.dodge_cooldown],
		["Q", "Web", player.web_wait, player.web_cooldown],
		["F", "Bristles", player.bristle_wait, player.bristle_cooldown],
		["Space", "Counter", player.counter_wait, player.counter_cooldown],
	]
	var screen := row.get_viewport_rect().size
	var step := BOX + GAP + 14.0
	var start := Vector2(screen.x / 2.0 - step * moves.size() / 2.0 + 7.0, screen.y - BOX - 20.0)
	var font := ThemeDB.fallback_font
	for i in moves.size():
		var info: Array = moves[i]
		var filled := 1.0 - clampf(info[2] / maxf(info[3], 0.01), 0.0, 1.0)
		var can_use := filled >= 1.0
		if can_use and not was_ready.get(i, true):
			pop[i] = 1.0
		was_ready[i] = can_use

		var spot := start + Vector2(step * i, -4.0 * pop.get(i, 0.0))
		var box := Rect2(spot, Vector2(BOX, BOX))
		var color: Color = player.rank_color if can_use else Color("6a6066")
		row.draw_rect(box, Color(0.06, 0.05, 0.06, 0.8))
		row.draw_rect(Rect2(spot + Vector2(0, BOX * (1.0 - filled)), Vector2(BOX, BOX * filled)), Color(color, 0.35))
		row.draw_rect(box, color.lerp(Color.WHITE, pop.get(i, 0.0)), false, 2.0)
		row.draw_string(font, spot + Vector2(-8, 17), info[0], HORIZONTAL_ALIGNMENT_CENTER, BOX + 16.0, 10, Color.WHITE)
		row.draw_string(font, spot + Vector2(-10, BOX + 11), info[1], HORIZONTAL_ALIGNMENT_CENTER, BOX + 20.0, 8, Color(1, 1, 1, 0.65))
