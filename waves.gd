extends Node

const Room := preload("res://room.gd")

@export var spider_scene: PackedScene
@export var first_wave := 4
@export var most_per_wave := 16
@export var room_size := Vector2(1500, 1000)
@export var spitter_scene: PackedScene

var player
var label: Label
var curtain: ColorRect
var pips: Array[ColorRect] = []
var room_number := 0
var room: Node2D

func _ready():
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	player.add_child(Room.light(Color("ffe8c8"), 5.0, 0.55))
	make_screen()
	run_game()

func _process(_delta):
	for i in pips.size():
		pips[i].color = Color("e8283c") if i < player.health else Color("3a1c22")
		# Your last heart beats
		var beat := 0.0
		if i == 0 and player.health == 1:
			beat = 0.25 * pow(absf(sin(Time.get_ticks_msec() * 0.006)), 4.0)
		pips[i].pivot_offset = pips[i].size / 2.0
		pips[i].scale = Vector2.ONE * (1.0 + beat)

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
		label.text = "Room %d: %s\nWave %d / %d" % [room_number, room.theme.name, wave + 1, total]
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
	if player.health > 0:
		Juice.finale()

func leave_room():
	player.health = mini(player.health + 1, player.max_health)
	label.text = "Room clear!\nGo right  >>"
	Juice.play("kill", 0.6)
	Juice.shake(0.4)
	room.open_door()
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

	# A burrow opens up first, so you get a warning
	room.dig_hole(spot)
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
		room.free()
	room = Room.new()
	$"../Floor".add_child(room)
	room.build(room_size, room_number)

# --- SCREEN ---

func fade(target: float):
	var tween := create_tween()
	tween.tween_property(curtain, "color:a", target, 0.25)
	await tween.finished

func make_heart() -> ShaderMaterial:
	# Each number is one row of a pixel heart, and each bit is one pixel
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
const int ROWS[8] = { 198, 495, 511, 511, 254, 124, 56, 16 };
void fragment() {
	int x = clamp(int(UV.x * 9.0), 0, 8);
	int y = clamp(int(UV.y * 8.0), 0, 7);
	if (((ROWS[y] >> (8 - x)) & 1) == 0) {
		COLOR.a = 0.0;
	} else if ((x == 1 && y == 2) || (x == 2 && y == 1)) {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), 0.6);
	} else if (y >= 5 || x >= 7) {
		COLOR.rgb *= 0.75;
	}
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	return paint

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
	row.add_theme_constant_override("separation", 3)
	var heart := make_heart()
	for i in player.max_health:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 16)
		pip.material = heart
		row.add_child(pip)
		pips.append(pip)

	label = Label.new()
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 40
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_outline_color", Color("14110f"))
	label.add_theme_constant_override("outline_size", 6)
