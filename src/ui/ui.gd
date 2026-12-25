class_name Ui
## Shared look: colours, fonts and widget builders.

const NAVY := Color("0a1526")
const PANEL := Color(0.035, 0.075, 0.14, 0.86)
const SNOW := Color("f3f7fc")
const DIM := Color("9db2cc")
const SUN := Color("ffcf5a")
const RED := Color("ff5a4d")
const SKY := Color("63b8ff")
const GREEN := Color("4fdc9a")
const MEDAL := [Color("5d6f88"), Color("d08a52"), Color("cfd9e6"), Color("ffcf5a")]
const MEDAL_NAME := ["No medal", "Bronze", "Silver", "Gold"]

static var _theme: Theme
## Phones and tablets, or `--touch` on a computer to try their layout.
static var touch: bool = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()


## Space to keep clear of a phone's notch and rounded corners, left and right. Always zero on a computer.
static func notch() -> Vector2:
	if not OS.has_feature("mobile"): return Vector2.ZERO
	var win := DisplayServer.window_get_size(); var r := DisplayServer.get_display_safe_area()
	var k := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size.x / maxf(win.x, 1.0)
	return Vector2(maxf(r.position.x, 0.0), maxf(win.x - r.end.x, 0.0)) * k


## Keeps a full-screen layer inside the notch.
static func inset(c: Control) -> void:
	var n := notch(); c.offset_left = n.x; c.offset_right = -n.y


static func font(w: String) -> FontFile: return load("res://assets/fonts/%s.ttf" % {head = "BarlowCondensed-ExtraBoldItalic", bold = "BarlowCondensed-Bold", semi = "BarlowCondensed-SemiBold", med = "BarlowCondensed-Medium", text = "Barlow-Regular", text_m = "Barlow-Medium"}[w])


static func box(c: Color, skew := 0.0, pad := 16.0, radius := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c; s.skew = Vector2(skew, 0); s.set_corner_radius_all(radius); s.set_content_margin_all(pad); s.content_margin_left = pad * 1.4; s.content_margin_right = pad * 1.4
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = font("text"); t.default_font_size = 24
	t.set_color("font_color", "Label", SNOW)
	for ty in ["Button", "OptionButton", "CheckButton"]:
		t.set_font("font", ty, font("semi")); t.set_font_size("font_size", ty, 32)
		t.set_color("font_color", ty, SNOW); t.set_color("font_hover_color", ty, NAVY); t.set_color("font_focus_color", ty, NAVY); t.set_color("font_pressed_color", ty, NAVY); t.set_color("font_hover_pressed_color", ty, NAVY); t.set_color("font_disabled_color", ty, Color(DIM, 0.45))
		t.set_stylebox("normal", ty, box(Color(0.12, 0.22, 0.36, 0.88), 0.14, 11)); t.set_stylebox("disabled", ty, box(Color(0.05, 0.09, 0.15, 0.55), 0.14, 11))
		t.set_stylebox("hover", ty, box(SNOW, 0.14, 11)); t.set_stylebox("focus", ty, box(SUN, 0.14, 11)); t.set_stylebox("pressed", ty, box(SUN, 0.14, 11)); t.set_stylebox("hover_pressed", ty, box(SUN, 0.14, 11))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 0.0, 22, 6))
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.16), 0, 4)); t.set_stylebox("grabber_area", "HSlider", box(SKY, 0, 4)); t.set_stylebox("grabber_area_highlight", "HSlider", box(SUN, 0, 4))
	t.set_stylebox("focus", "HSlider", _outline())
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.05), 0, 4)); t.set_stylebox("grabber", "VScrollBar", box(Color(1, 1, 1, 0.28), 0, 4)); t.set_stylebox("grabber_highlight", "VScrollBar", box(SUN, 0, 4)); t.set_stylebox("grabber_pressed", "VScrollBar", box(SUN, 0, 4))
	t.set_stylebox("panel", "PopupMenu", box(NAVY, 0, 8)); t.set_font_size("font_size", "PopupMenu", 26); t.set_font("font", "PopupMenu", font("med"))
	_theme = t
	return t


static func _outline() -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.draw_center = false; s.border_color = SUN; s.set_border_width_all(2); s.set_expand_margin_all(8); s.set_corner_radius_all(6)
	return s


static func label(text: String, size := 24, color := SNOW, f := "text") -> Label:
	var l := Label.new()
	l.text = text; l.add_theme_font_override("font", font(f)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color)
	return l


static func wrap(text: String, size := 24, color := SNOW, width := 600.0, f := "text") -> Label:
	var l := label(text, size, color, f); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = width
	return l


static func button(text: String, act: Callable, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(width, 60)
	b.pressed.connect(func() -> void: Sfx.play("ui_ok", 0.6); act.call())
	b.focus_entered.connect(func() -> void: Sfx.play("ui_move", 0.6))
	b.mouse_entered.connect(func() -> void: if not b.disabled: b.grab_focus())
	return b


static func row(sep := 16) -> HBoxContainer: var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); return h
static func col(sep := 12) -> VBoxContainer: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v
static func gap(h: float) -> Control: var c := Control.new(); c.custom_minimum_size = Vector2(0, h); return c


static func panel(c := PANEL, pad := 22.0) -> PanelContainer:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", box(c, 0.0, pad, 6)); return p


static func clock(t: float) -> String:
	var cs := roundi(maxf(t, 0.0) * 100.0)
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


static func speed(v: float) -> String: return "%d" % roundi(v * (2.237 if Settings.mph else 3.6))
static func speed_unit() -> String: return "MPH" if Settings.mph else "KM/H"


static func commas(n: int) -> String:
	var s := str(absi(n)); var o := ""
	for i in s.length(): o += s[i] + ("," if (s.length() - i) % 3 == 1 and i < s.length() - 1 else "")
	return ("-" if n < 0 else "") + o


static func value(kind: String, v: float) -> String:
	match kind:
		"score": return commas(roundi(v))
		"place": return ["-", "1st", "2nd", "3rd", "4th"][clampi(roundi(v), 0, 4)]
	return clock(v)
