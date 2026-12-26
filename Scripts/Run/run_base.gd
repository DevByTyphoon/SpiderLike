extends Node
# What every part of a run shares: the difficulty levels, and what is going on right now.
# It is one part of waves.gd. The parts stack up, and this one can use everything in the parts before it.

const Room := preload("res://Scripts/Misc/room.gd")
const Menus := preload("res://Scripts/Menus/menus.gd")
const FloorPlan := preload("res://Scripts/Run/floor_plan.gd")
const FloorMap := preload("res://Scripts/Run/floor_map.gd")
const Items := preload("res://Scripts/Items/items.gd")
const Pickup := preload("res://Scripts/Items/pickup.gd")
const Offer := preload("res://Scripts/Items/offer.gd")
const Pixels := preload("res://Scripts/Menus/pixels.gd")
const Swarm := preload("res://Scripts/Enemies/swarm.gd")
const BossBar := preload("res://Scripts/Menus/boss_bar.gd")
const SpeedTest := preload("res://Scripts/Testing/speed_test.gd")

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
var skip_to_boss := false  # F4 and F9 in the editor
var boss_floor := 2        # which floor they skip to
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

# --- HELPERS ---

func get_level() -> Dictionary:
	return LEVELS[clampi(int(Juice.settings.difficulty), 0, 2)]
