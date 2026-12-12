class_name TapContainer
extends MarginContainer
## Dokunulabilir alan. Kaydırma hareketini dokunma saymaz.

signal tapped

const MAX_MOVE := 10.0

var _pressed_at := Vector2.INF


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressed_at = button.global_position
	elif _pressed_at.is_finite():
		var moved := _pressed_at.distance_to(button.global_position)
		_pressed_at = Vector2.INF
		if moved <= MAX_MOVE:
			tapped.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_pressed_at = Vector2.INF
