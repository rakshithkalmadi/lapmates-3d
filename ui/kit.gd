extends RefCounted
## The pieces every screen is built from: labels, buttons, panels and dialogs.

const Style = preload("res://ui/style.gd")


static func label(parent: Node, text: String, size := 24,
		colour := Color.WHITE) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_override("font", Style.bold())
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", colour)
	parent.add_child(made)
	return made


## `fill` colours the whole button; by default it is a dark panel.
static func button(parent: Node, text: String, does: Callable,
		fill := Style.PANEL, size := 24, ink := Color.WHITE) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = Vector2(64, 64)
	made.add_theme_font_override("font", Style.bold())
	made.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		made.add_theme_color_override(state, ink)
	made.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := Style.panel()
		box.bg_color = Color(fill, 0.35) if state == "disabled" \
			else fill.lightened(0.15) if state == "pressed" else fill
		box.content_margin_left = 16
		box.content_margin_right = 16
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		made.add_theme_stylebox_override(state, box)
	made.pressed.connect(does)
	parent.add_child(made)
	return made


## A button shown chosen in red among others of its kind.
static func choice(parent: Node, text: String, chosen: bool, does: Callable,
		size := 22) -> Button:
	return button(parent, text, does, Style.RED if chosen else Style.PANEL, size)


static func row(parent: Node, gap := 10) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


static func column(parent: Node, gap := 10) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


static func panel(parent: Node) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Style.panel())
	parent.add_child(box)
	return box


## A full-screen page with a dark back. Returns the column to fill.
static func page(screen: Control) -> VBoxContainer:
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.09, 0.1, 0.13)
	screen.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	screen.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	return column(margin, 14)


## Dims the screen and centres a box on it. Returns the column to fill; free the
## column's `dialog_root` meta to close it.
static func dialog(over: Node, title: String) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	over.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	shade.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inside := column(panel(centre), 12)
	inside.set_meta("dialog_root", shade)
	label(inside, title, 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return inside


static func close(dialog_column: VBoxContainer) -> void:
	var shade: Node = dialog_column.get_meta("dialog_root")
	shade.get_parent().remove_child(shade)
	shade.queue_free()
