extends Node2D
## ミニゲーム2『妖精の空翔び』（2D・単体で完結）。
## 強制スクロール避けアクション: 空の背景が左へ流れ続け、妖精は左側を自由に飛ぶ。
## 右から来る敵（カラス・コウモリ・嵐雲・ハチ）を避け、星屑と花を集めてコンボを稼ぎ、
## 1500m 先のゴール到達でクリア。ハート3つが尽きると墜落。
## 「まもりの羽根」バリア（Space / バリアボタン）: 2.5秒間無敵＋触れた敵を弾く。使用後14秒で再充填。
## 操作: PC=WASD/矢印 or 左ボタンドラッグで移動 / タッチ=ドラッグで移動（指の位置へ追従）。
## ドラッグは指の現在位置そのものを使う（relative は使わない）。

signal game_finished(clear: bool, score: int)

const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")
const VIEW := Vector2(1280, 720)
const GOAL := 1500.0
const MAX_HEARTS := 3


# ================================================================ 2Dイラスト描画クラス
## 背景: 空・太陽・雲（パララックス）・森の梢・きらめき
class BgArt:
	extends Node2D
	var scroll := 0.0
	var t := 0.0

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, col)

	func _cloud(x: float, y: float, s: float, col: Color) -> void:
		_ellipse(Vector2(x, y), 52 * s, 20 * s, col)
		_ellipse(Vector2(x - 30 * s, y + 5 * s), 32 * s, 14 * s, col)
		_ellipse(Vector2(x + 32 * s, y + 4 * s), 36 * s, 15 * s, col)
		_ellipse(Vector2(x + 2 * s, y - 12 * s), 30 * s, 15 * s, col)

	func _draw() -> void:
		# 空のグラデーション
		var bands := 16
		for i in bands:
			var f := float(i) / float(bands)
			var c := Color(0.36, 0.62, 0.92).lerp(Color(0.98, 0.83, 0.6), f)
			draw_rect(Rect2(0, f * 720.0, 1280, 720.0 / bands + 2.0), c)
		# 太陽と光
		draw_circle(Vector2(1150, 96), 66, Color(1, 0.9, 0.5, 0.25))
		draw_circle(Vector2(1150, 96), 46, Color(1, 0.95, 0.62))
		# 遠雲（ゆっくり）
		for i in 6:
			var x := fposmod(float(i) * 260.0 + 80.0 - scroll * 0.25, 1560.0) - 180.0
			_cloud(x, 70.0 + float(i % 3) * 54.0, 0.8, Color(1, 1, 1, 0.55))
		# 近雲（速い）
		for i in 5:
			var x := fposmod(float(i) * 330.0 + 190.0 - scroll * 0.6, 1700.0) - 220.0
			_cloud(x, 150.0 + float((i + 1) % 3) * 120.0, 1.15, Color(1, 1, 1, 0.85))
		# きらめき粒子
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for i in 36:
			var px := fposmod(rng.randf_range(0, 1280) - scroll * 1.4, 1280.0)
			var py := rng.randf_range(30, 620)
			var a := 0.3 + 0.45 * sin(t * 2.2 + float(i) * 1.7)
			draw_circle(Vector2(px, py), 2.2, Color(1, 1, 0.85, clampf(a, 0.08, 0.75)))
		# 森の梢（下部・最速で流れる）
		draw_rect(Rect2(0, 648, 1280, 72), Color(0.16, 0.42, 0.24))
		for i in 16:
			var x := fposmod(float(i) * 96.0 - scroll, 1440.0) - 80.0
			var h := 44.0 + float(i % 4) * 13.0
			draw_circle(Vector2(x, 668), h, Color(0.13, 0.36, 0.2))
			draw_circle(Vector2(x + 18, 656), h * 0.6, Color(0.2, 0.48, 0.26))
		# 花畑の点描
		for i in 22:
			var x := fposmod(float(i) * 67.0 + 20.0 - scroll * 1.05, 1340.0) - 30.0
			var cols := [Color(1, 0.6, 0.75), Color(1, 0.9, 0.4), Color(0.75, 0.7, 1)]
			draw_circle(Vector2(x, 700 - float(i % 3) * 9.0), 3.4, cols[i % 3])


