extends Node2D
## ミニゲーム3『吸血鬼少女の夜宴』（2D・単体で完結）。
## ゴシックな中庭（1画面アリーナ）で吸血鬼少女を操り、四方から来る敵を爪の斬撃で薙ぎ払う。
## 倒した敵が落とす「血の雫」を集めると HP 回復＋必殺ゲージが溜まり、満タンで必殺
## 「紅月バースト」（画面全体に大ダメージ＋蝙蝠の群れ）を放てる。全5ウェーブ制覇でクリア。
## 操作: PC=WASD/矢印で移動、J/クリックで攻撃、Shift/Kでダッシュ、Lで必殺。
## タッチ=左側バーチャルスティック（指の位置差分方式）＋攻撃/ダッシュ/必殺ボタン。

signal game_finished(clear: bool, score: int)

const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")
const VIEW := Vector2(1280, 720)
const MAX_HP := 100
const ARENA := Rect2(56, 128, 1168, 540)
const WAVES: Array = [
	{"count": 5, "iv": 1.6}, {"count": 7, "iv": 1.4}, {"count": 9, "iv": 1.2},
	{"count": 11, "iv": 1.05}, {"count": 13, "iv": 0.9},
]
const KIND_STATS: Array = [
	{"hp": 2, "speed": 96.0, "dmg": 8, "r": 30.0},
	{"hp": 1, "speed": 128.0, "dmg": 6, "r": 27.0},
	{"hp": 5, "speed": 56.0, "dmg": 14, "r": 44.0},
]


# ================================================================ 2Dイラスト描画クラス
## 背景: 紅い月・洋館シルエット・中庭の床
class BgArt:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		var bands := 14
		for i in bands:
			var f := float(i) / float(bands)
			var c := Color(0.05, 0.04, 0.11).lerp(Color(0.16, 0.08, 0.16), f)
			draw_rect(Rect2(0, f * 720.0, 1280, 720.0 / bands + 2.0), c)
		# 紅い月
		var pulse := 0.9 + 0.1 * sin(t * 1.3)
		draw_circle(Vector2(1058, 128), 92 * pulse, Color(0.75, 0.16, 0.14, 0.25))
		draw_circle(Vector2(1058, 128), 68, Color(0.82, 0.22, 0.18))
		draw_circle(Vector2(1036, 108), 60, Color(0.7, 0.15, 0.13))
		# 星
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		for i in 44:
			var p := Vector2(rng.randf_range(10, 900), rng.randf_range(8, 190))
			draw_circle(p, 1.5, Color(1, 1, 1, 0.3 + 0.3 * sin(t * 2.0 + float(i))))
		# 洋館シルエット（左奥）
		var sil := Color(0.07, 0.05, 0.12)
		draw_rect(Rect2(30, 130, 300, 150), sil)
		draw_colored_polygon(PackedVector2Array([Vector2(16, 132), Vector2(180, 52), Vector2(344, 132)]), sil)
		draw_rect(Rect2(140, 74, 34, 60), sil)
		draw_colored_polygon(PackedVector2Array([Vector2(134, 76), Vector2(157, 44), Vector2(180, 76)]), sil)
		for wy in [168, 208, 244]:
			for wx in [70, 130, 200, 262]:
				if (wx + wy) % 3 != 0:
					draw_rect(Rect2(wx, wy, 15, 22), Color(1, 0.72, 0.3, 0.75))
		# 柵と柱
		for x in range(370, 1280, 46):
			draw_rect(Rect2(x, 236, 7, 46), Color(0.1, 0.08, 0.15))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2, 236), Vector2(x + 3, 222), Vector2(x + 9, 236)]), Color(0.1, 0.08, 0.15))
		draw_rect(Rect2(360, 252, 920, 6), Color(0.1, 0.08, 0.15))
		# 中庭の床
		draw_rect(Rect2(0, 282, 1280, 438), Color(0.13, 0.1, 0.13))
		draw_rect(Rect2(0, 282, 1280, 8), Color(0.22, 0.17, 0.2))
		for i in 9:
			var y := 330.0 + float(i * i) * 5.2 + float(i) * 22.0
			if y < 716.0:
				draw_line(Vector2(0, y), Vector2(1280, y), Color(0, 0, 0, 0.22), 2.0)
		for i in 11:
			var x0 := 80.0 + float(i) * 112.0
			draw_line(Vector2(640 + (x0 - 640) * 0.55, 290), Vector2(x0, 720), Color(0, 0, 0, 0.18), 2.0)
		# アリーナ枠（戦闘エリア）
		draw_rect(ARENA, Color(0.9, 0.3, 0.3, 0.16), false, 2.0)
		# 蝋燭の明かり（左右）
		for cx in [70.0, 1210.0]:
			draw_circle(Vector2(cx, 330), 26, Color(1, 0.7, 0.3, 0.14))
			draw_circle(Vector2(cx, 322 + sin(t * 7.0 + cx) * 2.0), 6, Color(1, 0.8, 0.35))
			draw_rect(Rect2(cx - 3, 330, 6, 22), Color(0.85, 0.82, 0.75))


