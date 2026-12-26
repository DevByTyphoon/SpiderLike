extends CanvasLayer
# The map. Small in the corner, and big while you hold Tab.

const Pixels := preload("res://Scripts/Menus/pixels.gd")
const COLORS := {
	"start": Color("e8dcc0"), "fight": Color("a89a90"), "item": Color("ffd24a"),
	"shop": Color("60d8c8"), "boss": Color("ff4030"), "elite": Color("c070ff"),
}

var run
var art: Node2D
var time := 0.0

func _ready():
	add_to_group("hud")
	art = Node2D.new()
	art.draw.connect(paint)
	add_child(art)

func _process(delta):
	time += delta
	art.queue_redraw()

func paint():
	if run.plan == null:
		return
	var screen := art.get_viewport_rect().size
	if Input.is_physical_key_pressed(KEY_TAB):
		art.draw_rect(Rect2(Vector2.ZERO, screen), Color(0.03, 0.02, 0.03, 0.75))
		paint_rooms(screen / 2.0, 3.0, 99)
	else:
		var box := Rect2(screen - Vector2(112, 86), Vector2(104, 78))
		art.draw_rect(box, Color(0.05, 0.04, 0.05, 0.6))
		art.draw_rect(box, Color(1, 1, 1, 0.15), false, 1.0)
		paint_rooms(box.get_center(), 1.0, 2)

func paint_rooms(middle: Vector2, zoom: float, far: int):
	var step := Vector2(20, 15) * zoom
	for spot in run.plan.cells:
		var cell: Dictionary = run.plan.cells[spot]
		var off: Vector2i = spot - run.here
		if not cell.seen or absi(off.x) > far or absi(off.y) > far:
			continue
		var center := middle + Vector2(off) * step
		for side in run.plan.neighbors(spot):
			if cell.visited or run.plan.cells[spot + side].visited:
				art.draw_line(center, center + Vector2(side) * step / 2.0, Color(1, 1, 1, 0.35), 2.0 * zoom)
	for spot in run.plan.cells:
		var cell: Dictionary = run.plan.cells[spot]
		var off: Vector2i = spot - run.here
		if not cell.seen or absi(off.x) > far or absi(off.y) > far:
			continue
		var center := middle + Vector2(off) * step
		# Big rooms look bigger here too
		var room_size: Vector2 = (cell.size / Vector2(1900, 1300) * Vector2(17, 13)).clamp(Vector2(8, 6), Vector2(16, 12)) * zoom
		var box := Rect2(center - room_size / 2.0, room_size)
		var color: Color = COLORS[cell.type]
		art.draw_rect(box.grow(1.0), Color("140e0e"))
		art.draw_rect(box, color if cell.visited else color.darkened(0.55))
		if spot == run.here:
			art.draw_rect(box.grow(1.0 + zoom), Color(1, 1, 1, 0.6 + 0.4 * sin(time * 6.0)), false, 1.0 + zoom * 0.5)
		if zoom > 2.0 and cell.type in ["item", "shop", "boss", "elite"]:
			var icon: String = {"item": "star", "shop": "web", "boss": "skull", "elite": "claw"}[cell.type]
			Pixels.draw_icon(art, icon, center - Vector2(8, 8), 2.0, Color.WHITE)