## 妖精イラスト（原点=中心）。羽ばたき・髪とスカートの揺れ・杖の星。
class FairyArt:
	extends Node2D
	var t := 0.0

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var flap := sin(t * 17.0) # 羽ばたき
		var sway := sin(t * 2.6)
		var skin := Color(0.98, 0.83, 0.68)
		var hair := Color(0.45, 0.85, 0.62)
		var hair_d := Color(0.32, 0.68, 0.48)
		var dress := Color(0.98, 0.55, 0.72)
		var dress_d := Color(0.9, 0.4, 0.6)
		# 羽（半透明・羽ばたきで上下）※体の後ろ
		var wcol := Color(0.75, 0.95, 1.0, 0.55)
		var wang := flap * 0.38
		_ellipse(Vector2(-16, -14), 30, 11, wcol, -0.7 - wang)
		_ellipse(Vector2(-20, 2), 24, 9, wcol, -0.15 - wang * 0.6)
		_ellipse(Vector2(14, -16), 26, 10, Color(0.75, 0.95, 1.0, 0.4), 0.6 + wang)
		# 脚（ぶらぶら揺れる）
		var leg := sway * 3.0
		draw_line(Vector2(-7, 22), Vector2(-9 + leg, 40), skin, 7.0)
		draw_line(Vector2(7, 22), Vector2(9 - leg, 40), skin, 7.0)
		draw_circle(Vector2(-10 + leg, 42), 5, Color(0.85, 0.3, 0.45)) # 靴
		draw_circle(Vector2(10 - leg, 42), 5, Color(0.85, 0.3, 0.45))
		# ドレス（ひらひら裾）
		draw_colored_polygon(PackedVector2Array([
			Vector2(-13, -6), Vector2(13, -6),
			Vector2(21 + sway * 2.0, 24), Vector2(7, 17), Vector2(0, 25),
			Vector2(-8, 17), Vector2(-21 + sway * 2.0, 24)]), dress)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-13, -6), Vector2(13, -6), Vector2(10, 4), Vector2(-10, 4)]), dress_d)
		# 腕と杖（右手）
		draw_line(Vector2(11, -2), Vector2(24, 10), skin, 6.0)
		draw_line(Vector2(-11, -2), Vector2(-19, 8 + sway * 2.0), skin, 6.0)
		draw_line(Vector2(24, 12), Vector2(34, -14), Color(0.55, 0.36, 0.18), 3.5)
		# 杖の星
		var sp := Vector2(35, -18)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + float(i) * PI / 5.0
			var r := 10.0 if i % 2 == 0 else 4.2
			star.append(sp + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(star, Color(1, 0.85, 0.3))
		# 頭と髪
		draw_circle(Vector2(0, -20), 14.5, skin)
		draw_arc(Vector2(0, -21), 14.5, PI * 0.95, PI * 2.05, 18, hair, 9.0)
		_ellipse(Vector2(-13, -8 + sway), 5.5, 12, hair_d, 0.25) # サイド毛束
		_ellipse(Vector2(13, -8 - sway), 5.5, 12, hair_d, -0.25)
		draw_circle(Vector2(-6, -19), 2.1, Color(0.15, 0.12, 0.2)) # 目
		draw_circle(Vector2(6, -19), 2.1, Color(0.15, 0.12, 0.2))
		draw_circle(Vector2(-9, -14), 3.0, Color(1, 0.6, 0.6, 0.6)) # 頬
		draw_circle(Vector2(9, -14), 3.0, Color(1, 0.6, 0.6, 0.6))
		# 花飾り
		for i in 5:
			var a := float(i) * TAU / 5.0
			draw_circle(Vector2(-9, -31) + Vector2(cos(a), sin(a)) * 4.4, 3.4, Color(1, 0.65, 0.8))
		draw_circle(Vector2(-9, -31), 2.6, Color(1, 0.9, 0.4))


## 敵イラスト（原点=中心）kind: 0カラス 1コウモリ 2嵐雲 3ハチ
class EnemyArt:
	extends Node2D
	var kind := 0
	var t := 0.0
	var phase := 0.0
	var flash := 0.0

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var fl := sin(t * 13.0 + phase)
		match kind:
			0: # カラス（左向き）
				var body := Color(0.13, 0.13, 0.2)
				_ellipse(Vector2(-8, -16), 17, 12, body, -0.5 - fl * 0.35) # 翼
				_ellipse(Vector2(0, 0), 21, 13, body)
				draw_colored_polygon(PackedVector2Array([Vector2(16, -4), Vector2(30, 4), Vector2(15, 6)]), body) # 尾
				draw_circle(Vector2(-17, -6), 10, body)
				draw_colored_polygon(PackedVector2Array([Vector2(-26, -6), Vector2(-36, -3), Vector2(-26, -1)]), Color(1, 0.7, 0.2)) # くちばし
				draw_circle(Vector2(-19, -8), 2.6, Color(1, 0.25, 0.2))
			1: # コウモリ
				var body := Color(0.42, 0.3, 0.55)
				var wy := fl * 9.0
				draw_colored_polygon(PackedVector2Array([
					Vector2(-5, -2), Vector2(-31, -15 - wy), Vector2(-13, 8)]), body)
				draw_colored_polygon(PackedVector2Array([
					Vector2(-13, 8), Vector2(-31, -15 - wy), Vector2(-30, 3 - wy)]), body)
				draw_colored_polygon(PackedVector2Array([
					Vector2(5, -2), Vector2(31, -15 - wy), Vector2(13, 8)]), body)
				draw_colored_polygon(PackedVector2Array([
					Vector2(13, 8), Vector2(31, -15 - wy), Vector2(30, 3 - wy)]), body)
				_ellipse(Vector2(0, 0), 11, 13, body)
				draw_circle(Vector2(-8, -13), 4.5, body) # 耳
				draw_circle(Vector2(8, -13), 4.5, body)
				draw_circle(Vector2(-4, -3), 2.2, Color(1, 0.3, 0.25))
				draw_circle(Vector2(4, -3), 2.2, Color(1, 0.3, 0.25))
				draw_colored_polygon(PackedVector2Array([Vector2(-3, 3), Vector2(-1, 7), Vector2(0, 3)]), Color.WHITE)
				draw_colored_polygon(PackedVector2Array([Vector2(3, 3), Vector2(1, 7), Vector2(0, 3)]), Color.WHITE)
			2: # 嵐雲（怒り顔＋稲妻）
				var g := Color(0.42, 0.45, 0.55)
				var gd := Color(0.33, 0.36, 0.45)
				_ellipse(Vector2(0, 4), 40, 20, gd)
				_ellipse(Vector2(-20, -4), 24, 17, g)
				_ellipse(Vector2(16, -8), 27, 19, g)
				_ellipse(Vector2(0, -14), 20, 14, g)
				draw_line(Vector2(-16, -6), Vector2(-6, -3), Color(0.1, 0.1, 0.14), 3.5) # 怒り眉
				draw_line(Vector2(16, -6), Vector2(6, -3), Color(0.1, 0.1, 0.14), 3.5)
				draw_circle(Vector2(-10, 1), 3.2, Color(1, 0.85, 0.3))
				draw_circle(Vector2(10, 1), 3.2, Color(1, 0.85, 0.3))
				draw_arc(Vector2(0, 14), 7, PI * 1.15, PI * 1.85, 10, Color(0.1, 0.1, 0.14), 3.0) # への字口
				var bolt := PackedVector2Array([Vector2(2, 18), Vector2(-6, 34), Vector2(1, 33), Vector2(-4, 46), Vector2(10, 28), Vector2(3, 29)])
				draw_colored_polygon(bolt, Color(1, 0.88, 0.3, 0.65 + 0.35 * sin(t * 9.0 + phase)))
			3: # ハチ
				var wy := fl * 5.0
				_ellipse(Vector2(-2, -13), 13, 6, Color(1, 1, 1, 0.65), -0.4 - fl * 0.2)
				_ellipse(Vector2(6, -13), 11, 5, Color(1, 1, 1, 0.5), 0.4 + fl * 0.2)
				_ellipse(Vector2(0, 0), 17, 12, Color(1, 0.78, 0.2))
				draw_rect(Rect2(-6, -11, 6, 22), Color(0.16, 0.13, 0.1))
				draw_rect(Rect2(5, -10, 5, 20), Color(0.16, 0.13, 0.1))
				draw_colored_polygon(PackedVector2Array([Vector2(16, -2), Vector2(26, 1), Vector2(16, 4)]), Color(0.16, 0.13, 0.1)) # 針（右=進行と逆？左へ進むので針は右後方）
				draw_circle(Vector2(-11, -3), 2.8, Color(0.12, 0.1, 0.1))
				var _unused = wy
		if flash > 0.0:
			draw_circle(Vector2.ZERO, 40, Color(1, 1, 1, 0.5 * flash))


## 収集アイテム kind: 0星屑 1花
class PickupArt:
	extends Node2D
	var kind := 0
	var t := 0.0

	func _draw() -> void:
		var pulse := 0.8 + 0.2 * sin(t * 4.0)
		if kind == 0:
			draw_circle(Vector2.ZERO, 17 * pulse, Color(1, 0.9, 0.4, 0.3))
			var star := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + float(i) * PI / 5.0 + t * 0.8
				var r := 13.0 if i % 2 == 0 else 5.5
				star.append(Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(star, Color(1, 0.86, 0.3))
			draw_circle(Vector2.ZERO, 3.4, Color(1, 0.97, 0.75))
		else:
			draw_circle(Vector2.ZERO, 16 * pulse, Color(1, 0.65, 0.8, 0.28))
			for i in 6:
				var a := float(i) * TAU / 6.0 + t * 0.6
				draw_circle(Vector2(cos(a), sin(a)) * 8.0, 6.0, Color(1, 0.62, 0.78))
			draw_circle(Vector2.ZERO, 4.6, Color(1, 0.9, 0.4))


## スパーク/軌跡
class SparkArt:
	extends Node2D
	var life := 1.0
	var col := Color(1, 0.9, 0.5)
	var big := 1.0

	func _draw() -> void:
		var r := 20.0 * big * (1.7 - life)
		for i in 6:
			var ang := float(i) * PI / 3.0 + 0.4
			draw_line(Vector2(cos(ang), sin(ang)) * r * 0.3,
				Vector2(cos(ang), sin(ang)) * r, Color(col.r, col.g, col.b, life), 2.6)
		draw_circle(Vector2.ZERO, 4.5 * life * big, Color(1, 0.97, 0.8, life))


## ハート表示（HUD内）
class HeartsArt:
	extends Node2D
	var count := 3

	func _heart(c: Vector2, s: float, col: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0, 11) * s, c + Vector2(-13, -1) * s, c + Vector2(-15, -9) * s,
			c + Vector2(-8, -16) * s, c + Vector2(0, -8) * s, c + Vector2(8, -16) * s,
			c + Vector2(15, -9) * s, c + Vector2(13, -1) * s])
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		for i in MAX_HEARTS:
			var col := Color(1, 0.36, 0.48) if i < count else Color(0.4, 0.35, 0.42, 0.7)
			_heart(Vector2(36 + i * 42, 36), 1.0, col)