## 吸血鬼少女イラスト（原点=足元中央）。scale.x で左右反転する前提の描画。
class VampireArt:
	extends Node2D
	var t := 0.0
	var walk := 0.0 # 0..1 歩行位相
	var atk := 0.0 # 攻撃モーション 0..1

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
		draw_colored_polygon(pts, col)

	func _rounded(r: Rect2, c: Color, rad := 8) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		draw_style_box(sb, r)

	func _draw() -> void:
		var bob := sin(walk * TAU * 2.0) * 2.5 if walk > 0.0 else sin(t * 2.0) * 1.2
		var sway := sin(t * 1.8)
		var skin := Color(0.97, 0.88, 0.82)
		var hair := Color(0.75, 0.78, 0.88)
		var hair_d := Color(0.58, 0.6, 0.74)
		var dress := Color(0.13, 0.1, 0.18)
		var dress_r := Color(0.55, 0.1, 0.16)
		# 影
		draw_set_transform(Vector2(0, 3), 0, Vector2(1, 0.26))
		draw_circle(Vector2.ZERO, 34, Color(0, 0, 0, 0.4))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# ツインテール（後ろ・揺れる）
		_ellipse(Vector2(-24, -62 + bob), 10, 34, hair_d, 0.18 + sway * 0.05)
		_ellipse(Vector2(24, -62 + bob), 10, 34, hair_d, -0.18 - sway * 0.05)
		# 脚と靴
		var st := sin(walk * TAU * 2.0) * 6.0 if walk > 0.0 else 0.0
		draw_line(Vector2(-8, -26), Vector2(-9 + st, -4), skin, 7.0)
		draw_line(Vector2(8, -26), Vector2(9 - st, -4), skin, 7.0)
		_rounded(Rect2(-16 + st, -8, 15, 7), Color(0.3, 0.05, 0.1), 3)
		_rounded(Rect2(2 - st, -8, 15, 7), Color(0.3, 0.05, 0.1), 3)
		# ドレス（裾フリル）
		draw_colored_polygon(PackedVector2Array([
			Vector2(-15, -78 + bob), Vector2(15, -78 + bob),
			Vector2(27, -22), Vector2(17, -28), Vector2(8, -21), Vector2(0, -28),
			Vector2(-8, -21), Vector2(-17, -28), Vector2(-27, -22)]), dress)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-15, -78 + bob), Vector2(15, -78 + bob), Vector2(11, -58 + bob), Vector2(-11, -58 + bob)]), dress_r)
		draw_circle(Vector2(0, -66 + bob), 4.5, Color(0.85, 0.15, 0.2)) # 胸のリボン石
		# 腕（攻撃時は前方へ大きく振る）
		var arm_end := Vector2(30, -52 + bob)
		if atk > 0.0:
			arm_end = Vector2(26 + sin(atk * PI) * 26.0, -66 + bob + atk * 22.0)
		draw_line(Vector2(-13, -72 + bob), Vector2(-22, -48 + bob + sway), dress, 9.0)
		draw_line(Vector2(13, -72 + bob), arm_end, dress, 9.0)
		draw_circle(arm_end, 5.5, skin)
		# 爪（攻撃時）
		if atk > 0.0:
			for i in 3:
				var cp := arm_end + Vector2(4 + i * 4, -4 + i * 4)
				draw_line(cp, cp + Vector2(9, -3 + i * 2), Color(0.95, 0.95, 1), 2.2)
		# 頭
		draw_circle(Vector2(0, -94 + bob), 16.5, skin)
		# 前髪と頭頂の髪
		draw_arc(Vector2(0, -96 + bob), 16.5, PI * 0.98, PI * 2.02, 18, hair, 11.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-16, -98 + bob), Vector2(-6, -86 + bob), Vector2(0, -97 + bob),
			Vector2(6, -86 + bob), Vector2(16, -98 + bob), Vector2(16, -106 + bob), Vector2(-16, -106 + bob)]), hair)
		_ellipse(Vector2(-16, -78 + bob), 5.5, 13, hair, 0.15) # サイド毛束
		_ellipse(Vector2(16, -78 + bob), 5.5, 13, hair, -0.15)
		# 蝙蝠の髪飾り
		var bx := -13.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, -107 + bob), Vector2(bx - 10, -115 + bob), Vector2(bx - 4, -104 + bob)]), Color(0.2, 0.1, 0.25))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, -107 + bob), Vector2(bx + 10, -115 + bob), Vector2(bx + 4, -104 + bob)]), Color(0.2, 0.1, 0.25))
		draw_circle(Vector2(bx, -108 + bob), 2.6, Color(0.85, 0.15, 0.2))
		# 赤い目と牙
		draw_circle(Vector2(-6, -92 + bob), 2.6, Color(0.9, 0.12, 0.16))
		draw_circle(Vector2(6, -92 + bob), 2.6, Color(0.9, 0.12, 0.16))
		draw_arc(Vector2(0, -84 + bob), 5.5, PI * 0.15, PI * 0.85, 10, Color(0.5, 0.15, 0.15), 1.8)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, -83 + bob), Vector2(-2, -83 + bob), Vector2(-3, -79 + bob)]), Color.WHITE)
		draw_colored_polygon(PackedVector2Array([Vector2(2, -83 + bob), Vector2(4, -83 + bob), Vector2(3, -79 + bob)]), Color.WHITE)
		draw_circle(Vector2(-11, -86 + bob), 3.4, Color(1, 0.6, 0.6, 0.55))
		draw_circle(Vector2(11, -86 + bob), 3.4, Color(1, 0.6, 0.6, 0.55))


