extends Control
## 画面左下のバーチャルスティック（変更メモ: 新規作成）。
## スマホのタッチでも、PCのマウスドラッグでも動く。倒した量を value に入れる。
## 大きく倒す（0.92以上）と world 経由でプレイヤーがダッシュ扱いになる。

var value := Vector2.ZERO

var _touch_index := -1
var _mouse_drag := false
const MAX_OFF := 52.0


func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, 74.0, Color(1, 1, 1, 0.07))
	draw_arc(center, 74.0, 0.0, TAU, 48, Color(1, 1, 1, 0.28), 2.0)
	draw_circle(center + value * MAX_OFF, 30.0, Color(1, 1, 1, 0.25))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_value(event.position)
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_reset()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_value(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_drag = event.pressed
		if event.pressed:
			_update_value(event.position)
		else:
			_reset()
	elif event is InputEventMouseMotion and _mouse_drag:
		_update_value(event.position)


func _update_value(local_pos: Vector2) -> void:
	var center := size * 0.5
	var diff := local_pos - center
	if diff.length() > MAX_OFF:
		diff = diff.normalized() * MAX_OFF
	value = diff / MAX_OFF
	queue_redraw()


func _reset() -> void:
	value = Vector2.ZERO
	queue_redraw()
