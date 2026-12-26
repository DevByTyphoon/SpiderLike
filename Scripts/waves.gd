extends Node
# Runs the whole game: floors, moving between rooms, fights, shops, and the HUD.

const Room := preload("res://Scripts/room.gd")
const Menus := preload("res://Scripts/menus.gd")
const FloorPlan := preload("res://Scripts/floor_plan.gd")
const FloorMap := preload("res://Scripts/floor_map.gd")
const Items := preload("res://Scripts/items.gd")
const Pickup := preload("res://Scripts/pickup.gd")
const Offer := preload("res://Scripts/offer.gd")
const Pixels := preload("res://Scripts/pixels.gd")
const Swarm := preload("res://Scripts/swarm.gd")
const BossBar := preload("res://Scripts/boss_bar.gd")
const SpeedTest := preload("res://Scripts/speed_test.gd")

@export var spider_scene: PackedScene
@export var spitter_scene: PackedScene
@export var most_per_wave := 24

# The whole difficulty of the game lives in this table
#   crowd   = how many spiders             attackers = extra spiders allowed to attack at once
#   health  = extra health for each        speed     = how fast they move, aim, and recover
#   overlap = the next wave comes when only this many are left
#   hearts  = how often hearts drop        champions = extra chance of a champion
#   pack    = how many leap together       pack_wait = seconds between pack attacks
const LEVELS := [
	{"name": "Spiderling", "crowd": 1.0, "attackers": 0, "health": 0, "speed": 1.0, "overlap": 2, "hearts": 1.0, "champions": 0.0, "pack": 3, "pack_wait": 14.0},
	{"name": "Hunter", "crowd": 1.25, "attackers": 3, "health": 1, "speed": 1.22, "overlap": 5, "hearts": 0.5, "champions": 0.2, "pack": 4, "pack_wait": 9.0},
	{"name": "Apex", "crowd": 1.65, "attackers": 6, "health": 2, "speed": 1.4, "overlap": 8, "hearts": 0.25, "champions": 0.45, "pack": 5, "pack_wait": 6.5},
]

# Prices in webs
@export var item_price := 15
@export var heart_price := 5
@export var upgrade_price := 10

var player
var menus
var items
var plan
var room
var here := Vector2i.ZERO
var floor_number := 0
var room_is_clear := false
var webs := 0
var web_pop := 0.0
var fights_won := 0
var trapdoor_scene: PackedScene
var goliath_scene: PackedScene
var skip_to_boss := false  # F4 in the editor
var skip_floor := false
var cheers := ["Room Cleared!", "Squashed!", "Web Swept!", "Stylish!", "Grotesque!", "Sly!"]
var cheersnohit := ["Not a Scratch!", "Baller!", "Like A True arachnid!", "Insane!"]
var rooms_cleared := 0


var curtain: ColorRect
var hearts: HBoxContainer
var heart_paint: ShaderMaterial
var pips: Array[ColorRect] = []
var purse: Node2D
var web_count: Label
var big_text: Label
var small_text: Label
var banner_tween: Tween

func _ready():
	add_to_group("run")
	trapdoor_scene = load("res://Scenes/trapdoor_spider.tscn")
	goliath_scene = load("res://Scenes/goliath_birdeater.tscn")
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

func new_offer(kind: String, price: int) -> Dictionary:
	return {"kind": kind, "price": price, "taken": false, "id": items.pick_new() if kind == "item" else ""}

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

# --- FIGHTS ---

func get_level() -> Dictionary:
	return LEVELS[clampi(int(Juice.settings.difficulty), 0, 2)]

func fight(cell: Dictionary):
	# Bigger rooms get bigger waves, and more of them
	var crowd: float = (4.5 + floor_number * 1.3) * pow(room.area() * 1.35, 0.75) * get_level().crowd
	var per_wave := clampi(roundi(crowd), 2, most_per_wave)
	var total: int = cell.waves + (1 if floor_number >= 3 else 0)
	for wave in total:
		var champion: bool = randf() < 0.1 + 0.07 * floor_number + get_level().champions
		var left := mini(per_wave + wave, most_per_wave)
		new_this_wave = false
		coming = {}
		while left > 0:
			var id := pick_kind()
			introduce(id)
			if id == "swarm":
				# A whole colony takes the place of three regular spiders
				spawn_swarm([7, 9, 12][clampi(int(Juice.settings.difficulty), 0, 2)] + mini(floor_number - 1, 4))
				left -= 3
			else:
				coming[id] = coming.get(id, 0) + 1
				spawn(champion, load(KINDS[id][0]), id)
				champion = false
				left -= 1
			await pause(0.12)
		await pause(0.8)

		# The next wave starts early, but the last one must be wiped out
		var leftovers: int = 0 if wave == total - 1 else mini(get_level().overlap, per_wave - 1)
		while Juice.get_tree().get_nodes_in_group("enemies").size() > leftovers:
			await Juice.get_tree().process_frame

