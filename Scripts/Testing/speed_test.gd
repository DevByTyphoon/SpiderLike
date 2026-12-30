extends CanvasLayer
# Press F3 in a cleared room. It fills the room with spiders, then switches off
# one part of the game at a time to see how much each part costs.
# The results are saved in speed_test.txt in the project folder.

const Baby := preload("res://Scripts/Player/spiderling.gd")
const ENEMIES := 24
const BABIES := 12
const WARM_UP := 0.6
const MEASURE := 2.5

var run
var player
var testing := false
var next_elite := 0
var next_enemy := 0
var next_rank := 0
var label: Label
var spiders := []
var helpers := []
var lines := []
var base := 0.0

func _ready():
	layer = 50
	label = Label.new()
	label.position = Vector2(8, 60)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)

func _input(event):
	# F1 goes through the newest enemies: pelican, molting, peacock, slingshot, bolas, dewdrop, ogre, fishing, mirror, diving bell, wheel, cellar, then a swarm
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1:
		if not testing and run.menus.state == "play" and run.room_is_clear:
			var id: String = ["pelican", "molting", "peacock", "slingshot", "bolas", "dewdrop", "ogre", "fishing", "mirror", "bell", "wheel", "cellar", "swarm"][next_enemy % 13]
			next_enemy += 1
			run.met.erase(id)
			run.introduce(id)
			if id == "swarm":
				run.spawn_swarm(9)
			else:
				run.spawn(false, load(run.KINDS[id][0]))
		return
	# F2 brings out the next mini boss, right where you are
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		if not testing and run.menus.state == "play" and run.room_is_clear and Juice.get_enemies().is_empty():
			run.elite_fight(["hive", "regius", "rattlejaw", "landlord"][next_elite % 4])
			next_elite += 1
		return
	# F6 plays his rank up animations one at a time
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F6:
		if not testing and run.menus.state == "play":
			run.player.rank_color = [Color("a8d060"), Color("ffb040"), Color("ff7030"), Color("ff3050")][next_rank % 4]
			run.player.acting.start("rank%d" % (next_rank % 4 + 1))
			next_rank += 1
		return
	# F4 takes you straight to Hollowfang. Press it in any cleared room
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F4:
		if not testing and run.menus.state == "play" and run.room_is_clear:
			run.boss_floor = 2
			run.skip_to_boss = true
		return
	# F9 takes you to the boss of the Mossy Den the same way
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9:
		if not testing and run.menus.state == "play" and run.room_is_clear:
			run.boss_floor = 1
			run.skip_to_boss = true
		return
	#f7 will skip a floor to go to the next this is for testing.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F7:
		if not testing and run.menus.state == "play" and run.room_is_clear:
			run.skip_floor = true
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		if testing:
			return
		if run.menus.state != "play" or not run.room_is_clear:
			label.text = "Speed test: clear this room first, then press F3"
			return
		start()

func _physics_process(_delta):
	if testing:
		# You can't get hurt, and nothing freezes or slows down
		player.safe_until = Time.get_ticks_msec() + 1000
		Juice.calm(1.0)

