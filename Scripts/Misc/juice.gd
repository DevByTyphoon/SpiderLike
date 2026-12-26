extends "res://Scripts/Juice/juice_screen.gd"
# This is the main script. The rest of it is in the Juice folder, and each part builds on the last:
#   juice_base.gd        Settings, and the lists that the other parts share.
#   juice_sound.gd       Every sound in the game.
#   juice_time.gd        Freezes, slow motion, and the camera.
#   juice_bullets.gd     The bullet list, and quick ways to draw dots.
#   juice_effects.gd     Sparks, rings, blood, corpses, and marks on the floor.
#   juice_screen.gd      The red edges when you are nearly dead.

func flash_paint() -> ShaderMaterial:
	if flash_shader == null:
		flash_shader = Shader.new()
		flash_shader.code = """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, tint.rgb, amount);
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = flash_shader
	return paint

func _ready():
	# Anything drawn with this ignores the darkness, so it seems to glow
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	shrink = Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.5, 0.8))
	shrink.add_point(Vector2(1, 0))
	make_dot()
	make_bullets()
	make_screen()
	load_game()

# --- SAVING ---

func load_game():
	var file := ConfigFile.new()
	if file.load(SAVE_FILE) == OK:
		for key in settings:
			settings[key] = file.get_value("settings", key, settings[key])
		for key in records:
			records[key] = file.get_value("records", key, records[key])
	apply_settings()

func save_game():
	var file := ConfigFile.new()
	for key in settings:
		file.set_value("settings", key, settings[key])
	for key in records:
		file.set_value("records", key, records[key])
	file.save(SAVE_FILE)

func apply_settings():
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	var full := DisplayServer.WINDOW_MODE_FULLSCREEN
	var is_full := DisplayServer.window_get_mode() == full
	if settings.fullscreen and not is_full:
		DisplayServer.window_set_mode(full)
	elif not settings.fullscreen and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _process(delta):
	time += delta
	update_aim()
	update_camera(delta)
	update_screen(delta)
