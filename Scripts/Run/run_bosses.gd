extends "res://Scripts/Run/run_fights.gd"
# Mini bosses, and the big boss at the end of a floor.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

# --- ROOMS ---

func new_offer(kind: String, price: int) -> Dictionary:
	return {"kind": kind, "price": price, "taken": false, "id": items.pick_new() if kind == "item" else ""}

# --- MINI BOSSES ---

# scene, name, title, health

const ELITES := {
	"regius": ["res://Scenes/MiniBosses/elite_jumper.tscn", "REGIUS", "The Crowned Leaper", 28],
	"rattlejaw": ["res://Scenes/MiniBosses/elite_spitter.tscn", "RATTLEJAW", "The Living Machine Gun", 25],
	"landlord": ["res://Scenes/MiniBosses/elite_trapdoor.tscn", "THE LANDLORD", "Every hole is his", 28],
	"hive": ["res://Scenes/MiniBosses/elite_hive.tscn", "THE HIVE MIND", "One mind, many mouths", 18],
}

# Which regular spider each one is the scary version of
const ELITE_OF := {"regius": "jumper", "rattlejaw": "spitter", "landlord": "trapdoor", "hive": "swarm"}

func pick_elite(planned: String) -> String:
	# You never fight one before you've met the normal kind
	if met.has(ELITE_OF[planned]):
		return planned
	var choices := []
	for id: String in ELITE_OF:
		if met.has(ELITE_OF[id]) and (id != "landlord" or floor_number > 1):
			choices.append(id)
	return "regius" if choices.is_empty() else choices.pick_random()

func elite_fight(id: String):
	var info: Array = ELITES[id]
	var elite = load(info[0]).instantiate()
	elite.position = room.free_spot(player.global_position, 380.0)
	toughen(elite, 0, 1.0 + (get_level().speed - 1.0) * 0.5 + 0.05 * (floor_number - 1))
	elite.max_health = info[3] + 9 * get_level().health + 8 * (floor_number - 1)

	for i in 3:
		Juice.burst(elite.position, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.6 + 0.3 * i)
		Juice.shake(0.3)
		Juice.play("slam", 0.6 + 0.15 * i, -8.0)
		await pause(0.22)
	if id != "landlord":
		room.dig_hole(elite.position)
	get_parent().add_child(elite)
	name_card(info[1], info[2])
	Juice.shake(0.8)
	Juice.play("kill", 0.45, 2.0)
	show_bar(elite, info[1])

	var spot: Vector2 = elite.position
	while is_instance_valid(elite) and player.health > 0:
		spot = elite.global_position
		await Juice.get_tree().process_frame
	if player.health <= 0:
		return
	for i in 8:
		drop("web", spot)
	drop("heart", spot)
	show_banner("%s Defeated" % info[1].capitalize(), "", 1.6)

func name_card(title: String, words: String):
	# The name slams onto the screen
	show_banner(title, words, 2.0)
	big_text.pivot_offset = big_text.size / 2.0
	big_text.scale = Vector2(3.0, 3.0)
	create_tween().tween_property(big_text, "scale", Vector2(1.5, 1.5), 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)

func show_bar(enemy, title: String):
	var bar := BossBar.new()
	bar.boss = enemy
	bar.title = title
	boss_layer = CanvasLayer.new()
	add_child(boss_layer)
	boss_layer.add_child(bar)

# --- BIG BOSSES ---

# scene, name, title, health, what it says when you win
# To rename one, just change it here
const BOSSES := {
	"lynx": ["res://Scenes/Bosses/lynx_boss.tscn", "THORNMOTHER", "Keeper of the Mossy Den", 65, "Thornmother Has Fallen"],
	"hollowfang": ["res://Scenes/Bosses/goliath_birdeater.tscn", "HOLLOWFANG", "Elder of the Old Burrow", 90, "Hollowfang Has Fallen"],
}
const BOSS_PRIZE := Vector2(0, 200)

func boss_fight(id: String):
	var info: Array = BOSSES[id]
	var cell: Dictionary = plan.cells[here]
	var level := get_level()
	var boss = load(info[0]).instantiate()
	boss.boss = true
	boss.position = Vector2.ZERO
	toughen(boss, 0, 1.0 + (level.speed - 1.0) * 0.6)
	# They come back every four floors, and they come back tougher
	boss.max_health = info[3] + (35 if id == "hollowfang" else 20) * level.health + 12 * maxi(floor_number - 2, 0)
	get_parent().add_child(boss)

	# The entrance. You can't move, and the camera drifts over to him
	player.end_aim()
	player.velocity = Vector2.ZERO
	player.set_physics_process(false)
	var camera: Camera2D = player.get_node("Camera2D")
	var home := camera.position
	var pan := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	pan.tween_property(camera, "position", home + (boss.global_position - player.global_position) * 0.7, 0.8)
	await pause(1.0)
	boss.wake_up()
	await pause(0.7)
	boss.roar()
	name_card(info[1], info[2])
	await pause(1.0)
	var back := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	back.tween_property(camera, "position", home, 0.4)
	player.set_physics_process(true)

	show_bar(boss, info[1])

	while is_instance_valid(boss) and player.health > 0:
		await Juice.get_tree().process_frame
	if player.health <= 0:
		return

	# His brood dies with him, the pit opens, and he leaves something behind
	end_brood()
	for shot in get_tree().get_nodes_in_group("shots"):
		shot.queue_free()
	await pause(0.9)
	end_brood()  # anyone who was still climbing out of a burrow
	room.open_pit()
	cell.offers = [new_offer("item", 0)]
	var prize := Offer.new()
	prize.info = cell.offers[0]
	prize.run = self
	prize.position = BOSS_PRIZE
	room.add_child(prize)
	show_banner(info[4], "The way down is open", 2.6)

var boss_layer: CanvasLayer

func end_brood():
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.dead:
			enemy.take_damage(999, Vector2.UP * 600.0, 0.5)

func call_brood():
	# He hisses, and a few of the young come running
	if Juice.get_enemies().size() >= 4:
		hurry_pack()
		return
	for i in 2:
		spawn(false, spider_scene)

func on_boss_dead(spot: Vector2):
	for i in 16:
		drop("web", spot)
	for i in 2:
		drop("heart", spot)
