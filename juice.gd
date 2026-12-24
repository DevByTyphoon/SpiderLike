extends Node

var sounds := {
	"swing": preload("res://Assets/Sound/Swing.wav"),
	"hit": preload("res://Assets/Sound/Attack.wav"),
	"kill": preload("res://Assets/Sound/Kill.wav"),
}

var shake_amount := 0.0
var freezing := false

func _process(delta):
	shake_amount = move_toward(shake_amount, 0.0, 4.0 * delta)
	var camera := get_viewport().get_camera_2d()
	if camera:
		var strength := shake_amount * shake_amount * 14.0
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1,1)) * strength
func shake(amount: float):
	shake_amount = minf(shake_amount + amount, 1.0)
	
func freeze(seconds: float):
	if freezing:
		return
	freezing = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0
	freezing = false 
	
func burst(spot: Vector2, direction: Vector2, amount: int, color: Color, spread := 35.0, power := 1.0):
	var p := CPUParticles2D.new()
	p.position = spot
	p.direction = direction
	p.spread = spread
	p.amount = amount
	p.color = color
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.4
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 150.0 * power
	p.initial_velocity_max = 450.0 * power
	p.scale_amount_min = 3.0
	p.scale_amount_max = 7.0
	p.finished.connect(p.queue_free)
	get_tree().current_scene.add_child(p)

func play(sound: String, pitch := 1.0, volume := 0.0):
	var s := AudioStreamPlayer.new()
	s.stream = sounds[sound]
	s.pitch_scale = pitch * randf_range(0.92, 1.08)
	s.volume_db = volume
	s.finished.connect(s.queue_free)
	add_child(s)
	s.play()
	
func ghost(source: Node2D):
	var g := source.duplicate() as Node2D
	g.transform = source.global_transform
	g.modulate.a = 0.5
	get_tree().current_scene.add_child(g)
	var fade := g.create_tween()
	fade.tween_property(g, "modulate:a", 0.0, 0.25)
	fade.tween_callback(g.queue_free)