# ================================================================ 本体
var _bg: BgArt
var _fairy_art: FairyArt
var _barrier_art: Node2D
var _hud: CanvasLayer
var _hearts_art: HeartsArt
var _dist_label: Label
var _score_label: Label
var _combo_label: Label
var _banner: Label
var _state_label: Label
var _help_label: Label
var _prog_fg: ColorRect
var _flash: ColorRect
var _barrier_btn: Button

var _fairy_pos := Vector2(240, 360)
var _hearts := MAX_HEARTS
var _dist := 0.0
var _bonus := 0
var _score := 0
var _combo := 0
var _combo_t := 0.0
var _invuln_t := 0.0
var _barrier_t := 0.0
var _feather_cd := 0.0
var _scroll := 0.0
var _spawn_t := 1.0
var _pickup_t := 2.2
var _trail_t := 0.0
var _finished := false
var _time := 0.0
var _touch_mode := false
var _drag_index := -1
var _drag_target := Vector2.INF
var _announced: Array = []
var _enemies: Array = []
var _pickups: Array = []
var _sparks: Array = []


func _ready() -> void:
	_touch_mode = DisplayServer.is_touchscreen_available()
	_bg = BgArt.new()
	add_child(_bg)
	_fairy_art = FairyArt.new()
	_fairy_art.position = _fairy_pos
	add_child(_fairy_art)
	# バリアの泡（簡易: 円を描く Node2D をその場で作る代わりに FairyArt の上に円弧ノード）
	_barrier_art = _make_barrier_node()
	_barrier_art.visible = false
	add_child(_barrier_art)
	_build_hud()
	_update_hud()


