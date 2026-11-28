extends Node2D
## ミニゲーム1『背面射撃 スナイパー作戦』（2D版・単体で完結）。
## 射撃パートは2D素材前提: 背景・ガンナー・敵ドローンはすべてコード描画の2Dイラストで構成し、
## 呼吸や髪の揺れ、反動、マズルフラッシュ、敵の浮遊・被弾フラッシュなどをアニメーションさせる
## 「動くイラスト（動画風）」演出にする。
## 普段はガンナーを背後から見る背面視点。照準ボタンで一人称の照準視点に切り替わる
## （2Dワールドをズームし、ガンナーを隠してスコープ枠とクロスヘア、ライフルの描画を重ねる）。
## 敵ドローンがレーンを進んでくるので、位置を変えて避けつつ狙撃して全5ウェーブを守り切る。
## 操作: A/D・◀▶ボタン=移動 / 右クリック・Space・照準ボタン=照準切替 / クリック・射撃ボタン=射撃 / R・装填ボタン=リロード。

signal game_finished(clear: bool, score: int)

const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")
const MAG := 5
const MAX_HP := 100
const VIEW := Vector2(1280, 720)
const CENTER := Vector2(640, 360)
const LANE_OFF: Array[float] = [-300.0, 0.0, 300.0]
const WAVES: Array = [
	{"count": 4, "hp": 2, "speed": 1.7, "shoot": 3.0},
	{"count": 6, "hp": 2, "speed": 2.0, "shoot": 2.7},
	{"count": 7, "hp": 3, "speed": 2.3, "shoot": 2.4},
	{"count": 9, "hp": 3, "speed": 2.7, "shoot": 2.1},
	{"count": 11, "hp": 4, "speed": 3.1, "shoot": 1.8},
]


# ================================================================ 2Dイラスト描画クラス
## 遠景: 空・月・廃墟シルエット（パララックス最奥）
class BgFar:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		# 空のグラデーション（帯で近似）
		var bands := 14
		for i in bands:
			var f := float(i) / float(bands)
			var c := Color(0.05, 0.08, 0.18).lerp(Color(0.24, 0.2, 0.34), f)
			draw_rect(Rect2(-260, -80 + f * 400.0, 1800, 400.0 / bands + 2.0), c)
		# 星
		var rng := RandomNumberGenerator.new()
		rng.seed = 777
		for i in 60:
			var p := Vector2(rng.randf_range(-240, 1520), rng.randf_range(-60, 210))
			var a := 0.35 + 0.4 * sin(t * 1.7 + float(i) * 1.3)
			draw_circle(p, 1.6, Color(1, 1, 1, clampf(a, 0.1, 0.8)))
		# 月
		draw_circle(Vector2(1050, 92), 42, Color(0.92, 0.9, 0.78))
		draw_circle(Vector2(1032, 80), 40, Color(0.16, 0.15, 0.3))
		# 遠景の廃墟ビル群
		var sil := Color(0.09, 0.11, 0.2)
		var xs := [-220.0, -60.0, 130.0, 330.0, 520.0, 760.0, 980.0, 1180.0, 1360.0]
		var hs := [150.0, 210.0, 120.0, 240.0, 165.0, 225.0, 140.0, 195.0, 155.0]
		var ws := [150.0, 170.0, 180.0, 160.0, 210.0, 190.0, 170.0, 180.0, 170.0]
		for i in xs.size():
			draw_rect(Rect2(xs[i], 330 - hs[i], ws[i], hs[i]), sil)
			# 窓明かり
			for wy in range(int(330 - hs[i]) + 18, 315, 26):
				for wx in range(int(xs[i]) + 14, int(xs[i] + ws[i]) - 12, 30):
					if (wx * 7 + wy * 13) % 5 == 0:
						draw_rect(Rect2(wx, wy, 7, 9), Color(1.0, 0.8, 0.4, 0.5))


## 中景〜地面: 地面・レーン・瓦礫・遠くの土嚢列
class BgGround:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		# 地面
		draw_rect(Rect2(-260, 322, 1800, 480), Color(0.16, 0.15, 0.17))
		draw_rect(Rect2(-260, 322, 1800, 10), Color(0.24, 0.22, 0.22))
		# レーンのガイドライン（奥へ収束）
		for lx in [370.0, 910.0]:
			draw_line(Vector2(lx, 720), Vector2(640 + (lx - 640) * 0.34, 330), Color(0.5, 0.48, 0.4, 0.55), 3.0)
		for i in 7:
			var f := float(i) / 7.0
			var y := 348.0 + pow(f, 1.6) * 350.0
			draw_line(Vector2(120 - f * 60, y), Vector2(1160 + f * 60, y), Color(0, 0, 0, 0.13), 2.0)
		# 瓦礫や岩
		var rub := Color(0.11, 0.11, 0.13)
		draw_colored_polygon(PackedVector2Array([Vector2(90, 470), Vector2(150, 420), Vector2(215, 470)]), rub)
		draw_colored_polygon(PackedVector2Array([Vector2(1080, 520), Vector2(1160, 455), Vector2(1245, 520)]), rub)
		draw_colored_polygon(PackedVector2Array([Vector2(180, 610), Vector2(235, 565), Vector2(295, 610)]), Color(0.13, 0.12, 0.14))
		# 壊れた壁（左右）
		draw_rect(Rect2(-240, 300, 210, 190), Color(0.12, 0.12, 0.17))
		draw_rect(Rect2(1310, 285, 210, 205), Color(0.12, 0.12, 0.17))
		draw_rect(Rect2(-240, 300, 210, 16), Color(0.2, 0.18, 0.2))


