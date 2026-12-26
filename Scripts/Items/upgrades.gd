extends CanvasLayer

signal picked(index: int)

const Pixels := preload("res://Scripts/Menus/pixels.gd")
# Body and Fangs work for everyone. Class is only for one spider: right now
# that means the wolf, since it's the only one that lays eggs. When another
# spider gets its own, add "for": "its kind" to the card in the pool.
const KINDS := {"Body": Color("a8d060"), "Fangs": Color("ff7a40"), "Class": Color("ffcf7a")}
# The icon and kind for each upgrade. The icons live in pixels.gd
const LOOKS := {
	"Long Legs": ["leg", "Body"],
	"Thick Shell": ["heart", "Body"],
	"Slippery": ["dash", "Body"],
	"Sure Footed": ["shield", "Body"],
	"Sharp Fangs": ["fang", "Fangs"],
	"Quick Fangs": ["claw", "Fangs"],
	"Coiled Spring": ["bolt", "Fangs"],
	"Blood Drinker": ["drop", "Fangs"],
	"Big Brood": ["egg", "Class"],
	"Fertile": ["egg", "Class"],
	"Tough Babies": ["shield", "Class"],
	"Crowded Nest": ["heart", "Class"],
	"Rabid Babies": ["baby", "Class"],
}

var player
var egg
var options := []
var owned := {}
var kills := 0

var pool := [
	{"name": "Long Legs", "text": "Move 15% faster", "max": 2,
		"apply": func(): player.max_speed *= 1.15},
	{"name": "Thick Shell", "text": "+1 max health, and heal 1", "max": 5,
		"apply": func(): add_health()},
	{"name": "Sharp Fangs", "text": "All bites deal +1 damage", "max": 3,
		"apply": func():
			player.bite_damage += 1
			player.charged_damage += 1},
	{"name": "Quick Fangs", "text": "Bite 20% faster", "max": 3,
		"apply": func(): player.bite_cooldown *= 0.8},
	{"name": "Coiled Spring", "text": "Charge 30% faster", "max": 3,
		"apply": func(): player.charge_time *= 0.7},
	{"name": "Slippery", "text": "Dodge 30% more often", "max": 3,
		"apply": func(): player.dodge_cooldown *= 0.7},
	{"name": "Sure Footed", "text": "Recover 40% faster after a missed charge", "max": 2,
		"apply": func(): player.miss_penalty *= 0.6},
	{"name": "Big Brood", "text": "+3 babies per egg", "max": 4,
		"apply": func(): egg.brood += 3},
	{"name": "Fertile", "text": "Eggs need 1 less kill", "max": 2,
		"apply": func(): egg.kills_needed -= 1},
	{"name": "Crowded Nest", "text": "Keep 8 more babies alive at once", "max": 4,
		"apply": func(): egg.max_babies += 8},
	{"name": "Tough Babies", "text": "New babies survive 1 more hit", "max": 3,
		"apply": func(): egg.baby_health += 1},
	{"name": "Rabid Babies", "text": "Babies bite 30% more often", "max": 3,
		"apply": func(): egg.baby_rest *= 0.7},
	{"name": "Blood Drinker", "text": "Heal 1 for every 12 kills", "max": 1,
		"apply": func(): kills = 0},
]

func _ready():
	add_to_group("upgrades")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 2
	hide()

func choose():
	player = get_tree().get_first_node_in_group("player")
	egg = player.get_node("Body/Egg")
	options = pool.filter(can_offer)
	options.shuffle()
	options = options.slice(0, 3)
	if options.is_empty():
		return

	build_cards()
	show()
	Juice.stop_aim(true)
	get_tree().paused = true
	var index: int = await picked
	get_tree().paused = false
	hide()

	var card = options[index]
	owned[card.name] = owned.get(card.name, 0) + 1
	card.apply.call()
	player.charging = false
	Juice.play("item_get", 1.0, 0.0, true)