func _make_barrier_node() -> Node2D:
	return BarrierArt.new()


# ---------------------------------------------------------------- HUD
func _place(c: Control, al: float, at: float, ar: float, ab: float,
		ol: float, ot: float, orr: float, ob: float) -> void:
	c.set_anchor_and_offset(SIDE_LEFT, al, ol, true)
	c.set_anchor_and_offset(SIDE_TOP, at, ot, true)
	c.set_anchor_and_offset(SIDE_RIGHT, ar, orr, true)
	c.set_anchor_and_offset(SIDE_BOTTOM, ab, ob, true)


func _mk_label(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.2, 0.25, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	_hearts_art = HeartsArt.new()
	_hud.add_child(_hearts_art)

	_dist_label = _mk_label(root, "", 26, Color(0.1, 0.2, 0.35))
	_place(_dist_label, 0.5, 0, 0.5, 0, -260, 12, 260, 50)
	_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 進行バー
	var prog_bg := ColorRect.new()
	prog_bg.color = Color(0, 0, 0, 0.4)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(prog_bg, 0.5, 0, 0.5, 0, -260, 54, 260, 70)
	root.add_child(prog_bg)
	_prog_fg = ColorRect.new()
	_prog_fg.color = Color(1, 0.8, 0.3)
	_prog_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_prog_fg, 0.5, 0, 0.5, 0, -258, 56, -258, 68)
	root.add_child(_prog_fg)

	_score_label = _mk_label(root, "SCORE 0", 24, Color(0.1, 0.2, 0.35))
	_place(_score_label, 1, 0, 1, 0, -316, 14, -16, 48)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label = _mk_label(root, "", 24, Color(0.85, 0.3, 0.5))
	_place(_combo_label, 0.5, 0, 0.5, 0, -200, 76, 200, 112)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_banner = _mk_label(root, "", 44, Color(1, 0.95, 0.6))
	_banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_banner.add_theme_constant_override("shadow_offset_x", 2)
	_banner.add_theme_constant_override("shadow_offset_y", 2)
	_place(_banner, 0.5, 0.5, 0.5, 0.5, -400, -140, 400, -70)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_label = _mk_label(root, "", 22, Color(0.1, 0.3, 0.5))
	_place(_state_label, 0.5, 1, 0.5, 1, -300, -150, 300, -116)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label = _mk_label(root, "", 17, Color(0.12, 0.25, 0.4))
	_place(_help_label, 0.5, 1, 0.5, 1, -470, -34, 470, -6)
	_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label.text = "ドラッグ:移動　バリアボタン:まもりの羽根" if _touch_mode else "WASD/矢印 or ドラッグ:移動　Space:まもりの羽根（無敵バリア）"

	_barrier_btn = Button.new()
	_barrier_btn.text = "バリア"
	_barrier_btn.add_theme_font_override("font", FONT)
	_barrier_btn.add_theme_font_size_override("font_size", 24)
	_barrier_btn.focus_mode = Control.FOCUS_NONE
	root.add_child(_barrier_btn)
	_place(_barrier_btn, 1, 1, 1, 1, -250, -104, -130, -40)
	_barrier_btn.pressed.connect(activate_barrier)
	_show_banner("妖精の空翔び スタート！")


