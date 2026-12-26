extends Node2D

const Baby := preload("res://Scripts/Player/spiderling.gd")
const DARK := Color("302117")
const CREAM := Color("e8dcc0")
const TAN := Color("b8a888")

@export var kills_needed := 4
@export var hatch_time := 1.2
@export var brood := 6
@export var max_babies := 12
@export var haul_speed := 0.85

var kills := 0
var ignored := 0
var hatch_left := 0.0
var time := 0.0
var last_health := 0
var babies := []
var baby_health := 2
var baby_rest := 1.0

var meter: Node2D
var words: Label
var prompt: Label

@onready var body: Node2D = get_parent()
@onready var player := body.get_parent()
@onready var abdomen: Node2D = body.get_node("Look/Abdomen")

func _ready():
	add_to_group("egg")
	show_behind_parent = true
	make_meter()

func _physics_process(delta):
	time += delta
	babies = babies.filter(func(baby): return is_instance_valid(baby))



	if is_ready() and Input.is_action_just_pressed("egg"):
		lay()
	elif hatch_left > 0.0:
		hatch_left -= delta
		if hatch_left <= 0.0:
			hatch()

	# The abdomen swells as the egg fills, and pulses when it's ready
	var puff := 1.0 + 0.25 * fill()
	if is_ready():
		puff += sin(time * 10.0) * 0.07
	abdomen.scale = abdomen.scale.lerp(Vector2.ONE * puff, 1.0 - exp(-10.0 * delta))

	update_meter()
	queue_redraw()

func fill() -> float:
	return minf(float(kills) / kills_needed, 1.0)

func is_ready() -> bool:
	return kills >= kills_needed and hatch_left <= 0.0

func add_kill():
	if ignored > 0:
		ignored -= 1
		return
	kills += 1
	if kills == kills_needed:
		Juice.play("swing", 0.5)

func ignore_next_kill():
	ignored += 1

func speed_factor() -> float:
	return haul_speed if hatch_left > 0.0 else 1.0

func lay():
	kills = 0
	hatch_left = hatch_time
	player.acting.start("egg")
	Juice.play("hit", 0.5)
	Juice.shake(0.3)

func hatch():
	var spot := to_global(Vector2(-54, 0))
	Juice.play("kill", 1.5)
	Juice.shake(0.5)
	Juice.burst(spot, Vector2.UP, 24, CREAM, 180.0, 0.9)
	for i in brood:
		if babies.size() >= max_babies:
			break
		var baby := Baby.new()
		baby.mother = body
		baby.health = baby_health
		baby.position = spot + Vector2.RIGHT.rotated(randf() * TAU) * 20.0
		get_tree().current_scene.add_child(baby)
		babies.append(baby)

func _draw():
	if hatch_left <= 0.0:
		return
	var grown := 1.0 - hatch_left / hatch_time
	var size := 13.0 + 7.0 * grown
	var wiggle := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 4.0 * grown
	var spot := Vector2(-54, 0) + wiggle
	Juice.dot(self, spot, size + 2.0, DARK)
	Juice.dot(self, spot, size, TAN)
	Juice.dot(self, spot + Vector2(2, -2), size * 0.7, CREAM)

# --- METER ---

func make_meter():
	var layer := CanvasLayer.new()
	layer.add_to_group("hud")
	add_child(layer)

	meter = Node2D.new()
	meter.position = Vector2(26, 46)
	meter.draw.connect(draw_meter)
	layer.add_child(meter)

	words = Label.new()
	words.position = Vector2(48, 34)
	layer.add_child(words)

	prompt = Label.new()
	prompt.text = "E"
	prompt.z_index = 5
	prompt.add_theme_font_size_override("font_size", 40)
	prompt.add_theme_color_override("font_outline_color", DARK)
	prompt.add_theme_constant_override("outline_size", 12)
	prompt.hide()
	player.add_child.call_deferred(prompt)

func update_meter():
	prompt.visible = is_ready()
	prompt.position = Vector2(-12, -125 + sin(time * 8.0) * 8.0)
	if hatch_left > 0.0:
		words.text = "Hatching..."
	elif is_ready():
		words.text = "Press E"
	else:
		words.text = "%d / %d" % [kills, kills_needed]
	words.text += "\nBabies: %d / %d" % [babies.size(), max_babies]
	meter.queue_redraw()

func draw_meter():
	var amount := fill()
	var ring := CREAM
	if hatch_left > 0.0:
		amount = 1.0 - hatch_left / hatch_time
		ring = Color.ORANGE
	elif is_ready():
		ring = Color.WHITE if sin(time * 12.0) > 0.0 else Color.GOLD

	var egg_size := 3.0 + 6.0 * amount
	if is_ready():
		egg_size += sin(time * 10.0)
	Juice.dot(meter, Vector2.ZERO, 15.0, DARK)
	Juice.dot(meter, Vector2.ZERO, egg_size, TAN)
	Juice.dot(meter, Vector2(1, -1), egg_size * 0.7, CREAM)
	if amount > 0.0:
		meter.draw_arc(Vector2.ZERO, 13.0, -PI / 2.0, -PI / 2.0 + TAU * amount, 32, ring, 2.0)
