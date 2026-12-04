class_name MenuScreen
extends Control
## Generic "title + text + list of choices" screen, used for menus, rewards and events.
## options: Array of [label: String, description: String, callback: Callable]

var _title := ""
var _body := ""
var _options: Array = []


func setup(title: String, body: String, options: Array) -> MenuScreen:
	_title = title
	_body = body
	_options = options
	return self


func _ready() -> void:
	# Our parent is a plain Node, so anchors don't follow the viewport: size ourselves.
	get_viewport().size_changed.connect(_fit)
	_fit()
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var t := Label.new()
	t.text = _title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 40)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	box.add_child(t)
	if _body != "":
		var b := Label.new()
		b.text = _body
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 20)
		box.add_child(b)
	box.add_child(Control.new())

	for opt in _options:
		var btn := Button.new()
		btn.text = opt[0]
		btn.custom_minimum_size = Vector2(0, 80)
		btn.add_theme_font_size_override("font_size", 24)
		btn.pressed.connect(func(): Sound.play("tap", 0.8))
		btn.pressed.connect(opt[2])
		box.add_child(btn)
		if opt[1] != "":
			var d := Label.new()
			d.text = opt[1]
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			d.add_theme_font_size_override("font_size", 17)
			d.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
			box.add_child(d)


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
