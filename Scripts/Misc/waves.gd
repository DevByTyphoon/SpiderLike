extends "res://Scripts/Run/run_rooms.gd"
# Runs the whole game: floors, moving between rooms, fights, shops, and the HUD.
#
# This is the main script. The rest of it is in the Run folder, and each part builds on the last:
#   run_base.gd          What every part of a run shares: the difficulty levels, and what is going on right now.
#   run_screen.gd        The text, hearts, and fades on the screen during a run.
#   run_loot.gd          Webs and hearts that enemies and cocoons drop.
#   run_fights.gd        Who shows up in each fight, and what happens when you clear the room.
#   run_bosses.gd        Mini bosses and Hollowfang.
#   run_rooms.gd         Walking into rooms, leaving them, and buying what is inside.

func _ready():
	add_to_group("run")
	trapdoor_scene = load("res://Scenes/Enemies/trapdoor_spider.tscn")
	goliath_scene = load("res://Scenes/Bosses/goliath_birdeater.tscn")
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")
	player.add_child(Room.light(Color("ffe8c8"), 5.0, 0.55))
	items = Items.new()
	items.run = self
	get_parent().add_child(items)
	make_screen()
	menus = Menus.new()
	menus.run = self
	add_child(menus)
	# Press F3 to test the speed. It only exists in the editor, never in a build
	if OS.has_feature("editor"):
		var test := SpeedTest.new()
		test.run = self
		add_child(test)
	run_game()

func _process(delta):
	if player == null or hearts == null:
		return
	update_pack(delta)
	update_hearts()
	web_pop = move_toward(web_pop, 0.0, delta * 4.0)
	web_count.text = str(webs)
	web_count.scale = Vector2.ONE * (1.0 + 0.4 * web_pop)
	purse.queue_redraw()

# --- FLOORS ---

func run_game():
	while is_inside_tree():
		if skip_to_boss:
			floor_number = 1
		floor_number += 1
		plan = FloorPlan.new(floor_number)
		if items.has("map"):
			plan.reveal_all()
		here = Vector2i.ZERO
		var came := Vector2i.ZERO
		var just_arrived := true
		if skip_to_boss:
			skip_to_boss = false
			for cell in plan.cells.values():
				if cell.type == "boss":
					here = cell.spot
					came = -plan.neighbors(here).keys()[0]
		while true:
			enter_room(came)
			if just_arrived and floor_number == 1 and not Juice.skip_title:
				await wait_on_title()
			else:
				# Try Again skips the title, so it needs its own start sound
				if just_arrived and floor_number == 1:
					Juice.play("run_start", 1.0, 0.0, true)
				await fade(0.0)
			if just_arrived:
				show_banner("Floor %d" % floor_number, room.theme.name, 2.4)
				just_arrived = false

			# Comes back with the door you left by, ZERO for the pit, or null if you died
			var way = await play_room()
			if way == null:
				return
			await fade(1.0)
			leave_room()
			if way == Vector2i.ZERO:
				break
			came = way
			here += came

func wait_on_title():
	# The first room sits behind the title screen until you press Play
	player.set_physics_process(false)
	menus.show_title()
	await fade(0.0)
	while menus.state != "play":
		await Juice.get_tree().process_frame
	player.set_physics_process(true)

func play_room():
	var cell: Dictionary = plan.cells[here]
	if not cell.cleared:
		var hits_before: int = player.hits_taken
		await pause(0.3)
		if cell.boss == "hollowfang":
			await boss_fight()
		elif cell.boss != "":
			if met.is_empty():
				# Straight here from the start. Meet some regular spiders first
				var warm_up := cell.duplicate()
				warm_up.waves = 1
				await fight(warm_up)
				if player.health <= 0:
					return null
			await elite_fight(pick_elite(cell.boss))
		else:
			await fight(cell)
		if player.health <= 0:
			return null
		await finish_room(cell, player.hits_taken == hits_before)
	room_is_clear = true

	# The pit only counts once you've stepped off it, so it can't open under you
	var pit_ready := false
	while true:
		await Juice.get_tree().process_frame
		if player.health <= 0:
			return null
		var side: Vector2i = room.exit_side(player.global_position)
		if side != Vector2i.ZERO:
			return side
		var over_pit: bool = player.global_position.length() < 56.0 and player.height <= 0.0
		if skip_to_boss:
			return Vector2i.ZERO
		if skip_floor:
			skip_floor = false
			return Vector2i.ZERO
		
		if not over_pit:
			pit_ready = true
		elif cell.type == "boss" and pit_ready:
			await fall()
			return Vector2i.ZERO

func fall():
	player.end_aim()
	player.set_physics_process(false)
	Juice.play("swing", 0.4)
	var body: Node2D = player.get_node("Body")
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_IN)
	tween.tween_property(player, "global_position", Vector2(0, 8), 0.5)
	tween.tween_property(body, "scale", Vector2(0.05, 0.05), 0.5)
	tween.tween_property(body, "rotation", body.rotation + 9.0, 0.5)
	await tween.finished
