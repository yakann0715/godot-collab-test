extends Node
## 全体管理（変更メモ: ゲームセレクトメニューを追加）。
## 流れ: 起動 → ゲームセレクトメニュー → 選んだゲームへ。
## ホラー: ノベル形式の導入 → フェード暗転 → 3D探索パート → 結末画面（従来どおり）。
## ミニゲーム1: 背面射撃スナイパー作戦（scripts/sniper_game.gd）。

const NovelIntro := preload("res://scripts/novel_intro.gd")
const GameWorld := preload("res://scripts/game_world.gd")
const SniperGame := preload("res://scripts/sniper_game.gd")
const FairyGame := preload("res://scripts/fairy_game.gd")
const VampireGame := preload("res://scripts/vampire_game.gd")
const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")

var _novel: CanvasLayer
var _world: Node3D
var _sniper: Node2D
var _fairy: Node2D
var _vampire: Node2D
var _fade: ColorRect
var _end_layer: CanvasLayer
var _menu_layer: CanvasLayer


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

	_show_menu()


# ---------------------------------------------------------------- メニュー
func _show_menu() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 20
	add_child(_menu_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.045, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(bg)

	var title := _mk_label("ゲームセレクト", 48, Color(0.95, 0.97, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-400, -292)
	title.size = Vector2(800, 70)
	_menu_layer.add_child(title)

	var sub := _mk_label("遊びたいゲームを選んでください", 22, Color(0.7, 0.78, 0.9))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.position = Vector2(-400, -218)
	sub.size = Vector2(800, 40)
	_menu_layer.add_child(sub)

	var horror := _mk_button("3Dホラー 暗闇脱出")
	horror.position = Vector2(-290, -160)
	horror.pressed.connect(_start_horror)
	_menu_layer.add_child(horror)

	var sniper := _mk_button("ミニゲーム1　背面射撃 スナイパー作戦")
	sniper.position = Vector2(-290, -72)
	sniper.pressed.connect(_start_sniper)
	_menu_layer.add_child(sniper)

	var fairy := _mk_button("ミニゲーム2　妖精の空翔び")
	fairy.position = Vector2(-290, 16)
	fairy.pressed.connect(_start_fairy)
	_menu_layer.add_child(fairy)

	var vampire := _mk_button("ミニゲーム3　吸血鬼少女の夜宴")
	vampire.position = Vector2(-290, 104)
	vampire.pressed.connect(_start_vampire)
	_menu_layer.add_child(vampire)


func _mk_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _mk_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 26)
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.size = Vector2(580, 64)
	return b


func _clear_menu() -> void:
	if _menu_layer != null:
		_menu_layer.queue_free()
		_menu_layer = null


# ---------------------------------------------------------------- ホラー（従来フロー）
func _start_horror() -> void:
	_clear_menu()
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


# ---------------------------------------------------------------- スナイパー
func _start_sniper() -> void:
	_clear_menu()
	_sniper = SniperGame.new()
	add_child(_sniper)
	_sniper.game_finished.connect(_on_sniper_finished)


func _on_sniper_finished(clear: bool, score: int) -> void:
	_end_layer = CanvasLayer.new()
	_end_layer.layer = 50
	add_child(_end_layer)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.82) if clear else Color(0.08, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_layer.add_child(bg)

	var title := Label.new()
	title.text = "作戦完了！" if clear else "作戦失敗……"
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75) if clear else Color(1.0, 0.35, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-300, -150)
	title.size = Vector2(600, 80)
	_end_layer.add_child(title)

	var body := Label.new()
	body.text = "全ウェーブの敵ドローンを撃破した！\nSCORE %d" % score if clear else "ガンナーは倒れてしまった……\nSCORE %d" % score
	body.add_theme_font_override("font", FONT)
	body.add_theme_font_size_override("font_size", 26)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.set_anchors_preset(Control.PRESET_CENTER)
	body.position = Vector2(-400, -50)
	body.size = Vector2(800, 110)
	_end_layer.add_child(body)

	var retry := Button.new()
	retry.text = "もう一度遊ぶ"
	retry.add_theme_font_override("font", FONT)
	retry.add_theme_font_size_override("font_size", 26)
	retry.set_anchors_preset(Control.PRESET_CENTER)
	retry.position = Vector2(-240, 110)
	retry.size = Vector2(220, 56)
	retry.pressed.connect(func() -> void:
		_end_layer.queue_free()
		_sniper.queue_free()
		_start_sniper()
	)
	_end_layer.add_child(retry)

	var back := Button.new()
	back.text = "メニューに戻る"
	back.add_theme_font_override("font", FONT)
	back.add_theme_font_size_override("font_size", 26)
	back.set_anchors_preset(Control.PRESET_CENTER)
	back.position = Vector2(20, 110)
	back.size = Vector2(220, 56)
	back.pressed.connect(func() -> void: get_tree().reload_current_scene())
	_end_layer.add_child(back)


