extends Node
## Demon Cat 3D - the level's song
##
## Autoload (Project Settings -> Globals -> Autoload as "LevelMusic"). One player
## covers every pass through the level - the tutorial room, the training pair and
## the house - so the room fading out and reloading for the next pass never
## restarts the track. It loops for as long as the level lasts.
##
## game.gd calls ensure_playing() as the level scene starts, which begins the
## song with the first room and leaves it alone on the later passes. stop() takes
## it away on the way to the game-over screen or back to the menu.
##
## Any of Godot's music formats will do: the file is looked up by name whatever
## the case of the name or the extension, so `level_1_song.ogg` (the lowercase
## the audio folder's README asks for) plays as readily as `Level_1_song.mp3`.
## MP3 loops with a small gap, because an MP3 carries encoder padding at each
## end; OGG Vorbis joins cleanly.
##
## Nothing plays if no track is found: the Output panel says which file was
## wanted, and lists what the folder does hold.
##
## Files: level_music.gd, project.godot, game.gd, audio/Level_1_song.mp3.

const TRACK := "res://audio/Level_1_song.mp3"
## A little under the Music bus's own level, so the song sits beneath the
## effects and the mice rather than competing with them. Raise it toward 0.0 dB
## to hear it louder.
const VOLUME_DB := -4.0

var _player: AudioStreamPlayer


func _ready() -> void:
	# Heard through the pause menu, like the menu's own track.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var track := _load_track()
	if track == null:
		return
	_player = AudioStreamPlayer.new()
	_player.name = "Player"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_player.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	_player.volume_db = VOLUME_DB
	_player.stream = track
	_player.finished.connect(_player.play)  # round again while he is here
	add_child(_player)


## Starts the track from the top unless it is already running, so the pass that
## reloads the level mid-run picks the song up where the last one left it.
func ensure_playing() -> void:
	if _player == null or _player.playing:
		return
	_player.play()
	if OS.is_debug_build():
		print("LevelMusic: playing %s on a loop." % TRACK)


## Stops the track, for the game-over screen and the way back to the menu.
func stop() -> void:
	if _player != null:
		_player.stop()


## A track read straight from disk, for a file the editor has not imported
## yet, so one dropped in mid-session still plays. Null for other formats.
func _read_file(path: String) -> AudioStream:
	if path.is_empty():
		return null
	match path.get_extension().to_lower():
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


## The song at TRACK, or the same name with another extension or another case
## as an imported stream - or as a file the editor has not imported yet.
func _load_track() -> AudioStream:
	var folder := TRACK.get_base_dir()
	var wanted := TRACK.get_file().to_lower()
	var stem := wanted.get_basename()
	var found := TRACK if ResourceLoader.exists(TRACK) else ""
	var loose := ""
	if found.is_empty():
		for file in DirAccess.get_files_at(folder):
			var lower := file.to_lower()
			if lower == wanted:
				found = folder.path_join(file)
				break
			if loose.is_empty() and lower.get_basename() == stem \
					and lower.get_extension() in ["mp3", "ogg", "wav"]:
				loose = folder.path_join(file)
	if found.is_empty():
		found = loose

	var track: AudioStream = null
	if not found.is_empty() and ResourceLoader.exists(found):
		track = load(found) as AudioStream
	if track == null:
		# Not imported yet, or the import cache is stale: read the file itself.
		track = _read_file(found)
	if track == null:
		# Silence is the hardest thing to debug, so name the cause.
		push_warning("LevelMusic: no playable track at %s, so the level is silent." % TRACK)
		print("LevelMusic: wanted %s. In %s: %s" % [
			TRACK, folder, ", ".join(DirAccess.get_files_at(folder))])
		return null
	if OS.is_debug_build():
		print("LevelMusic: using %s (%.1f s)." % [found, track.get_length()])
	return track
