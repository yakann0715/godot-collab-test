extends Control
## フローティングスティックの見た目と値の管理（変更メモ: 入力方式を変更）。
## タッチの振り分けは game_world が一元管理する（Control の _gui_input では
## 二本指の同時ドラッグを正しく受けられないため）。ここは座標を受けて
## 土台とノブを描き、value を更新するだけ。

var value := Vector2.ZERO

var _active := false
var _base := Vector2.ZERO
const MAX_OFF := 52.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _home() -> Vector2:
	return Vector2(104.0, size.y - 104.0)


func _draw() -> void:
	var center := _base if _active else _home()
	draw_circle(center, 74.0, Color(1, 1, 1, 0.10 if _active else 0.06))
	draw_arc(center, 74.0, 0.0, TAU, 48, Color(1, 1, 1, 0.30 if _active else 0.18), 2.0)
	draw_circle(center + value * MAX_OFF, 30.0, Color(1, 1, 1, 0.28 if _active else 0.16))


## 触れた場所に土台を出す（座標はこのControlのローカル座標）
func press_at(local_pos: Vector2) -> void:
	_active = true
	_base = Vector2(
		clampf(local_pos.x, 78.0, maxf(size.x - 78.0, 78.0)),
		clampf(local_pos.y, 78.0, maxf(size.y - 78.0, 78.0)))
	drag_to(local_pos)


func drag_to(local_pos: Vector2) -> void:
	if not _active:
		return
	var diff := local_pos - _base
	if diff.length() > MAX_OFF:
		diff = diff.normalized() * MAX_OFF
	value = diff / MAX_OFF
	queue_redraw()


func release_touch() -> void:
	_active = false
	value = Vector2.ZERO
	queue_redraw()
