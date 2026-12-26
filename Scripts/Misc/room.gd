extends "res://Scripts/Room/room_contents.gd"
# Builds one room from its spot on the floor plan: ground, walls, doors,
# boulders, sticky webs, cocoons to break, and lights.
#
# This is the main script. The rest of it is in the Room folder, and each part builds on the last:
#   room_base.gd         What every part of a room shares: its size, its colors, and the small helpers.
#   room_floor.gd        The ground, and everything lying on it.
#   room_walls.gd        Walls, webs, and the solid parts you bump into.
#   room_doors.gd        Doors, and the webs that lock them.
#   room_life.gd         Things that make a room feel alive: dust, mushrooms, the shopkeeper.
#   room_contents.gd     Decides where boulders, sticky webs, cocoons, and mushrooms go.

func build(new_cell: Dictionary, floor_number: int, new_doors: Dictionary):
	cell = new_cell
	doors = new_doors
	size = cell.size
	half = size / 2.0
	theme = THEMES[(floor_number - 1) % THEMES.size()].duplicate()
	room_seed = cell.seed
	if DenArt.has_art(theme.name):
		art = DenArt.new(self, theme.name)
		for shade in ["low", "mid", "high", "wall"]:
			theme[shade] = art.look[shade]
	player = get_tree().get_first_node_in_group("player")
	RenderingServer.set_default_clear_color(theme.wall.darkened(1.0 - DARKNESS))
	place_boulders()
	place_sticky_webs()
	place_ice()

	# Things added first are drawn first, so this goes from the floor up
	make_darkness()
	if art:
		add_painter("Outside", art.paint_outside)
	make_ground()
	if art and art.has_shadow():
		under = add_painter("Under", art.paint_under)
	add_painter("Details", paint_details)
	if cell.type == "boss":
		add_painter("Pit", paint_pit)
		$Pit.visible = cell.cleared  # a boss stands on it until you win
	add_painter("Decals", func(_node): pass)
	add_painter("Ice", paint_ice)
	add_painter("Sticky", paint_sticky)
	shadows = add_painter("Shadows", paint_shadows)
	add_painter("Boulders", paint_boulders)
	add_painter("Walls", paint_walls)
	add_painter("Webs", paint_webs)
	make_solids()
	make_doors()
	make_cocoons()
	make_mushrooms()
	make_motes()
	if art:
		art.add_flies()
		life = add_painter("Life", art.paint_life)
		life.material = Juice.bright
		if art.has_center:
			add_child(light(art.look.lamp, 3.2, 0.4, Vector2(0, -half.y + 30.0)))
	if cell.type == "shop":
		add_painter("Shopkeeper", paint_shopkeeper)
		add_child(light(Color("ffcf7a"), 2.4, 0.7, Vector2(0, -140)))
	if cell.type == "item":
		add_child(light(Color("ffd24a"), 2.2, 0.8))

func _process(delta):
	time += delta
	shadows.queue_redraw()
	if arrows:
		arrows.queue_redraw()
	if life:
		life.queue_redraw()
	if under:
		under.queue_redraw()
	if cell.type == "shop":
		$Shopkeeper.queue_redraw()
	if cell.type == "boss":
		$Pit.queue_redraw()

func _physics_process(_delta):
	if player == null:
		return
	player.ground_slow = 1.0
	for patch in sticky:
		if player.global_position.distance_to(patch[0]) < patch[1]:
			player.ground_slow = 0.55
	player.slippery = on_ice(player.global_position)
	slide_enemies(_delta)

func on_ice(spot: Vector2) -> bool:
	for patch in ice:
		if spot.distance_to(patch[0]) < patch[1]:
			return true
	return false

func slide_enemies(delta):
	for enemy in Juice.get_enemies():
		if not is_instance_valid(enemy) or enemy.dead or enemy.buried:
			continue
		var slide: Vector2 = enemy.get_meta("slide", Vector2.ZERO)
		if enemy.velocity.length() > slide.length() or not on_ice(enemy.global_position):
			slide = enemy.velocity.limit_length(500.0)
		else:
			slide = slide.lerp(enemy.velocity, 0.05)
			enemy.move_and_collide((slide - enemy.velocity) * delta)
		enemy.set_meta("slide", slide)
