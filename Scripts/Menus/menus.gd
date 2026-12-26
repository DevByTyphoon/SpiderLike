extends CanvasLayer
# Title, pause, move list, settings, and death screens.

const Pixels := preload("res://Scripts/Menus/pixels.gd")
const CREAM := Color("e8dcc0")
const GOLD := Color("ffd24a")
const DIM := Color("9a8f84")
const RED: Array[Color] = [
	Color("ffd0c8"), Color("ff9a88"), Color("ff6a58"), Color("f0403c"),
	Color("d02c34"), Color("a8202c"), Color("801824"),
]

const BASICS := [
	["LMB", "Bite", "Three in a row ends in a Crunch"],
	["Hold LMB", "Lunge", "Let go on gold for a Perfect"],
	["RMB", "Sweep", "Stuns, and cuts through bullets"],
	["Shift", "Dodge", "Go through attacks for style"],
	["Hold Shift", "Sprint", "Run fast, then attack"],
	["Q", "Web", "Yanks an enemy. Hold to aim"],
	["F", "Bristles", "Shotgun blast. Hold to aim"],
	["Space", "Counter", "Block a hit, send bullets back"],
	["E", "Egg Sac", "Kills fill it, then it hatches"],
	["Tab", "Map", "Hold it to see the whole floor"],
]
const COMBOS := [
	["Shift, LMB", "Rip", "Tear through a crowd"],
	["Shift, RMB", "Cyclone", "A flying spin"],
	["LMB, LMB, RMB", "Slam", "Jump and crack the ground"],
	["Slam + F", "Needle Rain", "Press F in the air"],
	["RMB + F", "Bristle Storm", "Needles everywhere"],
	["Q, RMB", "Wrecking Ball", "Swing what you caught"],
	["Q, Shift", "Zip", "Fly to what you caught"],
]

var state := "play"
var back_to := "title"
var run
var page: Control
var logo: Node2D
var screen := Vector2(640, 360)
var time := 0.0

# Numbers for the death screen
var kills := 0
var best_rank := 0
var run_time := 0.0

func _ready():
	add_to_group("menus")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10

func _process(delta):
	time += delta
	if is_instance_valid(logo):
		logo.queue_redraw()
	if state == "play" and not get_tree().paused:
		run_time += delta
		var style = get_tree().get_first_node_in_group("style")
		if style:
			best_rank = maxi(best_rank, style.rank)

func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if state == "play":
			var player = get_tree().get_first_node_in_group("player")
			if not get_tree().paused and player and player.health > 0:
				show_pause()
		elif state == "pause":
			resume()
		elif state in ["moves", "settings"]:
			go_back()
	elif event.physical_keycode == KEY_R and state == "death":
		retry()

func on_kill():
	kills += 1

func set_hud(shown: bool):
	for item in get_tree().get_nodes_in_group("hud"):
		item.visible = shown

# --- BUILDING PAGES ---

func new_page(new_state: String, darkness: float):
	close_page()
	state = new_state
	screen = get_viewport().get_visible_rect().size
	page = Control.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.03, darkness)
	page.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.15)

func close_page():
	if is_instance_valid(page):
		page.queue_free()
	page = null
	logo = null

func add_word(word: String, y: float, cell: float, colors: Array[Color], with_spider := false):
	logo = Node2D.new()
	logo.draw.connect(paint_word.bind(logo, word, y, cell, colors, with_spider))
	page.add_child(logo)

func paint_word(node: Node2D, word: String, y: float, cell: float, colors: Array[Color], with_spider: bool):
	var wide := Pixels.word_width(word, cell)
	var spot := Vector2((screen.x - wide) / 2.0, y + sin(time * 1.6) * 2.0)
	if with_spider:
		paint_hanging_spider(node, spot + Vector2(wide - cell * 2.0, cell * 7.0 + 4.0))
	Pixels.draw_word(node, word, spot, cell, colors)

func paint_hanging_spider(node: Node2D, top: Vector2):
	var body := top + Vector2(sin(time * 1.1) * 7.0, 52.0 + sin(time * 0.7) * 14.0)
	node.draw_line(top, body, CREAM.darkened(0.15), 1.0)
	var dark := Color("140e0e")
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var lift := (i - 1.4) * 6.0 + sin(time * 5.0 + i * 1.7) * 1.5
			var knee := body + Vector2(11.0 * side, lift - 3.0)
			node.draw_polyline(PackedVector2Array([body, knee, knee + Vector2(4.0 * side, 9.0)]), Color("8a5418"), 2.0)
	node.draw_circle(body, 8.0, dark)
	node.draw_circle(body + Vector2(0, 9), 6.0, dark)
	node.draw_circle(body, 6.0, Color("8a5418"))
	node.draw_circle(body + Vector2(0, 9), 4.0, Color("c08a56"))
	if fmod(time, 3.7) > 0.12:
		node.draw_rect(Rect2(body + Vector2(-3, 9), Vector2(2, 2)), Color("c8ffd8"))
		node.draw_rect(Rect2(body + Vector2(1, 9), Vector2(2, 2)), Color("c8ffd8"))