func start():
	testing = true
	player = run.player
	lines = []
	var screen := get_viewport().get_viewport_rid()
	var old_vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(screen, true)

	note("SPIDERLIKE SPEED TEST   Godot %s" % Engine.get_version_info().string)
	note("CPU: %s   GPU: %s" % [OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	note("Window: %s   Room: %s   Lights: %d" % [DisplayServer.window_get_size(), run.room.half * 2.0, find("PointLight2D").size()])
	note("%-26s %8s %8s %8s %8s %8s %8s %8s %8s" % ["", "avg ms", "fps", "1% low", "worst", "cpu ms", "gpu ms", "physics", "draws"])

	await measure("Empty room")
	fill_room()
	await get_tree().create_timer(1.0, true, false, true).timeout
	base = await measure("Everything on")

	switch(parts("Body/Legs"), false)
	await measure("No legs")
	switch(parts("Body/Legs"), true)

	var lights := find("PointLight2D")
	for lamp in lights:
		lamp.enabled = false
	await measure("No lights")
	for lamp in lights:
		if is_instance_valid(lamp):
			lamp.enabled = true

	var flairs := []
	for spider in spiders:
		flairs.append(spider.flair)
	switch(flairs, false)
	await measure("No eyes or sway")
	switch(flairs, true)

	switch([run.room.shadows], false)
	await measure("No shadows")
	switch([run.room.shadows], true)

	var hud := get_tree().get_nodes_in_group("hud")
	for item in hud:
		item.visible = false
	await measure("No HUD")
	for item in hud:
		item.visible = true

	for spider in spiders:
		spider.set_physics_process(false)
	await measure("Enemies frozen")
	for spider in spiders:
		spider.set_physics_process(true)

	for baby in helpers:
		if is_instance_valid(baby):
			baby.queue_free()
	await measure("No babies")

	shooting = true
	shoot()
	await measure("400 bullets")
	shooting = false
	Juice.wipe_bullets(Vector2.ZERO, 5000.0)

	storming = true
	storm()
	await measure("Lots of blood")
	storming = false
	await measure("After the blood")

	for spider in spiders:
		spider.queue_free()
	await measure("Empty room again")

	RenderingServer.viewport_set_measure_render_time(screen, false)
	DisplayServer.window_set_vsync_mode(old_vsync)
	save()
	spiders.clear()
	helpers.clear()
	testing = false

func fill_room():
	for i in ENEMIES:
		var scene: PackedScene = run.spitter_scene if i % 3 == 2 and run.spitter_scene else run.spider_scene
		var spider = scene.instantiate()
		spider.max_health = 99999
		spider.max_leapers = 6
		spider.position = run.room.free_spot(player.global_position, 150.0)
		run.get_parent().add_child(spider)
		spiders.append(spider)
	for i in BABIES:
		var baby := Baby.new()
		baby.mother = player.get_node("Body")
		baby.health = 99999
		baby.position = player.global_position + Vector2.RIGHT.rotated(TAU * i / BABIES) * 30.0
		get_tree().current_scene.add_child(baby)
		helpers.append(baby)

var shooting := false

func shoot():
	while shooting:
		Juice.fire_ring(Vector2.ZERO, 40, 110.0, randi() % 4, randf() * TAU, 0.5, 2.4)
		await get_tree().create_timer(0.24, true, false, true).timeout

var storming := false

func storm():
	# About as much blood as a really good fight
	while storming:
		for i in 2:
			var spot: Vector2 = spiders.pick_random().global_position
			Juice.burst(spot, Vector2.RIGHT.rotated(randf() * TAU), 26, Color("d0342c"), 30.0, 1.4)
		await get_tree().create_timer(0.1, true, false, true).timeout

func measure(title: String) -> float:
	label.text = "Speed test: %s\nStand still, this takes about 40 seconds" % title
	await get_tree().create_timer(WARM_UP, true, false, true).timeout
	var screen := get_viewport().get_viewport_rid()
	var frames := []
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var physics := 0.0
	var started := Time.get_ticks_usec()
	var last := started
	while Time.get_ticks_usec() - started < MEASURE * 1000000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(screen) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(screen)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		physics = maxf(physics, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)

	var total := 0.0
	for frame: float in frames:
		total += frame
	var count := float(frames.size())
	var average := total / count
	frames.sort()
	var slow: float = frames[int(count * 0.99)]
	var saved := ""
	if base > 0.0:
		saved = "   %+.2f ms" % (average - base)
	note("%-26s %8.2f %8.0f %8.2f %8.2f %8.2f %8.2f %8.2f %8.0f%s" % [
		title, average, 1000.0 / average, slow, frames[-1], cpu / count, gpu / count, physics, draws / count, saved])
	return average

func find(type: String) -> Array:
	return get_tree().current_scene.find_children("*", type, true, false)

func parts(path: String) -> Array:
	var found := [player.get_node(path)]
	for spider in spiders:
		found.append(spider.get_node(path))
	return found

func switch(nodes: Array, on: bool):
	for node in nodes:
		node.visible = on
		node.set_process(on)
		node.set_physics_process(on)

func note(line: String):
	lines.append(line)
	print(line)

func save():
	var file := FileAccess.open("res://speed_test.txt", FileAccess.WRITE)
	if file == null:
		label.text = "Speed test done, but it couldn't save. Copy it from the Output panel"
		return
	file.store_string("\n".join(PackedStringArray(lines)) + "\n")
	file.close()
	label.text = "Speed test done! It's saved in speed_test.txt"
	await get_tree().create_timer(5.0, true, false, true).timeout
	label.text = ""
