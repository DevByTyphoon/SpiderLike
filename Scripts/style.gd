extends CanvasLayer
# Fighting with variety fills the meter, and every rank gives you a new power.

const RANKS := ["Hatchling", "Crawler", "Hunter", "Predator", "APEX"]
const COLORS := [Color("8a8a8a"), Color("a8d060"), Color("ffb040"), Color("ff7030"), Color("ff3050")]
const POWERS := [
	"Mix up your attacks",
	"Faster attacks and movement",
	"Crunch makes shockwaves",
	"Kills explode, eggs fill twice as fast",
	"+1 damage, and glue can't stop you",
]
const MOVES := {
	"bite": ["Bite", 9.0],
	"snap": ["Snap", 11.0],
	"crunch": ["CRUNCH", 24.0],
	"rip": ["RIP", 20.0],
	"charge": ["LUNGE", 24.0],
	"sweep": ["Sweep", 12.0],
	"cyclone": ["CYCLONE", 14.0],
	"slam": ["SLAM", 26.0],
	"web": ["Web", 14.0],
	"bristles": ["Bristles", 8.0],
	"counter": ["COUNTER!", 40.0],
	"storm": ["BRISTLE STORM", 10.0],
	"rain": ["NEEDLE RAIN", 10.0],
	"wrecker": ["WRECKING BALL", 28.0],
	"zip": ["ZIP", 24.0],
}

@export var drain := 12.0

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
	var draining := fighting and calm > 2.0
	if draining:
		score = maxf(score - (drain + rank * 4.0) * delta, 0.0)

	var new_rank := clampi(int(score / 100.0), 0, 4)
	if new_rank > rank:
		Juice.play("rank_up", 0.94 + new_rank * 0.06, 0.0, true)
		title.scale = Vector2(1.6, 1.6)
		splash(RANKS[new_rank] + "!", COLORS[new_rank])
		if player:
			Juice.ring(player.global_position, 90.0 + new_rank * 30.0, COLORS[new_rank])
	rank = new_rank

	var color: Color = COLORS[rank]
	title.scale = title.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	title.text = RANKS[rank]
	title.modulate = color
	title.rotation = randf_range(-0.02, 0.02) * maxf(rank - 2, 0)
	power.text = POWERS[rank]
	power.modulate = Color(color.lightened(0.4), 0.9)
	bar.size.x = 130.0 * clampf((score - rank * 100.0) / 100.0, 0.0, 1.0)
	bar.color = color
	if draining and sin(time * 14.0) > 0.0:
		bar.color = Color.WHITE

	if player == null:
		player = get_tree().get_first_node_in_group("player")
		return
	player.rank = rank
	player.rank_color = color if rank > 0 else Color("e8dcc0")
	player.rage = 1 if rank == 4 else 0
	player.style_speed = 1.0 - rank * 0.07
	player.style_move = 1.0 + rank * 0.04

func on_move(kind: String):
	# The more you've repeated a move lately, the less it's worth
	var info: Array = MOVES[kind]
	var repeats := recent.count(kind)
	var points: float = info[1] / (1.0 + repeats * 0.7)
	score = minf(score + points, 499.0)
	recent.append(kind)
	if recent.size() > 6:
		recent.pop_front()
	calm = 0.0
	add_row(kind, info[0], points)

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
	last_row.text = "%s  +%d" % [text, ceili(points)]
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
	score = minf(score + 14.0, 499.0)
	calm = 0.0
	if rank >= 3:
		player.get_node("Body/Egg").add_kill()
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

func on_hurt():
	score = maxf(score - 130.0, 0.0)
