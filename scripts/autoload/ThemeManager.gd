extends Node
## Gündüz ve gece Theme kaynakları. Bütün renkler, yazı tipleri ve ölçüler burada.
## Sahneler yalnızca theme_type_variation adlarını kullanır ("Body", "Kicker_spor"...).

signal theme_changed

const DAY := {
	"paper": Color("f4f3ef"), "surface": Color("ffffff"), "ink": Color("141414"),
	"muted": Color("66635c"), "rule": Color("e3e0d8"), "red": Color("b3261e"),
	"spor": Color("d9480f"), "teknoloji": Color("1971c2"), "oyun": Color("7048e8"), "dunya": Color("2b8a3e"),
}
const NIGHT := {
	"paper": Color("0f0f10"), "surface": Color("1b1b1d"), "ink": Color("f5f3ee"),
	"muted": Color("a3a099"), "rule": Color("2e2e31"), "red": Color("ff6b5e"),
	"spor": Color("ff8a4c"), "teknoloji": Color("5aa9f0"), "oyun": Color("a58bff"), "dunya": Color("6fd18a"),
}
const SECTION_IDS: PackedStringArray = ["spor", "teknoloji", "oyun", "dunya"]
const TOUCH := 44
const RADIUS := 16

var palette: Dictionary = DAY
var is_night := false

var _playfair: Font = preload("res://fonts/PlayfairDisplay.ttf")
var _source_serif: Font = preload("res://fonts/SourceSerif4.ttf")
var _inter: Font = preload("res://fonts/Inter.ttf")
var _logo_font: Font
var _display_font: Font
var _title_font: Font
var _reading_font: Font
var _lede_font: Font
var _ui_font: Font
var _label_font: Font


func _ready() -> void:
	_logo_font = _variation(_playfair, {"wght": 900})
	_display_font = _variation(_inter, {"wght": 800, "opsz": 32})
	_title_font = _variation(_inter, {"wght": 680, "opsz": 24})
	_reading_font = _variation(_source_serif, {"wght": 400})
	_lede_font = _variation(_source_serif, {"wght": 600})
	_ui_font = _variation(_inter, {"wght": 500})
	_label_font = _variation(_inter, {"wght": 700})
	if DisplayServer.is_dark_mode_supported():
		DisplayServer.set_system_theme_change_callback(apply)
	AppSettings.changed.connect(apply)
	apply()


func apply() -> void:
	match AppSettings.theme_mode:
		"gece": is_night = true
		"gunduz": is_night = false
		_: is_night = DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()
	palette = (NIGHT if is_night else DAY).duplicate()
	if AppSettings.high_contrast:
		_raise_contrast()
	get_tree().root.theme = _build()
	RenderingServer.set_default_clear_color(palette["paper"])
	theme_changed.emit()


## "Kicker" + "spor" -> "Kicker_spor"; tanınmayan bölümde kırmızı olan temel stil kalır.
func section_variation(base: String, section_id: String) -> StringName:
	return StringName("%s_%s" % [base, section_id]) if SECTION_IDS.has(section_id) else StringName(base)


func _raise_contrast() -> void:
	palette["paper"] = Color.BLACK if is_night else Color.WHITE
	palette["surface"] = Color("141414") if is_night else Color("f3f3f3")
	palette["ink"] = Color.WHITE if is_night else Color.BLACK
	palette["muted"] = Color("dcd9d2") if is_night else Color("33302a")
	palette["rule"] = Color("8f8c85") if is_night else Color("77746c")
	for key: String in ["red", "spor", "teknoloji", "oyun", "dunya"]:
		palette[key] = palette[key].lightened(0.2) if is_night else palette[key].darkened(0.3)


func _variation(base: Font, axes: Dictionary) -> FontVariation:
	var server := TextServerManager.get_primary_interface()
	var font := FontVariation.new()
	var coordinates := {}
	for axis: String in axes:
		coordinates[server.name_to_tag(axis)] = axes[axis]
	font.base_font = base
	font.variation_opentype = coordinates
	return font


