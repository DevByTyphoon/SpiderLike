extends Node

@export var spider_scene: PackedScene
@export var first_wave := 4
@export var most_per_wave := 16
@export var room_size := Vector2(1500, 1000)
@export var spitter_scene: PackedScene

const WALL := 80.0
const DOOR := 220.0
const FLOORS: Array[Color] = [Color("3b4a3f"), Color("4a3f3b"), Color("3b404f"), Color("4b3b4c")]

var player
var label: Label
var curtain: ColorRect
var pips: Array[ColorRect] = []
var room_number := 0
var room: Node2D
var door: Node2D

func _ready():
	RenderingServer.set_default_clear_color(Color("14110f"))
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	make_screen()
	run_game()

func _process(_delta):
	for i in pips.size():
		pips[i].color = Color.CRIMSON if i < player.health else Color(0.2, 0.2, 0.2)

# --- GAME LOOP ---

func run_game():
	while is_inside_tree():
		room_number += 1
		build_room()
		player.global_position = Vector2(-room_size.x / 2.0 + 150.0, 0)
		player.velocity = Vector2.ZERO
		player.reset_physics_interpolation()
		player.get_node("Camera2D").reset_smoothing()
		await fade(0.0)
		await fight()
		await leave_room()
		await $Upgrades.choose()

func fight():
	var total := mini(2 + room_number, 6)
	for wave in total:
		label.text = "Room %d\nWave %d / %d" % [room_number, wave + 1, total]
		await pause(1.0)
		label.text = ""

		var count := mini(first_wave + room_number - 1 + wave * 2, most_per_wave)
		for n in count:
			spawn()
			await pause(0.15)
		await pause(0.8)

		# The next wave starts early, but the last one must be wiped out
		var leftovers := 0 if wave == total - 1 else 2
		while Juice.get_tree().get_nodes_in_group("enemies").size() > leftovers:
			await Juice.get_tree().process_frame

func leave_room():
	player.health = mini(player.health + 1, player.max_health)
	label.text = "Room clear!\nGo right  >>"
	Juice.play("kill", 0.6)
	Juice.shake(0.4)
	door.queue_free()
	while player.global_position.x < room_size.x / 2.0 + 10.0:
		await Juice.get_tree().process_frame
	label.text = ""
	await fade(1.0)

func pause(seconds: float):
	await Juice.get_tree().create_timer(seconds).timeout

func spawn():
	var half := room_size / 2.0 - Vector2(100, 100)
	var spot := Vector2.ZERO
	for attempt in 20:
		spot = Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		if spot.distance_to(player.global_position) > 320.0:
			break

	# Dirt puffs up first, so you get a warning
	Juice.burst(spot, Vector2.UP, 10, Color.LIGHT_GRAY, 180.0, 0.4)
	await pause(0.6)
	var scene := spider_scene
	if spitter_scene and room_number >= 2 and randf() < 0.25:
		scene = spitter_scene
	var spider := scene.instantiate()
	spider.position = spot
	spider.max_leapers = mini(2 + room_number, 6)
	get_parent().add_child(spider)
	Juice.burst(spot, Vector2.UP, 16, Color.LIGHT_GRAY, 180.0, 0.7)



# --- ROOM ---

func build_room():
	if room:
		room.queue_free()
	room = Node2D.new()
	$"../Floor".add_child(room)

	var half := room_size / 2.0
	var ground := FLOORS[(room_number - 1) % FLOORS.size()]
	add_block(Rect2(-half, room_size), ground, false)
	for i in 140:
		var spot := Vector2(randf_range(-half.x, half.x - 8), randf_range(-half.y, half.y - 8))
		add_block(Rect2(spot, Vector2(8, 8)), ground.lightened(0.12), false)

	var wall := ground.darkened(0.5)
	var side := (room_size.y - DOOR) / 2.0
	add_block(Rect2(-half.x - WALL, -half.y - WALL, room_size.x + WALL * 2, WALL), wall, true)
	add_block(Rect2(-half.x - WALL, half.y, room_size.x + WALL * 2, WALL), wall, true)
	add_block(Rect2(-half.x - WALL, -half.y, WALL, room_size.y), wall, true)
	add_block(Rect2(half.x, -half.y, WALL, side), wall, true)
	add_block(Rect2(half.x, DOOR / 2.0, WALL, side), wall, true)
	door = add_block(Rect2(half.x, -DOOR / 2.0, WALL, DOOR), Color("8a5418"), true)

func add_block(rect: Rect2, color: Color, solid: bool) -> Node2D:
	var block: Node2D
	if solid:
		block = StaticBody2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		var shape := CollisionShape2D.new()
		shape.shape = box
		block.add_child(shape)
	else:
		block = Node2D.new()
	block.position = rect.get_center()

	var corner := rect.size / 2.0
	var picture := Polygon2D.new()
	picture.color = color
	picture.polygon = PackedVector2Array([
		-corner, Vector2(corner.x, -corner.y), corner, Vector2(-corner.x, corner.y),
	])
	block.add_child(picture)
	room.add_child(block)
	return block

# --- SCREEN ---

func fade(target: float):
	var tween := create_tween()
	tween.tween_property(curtain, "color:a", target, 0.25)
	await tween.finished

func make_screen():
	var layer := CanvasLayer.new()
	add_child(layer)

	curtain = ColorRect.new()
	curtain.color = Color.BLACK
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var row := HBoxContainer.new()
	row.position = Vector2(10, 10)
	layer.add_child(row)
	for i in player.max_health:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(13, 13)
		row.add_child(pip)
		pips.append(pip)

	label = Label.new()
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 40
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
