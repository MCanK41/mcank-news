class_name SwipeDetector
extends Node
## area içinde sağa sola kaydırmayı yakalar. step: sola kaydırma +1 (sonraki), sağa -1 (önceki).

signal swiped(step: int)

const MIN_MOVE := 56.0

@export var area: Control

var _start := Vector2.INF
var _swiping := false


func _input(event: InputEvent) -> void:
	if not area.is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	if touch and touch.index == 0:
		if touch.pressed:
			_start = touch.position if area.get_global_rect().has_point(touch.position) else Vector2.INF
		elif _swiping:
			swiped.emit(-1 if touch.position.x > _start.x else 1)
		_swiping = false
		return
	var drag := event as InputEventScreenDrag
	if drag and drag.index == 0 and _start.is_finite() and not _swiping:
		var moved := drag.position - _start
		if absf(moved.y) > 24.0 and absf(moved.y) > absf(moved.x):
			_start = Vector2.INF  # dikey kaydırma
		elif absf(moved.x) > MIN_MOVE:
			_swiping = true
			# Parmağın altındaki düğme bırakınca basılmış sayılmasın.
			area.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)


## Yeni içerik kaydırma yönünden hafifçe kayarak gelir.
static func slide_in(content: Control, step: int) -> void:
	content.position.x = 36.0 * step
	content.modulate.a = 0.0
	var tween := content.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(content, "position:x", 0.0, 0.2)
	tween.tween_property(content, "modulate:a", 1.0, 0.2)