func _build() -> Theme:
	var t := Theme.new()
	var s := AppSettings.text_scale()
	t.default_font = _ui_font
	t.default_font_size = 14
	_add_labels(t, s)
	_add_panels(t)
	_add_buttons(t)
	_add_section_colors(t)
	t.set_constant("separation", "VBoxContainer", 0)
	t.set_constant("separation", "HBoxContainer", 0)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


func _add_labels(t: Theme, s: float) -> void:
	_label(t, "Logo", _logo_font, 27, "ink")
	_label(t, "Greeting", _display_font, 27 * s, "ink", 1.2)
	_label(t, "PageTitle", _display_font, 28, "ink")
	_label(t, "BlockTitle", _display_font, 20, "ink")
	_label(t, "HeroTitle", _display_font, 24 * s, "", 1.2)
	_label(t, "HeroMeta", _ui_font, 12, "")
	_label(t, "HeroKicker", _label_font, 12, "")
	t.set_color("font_color", "HeroKicker", Color.WHITE)
	t.set_color("font_color", "HeroTitle", Color.WHITE)
	t.set_color("font_color", "HeroMeta", Color(1, 1, 1, 0.82))
	_label(t, "ArticleHead", _display_font, 26 * s, "ink", 1.22)
	_label(t, "BigTitle", _title_font, 19 * s, "ink", 1.28)
	_label(t, "BigTitleRead", _title_font, 19 * s, "muted", 1.28)
	_label(t, "StoryTitle", _title_font, 15.5 * s, "ink", 1.32)
	_label(t, "StoryTitleRead", _title_font, 15.5 * s, "muted", 1.32)
	_label(t, "Lede", _lede_font, 18 * s, "ink", 1.45)
	_label(t, "Body", _reading_font, 17 * s, "ink", 1.58)
	_label(t, "Point", _reading_font, 16 * s, "ink", 1.45)
	_label(t, "BodyMuted", _reading_font, 16 * s, "muted", 1.5)
	_label(t, "Meta", _ui_font, 12, "muted")
	_label(t, "Setting", _ui_font, 15, "ink")
	_label(t, "Hint", _ui_font, 13, "muted", 1.45)
	_label(t, "Kicker", _label_font, 12, "red")
	_label(t, "Score", _display_font, 24, "ink")
	_label(t, "TeamName", _ui_font, 13, "ink")
	_label(t, "TeamNameBold", _label_font, 13, "ink")
	_label(t, "StatValue", _display_font, 19, "ink")
	_label(t, "StatLabel", _ui_font, 11, "muted")
	_label(t, "Olumlu", _label_font, 12, "dunya")
	_label(t, "Karisik", _label_font, 12, "muted")
	_label(t, "Olumsuz", _label_font, 12, "red")


func _add_panels(t: Theme) -> void:
	_panel(t, "PageBack", "Panel", _box("paper"))
	_panel(t, "ArticleBack", "PanelContainer", _box("paper"))
	_panel(t, "Card", "PanelContainer", _card(16, 16))
	_panel(t, "MatchCard", "PanelContainer", _card(12, 10))
	_panel(t, "Flush", "PanelContainer", _card(0, 0))
	_panel(t, "Bar", "PanelContainer", _box("paper", "rule", [0, 0, 0, 1]))
	_panel(t, "NavBar", "PanelContainer", _box("surface", "rule", [0, 1, 0, 0]))
	_panel(t, "Rule", "Panel", _box("rule"))
	var notice := _card(14, 8)
	notice.border_color = palette["red"]
	notice.set_border_width_all(1)
	_panel(t, "Notice", "PanelContainer", notice)