## 敵イラスト kind: 0松明の村人/狩人 1幽霊 2聖騎士（重装）
class EnemyArt:
	extends Node2D
	var kind := 0
	var t := 0.0
	var phase := 0.0
	var flash := 0.0
	var hp_frac := 1.0

	func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
		var pts := PackedVector2Array()
		for i in 18:
			var a := TAU * float(i) / 18.0
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
		draw_colored_polygon(pts, col)

	func _rounded(r: Rect2, c: Color, rad := 7) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		draw_style_box(sb, r)

	func _draw() -> void:
		var st := sin(t * 7.0 + phase)
		draw_set_transform(Vector2(0, 3), 0, Vector2(1, 0.26))
		draw_circle(Vector2.ZERO, 30 if kind < 2 else 44, Color(0, 0, 0, 0.38))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		match kind:
			0: # 狩人（松明と熊手）
				var coat := Color(0.4, 0.3, 0.18)
				draw_line(Vector2(-7, -30), Vector2(-8 + st * 5.0, -3), Color(0.2, 0.16, 0.12), 8.0)
				draw_line(Vector2(7, -30), Vector2(8 - st * 5.0, -3), Color(0.2, 0.16, 0.12), 8.0)
				_rounded(Rect2(-15, -66, 30, 40), coat, 8)
				draw_line(Vector2(-12, -58), Vector2(-24, -36), coat, 8.0)
				draw_line(Vector2(12, -58), Vector2(24, -44), coat, 8.0)
				# 松明
				draw_line(Vector2(24, -44), Vector2(30, -70), Color(0.4, 0.26, 0.12), 5.0)
				var fl := 0.85 + 0.3 * sin(t * 11.0 + phase)
				draw_circle(Vector2(31, -76), 11 * fl, Color(1, 0.55, 0.15, 0.4))
				_ellipse(Vector2(31, -78), 6, 10 * fl, Color(1, 0.62, 0.18))
				draw_circle(Vector2(31, -76), 3.2, Color(1, 0.9, 0.5))
				# 熊手
				draw_line(Vector2(-24, -36), Vector2(-30, -12), Color(0.5, 0.38, 0.2), 3.5)
				for i in 3:
					draw_line(Vector2(-34 + i * 4, -12), Vector2(-34 + i * 4, -20), Color(0.7, 0.72, 0.75), 2.0)
				draw_circle(Vector2(0, -76), 12.5, Color(0.93, 0.76, 0.6))
				_rounded(Rect2(-13, -88, 26, 8), Color(0.3, 0.2, 0.1), 3) # 帽子つば
				_rounded(Rect2(-8, -98, 16, 12), Color(0.3, 0.2, 0.1), 3)
				draw_circle(Vector2(-4.5, -75), 1.9, Color(0.12, 0.1, 0.1))
				draw_circle(Vector2(4.5, -75), 1.9, Color(0.12, 0.1, 0.1))
			1: # 幽霊（浮遊・半透明）
				var hov := sin(t * 2.6 + phase) * 5.0
				var gcol := Color(0.88, 0.92, 1.0, 0.85)
				_ellipse(Vector2(0, -52 + hov), 21, 26, gcol)
				var pts := PackedVector2Array()
				pts.append(Vector2(-21, -48 + hov))
				pts.append(Vector2(21, -48 + hov))
				for i in 5:
					var x := 21.0 - float(i) * 10.5
					pts.append(Vector2(x - 5.0, -16 + hov + sin(t * 6.0 + phase + float(i)) * 4.0))
					pts.append(Vector2(x - 10.0, -24 + hov))
				draw_colored_polygon(pts, gcol)
				draw_circle(Vector2(-7, -56 + hov), 3.4, Color(0.1, 0.12, 0.25))
				draw_circle(Vector2(7, -56 + hov), 3.4, Color(0.1, 0.12, 0.25))
				_ellipse(Vector2(0, -44 + hov), 4.5, 6.5, Color(0.1, 0.12, 0.25))
			2: # 聖騎士（重装・大剣）
				var armor := Color(0.62, 0.65, 0.72)
				var armor_d := Color(0.42, 0.45, 0.52)
				draw_line(Vector2(-11, -38), Vector2(-12 + st * 4.0, -4), armor_d, 12.0)
				draw_line(Vector2(11, -38), Vector2(12 - st * 4.0, -4), armor_d, 12.0)
				_rounded(Rect2(-25, -92, 50, 58), armor, 10)
				_rounded(Rect2(-25, -92, 50, 14), armor_d, 7)
				draw_colored_polygon(PackedVector2Array([Vector2(-4, -84), Vector2(4, -84), Vector2(4, -48), Vector2(-4, -48)]), Color(0.8, 0.15, 0.18)) # 十字
				draw_colored_polygon(PackedVector2Array([Vector2(-11, -62), Vector2(11, -62), Vector2(11, -56), Vector2(-11, -56)]), Color(0.8, 0.15, 0.18))
				# 大剣（右手）
				draw_line(Vector2(24, -70), Vector2(38, -34), armor, 10.0)
				draw_line(Vector2(36, -36), Vector2(52, -86), Color(0.85, 0.88, 0.92), 7.0)
				draw_line(Vector2(28, -48), Vector2(46, -40), Color(0.85, 0.7, 0.3), 5.0)
				# 兜
				_rounded(Rect2(-17, -122, 34, 32), armor, 9)
				draw_rect(Rect2(-13, -108, 26, 5), Color(0.1, 0.1, 0.14))
				draw_colored_polygon(PackedVector2Array([Vector2(-3, -122), Vector2(0, -140), Vector2(4, -122)]), Color(0.8, 0.15, 0.18))
		if flash > 0.0:
			draw_circle(Vector2(0, -50), 52 if kind == 2 else 40, Color(1, 1, 1, 0.5 * flash))
		# HPバー
		if kind == 2 or hp_frac < 1.0:
			var w := 76.0 if kind == 2 else 52.0
			var y := -148.0 if kind == 2 else -104.0
			if kind == 1:
				y = -92.0
			draw_rect(Rect2(-w / 2, y, w, 8), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-w / 2 + 1, y + 1.5, (w - 2) * clampf(hp_frac, 0.0, 1.0), 5),
				Color(0.4, 1, 0.5) if hp_frac > 0.35 else Color(1, 0.4, 0.3))