# ---------------------------------------------------------------- ミニゲーム共通の結末画面
func _show_mini_end(clear: bool, score: int, title_clear: String, title_over: String,
		body_clear: String, body_over: String, restart: Callable) -> void:
	_end_layer = CanvasLayer.new()
	_end_layer.layer = 50
	add_child(_end_layer)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.82) if clear else Color(0.08, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_layer.add_child(bg)

	var title := Label.new()
	title.text = title_clear if clear else title_over
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(0.6, 1.0, 0.75) if clear else Color(1.0, 0.35, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-300, -150)
	title.size = Vector2(600, 80)
	_end_layer.add_child(title)

	var body := Label.new()
	body.text = (body_clear if clear else body_over) + "\nSCORE %d" % score
	body.add_theme_font_override("font", FONT)
	body.add_theme_font_size_override("font_size", 26)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.set_anchors_preset(Control.PRESET_CENTER)
	body.position = Vector2(-400, -50)
	body.size = Vector2(800, 110)
	_end_layer.add_child(body)

	var retry := Button.new()
	retry.text = "もう一度遊ぶ"
	retry.add_theme_font_override("font", FONT)
	retry.add_theme_font_size_override("font_size", 26)
	retry.set_anchors_preset(Control.PRESET_CENTER)
	retry.position = Vector2(-240, 110)
	retry.size = Vector2(220, 56)
	retry.pressed.connect(restart)
	_end_layer.add_child(retry)

	var back := Button.new()
	back.text = "メニューに戻る"
	back.add_theme_font_override("font", FONT)
	back.add_theme_font_size_override("font_size", 26)
	back.set_anchors_preset(Control.PRESET_CENTER)
	back.position = Vector2(20, 110)
	back.size = Vector2(220, 56)
	back.pressed.connect(func() -> void: get_tree().reload_current_scene())
	_end_layer.add_child(back)


# ---------------------------------------------------------------- 妖精（ミニゲーム2）
func _start_fairy() -> void:
	_clear_menu()
	_fairy = FairyGame.new()
	add_child(_fairy)
	_fairy.game_finished.connect(_on_fairy_finished)


func _on_fairy_finished(clear: bool, score: int) -> void:
	_show_mini_end(clear, score,
		"ゴール到着！", "墜落……",
		"妖精は星屑の風に乗って、花の谷へたどり着いた！",
		"妖精の羽根は力尽きてしまった……",
		func() -> void:
			_end_layer.queue_free()
			_fairy.queue_free()
			_start_fairy()
	)


# ---------------------------------------------------------------- 吸血鬼（ミニゲーム3）
func _start_vampire() -> void:
	_clear_menu()
	_vampire = VampireGame.new()
	add_child(_vampire)
	_vampire.game_finished.connect(_on_vampire_finished)


func _on_vampire_finished(clear: bool, score: int) -> void:
	_show_mini_end(clear, score,
		"夜宴制覇！", "夜明け……",
		"吸血鬼少女は全ての敵を薙ぎ払い、紅い月の下で微笑んだ。",
		"吸血鬼少女は倒れてしまった……",
		func() -> void:
			_end_layer.queue_free()
			_vampire.queue_free()
			_start_vampire()
	)
