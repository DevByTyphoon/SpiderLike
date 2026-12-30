extends "res://Scripts/Run/run_loot.gd"
# Who shows up in each fight, and what happens when you clear the room.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

# --- FIGHTS ---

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
			if id == "":
				break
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

	# A burrow opens up first, so you get a warning. Trapdoors only puff some dirt, and ogres come from above
	if scene != trapdoor_scene and not scene.resource_path.contains("ogre"):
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

# --- WHO LIVES WHERE ---

# Every enemy, with the name and tip that show up the first time you meet it

const KINDS := {
	"jumper": ["res://Scenes/Enemies/jumping_spider.tscn", "Jumping Spider", "Red circles show where it lands"],
	"trapdoor": ["res://Scenes/Enemies/trapdoor_spider.tscn", "Trapdoor Spider", "Watch the floor for silk"],
	"swarm": ["", "Social Spiders", "They think as one, so break up the group"],
	"spitter": ["res://Scenes/Enemies/spitting_spider.tscn", "Spitting Spider", "Spin or Counter to knock its glue back"],
	"wheel": ["res://Scenes/Enemies/wheel_spider.tscn", "Wheel Spider", "Hit it hard while it rolls to go bowling"],
	"cellar": ["res://Scenes/Enemies/cellar_spider.tscn", "Cellar Spider", "Get to it before it finishes shaking"],
	"bell": ["res://Scenes/Enemies/diving_bell_spider.tscn", "Diving Bell Spider", "Pop its bubble before it can be hurt"],
	"mirror": ["res://Scenes/Enemies/mirror_spider.tscn", "Mirror Spider", "Don't shoot while its back is shiny"],
	"fishing": ["res://Scenes/Enemies/fishing_spider.tscn", "Fishing Spider", "Watch for shadows under the ice"],
	"ogre": ["res://Scenes/Enemies/ogre_spider.tscn", "Ogre-Faced Spider", "If a shadow has eyes, move. Or slam it"],
	"molting": ["res://Scenes/Enemies/molting_spider.tscn", "Molting Spider", "Hit him while he's soft. Don't trust the shells"],
	"peacock": ["res://Scenes/Enemies/peacock_spider.tscn", "Peacock Spider", "His dance makes everyone stronger. Ruin it"],
	"slingshot": ["res://Scenes/Enemies/slingshot_spider.tscn", "Slingshot Spider", "Hit it while the web is stretched"],
	"bolas": ["res://Scenes/Enemies/bolas_spider.tscn", "Bolas Spider", "Dodge to get unstuck from the ball"],
	"pelican": ["res://Scenes/Enemies/pelican_spider.tscn", "Pelican Spider", "Get close, where it can't reach you"],
	"dewdrop": ["res://Scenes/Enemies/dewdrop_spider.tscn", "Dewdrop Spider", "It steals your webs. Catch it before it gets away"],
}

# Which enemies live on each floor, and how common they are. Every floor only has its own.
# On floor 1, one new kind joins every fight, in this order
const ROSTERS := {
	"Mossy Den": {"jumper": 10.0, "swarm": 2.0, "spitter": 3.5, "peacock": 2.0},
	"Old Burrow": {"trapdoor": 4.0, "wheel": 4.5, "cellar": 3.0, "ogre": 3.0},
	"Cold Hollow": {"bell": 6.0, "mirror": 5.0, "fishing": 4.0, "molting": 3.0},
	"The Nest": {"slingshot": 6.0, "bolas": 3.5, "pelican": 4.0, "dewdrop": 2.0},
}

var met := {}
var new_this_wave := false
var coming := {}   # how many of each are still climbing out

# No more than this many at once
const MOST := {"trapdoor": 5, "wheel": 4, "cellar": 3, "bell": 4, "mirror": 3, "fishing": 3, "ogre": 2,
	"molting": 2, "peacock": 1, "slingshot": 5, "bolas": 3, "pelican": 3, "dewdrop": 2}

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
	names = names.filter(func(id): return met.has(id) and not is_full(id))
	var total := 0.0
	for id in names:
		total += roster[id]
	var pick := randf() * total
	for id in names:
		pick -= roster[id]
		if pick <= 0.0:
			return id
	return ""   # everyone is full, so this wave stays small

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
