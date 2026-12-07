# Audio

Drop the game's audio files in this folder and reference them from scripts and
scenes as `res://audio/<name>`. Godot imports `.wav`, `.ogg` and `.mp3` from
here (and from any subfolder), writing a `<name>.import` beside each file.

- **Music** tracks go here: `menu_music.wav` is the menu theme and
  `Level_1_song.mp3` is Level 1's song. Future tracks can live in `music/` if
  this folder gets busy.
- **Sound effects** can go in `sfx/`, e.g. `sfx/jump.wav`.

The folder is a plain container: nothing here is loaded automatically except
the two tracks described below. Keep file names lowercase with underscores.

## Buses

`default_bus_layout.tres` in the project root defines three buses: **Master**,
**Music** and **Sound effects**, the last two sending into Master. They start
at the levels the Options sliders show (Master 80%, Music 70%, Sound effects
80%). Point a player at one with `player.bus = &"Music"`; the Options sliders
set those same buses as 0-100% of amplitude, muted at 0%.

The menu buttons play a short click through Sound effects. It is synthesised
in `ui_sfx.gd`, so there is no click file to copy in.

Mittens' claw swipe works the same way, with an escape hatch: `slash_sfx.gd`
synthesises four takes and picks a random one for each swing, nudged a few
percent in pitch, so two strikes never sound identical. Drop a recorded
`sfx/slash.wav` in this folder and it is used instead of the takes — the file
is looked up when the level builds the cat, so add it and start the level
again. The pitch variation still applies.

## menu_music.wav

`menu_music.gd` (registered in Project Settings -> Globals -> Autoload as
`MenuMusic`) looks for `res://audio/menu_music.wav` once at boot and plays it
across the opening cutscene, the main menu and the options screen, so the track
never restarts when the scene changes.

- Drop the file in there and start the game. Without it the game is silent.
- Only the first **8 seconds** play, looped (0:00-0:08); the tail after that is
  never reached. The loop point gets a 5 ms crossfade, so it joins cleanly even
  when 8.000 s falls in the middle of a note.
- The track is read straight from the `.wav` as PCM, so the Import dock's
  **Compress Mode** doesn't matter: the crossfade needs real samples, and the
  importer's default QOA form hides them. Convert other formats to WAV first.
- **Exports** leave out raw `.wav` files unless you ask for them: in
  **Export -> Resources**, add `audio/*.wav` to *Filters to export
  non-resource files/folders*. Without it the imported copy still loops
  0:00-0:08, just with no crossfade at the seam.

## Level_1_song.mp3

`level_music.gd` (registered in Project Settings -> Globals -> Autoload as
`LevelMusic`) plays `res://audio/Level_1_song.mp3` from the top on the **Music**
bus and loops it. `game.gd` asks for it as the level scene starts, and the
player outlives the scene reloads: the song runs on across the tutorial room,
the training pair and the house, and a lost life does not restart it. It stops
at the game-over screen and on the way back to the menu.

- Drop the file in there and start the level. Without it Level 1 is silent.
- MP3 is fine: Godot imports and plays it as it is, and the loop is set in
  code, so no Import dock setting is needed. For a loop that cannot gap,
  re-encode to **OGG Vorbis**: an MP3 carries encoder padding at each end,
  which can leave a short silence where the end meets the start.
- The song plays at `VOLUME_DB` below the Music bus's own level, so it sits
  under the mice and the claw; that one number is where to make it louder.
- `level_music.gd` looks for the name `TRACK` points at, but it finds the
  file whatever the case of the name or the extension: `level_1_song.ogg`
  plays just as well as `Level_1_song.mp3`, so following the lowercase rule
  above costs nothing.
- A file the editor has not imported yet still plays (it is read from disk),
  but the editor importing it is what makes it a normal project resource.
- If it is not there, the Output panel says so and lists what the folder does
  hold: `LevelMusic: wanted res://audio/Level_1_song.mp3. In res://audio: …`
