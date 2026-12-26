extends "res://Scripts/Run/run_bosses.gd"
# Walking into rooms, leaving them, and buying what is inside.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

# --- ROOMS ---

func enter_room(came: Vector2i):
	if room:
		room.free()
	var cell: Dictionary = plan.cells[here]
	plan.reveal_around(here)
	room = Room.new()
	$"../Floor".add_child(room)
	room.build(cell, floor_number, plan.neighbors(here))
	room_is_clear = cell.cleared
	if cell.cleared:
		room.open_doors(false)

	# Come in through the door opposite the one you left by
	var way := Vector2(came)
	player.global_position = way * 95.0 - way * room.half if came != Vector2i.ZERO else Vector2(0, 70)
	player.velocity = way * 220.0
	player.get_node("Body").scale = Vector2.ONE
	player.set_physics_process(true)
	player.reset_physics_interpolation()
	player.get_node("Camera2D").reset_smoothing()
	for baby in get_tree().get_nodes_in_group("babies"):
		baby.arrive(player.global_position)

	if cell.offers.is_empty():
		stock(cell)
	for i in cell.offers.size():
		if not cell.offers[i].taken:
			var offer := Offer.new()
			offer.info = cell.offers[i]
			offer.run = self
			offer.position = Vector2(0, -10) if cell.offers.size() == 1 else Vector2(-190 + i * 190, 40)
			if cell.type == "boss":
				offer.position = BOSS_PRIZE
			room.add_child(offer)
	for spot in cell.get("hearts", []):
		drop("heart", spot, false)

func leave_room():
	# Loose webs come with you, and hearts wait where you left them
	var cell: Dictionary = plan.cells[here]
	cell.hearts = []
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if pickup.kind == "web":
			webs += 1
		else:
			cell.hearts.append(pickup.position)
		pickup.free()
	for shot in get_tree().get_nodes_in_group("shots"):
		shot.queue_free()
	items.clear_room_stuff()

func stock(cell: Dictionary):
	if cell.type == "item":
		cell.offers = [new_offer("item", 0)]
	elif cell.type == "shop":
		cell.offers = [new_offer("heart", heart_price), new_offer("item", item_price), new_offer("upgrade", upgrade_price)]

func take_offer(offer):
	var info: Dictionary = offer.info
	if info.kind == "heart" and player.health >= player.max_health:
		offer.nag_wait = 1.5
		show_banner("You're already full", "", 1.0)
		return
	if offer.get_price() > 0:
		Juice.play("buy", 1.0, 0.0, true)
	webs -= offer.get_price()
	info.taken = true
	offer.queue_free()
	Juice.ring(player.global_position, 120.0, offer.get_look()[2])
	if info.kind == "item":
		Juice.play("item_get", 1.0, 0.0, true)
	elif info.kind == "heart":
		Juice.play("heart_get", 1.0, 0.0, true)
	match info.kind:
		"item":
			items.take(info.id)
			show_banner(items.ITEMS[info.id].name, items.ITEMS[info.id].text, 2.8)
		"heart":
			player.health = mini(player.health + 2, player.max_health)
		"upgrade":
			$Upgrades.choose()