func can_offer(card: Dictionary) -> bool:
	# Class upgrades only show up for the spider they belong to
	if LOOKS[card.name][1] == "Class" and card.get("for", "wolf") != player.kind:
		return false
	return owned.get(card.name, 0) < card.max

func build_cards():
	for child in get_children():
		child.queue_free()
	var screen := get_viewport().get_visible_rect().size

	var title := make_label("Choose an upgrade", 22, Color("ffd24a"))
	title.position = Vector2(0, 44)
	title.size = Vector2(screen.x, 30)
	add_child(title)
	var hint := make_label("Click one, or press its number", 10, Color("9a8f84"))
	hint.position = Vector2(0, 74)
	hint.size = Vector2(screen.x, 16)
	add_child(hint)

	var left := screen.x / 2.0 - (options.size() * 190.0 - 14.0) / 2.0
	for i in options.size():
		var card := make_card(i)
		card.position = Vector2(left + i * 190.0, 108)
		add_child(card)

func make_card(index: int) -> Button:
	var info: Dictionary = options[index]
	var look: Array = LOOKS.get(info.name, ["bolt", "Body"])
	var kind: String = look[1]
	var color: Color = KINDS[kind]
	var have: int = owned.get(info.name, 0)

	var card := Button.new()
	card.size = Vector2(176, 180)
	card.pivot_offset = card.size / 2.0
	card.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("1a1416") if state == "normal" else Color("1a1416").lerp(color, 0.18)
		box.border_color = color.darkened(0.35) if state == "normal" else color
		box.set_border_width_all(2)
		card.add_theme_stylebox_override(state, box)

	var art := Node2D.new()
	art.draw.connect(func():
		art.draw_circle(Vector2(88, 42), 32.0, Color(color, 0.1))
		Pixels.draw_icon(art, look[0], Vector2(68, 22), 5.0, color)
		# One square per level. The bright ones are what you'd have after this
		var most: int = info.max
		for i in most:
			var spot := Vector2(88 - most * 7 + i * 14 + 2, 156)
			art.draw_rect(Rect2(spot, Vector2(10, 10)), color if i <= have else Color("3a3034"))
			if i == have:
				art.draw_rect(Rect2(spot, Vector2(10, 10)), Color.WHITE, false, 2.0))
	card.add_child(art)

	add_line(card, info.name, 15, Color.WHITE, Rect2(4, 74, 168, 22))
	add_line(card, info.text, 11, Color("d8ccbc"), Rect2(10, 98, 156, 48))
	add_line(card, kind, 9, color, Rect2(4, 60, 168, 14))
	add_line(card, str(index + 1), 13, color, Rect2(4, 3, 20, 20))

	card.pressed.connect(func(): picked.emit(index))
	card.mouse_entered.connect(func():
		Juice.play("menu_move")
		card.create_tween().tween_property(card, "scale", Vector2(1.07, 1.07), 0.08))
	card.mouse_exited.connect(func():
		card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.1))

	# Cards drop in one after another
	card.modulate.a = 0.0
	card.scale = Vector2(0.7, 0.7)
	var tween := card.create_tween()
	tween.tween_interval(0.08 * index)
	tween.tween_property(card, "modulate:a", 1.0, 0.1)
	tween.parallel().tween_property(card, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	return card

func make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("140e0e"))
	label.add_theme_constant_override("outline_size", 4)
	return label

func add_line(card: Control, text: String, font_size: int, color: Color, box: Rect2):
	var label := make_label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = box.position
	label.size = box.size
	card.add_child(label)

func _input(event):
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var number: int = event.physical_keycode - KEY_1
	if number >= 0 and number < options.size():
		picked.emit(number)

func add_health():
	player.max_health += 1
	player.health += 1

func on_kill():
	if not owned.has("Blood Drinker"):
		return
	kills += 1
	if kills >= 12:
		kills = 0
		player.health = mini(player.health + 1, player.max_health)
		Juice.play("heart_get", 1.0, 0.0, true)
