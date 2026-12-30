extends CanvasLayer
# Rewards variety and risk. The rules:
#   1. The meter always drains in a fight, and drains faster at every rank
#   2. One swing scores once. Hitting a whole crowd only adds a little
#   3. Repeating a move makes it stale, until it's worth almost nothing
#   4. Dodging through attacks, Counters, and knocking glue back score big,
#      and every bullet that grazes you scores a little
#   5. Getting hit costs you two ranks
#   6. The higher you climb, the harder every enemy fights

const RANKS := ["Hatchling", "Crawler", "Hunter", "Predator", "APEX"]
const COLORS := [Color("8a8a8a"), Color("a8d060"), Color("ffb040"), Color("ff7030"), Color("ff3050")]
const POWERS := [
	"Mix up your attacks",
	"Faster attacks",
	"Crunch makes shockwaves",
	"Kills explode, but they're angry",
	"+1 damage, double webs, and they're FURIOUS",
]
const MOVES := {
	"shrapnel": ["You ROCK!", 15.0],
	"hooked": ["Catch of the Day!", 20],
	"pop": ["POP QUIZ", 5],
	"hang": ["HANG IN THERE", 25.0],
	"molts": ["NUTS AND MOLTS", 25.0],
	"bite": ["Bite", 9.0],
	"snap": ["Snap", 11.0],
	"crunch": ["CRUNCH", 24.0],
	"rip": ["RIP & TEAR", 20.0],
	"charge": ["LUNGE", 24.0],
	"sweep": ["Sweep", 12.0],
	"cyclone": ["CYCLONE", 14.0],
	"slam": ["SLAM", 26.0],
	"web": ["Web", 14.0],
	"bristles": ["BRISTLES", 8.0],
	"counter": ["COUNTER!", 40.0],
	"storm": ["BRISTLE STORM", 10.0],
	"rain": ["NEEDLE RAIN", 10.0],
	"wrecker": ["WRECKING BALL", 28.0],
	"zip": ["ZIP", 24.0],
	"close": ["CLOSE ONE!", 30.0],
	"reflect": ["RETURN TO SENDER", 34.0],
}

const STARTS := [0.0, 100.0, 240.0, 430.0, 680.0, 860.0]   # score each rank begins at
const DRAINS := [3.0, 7.0, 13.0, 20.0, 30.0]                # lost every second at each rank
const STALE := 1.3                                          # higher = repeats lose value faster
const SAME_SWING := 0.6

var swing_kind := ""
var swing_at := -9.0
var swing_hits := 0
var swing_worth := 0.0

var score := 0.0
var rank := 0
var calm := 0.0
var time := 0.0
var recent := []
var player
var corner: Control
var title: Label
var power: Label
var back: ColorRect
var bar: ColorRect
var feed: VBoxContainer
var last_row: Label
var last_kind := ""
var last_count := 0

func _ready():
	add_to_group("style")
	add_to_group("hud")
	corner = Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)

	title = make_label(22)
	title.position = Vector2(-210, 4)
	title.size = Vector2(200, 30)
	title.pivot_offset = Vector2(200, 15)
	corner.add_child(title)

	back = ColorRect.new()
	back.color = Color(0.05, 0.04, 0.05, 0.7)
	back.position = Vector2(-142, 36)
	back.size = Vector2(134, 10)
	corner.add_child(back)
	bar = ColorRect.new()
	bar.position = Vector2(-140, 38)
	bar.size = Vector2(130, 6)
	corner.add_child(bar)

	power = make_label(10)
	power.position = Vector2(-250, 46)
	power.size = Vector2(240, 16)
	corner.add_child(power)

	feed = VBoxContainer.new()
	feed.position = Vector2(-210, 66)
	feed.size = Vector2(200, 100)
	feed.add_theme_constant_override("separation", -4)
	corner.add_child(feed)

func make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color("14110f"))
	label.add_theme_constant_override("outline_size", 5)
	return label

