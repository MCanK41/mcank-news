extends Node
## Kullanıcı ayarları. user://settings.cfg içinde ConfigFile olarak saklanır.

signal changed

const PATH := "user://settings.cfg"
const THEMES: PackedStringArray = ["sistem", "gunduz", "gece"]
const TEXT_SIZES: PackedStringArray = ["kucuk", "normal", "buyuk"]
const TEXT_SCALES := {"kucuk": 0.9, "normal": 1.0, "buyuk": 1.2}

var theme_mode := "sistem"
var text_size := "normal"
var high_contrast := false
var disabled_sections: PackedStringArray = []
## Sayı saatleri, gece yarısından itibaren dakika (Türkiye saati).
var morning_minutes := 8 * 60
var evening_minutes := 20 * 60


func _ready() -> void:
	_load()


func text_scale() -> float:
	return TEXT_SCALES.get(text_size, 1.0)


func set_theme_mode(value: String) -> void:
	theme_mode = value
	_commit()


func set_text_size(value: String) -> void:
	text_size = value
	_commit()


func set_high_contrast(value: bool) -> void:
	high_contrast = value
	_commit()


func is_section_enabled(section_id: String) -> bool:
	return not disabled_sections.has(section_id)


func set_section_enabled(section_id: String, enabled: bool) -> void:
	var at := disabled_sections.find(section_id)
	if enabled and at >= 0:
		disabled_sections.remove_at(at)
	elif not enabled and at < 0:
		disabled_sections.append(section_id)
	_commit()


func set_hours(morning: int, evening: int) -> void:
	morning_minutes = clampi(morning, 5 * 60, 11 * 60 + 30)
	evening_minutes = clampi(evening, 17 * 60, 23 * 60 + 30)
	_commit()


func _commit() -> void:
	var file := ConfigFile.new()
	file.set_value("gorunum", "tema", theme_mode)
	file.set_value("gorunum", "yazi_boyutu", text_size)
	file.set_value("gorunum", "yuksek_kontrast", high_contrast)
	file.set_value("bolumler", "kapali", disabled_sections)
	file.set_value("sayi", "sabah", morning_minutes)
	file.set_value("sayi", "aksam", evening_minutes)
	var err := file.save(PATH)
	if err != OK:
		push_warning("Ayarlar kaydedilemedi: %s" % error_string(err))
	changed.emit()


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	var saved_theme := str(file.get_value("gorunum", "tema", theme_mode))
	if THEMES.has(saved_theme):
		theme_mode = saved_theme
	var saved_size := str(file.get_value("gorunum", "yazi_boyutu", text_size))
	if TEXT_SIZES.has(saved_size):
		text_size = saved_size
	high_contrast = bool(file.get_value("gorunum", "yuksek_kontrast", false))
	disabled_sections = PackedStringArray(file.get_value("bolumler", "kapali", []))
	morning_minutes = int(file.get_value("sayi", "sabah", morning_minutes))
	evening_minutes = int(file.get_value("sayi", "aksam", evening_minutes))
