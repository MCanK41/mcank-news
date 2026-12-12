class_name ToggleSwitch
extends Button
## Aç/kapat anahtarı. Her ekran yoğunluğunda net kalsın diye çizilerek oluşturulur.

const TRACK := Vector2(46, 26)


func _init() -> void:
	toggle_mode = true
	theme_type_variation = "IconButton"
	custom_minimum_size = Vector2(56, ThemeManager.TOUCH)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	var colors := ThemeManager.palette
	var rect := Rect2((size - TRACK) / 2.0, TRACK)
	var track := StyleBoxFlat.new()
	track.set_corner_radius_all(13)
	track.bg_color = colors["ink"] if button_pressed else colors["rule"]
	draw_style_box(track, rect)
	var knob := StyleBoxFlat.new()
	knob.set_corner_radius_all(10)
	knob.bg_color = colors["paper"] if button_pressed else colors["surface"]
	var x := TRACK.x - 23.0 if button_pressed else 3.0
	draw_style_box(knob, Rect2(rect.position + Vector2(x, 3), Vector2(20, 20)))
