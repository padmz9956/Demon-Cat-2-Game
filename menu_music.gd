extends Node
## Demon Cat 3D - menu music
##
## Autoload (Project Settings -> Globals -> Autoload as "MenuMusic"). One
## player covers the opening cutscene, the main menu and the options screen,
## so the track never restarts when the scene changes.
##
## Drop your track at res://audio/menu_music.wav. The first 8 seconds loop
## (0:00-0:08) and the remaining 8-10 s is unused. The last 5 ms before the
## loop point crossfades into the first 5 ms after it, so a seam that falls
## inside a note still joins without a click.
##
## The file is looked up once at boot: add it, then start the game again.
##
## A level can call stop() to take the track silent; the menu calls
## ensure_playing() on the way back in, so a level never leaves it silent.

const TRACK := "res://audio/menu_music.wav"
const LOOP_SECONDS := 8.0  ## the loop is 0:00-0:08
const SEAM_SECONDS := 0.005  ## crossfade length at the loop point

var _player: AudioStreamPlayer


func _ready() -> void:
	# Keep playing if a screen ever pauses the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var stream := _load_track()
	if stream == null:
		push_warning("MenuMusic: no playable track at %s, so the menu is silent." % TRACK)
		return
	if stream is AudioStreamWAV:
		_loop_wav(stream)

	_player = AudioStreamPlayer.new()
	_player.name = "Player"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	_player.stream = stream
	add_child(_player)
	_player.play()
	if OS.is_debug_build():
		print("MenuMusic: playing %s, looping 0:00-%.0f s." % [TRACK, LOOP_SECONDS])


## Stops the track, for a scene that does not want it (game.gd does this).
func stop() -> void:
	if _player == null:
		return
	_player.stop()


## Starts the track again if it has been stopped: main_menu.gd calls this, so
## leaving a level brings the music back from the top. While the track is
## playing (menu to Options, or the cutscene into the menu) this does nothing,
## so it never restarts mid-track.
func ensure_playing() -> void:
	if _player == null or _player.playing:
		return
	_player.play()


## The raw WAV read as PCM, so the seam can be blended. Godot imports WAVs
## as QOA by default, which hides the samples, so the file is read straight
## from disk; the imported copy is the fallback, for exports that leave the
## raw file out.
func _load_track() -> AudioStream:
	if FileAccess.file_exists(TRACK):
		var wav := AudioStreamWAV.load_from_file(TRACK)
		if wav != null:
			return wav
	if ResourceLoader.exists(TRACK):
		return load(TRACK) as AudioStream
	return null


## Loops the first LOOP_SECONDS of the WAV, blending the seam.
func _loop_wav(wav: AudioStreamWAV) -> void:
	var end := int(LOOP_SECONDS * wav.mix_rate)
	var last := roundi(wav.get_length() * wav.mix_rate) - 1
	if end > last:
		end = last  # a file no longer than the loop plays whole
	if end < 2:
		return
	var seam := int(SEAM_SECONDS * wav.mix_rate)
	if seam >= 2 and seam * 2 < end and _blend_seam(wav, end, seam):
		wav.loop_begin = seam  # the faded-in head now plays at the end
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = end


## Blends the last `seam` frames before `end` into the first `seam` frames, so
## playback from frame `seam` continues out of the blended end without a jump.
## Returns false for packed formats, which can't be blended here.
func _blend_seam(wav: AudioStreamWAV, end: int, seam: int) -> bool:
	if wav.format != AudioStreamWAV.FORMAT_8_BITS and wav.format != AudioStreamWAV.FORMAT_16_BITS:
		return false
	var wide := wav.format == AudioStreamWAV.FORMAT_16_BITS
	var channels := 2 if wav.stereo else 1
	var data := wav.data
	for i in seam:
		var weight := float(i) / float(seam - 1)  # 0 at the tail, 1 at the head
		for c in channels:
			var at := (end - seam + i) * channels + c
			var head := i * channels + c
			var value := lerpf(_read(data, at, wide), _read(data, head, wide), weight)
			if wide:
				data.encode_s16(at * 2, roundi(value * 32767.0))
			else:
				data.encode_s8(at, roundi(value * 127.0))
	wav.data = data
	return true


## One PCM sample as -1..1, `at` counting sample frames across channels.
func _read(data: PackedByteArray, at: int, wide: bool) -> float:
	if wide:
		return float(data.decode_s16(at * 2)) / 32768.0
	return float(data.decode_s8(at)) / 128.0