## ガンナー背面イラスト（原点=足元中央）。髪揺れ・呼吸・反動・マズルフラッシュを描画する。
class GunnerArt:
	extends Node2D
	var sway := 0.0
	var breath := 0.0
	var recoil := 0.0
	var flash := 0.0

	func _rounded(r: Rect2, c: Color, rad := 10) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		draw_style_box(sb, r)

	func _draw() -> void:
		var bob := breath * 2.0
		var rec := recoil * 7.0
		# 影
		draw_set_transform(Vector2(0, 6), 0, Vector2(1, 0.28))
		draw_circle(Vector2.ZERO, 74, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		var skin := Color(0.96, 0.8, 0.66)
		var hair := Color(0.42, 0.24, 0.13)
		var hair_d := Color(0.33, 0.18, 0.1)
		var uniform := Color(0.14, 0.48, 0.54)
		var uniform_d := Color(0.09, 0.34, 0.4)
		var dark := Color(0.1, 0.13, 0.18)
		# 脚とブーツ
		_rounded(Rect2(-34, -78, 24, 66), dark, 8)
		_rounded(Rect2(10, -78, 24, 66), dark, 8)
		_rounded(Rect2(-40, -18, 34, 16), Color(0.06, 0.07, 0.09), 6)
		_rounded(Rect2(6, -18, 34, 16), Color(0.06, 0.07, 0.09), 6)
		# コート裾
		draw_colored_polygon(PackedVector2Array([
			Vector2(-46, -150 + bob), Vector2(46, -150 + bob), Vector2(56, -66), Vector2(-56, -66)]), uniform_d)
		# 胴（制服）
		_rounded(Rect2(-48, -208 + bob, 96, 66), uniform, 16)
		# ベルトとポーチ
		draw_rect(Rect2(-48, -150 + bob, 96, 10), Color(0.2, 0.16, 0.1))
		_rounded(Rect2(24, -146 + bob, 20, 22), Color(0.3, 0.24, 0.14), 4)
		# バックパック（背中）
		_rounded(Rect2(-30, -202 + bob, 60, 52), Color(0.16, 0.2, 0.24), 10)
		_rounded(Rect2(-30, -202 + bob, 60, 12), Color(0.75, 0.3, 0.25), 5)
		draw_line(Vector2(14, -202 + bob), Vector2(22, -232 + bob), Color(0.6, 0.65, 0.7), 3.0)
		draw_circle(Vector2(22, -234 + bob), 3.5, Color(1, 0.3, 0.25))
		# 腕（右腕はライフルへ、左腕は支えへ）
		draw_line(Vector2(42, -196 + bob), Vector2(74, -158 + bob + rec * 0.4), uniform, 17.0)
		draw_line(Vector2(-42, -196 + bob), Vector2(-16, -140 + bob), uniform, 17.0)
		draw_circle(Vector2(74, -156 + bob + rec * 0.4), 9, skin)
		draw_circle(Vector2(-14, -138 + bob), 9, skin)
		# ライフル（背後から右上へ構える）
		var base := Vector2(30, -150 + bob + rec)
		var tip := Vector2(118, -238 + bob + rec)
		draw_line(base, tip, Color(0.07, 0.08, 0.1), 13.0)
		draw_line(base + Vector2(-14, 8), base + Vector2(8, -2), Color(0.07, 0.08, 0.1), 16.0) # ストック
		var mid := base.lerp(tip, 0.55)
		draw_line(mid + Vector2(-4, -12), mid + Vector2(10, -18), Color(0.07, 0.08, 0.1), 7.0) # スコープ
		draw_line(base.lerp(tip, 0.3), base.lerp(tip, 0.3) + Vector2(4, 16), Color(0.07, 0.08, 0.1), 8.0) # マガジン
		if flash > 0.0:
			var s := 26.0 * flash
			var star := PackedVector2Array()
			for i in 8:
				var ang := float(i) * PI / 4.0 + 0.4
				var r := s if i % 2 == 0 else s * 0.38
				star.append(tip + Vector2(cos(ang), sin(ang)) * r)
			draw_colored_polygon(star, Color(1, 0.85, 0.35, flash))
			draw_circle(tip, 7.0 * flash, Color(1, 0.95, 0.6, flash))
		# 首と頭（後頭部）
		draw_rect(Rect2(-9, -226 + bob, 18, 14), skin)
		draw_circle(Vector2(0, -238 + bob), 27, skin)
		# 後ろ髪（頭を覆う）＋サイドの毛束
		draw_circle(Vector2(0, -242 + bob), 28, hair)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-27, -238 + bob), Vector2(-14, -196 + bob), Vector2(-4, -238 + bob)]), hair_d)
		draw_colored_polygon(PackedVector2Array([
			Vector2(27, -238 + bob), Vector2(15, -198 + bob), Vector2(5, -238 + bob)]), hair_d)
		# ポニーテール（揺れる）
		var sw := sway * 13.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5, -262 + bob), Vector2(11, -262 + bob),
			Vector2(20 + sw, -196 + bob), Vector2(6 + sw, -188 + bob), Vector2(-6 + sw * 0.6, -198 + bob)]), hair)
		draw_circle(Vector2(3, -261 + bob), 6, Color(0.3, 0.85, 0.9)) # 髪留め
		# キャップ
		draw_arc(Vector2(0, -246 + bob), 29, PI, TAU, 24, uniform_d, 13.0)
		draw_line(Vector2(-29, -246 + bob), Vector2(29, -246 + bob), uniform_d, 5.0)


