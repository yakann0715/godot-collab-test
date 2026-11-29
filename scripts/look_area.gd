extends Control
## 視点専用のタッチエリア（変更メモ: 新規作成）。
## 画面右側だけを覆う透明な Control。ここで始めたタッチのドラッグだけが
## 視点を動かす。スティックやボタンは別の Control が受けるので、
## 二本指で操作しても視点と移動が混ざらない。
## プレイヤー側で生のタッチ入力を拾う方式だと、タッチ番号の取り違えで
## スティック操作に視点が付いてくることがあったため、この形に分離した。

signal look_dragged(relative: Vector2)

var _touch_index := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
	elif event is InputEventScreenDrag and event.index == _touch_index:
		look_dragged.emit(event.relative)