func _physics_process(delta):
	time += delta
	calm += delta
	var fighting := get_tree().get_nodes_in_group("enemies").size() > 0
	# Backing off makes it drain three times as fast
	var draining := fighting and calm > 1.6
	if fighting:
		score = maxf(score - DRAINS[rank] * (3.0 if draining else 1.0) * delta, 0.0)

	var new_rank := 0
	while new_rank < 4 and score >= STARTS[new_rank + 1]:
		new_rank += 1
	# A little slack, so you don't flicker between two ranks
	if new_rank < rank and score > STARTS[rank] - 20.0:
		new_rank = rank
	if new_rank > rank:
		Juice.play("rank_up", 0.94 + new_rank * 0.06, 0.0, true)
		title.scale = Vector2(1.6, 1.6)
		splash(RANKS[new_rank] + "!", COLORS[new_rank])
		if player:
			Juice.ring(player.global_position, 90.0 + new_rank * 30.0, COLORS[new_rank])
			player.rank_color = COLORS[new_rank]
			player.on_rank_up(new_rank)
	rank = new_rank
	Juice.heat = rank if fighting else 0

	var color: Color = COLORS[rank]
	title.scale = title.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	title.text = RANKS[rank]
	title.modulate = color
	title.rotation = randf_range(-0.02, 0.02) * maxf(rank - 2, 0)
	power.text = POWERS[rank]
	power.modulate = Color(color.lightened(0.4), 0.9)
	bar.size.x = 130.0 * clampf((score - STARTS[rank]) / (STARTS[rank + 1] - STARTS[rank]), 0.0, 1.0)
	bar.color = color
	if draining and sin(time * 14.0) > 0.0:
		bar.color = Color.WHITE

	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	player.rank = rank
	player.rank_color = color if rank > 0 else Color("e8dcc0")
	player.rage = 1 if rank == 4 else 0
	player.style_speed = 1.0 - rank * 0.05
	player.style_move = 1.0 + rank * 0.03

func on_move(kind: String):
	# The more you've repeated a move lately, the less it's worth
	var info: Array = MOVES[kind]
	if kind == swing_kind and time - swing_at < SAME_SWING:
		# More hits from the same swing are only a small bonus
		swing_hits += 1
		if swing_hits <= 4:
			score = minf(score + swing_worth * 0.12, STARTS[5])
		add_row(kind, info[0], 0.0)
		return
	swing_kind = kind
	swing_at = time
	swing_hits = 0

	var repeats := recent.count(kind)
	var points: float = info[1] / (1.0 + repeats * STALE)
	swing_worth = points
	score = minf(score + points, STARTS[5])
	recent.append(kind)
	if recent.size() > 8:
		recent.pop_front()
	calm = 0.0
	add_row(kind, info[0] + ("  (stale)" if repeats >= 3 else ""), points)

func add_row(kind: String, text: String, points: float):
	# Several hits from the same move share one line, like "Sweep x4"
	if kind == last_kind and is_instance_valid(last_row):
		last_count += 1
	else:
		last_row = make_label(13)
		last_row.modulate = COLORS[rank].lightened(0.3)
		feed.add_child(last_row)
		feed.move_child(last_row, 0)
		last_kind = kind
		last_count = 1
		if feed.get_child_count() > 6:
			feed.get_child(-1).queue_free()
	last_row.text = "%s  +%d" % [text, ceili(points)] if points > 0.0 else text
	if last_count > 1:
		last_row.text = "%s x%d" % [text, last_count]

	if last_row.has_meta("fade"):
		last_row.get_meta("fade").kill()
	last_row.modulate.a = 1.0
	var tween := last_row.create_tween()
	last_row.set_meta("fade", tween)
	tween.tween_interval(1.2)
	tween.tween_property(last_row, "modulate:a", 0.0, 0.4)
	tween.tween_callback(last_row.queue_free)

func splash(text: String, color: Color):
	# The rank name slams onto the screen when you go up
	var label := make_label(40)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = 84
	label.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x / 2.0, 28)
	label.scale = Vector2(2.6, 2.6)
	label.rotation = randf_range(-0.12, 0.12)
	label.modulate.a = 0.0
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(label, "modulate:a", 1.0, 0.1)
	tween.tween_interval(0.55)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)

func on_kill():
	score = minf(score + 7.0, STARTS[5])
	if rank >= 3:
		explode(Juice.last_kill)

func explode(spot: Vector2):
	# A short delay lets explosions ripple through a crowd
	await Juice.get_tree().create_timer(0.09).timeout
	if not is_inside_tree():
		return
	Juice.ring(spot, 115.0, COLORS[rank])
	Juice.burst(spot, Vector2.UP, 14, COLORS[3], 180.0, 1.2)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var away: Vector2 = enemy.global_position - spot
		if away.length() < 115.0 and not enemy.dead:
			enemy.take_damage(1, away.normalized() * 450.0, 0.2)

func on_graze(count: int):
	score = minf(score + 1.3 * count, STARTS[5])
	calm = minf(calm, 0.8)

func on_hurt():
	score = STARTS[maxi(rank - 2, 0)]
	recent.clear()
