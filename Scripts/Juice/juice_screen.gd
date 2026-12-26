extends "res://Scripts/Juice/juice_effects.gd"
# The red edges when you are nearly dead.
# It is one part of juice.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SCREEN EDGES ---

func make_screen():
	var layer := CanvasLayer.new()
	add_child(layer)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float red = 0.0;
uniform float focus = 0.0;
void fragment() {
	float edge = smoothstep(0.45, 1.05, distance(UV, vec2(0.5)) * 1.4);
	vec3 shade = mix(vec3(0.03, 0.02, 0.04), vec3(0.75, 0.04, 0.08), red);
	COLOR = vec4(shade, edge * max(mix(0.3, 0.85, red), focus * 0.8));
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	screen = ColorRect.new()
	screen.material = paint
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

const LOW_HEALTH := 3
var danger := ""
var danger_player: AudioStreamPlayer

func update_danger(health: int):
	# Loops a warning while you're hurt. It pauses by itself when the game does
	var wanted := ""
	if health == 1:
		wanted = "lethal_health"
	elif health > 1 and health <= LOW_HEALTH:
		wanted = "low_health"
	if hushed:
		wanted = ""
	if wanted == danger:
		return
	danger = wanted
	if is_instance_valid(danger_player):
		danger_player.queue_free()
	danger_player = null
	if wanted == "":
		return
	var version: Array = sounds[wanted][0]
	var stream = version[0]
	stream.loop = true
	danger_player = AudioStreamPlayer.new()
	danger_player.stream = stream
	danger_player.volume_db = version[1]
	add_child(danger_player)
	danger_player.play()

func update_screen(delta):
	hurt_flash = move_toward(hurt_flash, 0.0, 2.0 * delta)
	var red := hurt_flash
	var player = get_tree().get_first_node_in_group("player")
	update_danger(player.health if player else 0)
	if player:
		if player.health < last_health:
			hurt_flash = 1.0
		last_health = player.health
		if player.health == 1:
			red = maxf(red, 0.4 + 0.2 * sin(time * 6.0))
	screen.material.set_shader_parameter("red", red)
	# The edges close in while you aim
	screen.material.set_shader_parameter("focus", (1.0 - aim_speed) / (1.0 - AIM_SPEED))