func spawn(champion: bool, scene: PackedScene, id := ""):
	var spot: Vector2 = room.free_spot(player.global_position, 300.0)

	# A burrow opens up first, so you get a warning. Trapdoors only puff some dirt
	if scene != trapdoor_scene:
		room.dig_hole(spot)
	Juice.burst(spot, Vector2.UP, 10, Color.LIGHT_GRAY, 180.0, 0.4)
	await pause(0.6)
	var spider := scene.instantiate()
	spider.position = spot
	spider.champion = champion
	spider.max_leapers = mini(2 + floor_number + get_level().attackers, 10)
	# Every floor makes them faster and tougher
	toughen(spider, get_level().health + floor_number - 1, get_level().speed * (1.0 + 0.06 * (floor_number - 1)))
	get_parent().add_child(spider)
	if coming.has(id):
		coming[id] -= 1
	Juice.burst(spot, Vector2.UP, 16, Color.LIGHT_GRAY, 180.0, 0.7)

# --- PACK ATTACKS ---
# Every so often a few jumpers crouch together, then leap from all sides.
# One goes for you, and the rest land where you'd run

var pack_left := 6.0

func update_pack(delta):
	if room_is_clear or player.health <= 0:
		pack_left = 4.0
		return
	pack_left -= delta
	if pack_left > 0.0:
		return
	var ready := []
	for enemy in Juice.get_enemies():
		if not is_instance_valid(enemy) or enemy.dead or not enemy.packs or enemy.rising > 0.0:
			continue
		# 0 is CREEP, so it isn't already busy with an attack
		if enemy.state == 0 and enemy.global_position.distance_to(player.global_position) < 400.0:
			ready.append(enemy)
	if ready.size() < 3:
		pack_left = 1.0
		return
	ready.shuffle()
	var pack: Array = ready.slice(0, get_level().pack)
	for i in pack.size():
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(TAU * i / (pack.size() - 1.0)) * 105.0
		pack[i].join_pack(i * 0.12, offset)
	Juice.play("kill", 0.45, -3.0)
	Juice.shake(0.3)
	pack_left = get_level().pack_wait * randf_range(0.8, 1.2)

func hurry_pack():
	pack_left = minf(pack_left, 0.25)

# --- MINI BOSSES ---
# scene, name, title, health

