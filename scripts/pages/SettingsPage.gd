extends Control
## Ayarlar: bölümler, sayı saatleri, yazı boyutu, tema, kontrast.

const THEME_NAMES := {"sistem": "Sistem", "gunduz": "Gündüz", "gece": "Gece"}
const SIZE_NAMES := {"kucuk": "Küçük", "normal": "Normal", "buyuk": "Büyük"}
const SECTION_NAMES := {"spor": "Spor", "teknoloji": "Teknoloji", "oyun": "Oyun", "dunya": "Dünya"}
const HOUR_STEP := 30


func _ready() -> void:
	_fill_choices(%ThemeChoices, THEME_NAMES, AppSettings.theme_mode, AppSettings.set_theme_mode)
	_fill_choices(%SizeChoices, SIZE_NAMES, AppSettings.text_size, AppSettings.set_text_size)
	_add_switch(%Contrast, "Yüksek kontrast", AppSettings.high_contrast, AppSettings.set_high_contrast)
	_add_stepper("Sabah Sayısı", func() -> int: return AppSettings.morning_minutes,
		func(step: int) -> void: AppSettings.set_hours(AppSettings.morning_minutes + step, AppSettings.evening_minutes))
	_add_stepper("Akşam Sayısı", func() -> int: return AppSettings.evening_minutes,
		func(step: int) -> void: AppSettings.set_hours(AppSettings.morning_minutes, AppSettings.evening_minutes + step))
	%Version.text = "mcank-news %s" % ProjectSettings.get_setting("application/config/version")


## Açık sayıda listede olmayan yeni bir bölüm varsa o da görünsün.
func refresh() -> void:
	var names := SECTION_NAMES.duplicate()
	for section: Dictionary in IssueStore.current.get("sections", []):
		names[section["id"]] = section["title"]
	if %Sections.get_child_count() == names.size():
		return
	for child in %Sections.get_children():
		%Sections.remove_child(child)
		child.queue_free()
	for id: String in names:
		_add_switch(%Sections, names[id], AppSettings.is_section_enabled(id),
			func(on: bool) -> void: AppSettings.set_section_enabled(id, on))


func _fill_choices(row: HBoxContainer, names: Dictionary, active: String, on_pick: Callable) -> void:
	var group := ButtonGroup.new()
	for id: String in names:
		var button := Button.new()
		button.text = names[id]
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = "Choice"
		button.custom_minimum_size.y = ThemeManager.TOUCH
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.set_pressed_no_signal(id == active)
		button.pressed.connect(on_pick.bind(id))
		row.add_child(button)


func _new_row(parent: Node, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 52
	var label := Label.new()
	label.text = title
	label.theme_type_variation = "Setting"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	parent.add_child(row)
	return row


func _add_switch(parent: Node, title: String, value: bool, on_toggle: Callable) -> void:
	var toggle := ToggleSwitch.new()
	toggle.set_pressed_no_signal(value)
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.toggled.connect(on_toggle)
	_new_row(parent, title).add_child(toggle)


func _add_stepper(title: String, get_minutes: Callable, change: Callable) -> void:
	var row := _new_row(%Hours, title)
	var clock := Label.new()
	clock.theme_type_variation = "Setting"
	clock.custom_minimum_size.x = 60
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var update := func() -> void: clock.text = TrText.minutes_clock(get_minutes.call())
	for step: int in [-HOUR_STEP, HOUR_STEP]:
		var button := Button.new()
		button.text = "−" if step < 0 else "+"
		button.theme_type_variation = "Stepper"
		button.custom_minimum_size = Vector2(ThemeManager.TOUCH, ThemeManager.TOUCH)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.pressed.connect(func() -> void:
			change.call(step)
			update.call())
		row.add_child(button)
		if step < 0:
			row.add_child(clock)
	update.call()
