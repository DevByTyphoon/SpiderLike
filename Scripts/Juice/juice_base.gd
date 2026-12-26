extends Node
# Settings, and the lists that the other parts share.
# It is one part of juice.gd. The parts stack up, and this one can use everything in the parts before it.

const MAX_DECALS := 220

# Every sound is a list of versions, and a random one plays each time.
# A version is [file, how much louder or quieter, seconds of silence to skip at the start]
# A fourth number changes the pitch, so recordings that don't match can sit together
var sounds := {
	"swing": [[preload("res://Assets/Sound/Swing.wav"), 0.0, 0.0]],
	"hit": [[preload("res://Assets/Sound/Attack.wav"), 0.0, 0.0]],
	"kill": [[preload("res://Assets/Sound/Kill.wav"), 0.0, 0.0]],
	"player_death": [[preload("res://Assets/Sound/DeathV2.wav"), 0.0, 0.0]],
	"death_menu": [[preload("res://Assets/Sound/DeathMenu.mp3"), 0.0, 0.0]],
	"player_squish": [[preload("res://Assets/Sound/PlayerDeath.mp3"), 2.0, 0.06]],
	"dash": [[preload("res://Assets/Sound/Dash.mp3"), 9.0, 0.06]],
	"step": [
		[preload("res://Assets/Sound/Step1.mp3"), 6.0, 0.02, 0.9],
		[preload("res://Assets/Sound/Step2.mp3"), 1.5, 0.02, 1.25],
		[preload("res://Assets/Sound/Step3.mp3"), 16.0, 0.18, 0.92],
	],
	# These two loop for as long as you're hurt
	"low_health": [[preload("res://Assets/Sound/lowhp.mp3"), -10.0, 0.0]],
	"lethal_health": [[preload("res://Assets/Sound/lethalhp.mp3"), -6.0, 0.0]],
	"bite": [
		[preload("res://Assets/Sound/Bite1.mp3"), -3.0, 0.045],
		[preload("res://Assets/Sound/Bite2.mp3"), 0.0, 0.025],
		[preload("res://Assets/Sound/Bite3.mp3"), 0.0, 0.02],
	],
	"enemy_hit": [
		[preload("res://Assets/Sound/Hit1.mp3"), 8.0, 0.02],
		[preload("res://Assets/Sound/Hit2.mp3"), 8.0, 0.02],
		[preload("res://Assets/Sound/Hit3.mp3"), 1.0, 0.175],
	],
	"enemy_death": [
		[preload("res://Assets/Sound/EnemyDeath1.mp3"), 10.0, 0.02],
		[preload("res://Assets/Sound/EnemyDeath2.mp3"), 9.0, 0.02],
		[preload("res://Assets/Sound/EnemyDeath3.mp3"), 3.0, 0.02],
	],
	"slam": [
		[preload("res://Assets/Sound/Slam.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/Slam2.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/Slam3.wav"), -3.0, 0.0],
	],
	"web_get": [[preload("res://Assets/Sound/CoinGet.wav"), -8.0, 0.0]],
	"heart_get": [[preload("res://Assets/Sound/HeartGet.wav"), 4.0, 0.0]],
	"item_get": [[preload("res://Assets/Sound/ItemGet.wav"), -3.0, 0.0]],
	"buy": [[preload("res://Assets/Sound/Buy.wav"), -3.0, 0.0]],
	"cant_afford": [[preload("res://Assets/Sound/Cant_afford.wav"), -6.0, 0.0]],
	"rank_up": [[preload("res://Assets/Sound/RankUp.wav"), -5.0, 0.0]],
	"button_click": [[preload("res://Assets/Sound/ButtonClick.wav"), -6.0, 0.0]],
	"menu_move": [
		[preload("res://Assets/Sound/MenuButtons.wav"), -8.0, 0.0],
		[preload("res://Assets/Sound/MenuButtons2.wav"), -8.0, 0.0],
		[preload("res://Assets/Sound/MenuButtons3.wav"), -10.0, 0.0],
	],
	"run_start": [
		[preload("res://Assets/Sound/RunStart.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/RunStart2.wav"), -3.0, 0.0],
		[preload("res://Assets/Sound/RunStart3.wav"), -3.0, 0.0],
	],
}
var last_version := {}

# After you die, only these sounds can play
const DEATH_SOUNDS := ["player_death", "player_squish", "death_menu"]
var hushed := false

var shake_amount := 0.0
var punch := 0.0
var last_camera
var base_zoom := Vector2.ONE

var freezing := false
var game_speed := 1.0
var freeze_ended := 0
var calm_until := 0
var last_played := {}
var decals := []
var corpses := []
var last_kill := Vector2.ZERO
var pull_back := 0.0   # the camera backs up a little while you sprint
var bright := CanvasItemMaterial.new()

const SAVE_FILE := "user://spiderlike.cfg"
var settings := {"volume": 0.8, "shake": 1.0, "fullscreen": false, "difficulty": 1}
var records := {"floor": 0, "rooms": 0, "kills": 0}
var skip_title := false

# Your style rank. Enemies fight harder as it climbs
var heat := 0

var shrink: Curve
var screen: ColorRect
var hurt_flash := 0.0
var last_health := 0
var time := 0.0

# Every spider shares this one, so the graphics card only prepares it once
var flash_shader: Shader
