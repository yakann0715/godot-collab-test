extends Control
## フローティングスティック（変更メモ: 固定式から作り直し）。
## 画面左側のゾーン全体が受け口。触れた場所にスティックの土台が出て、
## そのまま倒すと移動、離すと消える（土台は左下の定位置に薄く残る）。
## 固定式より親指の自然な位置に合うので、スマホで操作しやすい。

var value := Vector2.ZERO

var _touch_index := -1
var _mouse_drag := false
var _active := false
var _base := Vector2.ZERO
const MAX_OFF := 52.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _home() -> Vector2:
	return Vector2(104.0, size.y - 104.0)


func _draw() -> void:
	var center := _base if _active else _home()
	draw_circle(center, 74.0, Color(1, 1, 1, 0.10 if _active else 0.06))
	draw_arc(center, 74.0, 0.0, TAU, 48, Color(1, 1, 1, 0.30 if _active else 0.18), 2.0)
	draw_circle(center + value * MAX_OFF, 30.0, Color(1, 1, 1, 0.28 if _active else 0.16))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_press_at(event.position)
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_release()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_value(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_drag = event.pressed
		if event.pressed:
			_press_at(event.position)
		else:
			_release()
	elif event is InputEventMouseMotion and _mouse_drag:
		_update_value(event.position)


func _press_at(local_pos: Vector2) -> void:
	_active = true
	_base = Vector2(
		clampf(local_pos.x, 78.0, maxf(size.x - 78.0, 78.0)),
		clampf(local_pos.y, 78.0, maxf(size.y - 78.0, 78.0)))
	_update_value(local_pos)


func _update_value(local_pos: Vector2) -> void:
	var diff := local_pos - _base
	if diff.length() > MAX_OFF:
		diff = diff.normalized() * MAX_OFF
	value = diff / MAX_OFF
	queue_redraw()


func _release() -> void:
	_active = false
	value = Vector2.ZERO
	queue_redraw()