func _update_hud() -> void:
	_hearts_art.count = _hearts
	_hearts_art.queue_redraw()
	_score = int(_dist) + _bonus
	_score_label.text = "SCORE %d" % _score
	_dist_label.text = "きょり %dm / %dm" % [int(_dist), int(GOAL)]
	var frac := clampf(_dist / GOAL, 0.0, 1.0)
	_prog_fg.set_anchor_and_offset(SIDE_RIGHT, 0.5, -258 + 516 * frac, true)
	_combo_label.text = "コンボ ×%d" % _combo if _combo >= 2 else ""
	if _barrier_t > 0.0:
		_state_label.text = "バリア展開中！"
	elif _feather_cd > 0.0:
		_state_label.text = "まもりの羽根 回復まで %d秒" % int(ceil(_feather_cd))
	else:
		_state_label.text = "まもりの羽根 使用可能！"


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- 速度・スポーン
func _speed_mps() -> float:
	return minf(55.0 + _dist * 0.05, 135.0)


func _scroll_px() -> float:
	return _speed_mps() * 4.2


func _spawn_enemy(kind: int = -1, y: float = -1.0) -> void:
	if kind < 0:
		var roll := randf()
		kind = 0 if roll < 0.38 else (1 if roll < 0.62 else (2 if roll < 0.8 else 3))
	var art := EnemyArt.new()
	art.kind = kind
	art.phase = randf() * 6.28
	add_child(art)
	move_child(art, 1)
	var yy := y if y >= 0.0 else randf_range(90.0, 600.0)
	var stats: Dictionary = [
		{"vx": 90.0, "r": 30.0}, {"vx": 55.0, "r": 28.0},
		{"vx": 25.0, "r": 42.0}, {"vx": 130.0, "r": 24.0}][kind]
	_enemies.append({"node": art, "kind": kind, "pos": Vector2(1360, yy),
		"base_y": yy, "vx": float(stats["vx"]), "r": float(stats["r"]),
		"phase": art.phase, "flash": 0.0})
	art.position = Vector2(1360, yy)


