extends RefCounted
## Demon Cat 3D - the claw's swipe
##
## One short swish for Mittens' strike, synthesised here so there is no sound
## file to ship (the menu click in ui_sfx.gd does the same). It plays through
## the "Sound effects" bus, so the Options slider controls it.
##
## The swish is air being cut: white noise through a filter that starts bright
## as the paw speeds up and dulls as it slows, behind a fast attack and a short
## decay. Four takes are made once and picked at random, each with a small pitch
## shift on the way out, so back-to-back strikes do not repeat themselves.
##
## A recorded swipe dropped at res://audio/sfx/slash.wav is used instead of the
## takes, still with the pitch shift. The file is looked up when the level
## builds the cat, so add it and start the level again.
##
## Files: slash_sfx.gd, player.gd, audio/sfx/slash.wav (optional).

const RECORDED := "res://audio/sfx/slash.wav"

const RATE := 44100
const SECONDS := 0.22
const PEAK := 0.8        ## how loud each take is against full scale
const TAKES := 4         ## how many swishes to choose between
const PITCH_SPREAD := 0.06  ## a swing may sit this far either side of its take

static var _bank: Array[AudioStream] = []
static var _recorded: AudioStream = null
static var _looked := false


## A ready player for the swipe: the "Sound effects" bus, or Master without it.
static func make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = "SlashSfx"
	player.bus = &"Sound effects" if AudioServer.get_bus_index(&"Sound effects") >= 0 else &"Master"
	player.stream = take()
	return player


## Swings the player at the next take, a touch sharper or duller than the last,
## so two strikes in a row are not the same sound.
static func play(player: AudioStreamPlayer) -> void:
	player.stream = take()
	player.pitch_scale = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	player.play()


## The next swipe: the recorded file if one is there, otherwise one of the
## synthesised takes, made on first use.
static func take() -> AudioStream:
	var recorded := _recorded_file()
	if recorded != null:
		return recorded
	if _bank.is_empty():
		for i in TAKES:
			_bank.append(slash())
	return _bank.pick_random()


## The recorded swipe, loaded once and remembered - imported, or read straight
## from disk if the editor has not imported it yet. Null when there is no file.
static func _recorded_file() -> AudioStream:
	if _looked:
		return _recorded
	_looked = true
	if ResourceLoader.exists(RECORDED):
		_recorded = load(RECORDED) as AudioStream
	if _recorded == null and FileAccess.file_exists(RECORDED):
		# Added, but the editor has not imported it yet.
		_recorded = AudioStreamWAV.load_from_file(RECORDED)
	return _recorded


## One swish: 16-bit mono, scaled to a fixed peak so the shape decides the
## loudness and every take is as loud as the last.
static func slash() -> AudioStreamWAV:
	var frames := int(SECONDS * RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	var lowpass := 0.0
	var peak := 0.0
	# Each take has its own bite: how open the filter starts, how dull it ends,
	# how fast it dies away, how quickly it comes in.
	var bright := randf_range(0.45, 0.65)
	var dull := randf_range(0.04, 0.09)
	var fall := randf_range(6.0, 9.0)
	var rise := randf_range(0.09, 0.16)
	for i in frames:
		var t := float(i) / float(frames)
		var attack := minf(t / rise, 1.0)
		var decay := exp(-maxf(t - rise, 0.0) * fall)
		var cutoff := lerpf(bright, dull, t * t)  # bright first, dull by the end
		lowpass = lerpf(lowpass, randf_range(-1.0, 1.0), cutoff)
		var value := lowpass * attack * decay
		samples[i] = value
		peak = maxf(peak, absf(value))
	var gain := PEAK / maxf(peak, 0.0001)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		data.encode_s16(i * 2, roundi(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