## 斬撃エフェクト
class SlashArt:
	extends Node2D
	var life := 1.0

	func _draw() -> void:
		var col := Color(0.95, 0.85, 1.0, life)
		draw_arc(Vector2(16, -58), 74, -1.25, 0.75, 26, col, 13.0 * life + 2.0)
		draw_arc(Vector2(16, -58), 52, -1.05, 0.6, 22, Color(1, 0.35, 0.4, life * 0.8), 7.0)
		draw_arc(Vector2(16, -58), 92, -1.35, 0.5, 26, Color(1, 1, 1, life * 0.5), 4.0)


## 血の雫
class BloodArt:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		var p := 0.85 + 0.15 * sin(t * 5.0)
		draw_circle(Vector2.ZERO, 13 * p, Color(0.85, 0.15, 0.2, 0.3))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -11), Vector2(7, 2), Vector2(5, 8), Vector2(0, 11),
			Vector2(-5, 8), Vector2(-7, 2)]), Color(0.8, 0.1, 0.16))
		draw_circle(Vector2(-2.5, 1), 2.4, Color(1, 0.55, 0.55))


## 蝙蝠（必殺演出・残像）
class BatArt:
	extends Node2D
	var t := 0.0

	func _draw() -> void:
		var fl := sin(t * 16.0) * 5.0
		var c := Color(0.16, 0.1, 0.22, 0.9)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-2, -1), Vector2(-18, -8 - fl), Vector2(-6, 6)]), c)
		draw_colored_polygon(PackedVector2Array([
			Vector2(2, -1), Vector2(18, -8 - fl), Vector2(6, 6)]), c)
		draw_circle(Vector2.ZERO, 4.5, c)
		draw_circle(Vector2(-1.5, -1), 1.0, Color(1, 0.3, 0.3))
		draw_circle(Vector2(1.5, -1), 1.0, Color(1, 0.3, 0.3))


## スパーク
class SparkArt:
	extends Node2D
	var life := 1.0
	var col := Color(1, 0.5, 0.4)
	var big := 1.0

	func _draw() -> void:
		var r := 26.0 * big * (1.7 - life)
		for i in 6:
			var ang := float(i) * PI / 3.0 + 0.3
			draw_line(Vector2(cos(ang), sin(ang)) * r * 0.3,
				Vector2(cos(ang), sin(ang)) * r, Color(col.r, col.g, col.b, life), 3.0)
		draw_circle(Vector2.ZERO, 5.5 * life * big, Color(1, 0.9, 0.7, life))


## バーチャルスティック表示（HUD内）
class JoyArt:
	extends Node2D
	var active := false
	var base := Vector2.ZERO
	var knob := Vector2.ZERO

	func _draw() -> void:
		if not active:
			# 待機表示（うっすら）
			draw_circle(Vector2(120, 590), 52, Color(1, 1, 1, 0.07))
			draw_arc(Vector2(120, 590), 52, 0, TAU, 32, Color(1, 1, 1, 0.25), 2.0)
			draw_circle(Vector2(120, 590), 22, Color(1, 1, 1, 0.12))
			return
		draw_circle(base, 56, Color(1, 1, 1, 0.1))
		draw_arc(base, 56, 0, TAU, 36, Color(1, 1, 1, 0.4), 2.5)
		draw_circle(knob, 24, Color(1, 1, 1, 0.35))