func _spawn_enemy_at(kind: int, pos: Vector2) -> void:
	_spawn_enemy(kind, pos.y)
	var e: Dictionary = _enemies[_enemies.size() - 1]
	e["pos"] = pos
	e["base_y"] = pos.y
	(e["node"] as Node2D).position = pos


func _spawn_pickup(kind: int = -1, pos: Vector2 = Vector2.INF) -> void:
	if kind < 0:
		kind = randi() % 2
	var art := PickupArt.new()
	art.kind = kind
	add_child(art)
	move_child(art, 1)
	var p := pos if pos != Vector2.INF else Vector2(1360, randf_range(100, 590))
	_pickups.append({"node": art, "kind": kind, "pos": p, "phase": randf() * 6.28})
	art.position = p


func _spawn_spark(pos: Vector2, big: float, col: Color) -> void:
	var s := SparkArt.new()
	s.position = pos
	s.big = big
	s.col = col
	add_child(s)
	_sparks.append({"node": s, "t": 0.35})


# ---------------------------------------------------------------- 公開API
func activate_barrier() -> void:
	if _finished or _barrier_t > 0.0 or _feather_cd > 0.0:
		return
	_barrier_t = 2.5
	_feather_cd = 14.0
	_spawn_spark(_fairy_pos, 1.6, Color(0.6, 0.9, 1))
	_update_hud()


func _damage_fairy() -> void:
	if _finished:
		return
	_hearts -= 1
	_invuln_t = 2.0
	_combo = 0
	_flash.color.a = 0.4
	_spawn_spark(_fairy_pos, 1.5, Color(1, 0.4, 0.4))
	_update_hud()
	if _hearts <= 0:
		_hearts = 0
		_finish(false)