func add_text(text: String, box: Rect2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = text
	label.position = box.position
	label.size = box.size
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("140e0e"))
	label.add_theme_constant_override("outline_size", 4)
	page.add_child(label)
	return label

func add_buttons(choices: Array, y: float, first_focus := true):
	# Each choice is [text, what to do]
	for i in choices.size():
		var text: String = choices[i][0]
		var button := Button.new()
		button.text = text
		button.flat = true
		button.size = Vector2(240, 22)
		button.position = Vector2((screen.x - 240.0) / 2.0, y + i * 23.0)
		button.add_theme_font_size_override("font_size", 16)
		for look in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			button.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		button.add_theme_color_override("font_color", CREAM)
		for look in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(look, GOLD)
		button.add_theme_color_override("font_outline_color", Color("140e0e"))
		button.add_theme_constant_override("outline_size", 5)
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(func():
			button.text = ">  %s  <" % text
			Juice.play("menu_move"))
		button.focus_exited.connect(func(): button.text = text)
		button.pressed.connect(func():
			Juice.play("button_click", 1.0, 0.0, true)
			choices[i][1].call())
		page.add_child(button)
		if i == 0 and first_focus:
			button.grab_focus()

# --- SCREENS ---

func show_title():
	new_page("title", 0.3)
	set_hud(false)
	add_word("SPIDERLIKE", 34.0, 6.0, Pixels.SUNSET, true)
	add_text("Everyone here is a spider.", Rect2(0, 92, screen.x, 20), 12, CREAM)
	add_buttons([
		["Play", start_run],
		["Difficulty: %s" % run.get_level().name, next_level],
		["Moves", show_moves],
		["Settings", show_settings],
		["Quit", func(): get_tree().quit()],
	], 212.0)
	if Juice.records.floor > 0:
		add_text("Best: floor %d, %d kills" % [Juice.records.floor, Juice.records.kills],
			Rect2(0, 336, screen.x, 18), 11, DIM)

func next_level():
	Juice.settings.difficulty = (int(Juice.settings.difficulty) + 1) % run.LEVELS.size()
	Juice.save_game()
	show_title()
	# Stay on this button, so you can keep clicking through them
	for button in page.get_children():
		if button is Button and button.position.y > 230.0:
			button.grab_focus()
			break

func start_run():
	close_page()
	state = "play"
	set_hud(true)
	Juice.play("run_start", 1.0, 0.0, true)

func show_pause():
	Juice.stop_aim(true)
	get_tree().paused = true
	new_page("pause", 0.72)
	add_word("PAUSED", 48.0, 6.0, Pixels.SUNSET)
	add_buttons([
		["Resume", resume],
		["Moves", show_moves],
		["Settings", show_settings],
		["Restart Run", retry],
		["Main Menu", to_title],
	], 150.0)
	var found := []
	for id in run.items.owned:
		found.append(run.items.ITEMS[id].name)
	if not found.is_empty():
		var list := add_text("Items: " + ", ".join(PackedStringArray(found)), Rect2(screen.x / 2.0 - 260.0, 290, 520, 50), 11, DIM)
		list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func resume():
	close_page()
	state = "play"
	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.charging = false
	get_tree().paused = false

func show_moves():
	remember_page()
	new_page("moves", 0.88)
	add_text("Moves", Rect2(0, 12, screen.x, 30), 22, GOLD)
	var middle := screen.x / 2.0
	add_column("Basics", BASICS, middle - 308.0)
	add_column("Combos", COMBOS, middle + 8.0)
	add_text("Mix up your moves to climb the style ranks. Every rank gives you a new power.",
		Rect2(0, 286, screen.x, 18), 11, CREAM)
	add_buttons([["Back", go_back]], 318.0)

