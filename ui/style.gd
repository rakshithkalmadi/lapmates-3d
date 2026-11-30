extends RefCounted
## The display's shared colours, panel and lettering.

const PANEL := Color(0.055, 0.058, 0.075, 0.88)
const RED := Color(0.88, 0.05, 0.05)
const MUTED := Color(0.72, 0.74, 0.8)
const PURPLE := Color(0.72, 0.45, 1.0)
const GREEN := Color(0.15, 0.85, 0.35)

static var _bold: FontVariation


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.7
	return _bold


## A dark box with a red edge along the top.
static func panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.border_color = RED
	box.border_width_top = 4
	box.corner_radius_top_right = 14
	box.set_content_margin_all(12)
	return box