func _collect(p: Dictionary) -> void:
	_combo += 1
	_combo_t = 4.0
	var gain := 50 + 10 * (_combo - 1)
	if p["kind"] == 1:
		gain += 20
	_bonus += gain
	if _combo > 0 and _combo % 5 == 0:
		_bonus += 100
		_show_banner("コンボ ×%d！ ボーナス+100" % _combo)
	_spawn_spark(p["pos"], 1.1, Color(1, 0.9, 0.4) if p["kind"] == 0 else Color(1, 0.6, 0.8))
	(p["node"] as Node).queue_free()
	_pickups.erase(p)
	_update_hud()


func _finish(clear: bool) -> void:
	if _finished:
		return
	_finished = true
	if clear:
		_bonus += 500
	_score = int(_dist) + _bonus
	game_finished.emit(clear, _score)


func debug_set_pos(p: Vector2) -> void:
	_fairy_pos = p


func debug_set_dist(d: float) -> void:
	_dist = d


func debug_force_clear() -> void:
	_finish(true)


# ---------------------------------------------------------------- 入力
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var vp := get_viewport().get_visible_rect().size
		if st.pressed:
			_touch_mode = true
			# 右下のバリアボタン付近はドラッグ対象にしない
			if st.position.x > vp.x - 280.0 and st.position.y > vp.y - 130.0:
				return
			_drag_index = st.index
			_drag_target = st.position
		elif st.index == _drag_index:
			_drag_index = -1
			_drag_target = Vector2.INF
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _drag_index:
			# 指の現在位置そのものを目標にする（relative は使わない）
			_drag_target = sd.position
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var vp2 := get_viewport().get_visible_rect().size
			if mb.pressed and mb.position.x > vp2.x - 280.0 and mb.position.y > vp2.y - 130.0:
				return # バリアボタン付近はドラッグ開始しない
			if mb.pressed:
				_drag_index = 999
				_drag_target = mb.position
			elif _drag_index == 999:
				_drag_index = -1
				_drag_target = Vector2.INF
	elif event is InputEventMouseMotion and _drag_index == 999:
		_drag_target = (event as InputEventMouseMotion).position
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_SPACE:
			activate_barrier()


# ---------------------------------------------------------------- 毎フレーム
func _process(delta: float) -> void:
	_time += delta
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.5)
	_bg.t = _time
	_bg.scroll = _scroll
	_bg.queue_redraw()
	_fairy_art.t = _time
	_fairy_art.position = _fairy_pos
	_fairy_art.position.y += sin(_time * 2.4) * 3.0
	# 無敵中は点滅
	_fairy_art.modulate.a = 0.35 if (_invuln_t > 0.0 and int(_time * 10.0) % 2 == 0) else 1.0
	_fairy_art.queue_redraw()
	_barrier_art.visible = _barrier_t > 0.0
	if _barrier_art.visible:
		_draw_barrier()
	if _finished:
		return

	# 距離とスクロール
	_dist += _speed_mps() * delta
	_scroll += _scroll_px() * delta
	for th in [500.0, 1000.0]:
		if _dist >= th and not _announced.has(th):
			_announced.append(th)
			_show_banner("スピードアップ！")
	if _dist >= GOAL:
		_dist = GOAL
		_finish(true)
		_update_hud()
		return

	# タイマー類
	_invuln_t = maxf(0.0, _invuln_t - delta)
	_barrier_t = maxf(0.0, _barrier_t - delta)
	_feather_cd = maxf(0.0, _feather_cd - delta)
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			_combo = 0
			_update_hud()

	# 移動（キーボード＋ドラッグ追従）
	var vel := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		vel.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		vel.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		vel.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		vel.y += 1.0
	if vel != Vector2.ZERO:
		_fairy_pos += vel.normalized() * 430.0 * delta
		_drag_target = Vector2.INF
	elif _drag_target != Vector2.INF:
		var to := _drag_target - _fairy_pos
		var step := 1500.0 * delta
		_fairy_pos += to if to.length() <= step else to.normalized() * step
	_fairy_pos.x = clampf(_fairy_pos.x, 64.0, 540.0)
	_fairy_pos.y = clampf(_fairy_pos.y, 64.0, 620.0)

	# 軌跡の星屑
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.09
		_spawn_spark(_fairy_pos + Vector2(-26, 6), 0.55, Color(0.8, 0.95, 1))

	# スポーン
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = lerpf(1.15, 0.58, _dist / GOAL) * randf_range(0.85, 1.2)
		_spawn_enemy()
	_pickup_t -= delta
	if _pickup_t <= 0.0:
		_pickup_t = randf_range(2.4, 3.6)
		_spawn_pickup()

	_update_enemies(delta)
	_update_pickups(delta)
	_update_sparks(delta)
	_update_hud()