func add_column(title: String, rows: Array, x: float):
	add_text(title, Rect2(x, 46, 300, 20), 14, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	for i in rows.size():
		var y := 68.0 + i * 21.4
		add_text(rows[i][0], Rect2(x, y, 92, 16), 10, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		add_text(rows[i][1], Rect2(x + 96, y - 2, 200, 16), 12, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		add_text(rows[i][2], Rect2(x + 96, y + 10, 210, 12), 8, DIM, HORIZONTAL_ALIGNMENT_LEFT)

func show_settings():
	remember_page()
	new_page("settings", 0.88)
	add_text("Settings", Rect2(0, 40, screen.x, 30), 22, GOLD)
	add_slider("Volume", "volume", 110.0)
	add_slider("Screen shake", "shake", 145.0)
	add_buttons([
		["Fullscreen: %s" % ("On" if Juice.settings.fullscreen else "Off"), flip_fullscreen],
		["Back", go_back],
	], 190.0)

func add_slider(text: String, key: String, y: float):
	add_text(text, Rect2(screen.x / 2.0 - 190.0, y, 150, 20), 14, CREAM, HORIZONTAL_ALIGNMENT_RIGHT)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Juice.settings[key]
	slider.position = Vector2(screen.x / 2.0 - 20.0, y + 2.0)
	slider.size = Vector2(190, 16)
	slider.value_changed.connect(func(value: float):
		Juice.settings[key] = value
		Juice.apply_settings()
		Juice.play("menu_move"))
	page.add_child(slider)

func flip_fullscreen():
	Juice.settings.fullscreen = not Juice.settings.fullscreen
	Juice.apply_settings()
	state = back_to  # so Back still goes to the right place
	show_settings()

func remember_page():
	if state in ["title", "pause"]:
		back_to = state

func go_back():
	Juice.save_game()
	if back_to == "pause":
		show_pause()
	else:
		show_title()

func show_death():
	new_page("death", 0.0)
	Juice.play("death_menu", 1.0, 0.0, true)
	set_hud(false)
	var record: bool = run.rooms_cleared > int(Juice.records.rooms)
	Juice.records.floor = maxi(Juice.records.floor, run.floor_number)
	Juice.records.rooms = maxi(Juice.records.rooms, run.rooms_cleared)
	Juice.records.kills = maxi(Juice.records.kills, kills)
	Juice.save_game()

	var shade: ColorRect = page.get_child(0)
	shade.create_tween().tween_property(shade, "color:a", 0.8, 0.6)
	add_word("SQUISHED", 40.0, 6.0, RED)

	var ranks := ["Hatchling", "Crawler", "Hunter", "Predator", "APEX"]
	var lines := [
		["Got to", "Floor %d, %d rooms cleared%s" % [run.floor_number, run.rooms_cleared, "   New record!" if record else ""]],
		["Kills", str(kills)],
		["Difficulty", run.get_level().name],
		["Best rank", ranks[best_rank]],
		["Time", "%d:%02d" % [int(run_time) / 60, int(run_time) % 60]],
	]
	for i in lines.size():
		var y := 102.0 + i * 21.0
		var middle := screen.x / 2.0
		reveal(add_text(lines[i][0], Rect2(middle - 200, y, 190, 20), 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT), i)
		reveal(add_text(lines[i][1], Rect2(middle + 10, y, 260, 20), 14, GOLD if i == 0 and record else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT), i)

	var picked := []
	for id in run.items.owned:
		picked.append(run.items.ITEMS[id].name)
	var upgrades = get_tree().get_first_node_in_group("upgrades")
	if upgrades:
		for upgrade in upgrades.owned:
			var level: int = upgrades.owned[upgrade]
			picked.append(upgrade if level == 1 else "%s x%d" % [upgrade, level])
	if not picked.is_empty():
		var list := add_text(", ".join(PackedStringArray(picked)), Rect2(screen.x / 2.0 - 230.0, 214, 460, 36), 10, CREAM)
		list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reveal(list, lines.size())
	add_buttons([["Try Again  (R)", retry], ["Main Menu", to_title]], 268.0, false)

func reveal(item: Control, order: int):
	# Lines pop in one after another
	item.modulate.a = 0.0
	var tween := item.create_tween()
	tween.tween_interval(0.35 + order * 0.16)
	tween.tween_callback(func(): Juice.play("hit", 1.3 + order * 0.12, -10.0))
	tween.tween_property(item, "modulate:a", 1.0, 0.1)

func retry():
	Juice.skip_title = true
	restart()

func to_title():
	Juice.skip_title = false
	restart()

func restart():
	Juice.stop("death_menu")
	Juice.hushed = false
	Juice.stop_aim(true)
	Juice.game_speed = 1.0
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
