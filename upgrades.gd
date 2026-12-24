extends CanvasLayer

signal picked(index: int)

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
	options = pool.filter(func(card): return owned.get(card.name, 0) < card.max)
	options.shuffle()
	options = options.slice(0, 3)
	if options.is_empty():
		return

	build_cards()
	show()
	get_tree().paused = true
	var index: int = await picked
	get_tree().paused = false
	hide()

	var card = options[index]
	owned[card.name] = owned.get(card.name, 0) + 1
	card.apply.call()
	player.charging = false
	Juice.play("kill", 1.4)

func build_cards():
	for child in get_children():
		child.queue_free()

	var title := Label.new()
	title.text = "Choose an upgrade"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 50

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = 115

	for i in options.size():
		var card = options[i]
		var level: int = owned.get(card.name, 0) + 1
		var button := Button.new()
		button.custom_minimum_size = Vector2(180, 150)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.focus_mode = Control.FOCUS_NONE
		button.text = "[%d]  %s\n\n%s\n\nLevel %d / %d" % [i + 1, card.name, card.text, level, card.max]
		button.pressed.connect(func(): picked.emit(i))
		row.add_child(button)

func _input(event):
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var number: int = event.physical_keycode - KEY_1
	if number >= 0 and number < options.size():
		picked.emit(number)

func add_health():
	player.max_health += 1
	player.health += 1
	var pips: Array = get_parent().pips
	var pip := pips[0].duplicate() as ColorRect
	pips[0].get_parent().add_child(pip)
	pips.append(pip)

func on_kill():
	if not owned.has("Blood Drinker"):
		return
	kills += 1
	if kills >= 12:
		kills = 0
		player.health = mini(player.health + 1, player.max_health)
		Juice.play("swing", 0.5)