# ================================================================ 本体
var _bg: BgArt
var _player_art: VampireArt
var _hud: CanvasLayer
var _joy_art: JoyArt
var _hp_fg: ColorRect
var _hp_label: Label
var _gauge_fg: ColorRect
var _gauge_label: Label
var _wave_label: Label
var _score_label: Label
var _combo_label: Label
var _banner: Label
var _state_label: Label
var _help_label: Label
var _flash: ColorRect
var _special_btn: Button

var _player_pos := Vector2(640, 420)
var _facing := 1
var _hp := MAX_HP
var _score := 0
var _gauge := 0.0
var _combo := 0
var _combo_t := 0.0
var _atk_cd := 0.0
var _atk_anim := 0.0
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2.RIGHT
var _invuln_t := 0.0
var _walk_phase := 0.0
var _wave := -1
var _spawn_left := 0
var _spawn_t := 0.0
var _between_t := 1.0
var _finished := false
var _time := 0.0
var _touch_mode := false
var _joy_index := -1
var _joy_origin := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _btn_attack := false
var _enemies: Array = []
var _shards: Array = []
var _sparks: Array = []
var _bats: Array = []
var _slashes: Array = []


func _ready() -> void:
	_touch_mode = DisplayServer.is_touchscreen_available()
	_bg = BgArt.new()
	add_child(_bg)
	_player_art = VampireArt.new()
	_player_art.position = _player_pos
	add_child(_player_art)
	_build_hud()
	_update_hud()
	_show_banner("吸血鬼少女の夜宴 スタート！")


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


func _mk_button(parent: Node, text: String, size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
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
	_flash.color = Color(1, 0.12, 0.15, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	_joy_art = JoyArt.new()
	_hud.add_child(_joy_art)

	# HPバー
	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0, 0, 0, 0.55)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(hp_bg, 0, 0, 0, 0, 16, 14, 336, 50)
	root.add_child(hp_bg)
	_hp_fg = ColorRect.new()
	_hp_fg.color = Color(0.85, 0.25, 0.35)
	_hp_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_hp_fg, 0, 0, 0, 0, 19, 17, 333, 47)
	root.add_child(_hp_fg)
	_hp_label = _mk_label(root, "HP 100", 22, Color.WHITE)
	_place(_hp_label, 0, 0, 0, 0, 24, 17, 330, 48)
	# 必殺ゲージ
	var g_bg := ColorRect.new()
	g_bg.color = Color(0, 0, 0, 0.55)
	g_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(g_bg, 0, 0, 0, 0, 16, 56, 336, 84)
	root.add_child(g_bg)
	_gauge_fg = ColorRect.new()
	_gauge_fg.color = Color(0.75, 0.3, 0.95)
	_gauge_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_gauge_fg, 0, 0, 0, 0, 19, 59, 19, 81)
	root.add_child(_gauge_fg)
	_gauge_label = _mk_label(root, "必殺ゲージ", 18, Color(0.95, 0.9, 1))
	_place(_gauge_label, 0, 0, 0, 0, 24, 59, 330, 83)

	_wave_label = _mk_label(root, "", 28, Color(1, 0.9, 0.8))
	_place(_wave_label, 0.5, 0, 0.5, 0, -220, 12, 220, 52)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label = _mk_label(root, "SCORE 0", 24, Color.WHITE)
	_place(_score_label, 1, 0, 1, 0, -316, 14, -16, 48)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label = _mk_label(root, "", 26, Color(1, 0.6, 0.4))
	_place(_combo_label, 0.5, 0, 0.5, 0, -200, 54, 200, 92)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_banner = _mk_label(root, "", 44, Color(1, 0.85, 0.5))
	_place(_banner, 0.5, 0.5, 0.5, 0.5, -420, -140, 420, -70)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_label = _mk_label(root, "", 22, Color(1, 0.7, 0.75))
	_place(_state_label, 0.5, 1, 0.5, 1, -300, -150, 300, -116)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label = _mk_label(root, "", 17, Color(0.88, 0.85, 0.92))
	_place(_help_label, 0.5, 1, 0.5, 1, -480, -34, 480, -6)
	_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label.text = "左スティック:移動　ボタン:攻撃/ダッシュ/必殺" if _touch_mode else "WASD/矢印:移動　J/クリック:攻撃　Shift/K:ダッシュ　L:必殺（ゲージ満タン時）"

	var atk := _mk_button(root, "攻撃", 26)
	_place(atk, 1, 1, 1, 1, -156, -116, -28, -28)
	atk.button_down.connect(func() -> void: _btn_attack = true)
	atk.button_up.connect(func() -> void: _btn_attack = false)
	var dash := _mk_button(root, "ダッシュ")
	_place(dash, 1, 1, 1, 1, -292, -104, -172, -40)
	dash.pressed.connect(try_dash)
	_special_btn = _mk_button(root, "必殺")
	_place(_special_btn, 1, 1, 1, 1, -292, -192, -172, -124)
	_special_btn.pressed.connect(use_special)