## 土嚢バリケード（ガンナーの前・画面下）
class CoverArt:
	extends Node2D

	func _draw() -> void:
		var sand := Color(0.5, 0.42, 0.29)
		var sand_d := Color(0.42, 0.35, 0.23)
		for row in 2:
			var y := -34.0 + row * 30.0
			for i in 7:
				var x := -215.0 + i * 62.0 + (row % 2) * 26.0
				var sb := StyleBoxFlat.new()
				sb.bg_color = sand if (i + row) % 2 == 0 else sand_d
				sb.corner_radius_top_left = 14
				sb.corner_radius_top_right = 14
				sb.corner_radius_bottom_left = 14
				sb.corner_radius_bottom_right = 14
				draw_style_box(sb, Rect2(x, y, 58, 27))
		draw_rect(Rect2(-225, 24, 450, 8), Color(0, 0, 0, 0.25))


## 敵ロボット/ドローンの2Dスプライト（原点=足元中央）
class EnemyArt:
	extends Node2D
	var hp_frac := 1.0
	var flash := 0.0
	var t := 0.0
	var phase := 0.0

	func _rounded(r: Rect2, c: Color, rad := 8) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		draw_style_box(sb, r)

	func _draw() -> void:
		var hov := sin(t * 2.4 + phase) * 4.0
		# 影
		draw_set_transform(Vector2(0, 4), 0, Vector2(1, 0.25))
		draw_circle(Vector2.ZERO, 46, Color(0, 0, 0, 0.32))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		var hull := Color(0.32, 0.36, 0.45)
		var dark := Color(0.16, 0.18, 0.24)
		# 脚（歩行ポーズで交互）
		var st := sin(t * 6.0 + phase) * 8.0
		_rounded(Rect2(-26 + st, -44, 15, 42), dark, 6)
		_rounded(Rect2(11 - st, -44, 15, 42), dark, 6)
		# 胴体
		_rounded(Rect2(-40, -128 + hov, 80, 88), hull, 12)
		_rounded(Rect2(-40, -128 + hov, 80, 16), Color(0.42, 0.47, 0.56), 8)
		# コア（脈動発光）
		var pulse := 0.75 + 0.25 * sin(t * 5.0 + phase)
		draw_circle(Vector2(0, -88 + hov), 15, Color(1, 0.45, 0.1, 0.35 * pulse))
		draw_circle(Vector2(0, -88 + hov), 9, Color(1, 0.6, 0.15))
		draw_circle(Vector2(0, -88 + hov), 4, Color(1, 0.9, 0.5))
		# 腕＝キャノン
		_rounded(Rect2(-58, -118 + hov, 15, 58), dark, 6)
		_rounded(Rect2(43, -118 + hov, 15, 58), dark, 6)
		draw_circle(Vector2(-50, -56 + hov), 7, Color(0.08, 0.08, 0.1))
		draw_circle(Vector2(50, -56 + hov), 7, Color(0.08, 0.08, 0.1))
		# 頭と赤い目
		_rounded(Rect2(-24, -168 + hov, 48, 42), dark, 9)
		var eye_a := 0.7 + 0.3 * sin(t * 3.0 + phase)
		draw_rect(Rect2(-17, -152 + hov, 34, 7), Color(1, 0.16, 0.16, eye_a))
		# アンテナと点滅灯
		draw_line(Vector2(14, -168 + hov), Vector2(22, -192 + hov), Color(0.6, 0.65, 0.7), 3.0)
		draw_circle(Vector2(22, -195 + hov), 4, Color(1, 0.25, 0.2, 0.4 + 0.6 * absf(sin(t * 2.6 + phase))))
		# 被弾フラッシュ
		if flash > 0.0:
			_rounded(Rect2(-42, -170 + hov, 84, 132), Color(1, 1, 1, 0.55 * flash), 12)
		# HPバー
		draw_rect(Rect2(-42, -208 + hov, 84, 9), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-40, -206 + hov, 80 * clampf(hp_frac, 0.0, 1.0), 5),
			Color(0.35, 1, 0.45) if hp_frac > 0.35 else Color(1, 0.4, 0.3))


