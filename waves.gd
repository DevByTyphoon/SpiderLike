extends Node

@export var spider_scene: PackedScene
@export var waves: Array[int] = [1, 2, 3]
@export var break_time := 1.5
@export var spawn_distance := 420

var player
var label: Label
var pips: Array[ColorRect] = []
var won := false

func _ready():
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	make_screen()
	run_waves()
	
func _process(_delta):
	for i in pips.size():
		pips[i].color = Color.CRIMSON if i < player.health else Color(0.2, 0.2, 0.2)
	if won and Input.is_physical_key_pressed(KEY_R):
		get_tree().reload_current_scene()
		
func run_waves():
	for i in waves.size():
		label.text = "Wave %d" % (i + 1)
		await get_tree().create_timer(break_time).timeout
		if not is_inside_tree():
			return
		label.text = ""

		for n in waves[i]:
			spawn(n, waves[i])

		while get_tree().get_nodes_in_group("enemies").size() > 0:
			await get_tree().process_frame
			if not is_inside_tree():
				return

	won = true
	label.text = "You win!\nPress R to play again"
func spawn(number: int, total: int):
	var angle := TAU * number / total + randf_range(-0.4, 0.4)
	var spot: Vector2 = player.global_position + Vector2.RIGHT.rotated(angle) * spawn_distance
	var spider := spider_scene.instantiate()
	spider.position = spot
	get_parent().add_child(spider)
	Juice.burst(spot, Vector2.UP, 16, Color.LIGHT_GRAY, 180.0, 0.6)
func make_screen():
	var layer := CanvasLayer.new()
	add_child(layer)

	var row := HBoxContainer.new()
	row.position = Vector2(20, 20)
	layer.add_child(row)
	for i in player.max_health:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(26, 26)
		row.add_child(pip)
		pips.append(pip)

	label = Label.new()
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 80
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 48)