func _update_hud() -> void:
	var frac := clampf(float(_hp) / float(MAX_HP), 0.0, 1.0)
	_hp_fg.set_anchor_and_offset(SIDE_RIGHT, 0, 19 + 314 * frac, true)
	_hp_fg.color = Color(0.85, 0.25, 0.35) if frac > 0.3 else Color(1, 0.15, 0.2)
	_hp_label.text = "HP %d" % _hp
	var gf := clampf(_gauge / 100.0, 0.0, 1.0)
	_gauge_fg.set_anchor_and_offset(SIDE_RIGHT, 0, 19 + 314 * gf, true)
	_gauge_fg.color = Color(1, 0.3, 0.45) if gf >= 1.0 else Color(0.75, 0.3, 0.95)
	_gauge_label.text = "必殺ゲージ MAX！" if gf >= 1.0 else "必殺ゲージ %d%%" % int(gf * 100.0)
	_score_label.text = "SCORE %d" % _score
	if _wave >= 0:
		_wave_label.text = "WAVE %d/%d　残り敵 %d" % [_wave + 1, WAVES.size(), _spawn_left + _enemies.size()]
	_combo_label.text = "%d COMBO!" % _combo if _combo >= 3 else ""
	_state_label.text = "必殺「紅月バースト」使用可能！" if gf >= 1.0 else ""
	_special_btn.modulate.a = 1.0 if gf >= 1.0 else 0.55


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- 敵
func _pick_kind() -> int:
	match _wave:
		0:
			return 0
		1:
			return 0 if randf() < 0.6 else 1
		2:
			return 0 if randf() < 0.45 else 1
		3:
			var r := randf()
			return 2 if r < 0.18 else (0 if r < 0.6 else 1)
		_:
			var r := randf()
			return 2 if r < 0.3 else (0 if r < 0.65 else 1)


func _spawn_pos() -> Vector2:
	var side := randi() % 4
	match side:
		0:
			return Vector2(ARENA.position.x + 10, randf_range(ARENA.position.y + 30, ARENA.end.y - 10))
		1:
			return Vector2(ARENA.end.x - 10, randf_range(ARENA.position.y + 30, ARENA.end.y - 10))
		2:
			return Vector2(randf_range(ARENA.position.x + 30, ARENA.end.x - 30), ARENA.position.y + 26)
		_:
			return Vector2(randf_range(ARENA.position.x + 30, ARENA.end.x - 30), ARENA.end.y - 6)


func _spawn_enemy(kind: int = -1, pos: Vector2 = Vector2.INF) -> void:
	if kind < 0:
		kind = _pick_kind()
	var art := EnemyArt.new()
	art.kind = kind
	art.phase = randf() * 6.28
	if kind == 2:
		art.scale = Vector2(1.3, 1.3)
	add_child(art)
	move_child(art, 1)
	var p := pos if pos != Vector2.INF else _spawn_pos()
	var st: Dictionary = KIND_STATS[kind]
	_enemies.append({"node": art, "kind": kind, "pos": p,
		"hp": int(st["hp"]), "max_hp": int(st["hp"]),
		"speed": float(st["speed"]) * randf_range(0.9, 1.1),
		"dmg": int(st["dmg"]), "r": float(st["r"]),
		"atk_cd": randf_range(0.3, 0.8), "flash": 0.0, "phase": art.phase,
		"kb": Vector2.ZERO})
	art.position = p
	_spawn_spark(p, 0.9, Color(0.6, 0.3, 0.8))
	if pos == Vector2.INF:
		_spawn_left -= 1


func _kill_enemy(e: Dictionary) -> void:
	_score += 100
	_spawn_spark(e["pos"] + Vector2(0, -50), 1.5, Color(0.9, 0.25, 0.3))
	# 血の雫ドロップ
	var drops := 2 if int(e["kind"]) == 2 else (1 if randf() < 0.75 else 0)
	for i in drops:
		_spawn_shard((e["pos"] as Vector2) + Vector2(randf_range(-16, 16), randf_range(-8, 8)))
	(e["node"] as Node).queue_free()
	_enemies.erase(e)
	_update_hud()


func _spawn_shard(pos: Vector2) -> void:
	var art := BloodArt.new()
	add_child(art)
	move_child(art, 1)
	_shards.append({"node": art, "pos": pos, "phase": randf() * 6.28})
	art.position = pos


func _spawn_spark(pos: Vector2, big: float, col: Color) -> void:
	var s := SparkArt.new()
	s.position = pos
	s.big = big
	s.col = col
	add_child(s)
	_sparks.append({"node": s, "t": 0.3})


