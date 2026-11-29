extends CanvasLayer
## ノベル形式の導入（変更メモ: 新規作成。レイアウト不具合の修正で CanvasLayer 化）。
## 真っ暗な画面にセリフを1行ずつ表示し、クリック/タップ/スペースで進む。
## 文字はタイプライター式に少しずつ出す。怖い場面では画面を小さく揺らす。
## 終わると finished シグナルを出し、main.gd が3Dパートへ切り替える。

signal finished

const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")

const LINES: Array = [
	["", "目が覚めた。……真っ暗だ。ここは、学校？　帰り道で気を失ったような気がする。"],
	["ユキ", "……誰か、いますかー……？"],
	["", "返事はない。スマホは電池切れ。教室のドアは、外から鍵がかかっているみたいだ。"],
	["", "机の上に、懐中電灯がひとつ置いてあった。まるで「使え」と言わんばかりに。"],
	["ユキ", "とにかく、出口を探そう。……なんで、こんなに静かなんだろう。"],
	["", "そのときだった。遠くで、ギィ……と、床を引っかくような音がした。"],
	["ユキ", "……っ！？　今の音……なに？"],
	["", "音は、少しずつ近づいてくる。――見つかる前に、出口の鍵を探さないと。"],
	["", "移動: WASD / 左スティック　視点: マウス / ドラッグ　ダッシュ: Shift　ライト: F / ライトボタン"],
	["ユキ", "（行こう。懐中電灯を握って……出口は、きっとどこかにある）"],
]

var _index:= 0
var _shown_chars:= 0.0
var _typing:= true
var _done:= false

var _bg: ColorRect
var _name_label: Label
var _text_label: Label
var _next_button: Button
var _root: Control


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_bg = ColorRect.new()
	_bg.color = Color(0.015, 0.015, 0.03, 1)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_bg)
	# 中央にうっすら見えるドアのシルエット（ダミー素材のみで表現）
	var door:= ColorRect.new()
	door.color = Color(0.10, 0.11, 0.14, 1)
	door.set_anchors_preset(Control.PRESET_CENTER)
	door.position = Vector2(-90, -300)
	door.size = Vector2(180, 420)
	_root.add_child(door)
	var door_light:= ColorRect.new()
	door_light.color = Color(0.45, 0.48, 0.55, 0.35)
	door_light.set_anchors_preset(Control.PRESET_CENTER)
	door_light.position = Vector2(-2, -300)
	door_light.size = Vector2(4, 420)
	_root.add_child(door_light)
	var title:= Label.new()
	title.text = "序章 ― 暗闇の目覚め"
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
	title.position = Vector2(28, 20)
	_root.add_child(title)
	# セリフ枠
	var panel:= Panel.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -190
	panel.offset_left = 16
	panel.offset_right = -16
	panel.offset_bottom = -16
	_root.add_child(panel)
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", FONT)
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	_name_label.position = Vector2(28, 14)
	panel.add_child(_name_label)
	_text_label = Label.new()
	_text_label.add_theme_font_override("font", FONT)
	_text_label.add_theme_font_size_override("font_size", 26)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text_label.offset_left = 28
	_text_label.offset_top = 52
	_text_label.offset_right = -170
	_text_label.offset_bottom = -16
	panel.add_child(_text_label)
	_next_button = Button.new()
	_next_button.text = "進む"
	_next_button.add_theme_font_override("font", FONT)
	_next_button.add_theme_font_size_override("font_size", 24)
	_next_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_next_button.position = Vector2(-140, -64)
	_next_button.size = Vector2(116, 44)
	_next_button.focus_mode = Control.FOCUS_NONE
	_next_button.pressed.connect(advance)
	panel.add_child(_next_button)
	var hint:= Label.new()
	hint.text = "クリック / タップ / スペースでも進めます"
	hint.add_theme_font_override("font", FONT)
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.55, 0.58, 0.65))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.position = Vector2(-360, -28)
	hint.size = Vector2(344, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(hint)
	_show_line()


func _process(delta: float) -> void:
	if _typing:
		_shown_chars += delta * 34.0
		_text_label.visible_characters = int(_shown_chars)
		if _text_label.visible_characters >= _text_label.text.length():
			_typing = false


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 「進む」ボタンの上はボタン側に任せる（二重に進むのを防ぐ）
		if not _next_button.get_global_rect().has_point(event.position):
			advance()
	elif event is InputEventScreenTouch and event.pressed:
		if not _next_button.get_global_rect().has_point(event.position):
			advance()
	elif event.is_action_pressed("ui_accept"):
		advance()


## 次の行へ。タイプ中ならまず全文表示する
func advance() -> void:
	if _done:
		return
	if _typing:
		_typing = false
		_text_label.visible_characters = -1
		return
	_index += 1
	if _index >= LINES.size():
		_done = true
		finished.emit()
		return
	_show_line()


func _show_line() -> void:
	_name_label.text = str(LINES[_index][0])
	_text_label.text = str(LINES[_index][1])
	_text_label.visible_characters = 0
	_shown_chars = 0.0
	_typing = true
	# 怖い音の場面（6行目）では画面を小さく揺らす
	if _index == 5:
		var base:= _bg.position
		var tween:= create_tween()
		for offset in [6.0, -6.0, 4.0, -4.0, 0.0]:
			tween.tween_property(_bg, "position:x", base.x + offset, 0.05)
