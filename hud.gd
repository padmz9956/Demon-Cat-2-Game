extends Control
## Demon Cat 3D - the in-game HUD: lives and hit points.
##
## Top-left, in the same cream-on-maroon lettering as the tutorial: the life
## counter, and under it one heart per hit point. A heart that is spent turns
## grey and gives a little kick, so a bite reads without counting anything.
##
## game.gd owns the numbers and pushes them in with set_lives() and set_hearts();
## the HUD only draws what it is told. Hearts are drawn by hand - two lobes and
## a point - so there is no texture, font or art asset to import.
##
## game.gd builds it through preload("res://hud.gd") rather than a class name,
## so the level still parses on a checkout whose class cache has not caught up.
##
## Files: hud.gd, game.gd.

const CREAM := Color(1.0, 0.92, 0.78)
const OUTLINE := Color(0.28, 0.04, 0.14)
const ORANGE := Color(1.0, 0.58, 0.12)

const HEARTS := 5
const HEART_SIZE := Vector2(36.0, 34.0)
const HEART_GAP := 8

var _lives_label: Label
var _hearts: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	# Fade in, so the HUD arrives with the news that it exists.
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.45)


## The life counter: three at the start of a run.
func set_lives(value: int) -> void:
	if _lives_label != null:
		_lives_label.text = str(maxi(value, 0))


## Fills the first `value` hearts and greys the rest. A heart that is emptied
## kicks, so the hit lands on screen as well as in the counter.
func set_hearts(value: int) -> void:
	var filled := clampi(value, 0, _hearts.size())
	for i in _hearts.size():
		var heart: Heart = _hearts[i]
		var want := i < filled
		if heart.filled == want:
			continue
		heart.filled = want
		heart.queue_redraw()
		if not want:
			heart.kick()


# ---------------------------------------------------------------------- look --

func _build() -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(46.0, 30.0)
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	var lives_row := HBoxContainer.new()
	lives_row.add_theme_constant_override("separation", 14)
	lives_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(lives_row)

	lives_row.add_child(_label("LIVES", 30, ORANGE, 12))
	_lives_label = _label("3", 44, CREAM, 16)
	_lives_label.custom_minimum_size = Vector2(34.0, 0.0)
	lives_row.add_child(_lives_label)

	var hearts_row := HBoxContainer.new()
	hearts_row.add_theme_constant_override("separation", HEART_GAP)
	hearts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(hearts_row)

	for i in HEARTS:
		var heart := Heart.new()
		heart.custom_minimum_size = HEART_SIZE
		hearts_row.add_child(heart)
		_hearts.append(heart)


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## One heart: two round lobes and a point, filled or greyed out.
class Heart extends Control:
	const FILLED := Color(0.98, 0.34, 0.44)
	const SPENT := Color(0.42, 0.38, 0.42)
	const SHINE := Color(1.0, 1.0, 1.0, 0.75)

	var filled := true
	var _tween: Tween


	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_update_pivot)
		_update_pivot()


	func _update_pivot() -> void:
		pivot_offset = size / 2.0


	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lobe := w * 0.26
		var col := FILLED if filled else SPENT
		draw_circle(Vector2(w * 0.30, h * 0.33), lobe, col)
		draw_circle(Vector2(w * 0.70, h * 0.33), lobe, col)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.055, h * 0.34),
			Vector2(w * 0.5, h * 0.95),
			Vector2(w * 0.945, h * 0.34),
		]), col)
		if filled:
			draw_circle(Vector2(w * 0.27, h * 0.26), lobe * 0.28, SHINE)


	## The kick the heart that was just spent gives.
	func kick() -> void:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_update_pivot()
		_tween = create_tween()
		_tween.tween_property(self, "scale", Vector2(1.3, 1.3), 0.07)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.22)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