## 敵弾（発光オーブ）
class ShotArt:
	extends Node2D

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 13, Color(1, 0.2, 0.2, 0.3))
		draw_circle(Vector2.ZERO, 7, Color(1, 0.3, 0.25))
		draw_circle(Vector2.ZERO, 3, Color(1, 0.85, 0.7))


## ヒット/爆発スパーク（放射状ライン）
class SparkArt:
	extends Node2D
	var life := 1.0
	var col := Color(1, 0.7, 0.3)
	var big := 1.0

	func _draw() -> void:
		var r := 34.0 * big * (1.6 - life)
		for i in 8:
			var ang := float(i) * PI / 4.0 + 0.3
			draw_line(Vector2(cos(ang), sin(ang)) * r * 0.35,
				Vector2(cos(ang), sin(ang)) * r, Color(col.r, col.g, col.b, life), 3.5)
		draw_circle(Vector2.ZERO, 8.0 * life * big, Color(1, 0.9, 0.55, life))


## 照準時の一人称ライフル描画（HUDレイヤー内・画面右下）
class RifleViewArt:
	extends Node2D
	var recoil := 0.0

	func _draw() -> void:
		var rec := recoil * 10.0
		var gun := Color(0.08, 0.09, 0.11)
		var gun_l := Color(0.16, 0.18, 0.22)
		# 本体（右下から中央下へ伸びる）
		draw_colored_polygon(PackedVector2Array([
			Vector2(60 + rec, 150 + rec), Vector2(330 + rec, 26 + rec),
			Vector2(356 + rec, 52 + rec), Vector2(96 + rec, 196 + rec)]), gun)
		draw_colored_polygon(PackedVector2Array([
			Vector2(96 + rec, 196 + rec), Vector2(356 + rec, 52 + rec),
			Vector2(372 + rec, 92 + rec), Vector2(140 + rec, 226 + rec)]), gun_l)
		# スコープ筒
		draw_line(Vector2(150 + rec, 96 + rec), Vector2(268 + rec, 34 + rec), gun_l, 20.0)
		draw_circle(Vector2(272 + rec, 33 + rec), 13, Color(0.25, 0.7, 0.85))
		# マガジンとグリップ、手（グローブ）
		draw_colored_polygon(PackedVector2Array([
			Vector2(210 + rec, 108 + rec), Vector2(238 + rec, 96 + rec),
			Vector2(252 + rec, 150 + rec), Vector2(224 + rec, 162 + rec)]), gun)
		draw_circle(Vector2(168 + rec, 168 + rec), 20, Color(0.12, 0.3, 0.34))
		draw_circle(Vector2(168 + rec, 162 + rec), 15, Color(0.96, 0.8, 0.66))


## スコープの円形ビネット（HUDレイヤー内）
class ScopeRingArt:
	extends Node2D
	var center := Vector2(640, 360)
	var radius := 265.0

	func _draw() -> void:
		draw_arc(center, radius, 0, TAU, 72, Color(0, 0, 0, 0.9), 150.0)
		draw_arc(center, radius - 76, 0, TAU, 72, Color(0.45, 1, 0.95, 0.8), 2.5)
		# 十字目盛
		draw_line(center + Vector2(-radius + 70, 0), center + Vector2(-52, 0), Color(0.45, 1, 0.95, 0.85), 2.0)
		draw_line(center + Vector2(52, 0), center + Vector2(radius - 70, 0), Color(0.45, 1, 0.95, 0.85), 2.0)
		draw_line(center + Vector2(0, -radius + 70), center + Vector2(0, -52), Color(0.45, 1, 0.95, 0.85), 2.0)
		draw_line(center + Vector2(0, 52), center + Vector2(0, radius - 70), Color(0.45, 1, 0.95, 0.85), 2.0)


# ================================================================ 本体
var _cam: Camera2D
var _bg_far: BgFar
var _bg_ground: BgGround
var _gunner: GunnerArt
var _cover: CoverArt
var _rifle_view: RifleViewArt
var _scope_ring: ScopeRingArt
var _hud: CanvasLayer
var _hp_fg: ColorRect
var _hp_label: Label
var _wave_label: Label
var _score_label: Label
var _ammo_label: Label
var _banner: Label
var _help_label: Label
var _state_label: Label
var _crosshair: Label
var _scope_parts: Array[ColorRect] = []
var _flash: ColorRect
var _aim_btn: Button
var _btn_left := false
var _btn_right := false

