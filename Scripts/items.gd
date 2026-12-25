extends Node2D
# Items are strange finds that change how you play. Upgrades change your
# numbers, and items change your rules.
#
# To add one: give it a line in ITEMS, then do something with it below.
# take() is for things that happen once, and the on_... functions are for
# things that happen every time.

const ITEMS := {
	"venom": {"name": "Venom Glands", "text": "Your attacks poison enemies", "icon": "drop", "color": Color("7ae05a")},
	"static": {"name": "Static Fur", "text": "Every 4th hit zaps 3 more enemies", "icon": "bolt", "color": Color("ffe95a")},
	"volatile": {"name": "Gas Belly", "text": "The dead sometimes explode", "icon": "bomb", "color": Color("ff8a3c")},
	"flies": {"name": "Fly Friends", "text": "Three flies circle you and bite", "icon": "bug", "color": Color("9ad0ff")},
	"molt": {"name": "Spare Skin", "text": "Shed it to cheat death, once", "icon": "shield", "color": Color("e8dcc0")},
	"hoarder": {"name": "Hoarder's Nest", "text": "Double webs, and they fly to you", "icon": "web", "color": Color("60d8c8")},
	"glass": {"name": "Glass Fangs", "text": "+3 damage, but half your max health", "icon": "fang", "color": Color("bff4ff")},
	"moth": {"name": "Moth Dust", "text": "Getting hit stuns the whole room", "icon": "star", "color": Color("d8c0ff")},
	"harpoon": {"name": "Harpoon Silk", "text": "Web hits hard and reloads twice as fast", "icon": "claw", "color": Color("f4eee0")},
	"quills": {"name": "Quill Coat", "text": "Dodging sprays needles", "icon": "quill", "color": Color("ffb060")},
	"adrenaline": {"name": "Adrenaline", "text": "At 1 health: much faster, +2 damage", "icon": "heart", "color": Color("ff4060")},
	"leech": {"name": "Fat Leech", "text": "Clear a room without a scratch to heal", "icon": "drop", "color": Color("d03050")},
	"slow": {"name": "Amber Drop", "text": "Perfects and Counters slow time", "icon": "clock", "color": Color("ffb82e")},
	"titan": {"name": "Titan Molt", "text": "Grow huge: +2 health, wider spins", "icon": "egg", "color": Color("c08a56")},
	"tiny": {"name": "Shrinking Spore", "text": "Tiny, quick, and dodgy", "icon": "dash", "color": Color("a8f0a0")},
	"two_way": {"name": "Backward Bristles", "text": "Bristles fire behind you too", "icon": "quill", "color": Color("ff9ad0")},
	"coupon": {"name": "Lucky Moth", "text": "Everything in shops is half price", "icon": "moon", "color": Color("ffe9a0")},
	"quake": {"name": "Fault Line", "text": "Crunch and Slam send out shockwaves", "icon": "bomb", "color": Color("d0a070")},
	"map": {"name": "All-Seeing Eye", "text": "Shows every room on the map", "icon": "eye", "color": Color("80e0ff")},
	"beetle": {"name": "Beetle Heart", "text": "+1 max health, and heal fully", "icon": "heart", "color": Color("ff7050")},
	"silk": {"name": "Silk Trail", "text": "Dodging leaves webs that slow enemies", "icon": "web", "color": Color("ffffff")},
}

var owned: Array[String] = []
var offered: Array[String] = []
var run  # waves.gd fills this in

var player
var poisoned := []      # [enemy, seconds left, seconds until it hurts]
var hits := 0
var time := 0.0
var fly_wait := 0.0
var fly_trail := []     # webs from Silk Trail: [spot, seconds left]
var trail_wait := 0.0

func _ready():
	add_to_group("items")
	z_index = 3

func has(id: String) -> bool:
	return id in owned

func pick_new() -> String:
	# Never offers the same item twice in a run, unless it runs out
	var choices := ITEMS.keys().filter(func(id): return id not in offered)
	if choices.is_empty():
		choices = ITEMS.keys()
	var id: String = choices.pick_random()
	offered.append(id)
	return id

func take(id: String):
	owned.append(id)
	player = get_tree().get_first_node_in_group("player")
	match id:
		"glass":
			player.bonus_damage += 3
			player.max_health = maxi(int(ceil(player.max_health / 2.0)), 1)
			player.health = mini(player.health, player.max_health)
		"harpoon":
			player.web_damage += 3
			player.web_cooldown *= 0.5
		"titan":
			player.body_size *= 1.3
			player.sweep_radius *= 1.3
			player.slam_radius *= 1.3
			player.max_health += 2
			player.health += 2
		"tiny":
			player.body_size *= 0.72
			player.max_speed *= 1.18
			player.dodge_cooldown *= 0.7
		"two_way":
			player.two_way = true
		"quake":
			player.quake = true
		"beetle":
			player.max_health += 1
			player.health = player.max_health
		"map":
			run.plan.reveal_all()

# --- THINGS THAT HAPPEN EVERY TIME ---

func on_hit(enemy):
	hits += 1
	if has("venom"):
		for entry in poisoned:
			if is_same(entry[0], enemy):
				entry[1] = 3.2
				return zap(enemy)
		poisoned.append([enemy, 3.2, 0.8])
	zap(enemy)

