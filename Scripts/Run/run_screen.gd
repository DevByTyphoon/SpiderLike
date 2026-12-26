extends "res://Scripts/Run/run_base.gd"
# The text, hearts, and fades on the screen during a run.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SCREEN ---

func pause(seconds: float):
	await Juice.get_tree().create_timer(seconds).timeout

func fade(target: float):
	var tween := create_tween()
	tween.tween_property(curtain, "color:a", target, 0.14)
	await tween.finished

func show_banner(title: String, text: String, seconds: float):
	big_text.text = title
	big_text.scale = Vector2.ONE
	small_text.text = text
	if banner_tween:
		banner_tween.kill()
	banner_tween = create_tween()
	for item in [big_text, small_text]:
		item.modulate.a = 0.0
		banner_tween.parallel().tween_property(item, "modulate:a", 1.0, 0.15)
	banner_tween.tween_interval(seconds)
	banner_tween.tween_property(big_text, "modulate:a", 0.0, 0.3)
	banner_tween.parallel().tween_property(small_text, "modulate:a", 0.0, 0.3)

func update_hearts():
	while pips.size() < player.max_health:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 16)
		pip.material = heart_paint
		hearts.add_child(pip)
		pips.append(pip)
	while pips.size() > player.max_health:
		pips.pop_back().queue_free()
	for i in pips.size():
		pips[i].color = Color("e8283c") if i < player.health else Color("3a1c22")
		# Your last heart beats
		var beat := 0.0
		if i == 0 and player.health == 1:
			beat = 0.25 * pow(absf(sin(Time.get_ticks_msec() * 0.006)), 4.0)
		pips[i].pivot_offset = pips[i].size / 2.0
		pips[i].scale = Vector2.ONE * (1.0 + beat)

func paint_purse():
	Pixels.draw_icon(purse, "web", Vector2(12, 92), 2.0, Color("60d8c8"))
	# Everything you've found, in rows of five
	for i in items.owned.size():
		var item: Dictionary = items.ITEMS[items.owned[i]]
		var spot := Vector2(12 + (i % 5) * 22, 118 + int(i / 5.0) * 22)
		Pixels.draw_icon(purse, item.icon, spot, 2.0, item.color)

func make_text(layer: CanvasLayer, font_size: int, y: float) -> Label:
	var label := Label.new()
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color("14110f"))
	label.add_theme_constant_override("outline_size", 6)
	label.modulate.a = 0.0
	return label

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

	heart_paint = make_heart()
	hearts = HBoxContainer.new()
	hearts.position = Vector2(10, 10)
	hearts.add_theme_constant_override("separation", 3)
	hearts.add_to_group("hud")
	layer.add_child(hearts)

	purse = Node2D.new()
	purse.draw.connect(paint_purse)
	purse.add_to_group("hud")
	layer.add_child(purse)
	web_count = Label.new()
	web_count.position = Vector2(34, 88)
	web_count.add_theme_font_size_override("font_size", 16)
	web_count.add_theme_color_override("font_outline_color", Color("14110f"))
	web_count.add_theme_constant_override("outline_size", 5)
	purse.add_child(web_count)

	big_text = make_text(layer, 26, 58.0)
	small_text = make_text(layer, 13, 90.0)

	var map := FloorMap.new()
	map.run = self
	add_child(map)
