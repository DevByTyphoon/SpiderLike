extends "res://Scripts/Juice/juice_base.gd"
# Every sound in the game.
# It is one part of juice.gd. The parts stack up, and this one can use everything in the parts before it.

# --- SOUND ---

func hush():
	# Cut off everything that is playing, and keep it quiet until the next run
	hushed = true
	for s in get_children():
		if s is AudioStreamPlayer:
			s.queue_free()

func stop(sound: String):
	for s in get_children():
		if s is AudioStreamPlayer and s.get_meta("sound", "") == sound:
			s.queue_free()

# Steady sounds always play at the same pitch
func play(sound: String, pitch := 1.0, volume := 0.0, steady := false):
	if hushed and sound not in DEATH_SOUNDS:
		return
	# The same sound twice in one instant only makes it louder and harsher
	var now := Time.get_ticks_msec()
	if now - last_played.get(sound, -100) < 30:
		return
	last_played[sound] = now

	# Pick a version, but never the same one twice in a row
	var versions: Array = sounds[sound]
	var pick := randi() % versions.size()
	if versions.size() > 1 and pick == last_version.get(sound, -1):
		pick = (pick + 1) % versions.size()
	last_version[sound] = pick
	var version: Array = versions[pick]

	var s := AudioStreamPlayer.new()
	s.stream = version[0]
	s.set_meta("sound", sound)
	s.pitch_scale = pitch if steady else pitch * randf_range(0.92, 1.08)
	if version.size() > 3:
		s.pitch_scale *= version[3]
	s.volume_db = volume + version[1]
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.finished.connect(s.queue_free)
	add_child(s)
	s.play(version[2])
