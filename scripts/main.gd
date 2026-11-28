extends Node
## 全体管理（変更メモ: 3D探索ホラー化に伴い作り直し）。
## 流れ: ノベル形式の導入 → フェード暗転 → 3D探索パート → 結末画面（クリア/ゲームオーバー）。
## ノベルと3Dはそれぞれのスクリプトに分け、本体はつなぎと結末表示だけを担当する。

const NovelIntro := preload("res://scripts/novel_intro.gd")
const GameWorld := preload("res://scripts/game_world.gd")
const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")

var _novel: CanvasLayer
var _world: Node3D
var _fade: ColorRect
var _end_layer: CanvasLayer


func _ready() -> void:
	# 暗転用のフェード（最前面の CanvasLayer に真っ黒な ColorRect）
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)

	_novel = NovelIntro.new()
	add_child(_novel)
	_novel.finished.connect(_on_novel_finished)


## ノベルが終わったら暗転して3Dパートへ
func _on_novel_finished() -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.8)
	tween.tween_callback(func() -> void:
		_novel.queue_free()
		_world = GameWorld.new()
		add_child(_world)
		_world.game_finished.connect(_on_game_finished)
	)
	tween.tween_property(_fade, "color:a", 0.0, 0.8)


## 結末画面（クリア / ゲームオーバー共通）
func _on_game_finished(clear: bool) -> void:
	_end_layer = CanvasLayer.new()
	_end_layer.layer = 50
	add_child(_end_layer)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.88) if clear else Color(0.08, 0, 0, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_layer.add_child(bg)

	var title := Label.new()
	title.text = "脱出成功！" if clear else "つかまった……"
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75) if clear else Color(1.0, 0.35, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-300, -140)
	title.size = Vector2(600, 80)
	_end_layer.add_child(title)

	var body := Label.new()
	body.text = "鍵を開け、夜明け前の通りに飛び出した。\n背後で、引っかく音が遠ざかっていく――。" if clear else "暗闇に、手が届いた。\nもう一度、鍵を見つけて出口を目指そう。"
	body.add_theme_font_override("font", FONT)
	body.add_theme_font_size_override("font_size", 24)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.set_anchors_preset(Control.PRESET_CENTER)
	body.position = Vector2(-400, -40)
	body.size = Vector2(800, 120)
	_end_layer.add_child(body)

	var retry := Button.new()
	retry.text = "もう一度遊ぶ"
	retry.add_theme_font_override("font", FONT)
	retry.add_theme_font_size_override("font_size", 26)
	retry.set_anchors_preset(Control.PRESET_CENTER)
	retry.position = Vector2(-110, 110)
	retry.size = Vector2(220, 56)
	retry.pressed.connect(func() -> void: get_tree().reload_current_scene())
	_end_layer.add_child(retry)