func _draw_barrier() -> void:
	# バリアは専用ノードの再描画ではなく、妖精位置に追従させる（描画はバリア用クラス）
	_barrier_art.position = _fairy_pos
	(_barrier_art as BarrierArt).t = _time
	_barrier_art.queue_redraw()


## バリアの泡
class BarrierArt:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		var r := 52.0 + sin(t * 5.0) * 3.0
		draw_circle(Vector2.ZERO, r, Color(0.55, 0.9, 1.0, 0.16))
		draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(0.6, 0.95, 1.0, 0.75), 3.0)
		draw_arc(Vector2.ZERO, r * 0.8, t * 1.5, t * 1.5 + 4.2, 30, Color(1, 1, 1, 0.5), 2.0)


func _update_enemies(delta: float) -> void:
	for e in _enemies.duplicate():
		var p := e["pos"] as Vector2
		p.x -= (_scroll_px() + float(e["vx"])) * delta
		match int(e["kind"]):
			0:
				pass
			1, 3:
				p.y = float(e["base_y"]) + sin(_time * (2.2 if int(e["kind"]) == 1 else 4.2) + float(e["phase"])) * (40.0 if int(e["kind"]) == 1 else 26.0)
			2:
				e["base_y"] = move_toward(float(e["base_y"]), _fairy_pos.y, 30.0 * delta)
				p.y = float(e["base_y"]) + sin(_time * 1.4 + float(e["phase"])) * 8.0
		e["pos"] = p
		var art := e["node"] as EnemyArt
		art.position = p
		art.t = _time
		e["flash"] = maxf(0.0, float(e["flash"]) - delta * 5.0)
		art.flash = float(e["flash"])
		art.queue_redraw()
		if p.x < -70.0:
			art.queue_free()
			_enemies.erase(e)
			continue
		# 当たり判定
		var rr := float(e["r"]) + 30.0
		if _barrier_t > 0.0 and p.distance_to(_fairy_pos) < rr + 24.0:
			_bonus += 20
			_spawn_spark(p, 1.2, Color(0.6, 0.9, 1))
			art.queue_free()
			_enemies.erase(e)
			_update_hud()
		elif _invuln_t <= 0.0 and p.distance_to(_fairy_pos) < rr:
			_damage_fairy()
			art.queue_free()
			_enemies.erase(e)


func _update_pickups(delta: float) -> void:
	for p in _pickups.duplicate():
		var pos := p["pos"] as Vector2
		pos.x -= _scroll_px() * delta
		pos.y += sin(_time * 3.0 + float(p["phase"])) * 12.0 * delta
		p["pos"] = pos
		var art := p["node"] as PickupArt
		art.position = pos
		art.t = _time
		art.queue_redraw()
		if pos.x < -50.0:
			art.queue_free()
			_pickups.erase(p)
		elif pos.distance_to(_fairy_pos) < 46.0:
			_collect(p)


func _update_sparks(delta: float) -> void:
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		var n := s["node"] as SparkArt
		n.position.x -= _scroll_px() * 0.5 * delta
		n.life = clampf(float(s["t"]) / 0.35, 0.0, 1.0)
		n.queue_redraw()
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_sparks.erase(s)
