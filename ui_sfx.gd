extends RefCounted
## Demon Cat 3D - interface sounds
##
## One short click for the menu buttons, synthesised here so there is no click
## file to ship. The scenes play it through the "Sound effects" bus, so the
## Options slider controls it.

const RATE := 44100
const SECONDS := 0.02


## A ready player for the click: the "Sound effects" bus, or Master without it.
static func make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = "UiClick"
	player.bus = &"Sound effects" if AudioServer.get_bus_index(&"Sound effects") >= 0 else &"Master"
	player.stream = click()
	return player


## A soft tick: lowpassed noise under a fast decay, 16-bit mono.
static func click() -> AudioStreamWAV:
	var frames := int(SECONDS * RATE)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var lowpass := 0.0
	for i in frames:
		var t := float(i) / float(frames)
		var attack := minf(t / 0.08, 1.0)  # 1.6 ms ramp in, so it never pops
		var decay := exp(-maxf(t - 0.08, 0.0) * 10.0)  # full level, quiet by the end
		lowpass = lerpf(lowpass, randf_range(-1.0, 1.0), 0.5)  # dull the noise
		var value := lowpass * attack * decay * 0.6
		data.encode_s16(i * 2, roundi(clampf(value, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
