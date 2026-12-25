extends Control
# The boss's health and guard, across the top of the screen.

const WIDE := 220.0

var boss
var title := ""
var shown := 0.0     # fills up when the fight starts
var ghost := 1.0     # the pale part that drains after a hit
var font := ThemeDB.fallback_font

func _ready():
	add_to_group("hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float):
	if not is_instance_valid(boss):
		modulate.a -= delta * 2.0
		if modulate.a <= 0.0:
			queue_free()
		return
	shown = minf(shown + delta * 1.2, 1.0)
	ghost = move_toward(ghost, get_left(), delta * 0.35)
	queue_redraw()

func get_left() -> float:
	return clampf(float(boss.health) / boss.full_health, 0.0, 1.0)

func _draw():
	if not is_instance_valid(boss):
		return
	var corner := Vector2((size.x - WIDE) / 2.0, 14.0)
	draw_rect(Rect2(corner - Vector2(3, 3), Vector2(WIDE + 6, 22)), Color(0.07, 0.05, 0.05, 0.9))
	draw_rect(Rect2(corner, Vector2(WIDE, 9)), Color("3a1a16"))
	draw_rect(Rect2(corner, Vector2(WIDE * minf(ghost, shown), 9)), Color("f0d0a0"))
	var red: Color = [Color("d85030"), Color("e83a28"), Color("ff2038")][boss.phase - 1]
	draw_rect(Rect2(corner, Vector2(WIDE * minf(get_left(), shown), 9)), red)
	# A notch where each phase begins
	for part: float in [0.33, 0.66]:
		draw_rect(Rect2(corner + Vector2(WIDE * part, 0), Vector2(2, 9)), Color("140e0e"))
	var wide: float = WIDE / boss.guard
	for i in boss.guard:
		var whole: bool = i < boss.guard - boss.cracks and boss.mode != "stunned"
		draw_rect(Rect2(corner + Vector2(wide * i, 12), Vector2(wide - 2.0, 4)), Color("ffd24a") if whole else Color("3a302a"))
	draw_string_outline(font, Vector2(0, 46), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, 4, Color("140e0e"))
	draw_string(font, Vector2(0, 46), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color("f4e0c0"))