var _aiming := false
var _aim := Vector2.ZERO ## -1..1 の照準オフセット
var _aim_drag_index := -1 ## 照準ドラッグ中の指番号
var _aim_last := Vector2.ZERO ## 照準の指の前回位置（移動量は位置差分で自前計算する）
var _aim_override := Vector2.INF ## テスト用: 狙うワールド座標（INF=無効）
var _zoom := 1.0
var _touch_mode := false
var _gunner_off := 0.0 ## 移動オフセット -280..280
var _hp := MAX_HP
var _score := 0
var _ammo := MAG
var _reloading := false
var _reload_t := 0.0
var _fire_cd := 0.0
var _recoil := 0.0
var _flash_t := 0.0
var _wave := -1
var _spawn_left := 0
var _spawn_t := 0.0
var _between_t := 1.2
var _finished := false
var _time := 0.0
var _enemies: Array = []
var _shots: Array = []
var _sparks: Array = []


func _ready() -> void:
	_touch_mode = DisplayServer.is_touchscreen_available()
	_build_world()
	_build_hud()
	_update_hud()


# ---------------------------------------------------------------- ワールド（2D）
func _build_world() -> void:
	_bg_far = BgFar.new()
	add_child(_bg_far)
	_bg_ground = BgGround.new()
	add_child(_bg_ground)
	_cover = CoverArt.new()
	_cover.position = Vector2(640, 668)
	add_child(_cover)
	_gunner = GunnerArt.new()
	_gunner.position = Vector2(640, 662)
	add_child(_gunner)
	_cam = Camera2D.new()
	_cam.position = CENTER
	add_child(_cam)
	_cam.make_current()


func _gunner_pos() -> Vector2:
	return Vector2(640 + _gunner_off, 662)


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


func _mk_button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.15, 0.1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# スコープの四方黒帯（照準中のみ）
	var scope_col := Color(0, 0, 0, 0.62)
	for spec in [[0, 0, 1, 0.2], [0, 0.8, 1, 1], [0, 0.2, 0.19, 0.8], [0.81, 0.2, 1, 0.8]]:
		var r := ColorRect.new()
		r.color = scope_col
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(r, spec[0], spec[1], spec[2], spec[3], 0, 0, 0, 0)
		r.visible = false
		root.add_child(r)
		_scope_parts.append(r)
	_scope_ring = ScopeRingArt.new()
	_scope_ring.visible = false
	_hud.add_child(_scope_ring)
	_rifle_view = RifleViewArt.new()
	_rifle_view.position = Vector2(830, 470)
	_rifle_view.visible = false
	_hud.add_child(_rifle_view)
	_crosshair = _mk_label(root, "＋", 46, Color(0.45, 1.0, 0.95))
	_place(_crosshair, 0.5, 0.5, 0.5, 0.5, -30, -36, 30, 36)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.visible = false

	# HPバー
	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0, 0, 0, 0.55)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hp_bg, 0, 0, 0, 0, 16, 14, 336, 52)
	root.add_child(hp_bg)
	_hp_fg = ColorRect.new()
	_hp_fg.color = Color(0.35, 0.9, 0.5)
	_hp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_hp_fg, 0, 0, 0, 0, 19, 17, 333, 49)
	root.add_child(_hp_fg)
	_hp_label = _mk_label(root, "HP 100", 22, Color.WHITE)
	_place(_hp_label, 0, 0, 0, 0, 24, 18, 330, 50)

	_wave_label = _mk_label(root, "", 28, Color(1, 0.95, 0.75))
	_place(_wave_label, 0.5, 0, 0.5, 0, -220, 12, 220, 52)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label = _mk_label(root, "SCORE 0", 24, Color.WHITE)
	_place(_score_label, 1, 0, 1, 0, -316, 16, -16, 50)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_label = _mk_label(root, "", 26, Color(0.85, 0.95, 1))
	_place(_ammo_label, 1, 1, 1, 1, -316, -152, -16, -112)
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_banner = _mk_label(root, "", 44, Color(1, 0.9, 0.5))
	_place(_banner, 0.5, 0.5, 0.5, 0.5, -400, -130, 400, -60)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_label = _mk_label(root, "", 24, Color(1, 0.75, 0.4))
	_place(_state_label, 0.5, 1, 0.5, 1, -200, -190, 200, -152)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label = _mk_label(root, "", 17, Color(0.85, 0.88, 0.95))
	_place(_help_label, 0.5, 1, 0.5, 1, -460, -138, 460, -104)
	_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label.text = "タッチ/ドラッグで照準移動・ボタンで操作" if _touch_mode else "A/D:移動　右クリック長押し or Space:照準　クリック:射撃　R:リロード　照準中はマウスで狙う"

	var bl := _mk_button(root, "◀")
	_place(bl, 0, 1, 0, 1, 24, -96, 104, -24)
	bl.button_down.connect(func() -> void: _btn_left = true)
	bl.button_up.connect(func() -> void: _btn_left = false)
	var br := _mk_button(root, "▶")
	_place(br, 0, 1, 0, 1, 116, -96, 196, -24)
	br.button_down.connect(func() -> void: _btn_right = true)
	br.button_up.connect(func() -> void: _btn_right = false)
	_aim_btn = _mk_button(root, "照準")
	_place(_aim_btn, 1, 1, 1, 1, -392, -96, -272, -24)
	_aim_btn.pressed.connect(func() -> void: set_aim(not _aiming))
	var shoot := _mk_button(root, "射撃")
	_place(shoot, 1, 1, 1, 1, -260, -96, -148, -24)
	shoot.pressed.connect(func() -> void: fire())
	var rel := _mk_button(root, "装填")
	_place(rel, 1, 1, 1, 1, -136, -96, -24, -24)
	rel.pressed.connect(start_reload)