func _add_buttons(t: Theme) -> void:
	var none := StyleBoxEmpty.new()
	_button(t, "Button", _ui_font, 14, "ink", "ink", _pill("surface"), _pill("rule"))
	_button(t, "IconButton", _ui_font, 14, "ink", "red", none, none)
	t.set_constant("icon_max_width", "IconButton", 22)
	var nav := StyleBoxEmpty.new()
	nav.content_margin_top = 9
	nav.content_margin_bottom = 7
	_button(t, "NavButton", _ui_font, 11, "muted", "red", nav, nav)
	t.set_constant("icon_max_width", "NavButton", 24)
	t.set_constant("h_separation", "NavButton", 3)
	_button(t, "TextButton", _label_font, 13, "red", "ink", none, none)
	_button(t, "Choice", _ui_font, 14, "ink", "paper", _pill("paper"), _pill("ink"))
	_button(t, "Stepper", _ui_font, 16, "ink", "ink", _pill("paper"), _pill("rule"))
	_button(t, "Primary", _label_font, 15, "paper", "paper", _pill("ink"), _pill("muted"))
	_button(t, "SectionTab", _display_font, 20, "muted", "red", _tab_space(), _tab_space())
	_button(t, "SubTab", _ui_font, 13, "ink", "paper", _pill("surface"), _pill("red"))


func _add_section_colors(t: Theme) -> void:
	var none := StyleBoxEmpty.new()
	for id in SECTION_IDS:
		t.set_type_variation("Kicker_" + id, "Kicker")
		t.set_color("font_color", "Kicker_" + id, palette[id])
		_button(t, "SectionTab_" + id, _display_font, 20, "muted", id, _tab_space(), _tab_space())
		_button(t, "SubTab_" + id, _ui_font, 13, "ink", "paper", _pill("surface"), _pill(id))
		_button(t, "TextButton_" + id, _label_font, 13, id, "ink", none, none)


## line_height: yazı boyutunun katı olarak satır aralığı (0 = yazı tipinin kendi aralığı).
func _label(t: Theme, variation: String, font: Font, size: float, color: String, line_height := 0.0) -> void:
	var px := roundi(size)
	t.set_type_variation(variation, "Label")
	t.set_font("font", variation, font)
	t.set_font_size("font_size", variation, px)
	if not color.is_empty():
		t.set_color("font_color", variation, palette[color])
	if line_height > 0.0:
		t.set_constant("line_spacing", variation, roundi(px * line_height - font.get_height(px)))


func _panel(t: Theme, variation: String, base: String, box: StyleBox) -> void:
	t.set_type_variation(variation, base)
	t.set_stylebox("panel", variation, box)


## borders: sol, üst, sağ, alt
func _box(fill: String, border := "", borders := [0, 0, 0, 0], pad_h := 0, pad_v := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = palette[fill]
	if not border.is_empty():
		box.border_color = palette[border]
		box.border_width_left = borders[0]
		box.border_width_top = borders[1]
		box.border_width_right = borders[2]
		box.border_width_bottom = borders[3]
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v
	return box


func _card(pad_h: int, pad_v: int) -> StyleBoxFlat:
	var box := _box("surface", "", [0, 0, 0, 0], pad_h, pad_v)
	box.set_corner_radius_all(RADIUS)
	return box


func _pill(fill: String) -> StyleBoxFlat:
	var box := _box(fill, "", [0, 0, 0, 0], 15, 6)
	box.set_corner_radius_all(22)
	return box


func _tab_space() -> StyleBoxEmpty:
	var box := StyleBoxEmpty.new()
	box.content_margin_left = 8
	box.content_margin_right = 8
	return box


func _button(t: Theme, variation: String, font: Font, size: int, color: String, active: String,
		normal: StyleBox, pressed: StyleBox) -> void:
	if variation != "Button":
		t.set_type_variation(variation, "Button")
	t.set_font("font", variation, font)
	t.set_font_size("font_size", variation, size)
	for state: String in ["font_color", "font_hover_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		t.set_color(state, variation, palette[color])
	for state: String in ["font_pressed_color", "font_hover_pressed_color",
			"icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(state, variation, palette[active])
	for state: String in ["font_disabled_color", "icon_disabled_color"]:
		t.set_color(state, variation, Color(palette["muted"], 0.5))
	for state: String in ["normal", "hover", "disabled"]:
		t.set_stylebox(state, variation, normal)
	for state: String in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, variation, pressed)
	t.set_stylebox("focus", variation, StyleBoxEmpty.new())