const ELITES := {
	"regius": ["res://Scenes/elite_jumper.tscn", "REGIUS", "The Crowned Leaper", 28],
	"rattlejaw": ["res://Scenes/elite_spitter.tscn", "RATTLEJAW", "The Living Machine Gun", 25],
	"landlord": ["res://Scenes/elite_trapdoor.tscn", "THE LANDLORD", "Every hole is his", 28],
	"hive": ["res://Scenes/elite_hive.tscn", "THE HIVE MIND", "One mind, many mouths", 18],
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

# --- HOLLOWFANG ---

const BOSS_NAME := "HOLLOWFANG"
const BOSS_TITLE := "Elder of the Old Burrow"
const BOSS_PRIZE := Vector2(0, 200)

func boss_fight():
	var cell: Dictionary = plan.cells[here]
	var level := get_level()
	var boss = goliath_scene.instantiate()
	boss.boss = true
	boss.position = Vector2.ZERO
	toughen(boss, 0, 1.0 + (level.speed - 1.0) * 0.6)
	boss.max_health = 65 + 15 * level.health + 12 * maxi(floor_number - 2, 0)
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
	name_card(BOSS_NAME, BOSS_TITLE)
	await pause(1.0)
	var back := create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	back.tween_property(camera, "position", home, 0.4)
	player.set_physics_process(true)

	show_bar(boss, BOSS_NAME)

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
	show_banner("Hollowfang Has Fallen", "The way down is open", 2.6)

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

func on_goliath_dead(spot: Vector2):
	for i in 16:
		drop("web", spot)
	for i in 2:
		drop("heart", spot)

# --- WHO LIVES WHERE ---
# Every enemy, with the name and tip that show up the first time you meet it

const KINDS := {
	"jumper": ["res://Scenes/jumping_spider.tscn", "Jumping Spider", "Red circles show where it lands"],
	"trapdoor": ["res://Scenes/trapdoor_spider.tscn", "Trapdoor Spider", "Watch the floor for silk"],
	"swarm": ["", "Social Spiders", "They think as one, so break up the group"],
	"spitter": ["res://Scenes/spitting_spider.tscn", "Spitting Spider", "Spin or Counter to knock its glue back"],
	"wheel": ["res://Scenes/wheel_spider.tscn", "Wheel Spider", "Hit it hard while it rolls to go bowling"],
	"cellar": ["res://Scenes/cellar_spider.tscn", "Cellar Spider", "Get to it before it finishes shaking"],
}

# Which enemies live on each floor, and how common they are.
# On floor 1, one new kind joins every fight, in this order
const ROSTERS := {
	"Mossy Den": {"jumper": 10.0, "swarm": 2.0, "spitter": 3.5},
	"Old Burrow": {"jumper": 6.0, "trapdoor": 4.0, "wheel": 4.5, "cellar": 3.0, "spitter": 2.0, "swarm": 0.8},
	"Cold Hollow": {"jumper": 9.0, "trapdoor": 3.0, "spitter": 4.5, "swarm": 1.2, "wheel": 1.5, "cellar": 1.5},
	"The Nest": {"jumper": 8.0, "trapdoor": 3.5, "spitter": 5.0, "swarm": 2.0, "wheel": 1.5, "cellar": 1.5},
}

var met := {}
var new_this_wave := false
var coming := {}   # how many of each are still climbing out

# No more than this many at once
const MOST := {"trapdoor": 4, "wheel": 3, "cellar": 2}

func pick_kind() -> String:
	var roster: Dictionary = ROSTERS[room.theme.name]
	var names := roster.keys()
	if floor_number == 1:
		names = names.slice(0, rooms_cleared + 1)
	# Anyone new always gets a turn, but only one new kind per wave
	if not new_this_wave:
		for id in names:
			if not met.has(id):
				return id
	names = names.filter(func(id): return met.has(id))
	var total := 0.0
	for id in names:
		total += roster[id]
	var pick := randf() * total
	for id in names:
		pick -= roster[id]
		if pick <= 0.0:
			return "jumper" if is_full(id) else id
	return "jumper"

func is_full(id: String) -> bool:
	# Some of them are only fun in small numbers
	if id == "swarm":
		return get_tree().get_nodes_in_group("swarms").size() >= (1 if floor_number < 3 else 2)
	if not MOST.has(id):
		return false
	var count: int = coming.get(id, 0)
	for enemy in Juice.get_enemies():
		if is_instance_valid(enemy) and enemy.scene_file_path == KINDS[id][0]:
			count += 1
	return count >= MOST[id]

func introduce(id: String):
	if met.has(id):
		return
	met[id] = true
	new_this_wave = true
	show_banner(KINDS[id][1], KINDS[id][2], 2.2)

func spawn_swarm(count: int):
	var spot: Vector2 = room.free_spot(player.global_position, 320.0)
	room.dig_hole(spot)
	Juice.burst(spot, Vector2.UP, 14, Color.LIGHT_GRAY, 180.0, 0.6)
	var swarm := Swarm.new()
	swarm.position = spot
	swarm.count = count
	swarm.speed = get_level().speed * (1.0 + 0.05 * (floor_number - 1))
	get_parent().add_child(swarm)

func toughen(spider, extra_health: int, speed: float):
	spider.max_health += extra_health * spider.bulk
	spider.creep_speed *= speed
	spider.crouch_time = maxf(spider.crouch_time / speed, spider.lock_time + 0.05)
	spider.rest_time /= speed
	# Time in the air changes less, so you can always see a landing coming
	spider.leap_time /= sqrt(speed)
	if "spit_wait" in spider:
		spider.spit_wait /= speed
		spider.glue_speed *= sqrt(speed)

func finish_room(cell: Dictionary, untouched: bool):
	cell.cleared = true
	room_is_clear = true
	Juice.wipe_bullets(Vector2.ZERO, 5000.0)
	rooms_cleared += 1
	fights_won += 1
	if cell.type == "fight":
		if untouched:
			show_banner(cheersnohit.pick_random(), "", 1.6)
		else:
			show_banner(cheers.pick_random(), "", 1.6)
		
	if cell.waves > 1:
		Juice.finale()
	Juice.play("kill", 0.6)
	Juice.shake(0.4)
	room.open_doors()
	items.on_room_clear(untouched)
	if randf() < (0.05 + 0.2 * cell.waves) * get_level().hearts:
		drop("heart", room.free_spot(player.global_position, 90.0), false)

	# Every second fight, you get to pick an upgrade. Mini bosses always give one
	if fights_won % 2 == 0 or cell.type == "elite":
		await pause(1.0)
		if player.health > 0:
			await $Upgrades.choose()

# --- WEBS AND HEARTS ---

func on_enemy_dead(spot: Vector2, champion: bool):
	var amount := 1 if randf() < 0.45 else 0
	if champion:
		amount = 5
		if randf() < 0.4 * get_level().hearts:
			drop("heart", spot)
	if Juice.heat >= 4:
		amount *= 2
	for i in amount * (2 if items.has("hoarder") else 1):
		drop("web", spot)
	items.on_enemy_dead(spot)

func on_cocoon_broken(spot: Vector2):
	if randf() < 0.07:
		drop("heart", spot)
	elif randf() < 0.55:
		for i in randi_range(1, 2) * (2 if items.has("hoarder") else 1):
			drop("web", spot)

func drop(kind: String, spot: Vector2, bounce := true):
	var pickup := Pickup.new()
	pickup.kind = kind
	pickup.run = self
	pickup.position = spot
	if not bounce:
		pickup.speed = Vector2.ZERO
	get_parent().add_child.call_deferred(pickup)

func collect(kind: String):
	if kind == "web":
		webs += 1
		web_pop = 1.0
		Juice.play("web_get")
	else:
		player.health = mini(player.health + 1, player.max_health)
		Juice.ring(player.global_position, 60.0, Color("ff4060"))
		Juice.play("heart_get", 1.0, 0.0, true)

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