func _update_hud() -> void:
	var frac: float = clampf(float(_hp) / float(MAX_HP), 0.0, 1.0)
	_hp_fg.set_anchor_and_offset(SIDE_RIGHT, 0, 19 + 314 * frac, true)
	_hp_fg.color = Color(0.35, 0.9, 0.5) if frac > 0.3 else Color(0.95, 0.35, 0.3)
	_hp_label.text = "HP %d" % _hp
	_score_label.text = "SCORE %d" % _score
	_ammo_label.text = "弾 %d/%d" % [_ammo, MAG]
	if _wave >= 0:
		_wave_label.text = "WAVE %d/%d　残り敵 %d" % [_wave + 1, WAVES.size(), _spawn_left + _enemies.size()]
	_state_label.text = "リロード中……" if _reloading else ""


func _show_banner(text: String) -> void:
	_banner.text = text
	var tw := create_tween()
	_banner.modulate.a = 1.0
	tw.tween_interval(1.6)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- 敵（2D）
func _enemy_pos(e: Dictionary) -> Vector2:
	var d: float = e["depth"]
	var x := 640.0 + float(e["lane"]) * lerpf(0.3, 1.0, d)
	var y := lerpf(330.0, 552.0, pow(d, 1.25))
	return Vector2(x, y)


func _spawn_enemy() -> void:
	var spec: Dictionary = WAVES[_wave]
	var art := EnemyArt.new()
	art.phase = randf() * 6.28
	add_child(art)
	move_child(art, 2) # 背景より前・カバーの後ろ側に保つ
	_enemies.append({
		"node": art, "hp": int(spec["hp"]), "max_hp": int(spec["hp"]),
		"speed": float(spec["speed"]) * randf_range(0.9, 1.1),
		"shoot_t": randf_range(1.2, 2.4), "shoot_iv": float(spec["shoot"]),
		"lane": LANE_OFF[randi() % LANE_OFF.size()], "depth": 0.0, "flash": 0.0,
	})
	_spawn_left -= 1


func _kill_enemy(e: Dictionary) -> void:
	_score += 100
	_spawn_spark(_enemy_pos(e) + Vector2(0, -90 * _enemy_scale(e)), 1.7, Color(1, 0.55, 0.2))
	(e["node"] as Node).queue_free()
	_enemies.erase(e)
	_update_hud()


func _enemy_scale(e: Dictionary) -> float:
	return lerpf(0.38, 1.12, float(e["depth"]))


func _spawn_spark(pos: Vector2, big: float, col: Color) -> void:
	var s := SparkArt.new()
	s.position = pos
	s.big = big
	s.col = col
	add_child(s)
	_sparks.append({"node": s, "t": 0.3})


func _enemy_fire(e: Dictionary) -> void:
	var from := _enemy_pos(e) + Vector2(0, -80 * _enemy_scale(e))
	var ball := ShotArt.new()
	ball.position = from
	add_child(ball)
	var target := _gunner_pos() + Vector2(0, -60)
	_shots.append({"node": ball, "from": from, "to": target, "t": 0.0,
		"dur": from.distance_to(target) / 460.0})


# ---------------------------------------------------------------- 公開API（テスト用含む）
func is_aiming() -> bool:
	return _aiming


func set_aim(on: bool) -> void:
	if _finished:
		return
	_aiming = on
	_crosshair.visible = on
	_scope_ring.visible = on
	_rifle_view.visible = on
	for r in _scope_parts:
		r.visible = on
	_aim_btn.text = "照準解除" if on else "照準"
	if not on:
		_aim = Vector2.ZERO
		_aim_override = Vector2.INF


## 照準の中心にするワールド座標（テスト用）
func debug_aim_at(pos: Vector2) -> void:
	_aim_override = pos
	_aim = Vector2.ZERO


## 現在のクロスヘアが指すワールド座標
func aim_world_point() -> Vector2:
	if _aim_override != Vector2.INF:
		return _aim_override
	var vp := get_viewport().get_visible_rect().size
	if vp == Vector2.ZERO:
		vp = VIEW
	var screen := vp * 0.5 + _aim * vp * 0.38
	return get_viewport().get_canvas_transform().affine_inverse() * screen