# ---------------------------------------------------------------- 戦闘API
func try_attack() -> void:
	if _finished or _atk_cd > 0.0:
		return
	_atk_cd = 0.38
	_atk_anim = 1.0
	var slash := SlashArt.new()
	slash.position = _player_pos
	slash.scale.x = float(_facing)
	add_child(slash)
	_slashes.append({"node": slash, "t": 0.18})
	# 斬撃判定: 前方112px・幅広い弧
	var hit_any := false
	for e in _enemies.duplicate():
		var d := (e["pos"] as Vector2) - _player_pos
		d.y *= 1.4 # 縦は少し狭く
		if d.length() <= 112.0 + float(e["r"]) and d.x * float(_facing) >= -34.0:
			hit_any = true
			_combo += 1
			_combo_t = 2.5
			e["hp"] = int(e["hp"]) - 1
			e["flash"] = 1.0
			e["kb"] = Vector2(float(_facing) * 150.0, d.y * 0.6)
			_spawn_spark((e["pos"] as Vector2) + Vector2(0, -50), 0.9, Color(1, 0.8, 0.5))
			if int(e["hp"]) <= 0:
				_kill_enemy(e)
	if hit_any:
		_score += 10
	_update_hud()


func try_dash() -> void:
	if _finished or _dash_cd > 0.0:
		return
	var dir := _joy_vec
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir == Vector2.ZERO:
		dir = Vector2(float(_facing), 0)
	_dash_dir = dir.normalized()
	_dash_t = 0.16
	_dash_cd = 0.9
	_invuln_t = maxf(_invuln_t, 0.26)
	for i in 3:
		var b := BatArt.new()
		b.position = _player_pos + Vector2(randf_range(-24, 24), randf_range(-80, -10))
		add_child(b)
		_bats.append({"node": b, "t": 0.7, "vel": Vector2(randf_range(-70, 70), randf_range(-60, -10))})


func use_special() -> void:
	if _finished or _gauge < 100.0:
		return
	_gauge = 0.0
	_show_banner("必殺！ 紅月バースト")
	_flash.color = Color(0.75, 0.1, 0.15, 0.55)
	# 蝙蝠の群れ
	for i in 10:
		var b := BatArt.new()
		b.position = _player_pos + Vector2(randf_range(-60, 60), randf_range(-110, -20))
		add_child(b)
		_bats.append({"node": b, "t": randf_range(0.9, 1.5),
			"vel": Vector2(randf_range(-260, 260), randf_range(-90, 30))})
	# 画面全体の敵に大ダメージ
	for e in _enemies.duplicate():
		e["hp"] = int(e["hp"]) - 3
		e["flash"] = 1.0
		_spawn_spark((e["pos"] as Vector2) + Vector2(0, -50), 1.3, Color(1, 0.3, 0.35))
		if int(e["hp"]) <= 0:
			_kill_enemy(e)
	_update_hud()


func _damage_player(dmg: int) -> void:
	if _finished:
		return
	_hp -= dmg
	_flash.color = Color(1, 0.12, 0.15, 0.4)
	_invuln_t = maxf(_invuln_t, 0.6)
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


func debug_force_clear() -> void:
	_finish(true)


# ---------------------------------------------------------------- 入力
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var vp := get_viewport().get_visible_rect().size
		if st.pressed:
			_touch_mode = true
			# 左側エリアのみスティック（右側ボタンと干渉させない）
			if st.position.x < vp.x * 0.45 and st.position.y > vp.y * 0.3 and _joy_index < 0:
				_joy_index = st.index
				_joy_origin = st.position
				_joy_vec = Vector2.ZERO
		elif st.index == _joy_index:
			_joy_index = -1
			_joy_vec = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_index:
			# relative は使わず、スティック原点と指の現在位置の差でベクトルを作る
			var d: Vector2 = sd.position - _joy_origin
			if d.length() > 120.0:
				d = d.normalized() * 120.0
			_joy_vec = d / 55.0
			if _joy_vec.length() > 1.0:
				_joy_vec = _joy_vec.normalized()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not _touch_mode:
			try_attack()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_J:
					try_attack()
				KEY_K, KEY_SHIFT:
					try_dash()
				KEY_L:
					use_special()


# ---------------------------------------------------------------- 毎フレーム
func _process(delta: float) -> void:
	_time += delta
	_bg.t = _time
	_bg.queue_redraw()
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.6)
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_atk_anim = maxf(0.0, _atk_anim - delta * 4.5)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_invuln_t = maxf(0.0, _invuln_t - delta)
	if _combo_t > 0.0:
		_combo_t -= delta
		if _combo_t <= 0.0:
			_combo = 0
			_update_hud()
	# スティック表示
	_joy_art.active = _joy_index >= 0
	if _joy_index >= 0:
		_joy_art.base = _joy_origin
		_joy_art.knob = _joy_origin + _joy_vec * 46.0
	_joy_art.queue_redraw()
	_player_art.t = _time
	_player_art.atk = _atk_anim
	_player_art.position = _player_pos
	_player_art.scale.x = float(_facing)
	_player_art.modulate.a = 0.4 if (_invuln_t > 0.0 and _dash_t <= 0.0 and int(_time * 12.0) % 2 == 0) else 1.0
	_player_art.queue_redraw()
	if _finished:
		return

	# 移動
	var move := _joy_vec
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1.0
	if move.length() > 1.0:
		move = move.normalized()
	if _dash_t > 0.0:
		_dash_t -= delta
		_player_pos += _dash_dir * 950.0 * delta
		_walk_phase += delta * 2.0
	else:
		_player_pos += move * 305.0 * delta
		if move != Vector2.ZERO:
			_walk_phase += delta * 2.6
			if absf(move.x) > 0.15:
				_facing = 1 if move.x > 0.0 else -1
	_player_art.walk = _walk_phase if move != Vector2.ZERO or _dash_t > 0.0 else 0.0
	_player_pos.x = clampf(_player_pos.x, ARENA.position.x + 26.0, ARENA.end.x - 26.0)
	_player_pos.y = clampf(_player_pos.y, ARENA.position.y + 56.0, ARENA.end.y - 4.0)
	_player_art.position = _player_pos
	if _btn_attack:
		try_attack()

	_update_waves(delta)
	_update_enemies(delta)
	_update_shards(delta)
	_update_fx(delta)
	_update_hud()


