extends Control
## 視点の速さスライダ（変更メモ: 新規作成）。
## 標準の HSlider はタッチ入力に反応しないため、タッチでも
## ドラッグできるよう専用に作ったもの。マウスでも操作できる。

signal value_changed(value: float)

var min_value := 0.5
var max_value := 2.0
var value := 1.0

var _dragging := false
const PAD := 16.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_set_from_x(event.position.x)
		else:
			_dragging = false
	elif event is InputEventScreenDrag and _dragging:
		_set_from_x(event.position.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_set_from_x(event.position.x)
	elif event is InputEventMouseMotion and _dragging:
		_set_from_x(event.position.x)


func _set_from_x(x: float) -> void:
	var ratio := clampf((x - PAD) / maxf(size.x - PAD * 2.0, 1.0), 0.0, 1.0)
	var v := snappedf(min_value + ratio * (max_value - min_value), 0.1)
	if not is_equal_approx(v, value):
		value = v
		value_changed.emit(v)
		queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	var ratio := (value - min_value) / (max_value - min_value)
	var kx := PAD + ratio * (size.x - PAD * 2.0)
	draw_line(Vector2(PAD, y), Vector2(size.x - PAD, y), Color(1, 1, 1, 0.25), 6.0)
	draw_line(Vector2(PAD, y), Vector2(kx, y), Color(0.55, 0.75, 1.0, 0.9), 6.0)
	draw_circle(Vector2(kx, y), 14.0, Color(0.9, 0.93, 1.0))