func zap(enemy):
	if not has("static") or hits % 4 != 0:
		return
	var from: Vector2 = enemy.global_position
	var near := get_tree().get_nodes_in_group("enemies").filter(func(other):
		return other != enemy and not other.dead and other.global_position.distance_to(from) < 300.0)
	near.sort_custom(func(a, b): return a.global_position.distance_to(from) < b.global_position.distance_to(from))
	for other in near.slice(0, 3):
		Juice.bolt(from, other.global_position)
		other.chip(1, Color("ffe95a"))
	if not near.is_empty():
		Juice.play("hit", 2.2, -4.0)

func on_dodge():
	if has("quills"):
		for i in 10:
			player.shoot_hair(Vector2.RIGHT.rotated(TAU * i / 10.0), "bristles", 0.2)

func on_hurt():
	if has("moth"):
		Juice.ring(player.global_position, 700.0, Color("d8c0ff"))
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.stun(2.2)

func on_perfect():
	if has("slow"):
		Juice.slow(0.4, 1.0)

func on_enemy_dead(spot: Vector2):
	if has("volatile") and randf() < 0.35:
		explode(spot)

func on_room_clear(untouched: bool):
	if has("leech") and untouched and player.health < player.max_health:
		player.health += 1
		Juice.ring(player.global_position, 80.0, Color("ff4060"))
		Juice.play("swing", 0.5)

func use_spare_skin() -> bool:
	# Called when you're about to die. True means you didn't
	if not has("molt"):
		return false
	owned.erase("molt")
	return true

func explode(spot: Vector2):
	await Juice.get_tree().create_timer(0.12).timeout
	if not is_inside_tree():
		return
	Juice.ring(spot, 130.0, Color("ff8a3c"))
	Juice.burst(spot, Vector2.UP, 16, Color("ff8a3c"), 180.0, 1.3)
	Juice.shake(0.4)
	Juice.play("kill", 0.9, -6.0)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var away: Vector2 = enemy.global_position - spot
		if away.length() < 130.0 and not enemy.dead:
			enemy.take_damage(2, away.normalized() * 500.0, 0.2)

func _physics_process(delta):
	if delta <= 0.0 or owned.is_empty() or player == null or player.health <= 0:
		return
	time += delta
	update_poison(delta)
	update_flies(delta)
	update_trail(delta)
	if has("adrenaline"):
		var low: bool = player.health == 1
		player.rush = 1.35 if low else 1.0
		player.rush_damage = 2 if low else 0
	queue_redraw()

func update_poison(delta):
	poisoned = poisoned.filter(func(entry): return is_instance_valid(entry[0]) and not entry[0].dead and entry[1] > 0.0)
	for entry in poisoned:
		entry[1] -= delta
		entry[2] -= delta
		if entry[2] <= 0.0:
			entry[2] = 0.8
			entry[0].chip(1, Color("7ae05a"))

func fly_spot(i: int) -> Vector2:
	var way := Vector2.RIGHT.rotated(time * 3.2 + TAU * i / 3.0)
	return player.global_position + way * (95.0 + sin(time * 5.0 + i * 2.0) * 14.0)

func update_flies(delta):
	fly_wait -= delta
	if not has("flies") or fly_wait > 0.0:
		return
	for i in 3:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not enemy.dead and enemy.global_position.distance_to(fly_spot(i)) < 32.0:
				enemy.chip(1, Color("9ad0ff"))
				fly_wait = 0.35
				return

func update_trail(delta):
	trail_wait -= delta
	if has("silk") and player.dodge_left > 0.0 and trail_wait <= 0.0:
		trail_wait = 0.045
		fly_trail.append([player.global_position, 4.0])
	for patch in fly_trail:
		patch[1] -= delta
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.global_position.distance_to(patch[0]) < 42.0 and enemy.height < 20.0:
				enemy.velocity *= 0.7
	fly_trail = fly_trail.filter(func(patch): return patch[1] > 0.0)

func clear_room_stuff():
	poisoned.clear()
	fly_trail.clear()

func _draw():
	for patch in fly_trail:
		var fade: float = minf(patch[1], 1.0)
		for i in 5:
			var out := Vector2.RIGHT.rotated(TAU * i / 5.0) * 34.0
			draw_line(patch[0], patch[0] + out, Color(1, 1, 1, 0.3 * fade), 2.0)
		draw_arc(patch[0], 20.0, 0.0, TAU, 10, Color(1, 1, 1, 0.3 * fade), 2.0)
	if has("flies") and player and player.health > 0:
		for i in 3:
			var spot := fly_spot(i)
			var flap := sin(time * 60.0 + i) * 4.0
			Juice.dot(self, spot, 6.0, Color("141a20"))
			Juice.dot(self, spot, 4.0, Color("4a6a80"))
			draw_line(spot, spot + Vector2(-8, -6 + flap), Color(0.8, 0.95, 1.0, 0.7), 3.0)
			draw_line(spot, spot + Vector2(8, -6 - flap), Color(0.8, 0.95, 1.0, 0.7), 3.0)