func _update_waves(delta: float) -> void:
	if _wave < 0:
		_between_t -= delta
		if _between_t <= 0.0:
			_start_wave(0)
		return
	if _spawn_left > 0:
		_spawn_t -= delta
		if _spawn_t <= 0.0 and _enemies.size() < 10:
			_spawn_t = float(WAVES[_wave]["iv"])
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
	_show_banner("WAVE %d" % (idx + 1) if idx < WAVES.size() - 1 else "最終WAVE！")
	_update_hud()


func _update_enemies(delta: float) -> void:
	for e in _enemies:
		var p := e["pos"] as Vector2
		var to := _player_pos - p
		to.y *= 1.25
		var dist := to.length()
		# ノックバック
		var kb := e["kb"] as Vector2
		if kb.length() > 4.0:
			p += kb * delta
			e["kb"] = kb * maxf(0.0, 1.0 - delta * 7.0)
		elif dist > float(e["r"]) + 24.0:
			p += to.normalized() * float(e["speed"]) * delta
		else:
			# 攻撃
			e["atk_cd"] = float(e["atk_cd"]) - delta
			if float(e["atk_cd"]) <= 0.0:
				e["atk_cd"] = 1.0
				if _invuln_t <= 0.0:
					_damage_player(int(e["dmg"]))
				_spawn_spark(_player_pos + Vector2(0, -50), 0.7, Color(1, 0.5, 0.3))
		e["pos"] = p
	# 敵同士の重なり回避（軽い分離）
	for i in _enemies.size():
		for j in range(i + 1, _enemies.size()):
			var a := _enemies[i]["pos"] as Vector2
			var b := _enemies[j]["pos"] as Vector2
			var d := b - a
			var min_d := float(_enemies[i]["r"]) + float(_enemies[j]["r"]) - 14.0
			if d.length() > 0.01 and d.length() < min_d:
				var push := d.normalized() * (min_d - d.length()) * 0.4
				_enemies[i]["pos"] = a - push
				_enemies[j]["pos"] = b + push
	for e in _enemies:
		var p := e["pos"] as Vector2
		p.x = clampf(p.x, ARENA.position.x + 18.0, ARENA.end.x - 18.0)
		p.y = clampf(p.y, ARENA.position.y + 44.0, ARENA.end.y - 2.0)
		e["pos"] = p
		var art := e["node"] as EnemyArt
		art.position = p
		art.t = _time
		e["flash"] = maxf(0.0, float(e["flash"]) - delta * 5.0)
		art.flash = float(e["flash"])
		art.hp_frac = float(e["hp"]) / float(e["max_hp"])
		if int(e["kind"]) == 1:
			art.position.y -= 6.0
		art.queue_redraw()


func _update_shards(delta: float) -> void:
	for s in _shards.duplicate():
		var p := s["pos"] as Vector2
		var d := _player_pos + Vector2(0, -46) - p
		if d.length() < 140.0:
			p += d.normalized() * 340.0 * delta
			s["pos"] = p
		var art := s["node"] as BloodArt
		art.position = p
		art.t = _time
		art.queue_redraw()
		if d.length() < 30.0:
			_hp = mini(MAX_HP, _hp + 4)
			_gauge = minf(100.0, _gauge + 25.0)
			_score += 10
			_spawn_spark(p, 0.7, Color(1, 0.35, 0.4))
			art.queue_free()
			_shards.erase(s)
			_update_hud()


func _update_fx(delta: float) -> void:
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		var n := s["node"] as SparkArt
		n.life = clampf(float(s["t"]) / 0.3, 0.0, 1.0)
		n.queue_redraw()
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_sparks.erase(s)
	for s in _slashes.duplicate():
		s["t"] = float(s["t"]) - delta
		var n := s["node"] as SlashArt
		n.life = clampf(float(s["t"]) / 0.18, 0.0, 1.0)
		n.queue_redraw()
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_slashes.erase(s)
	for b in _bats.duplicate():
		b["t"] = float(b["t"]) - delta
		var n := b["node"] as BatArt
		n.position += (b["vel"] as Vector2) * delta
		n.t = _time
		n.queue_redraw()
		if float(b["t"]) <= 0.0:
			n.queue_free()
			_bats.erase(b)