func start_reload() -> void:
	if _finished or _reloading or _ammo == MAG:
		return
	_reloading = true
	_reload_t = 1.4
	_update_hud()


func fire() -> void:
	if _aiming:
		_fire_at(aim_world_point(), 2)
	else:
		_fire_at(Vector2(640 + _gunner_off * 0.45, 330) + Vector2(randf_range(-70, 70), randf_range(-45, 45)), 1)


## 任意のワールド座標へ撃つ（クリック射撃からも使う）
func _fire_at(point: Vector2, dmg: int) -> void:
	if _finished or _reloading or _fire_cd > 0.0:
		return
	if _ammo <= 0:
		start_reload()
		return
	_ammo -= 1
	_fire_cd = 0.55 if _aiming else 0.3
	_recoil = 1.0
	_flash_t = 0.07
	# 最も手前（depth最大）で範囲内に入った敵を優先
	var best: Dictionary = {}
	for e in _enemies:
		var sc := _enemy_scale(e)
		var c := _enemy_pos(e) + Vector2(0, -85 * sc)
		var half := Vector2(56 * sc, 88 * sc)
		if absf(point.x - c.x) <= half.x and absf(point.y - c.y) <= half.y:
			if best.is_empty() or float(e["depth"]) > float(best["depth"]):
				best = e
	if not best.is_empty():
		best["hp"] = int(best["hp"]) - dmg
		best["flash"] = 1.0
		_spawn_spark(point, 0.8, Color(1, 0.8, 0.3))
		if int(best["hp"]) <= 0:
			_kill_enemy(best)
	_update_hud()


func _damage_player(dmg: int) -> void:
	if _finished:
		return
	_hp -= dmg
	_flash.color.a = 0.38
	_update_hud()
	if _hp <= 0:
		_hp = 0
		_finish(false)


func _finish(clear: bool) -> void:
	if _finished:
		return
	_finished = true
	if clear:
		_score += 500
	game_finished.emit(clear, _score)


## テスト用: 即時クリア
func debug_force_clear() -> void:
	_finish(true)


# ---------------------------------------------------------------- 入力
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			set_aim(mb.pressed)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_aim_override = Vector2.INF
			if _aiming:
				_fire_at(aim_world_point(), 2)
			else:
				_fire_at(get_global_mouse_position() + Vector2(randf_range(-26, 26), randf_range(-18, 18)), 1)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_mode = true
			_aim_drag_index = st.index
			_aim_last = st.position
		elif st.index == _aim_drag_index:
			_aim_drag_index = -1
	elif event is InputEventScreenDrag and _aiming:
		var sd := event as InputEventScreenDrag
		_aim_override = Vector2.INF
		if sd.index != _aim_drag_index:
			_aim_drag_index = sd.index
			_aim_last = sd.position
		# 移動量は sd.relative を使わず、指の現在位置と前回位置の差分で出す。
		# Web実機では二本指のとき relative が指同士で混ざって壊れるため（ホラー側と同対策）
		var d: Vector2 = sd.position - _aim_last
		_aim_last = sd.position
		if d.length() > 80.0:
			d = d.normalized() * 80.0
		_aim.x = clampf(_aim.x + d.x * 0.0035, -1.0, 1.0)
		_aim.y = clampf(_aim.y + d.y * 0.0035, -1.0, 1.0)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_SPACE:
				set_aim(not _aiming)
			elif k.keycode == KEY_R:
				start_reload()
			elif k.keycode == KEY_ESCAPE and _aiming:
				set_aim(false)


