extends "res://Scripts/Run/run_screen.gd"
# Webs and hearts that enemies and cocoons drop.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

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