# ---------------------------------------------------------------- 毎フレーム
func _process(delta: float) -> void:
	_time += delta
	if _fire_cd > 0.0:
		_fire_cd -= delta
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	if _flash_t > 0.0:
		_flash_t -= delta
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.4)
	if _reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_reloading = false
			_ammo = MAG
			_update_hud()

	# 背景アニメーション（パララックス＋ゆらぎ）
	_bg_far.t = _time
	_bg_far.position.x = (_cam.position.x - CENTER.x) * 0.4 + sin(_time * 0.12) * 5.0
	_bg_far.queue_redraw()
	_bg_ground.t = _time
	_bg_ground.position.x = (_cam.position.x - CENTER.x) * 0.18
	_bg_ground.queue_redraw()

	# ガンナーのアニメーション（呼吸・髪揺れ・反動）
	_gunner.visible = not _aiming
	_gunner.position = _gunner_pos()
	_gunner.position.y += sin(_time * 2.2) * 2.0
	_gunner.sway = sin(_time * 1.6)
	_gunner.breath = sin(_time * 2.2)
	_gunner.recoil = _recoil
	_gunner.flash = clampf(_flash_t / 0.07, 0.0, 1.0) if _flash_t > 0.0 else 0.0
	_gunner.queue_redraw()
	_cover.position.x = 640 + _gunner_off
	_rifle_view.recoil = _recoil if _aiming else 0.0
	if _aiming:
		_rifle_view.queue_redraw()

	if _finished:
		return

	# 移動
	var dir := 0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or _btn_left:
		dir -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or _btn_right:
		dir += 1
	_gunner_off = clampf(_gunner_off + dir * 380.0 * delta, -300.0, 300.0)

	# 照準（PCはマウス位置に追従）
	if _aiming and not _touch_mode and _aim_override == Vector2.INF:
		var vp := get_viewport().get_visible_rect().size
		var mp := get_viewport().get_mouse_position()
		if vp.x > 0.0 and vp.y > 0.0:
			_aim.x = clampf(((mp.x / vp.x) * 2.0 - 1.0) * 1.25, -1.0, 1.0)
			_aim.y = clampf(((mp.y / vp.y) * 2.0 - 1.0) * 1.25, -1.0, 1.0)

	# カメラ（2Dズームで一人称照準を表現）
	var want_pos := CENTER
	var want_zoom := 1.0
	if _aiming:
		if _aim_override != Vector2.INF:
			want_pos = Vector2(clampf(_aim_override.x, 420, 860), clampf(_aim_override.y, 240, 430))
		else:
			want_pos = CENTER + Vector2(_aim.x * 230.0, _aim.y * 105.0 - 25.0)
		want_zoom = 1.9
	_zoom = lerpf(_zoom, want_zoom, 1.0 - exp(-8.0 * delta))
	_cam.position = _cam.position.lerp(want_pos, 1.0 - exp(-10.0 * delta))
	_cam.zoom = Vector2(_zoom, _zoom)
	# クロスヘアとスコープリングの追従
	var vp2 := get_viewport().get_visible_rect().size
	if vp2 == Vector2.ZERO:
		vp2 = VIEW
	var ch := vp2 * 0.5 + _aim * vp2 * 0.38
	if _aim_override != Vector2.INF:
		ch = vp2 * 0.5
	_crosshair.position = Vector2(-30, -36) + ch - vp2 * 0.5
	_scope_ring.center = ch
	_scope_ring.queue_redraw()

	_update_waves(delta)
	_update_enemies(delta)
	_update_shots(delta)
	_update_sparks(delta)


func _update_waves(delta: float) -> void:
	if _wave < 0:
		_between_t -= delta
		if _between_t <= 0.0:
			_start_wave(0)
		return
	if _spawn_left > 0:
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn_t = 1.5
			_spawn_enemy()
			_update_hud()
	elif _enemies.is_empty():
		if _wave >= WAVES.size() - 1:
			_finish(true)
			return
		_score += 250
		_show_banner("WAVE %d クリア！ ボーナス+250" % (_wave + 1))
		_start_wave(_wave + 1)
		_update_hud()


func _start_wave(idx: int) -> void:
	_wave = idx
	_spawn_left = int(WAVES[idx]["count"])
	_spawn_t = 0.4
	_show_banner("WAVE %d スタート！" % (idx + 1))
	_update_hud()


func _update_enemies(delta: float) -> void:
	for e in _enemies:
		var art := e["node"] as EnemyArt
		if float(e["depth"]) < 0.78:
			e["depth"] = minf(0.78, float(e["depth"]) + float(e["speed"]) * 0.028 * delta)
		else:
			e["shoot_t"] = float(e["shoot_t"]) - delta
			if float(e["shoot_t"]) <= 0.0:
				e["shoot_t"] = float(e["shoot_iv"]) * randf_range(0.85, 1.2)
				_enemy_fire(e)
		var sc := _enemy_scale(e)
		art.position = _enemy_pos(e)
		art.scale = Vector2(sc, sc)
		art.t = _time
		e["flash"] = maxf(0.0, float(e["flash"]) - delta * 5.0)
		art.flash = float(e["flash"])
		art.hp_frac = float(e["hp"]) / float(e["max_hp"])
		art.queue_redraw()


func _update_shots(delta: float) -> void:
	for s in _shots.duplicate():
		s["t"] = float(s["t"]) + delta / maxf(float(s["dur"]), 0.01)
		var n := s["node"] as Node2D
		n.position = (s["from"] as Vector2).lerp(s["to"] as Vector2, clampf(float(s["t"]), 0.0, 1.0))
		n.position.y -= sin(clampf(float(s["t"]), 0.0, 1.0) * PI) * 26.0 # 放物線っぽく
		if float(s["t"]) >= 1.0:
			if absf(n.position.x - _gunner_pos().x) < 95.0:
				_damage_player(9)
			else:
				_spawn_spark(n.position, 0.6, Color(1, 0.5, 0.2))
			n.queue_free()
			_shots.erase(s)


func _update_sparks(delta: float) -> void:
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		var n := s["node"] as SparkArt
		n.life = clampf(float(s["t"]) / 0.3, 0.0, 1.0)
		n.queue_redraw()
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_sparks.erase(s)
