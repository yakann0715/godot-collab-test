extends Node3D
## ミニゲーム1『背面射撃 スナイパー作戦』（新規作成・単体で完結）。
## 普段はガンナーを背後から見る三人称視点。照準ボタンで一人称スコープ視点に切り替わる。
## 敵ドローンがレーンを進んでくるので、位置を変えて避けつつ狙撃して全5ウェーブを守り切る。
## 操作: A/D・◀▶ボタン=移動 / 右クリック・Space・照準ボタン=照準切替 / クリック・射撃ボタン=射撃 / R・装填ボタン=リロード。
## 照準中はマウス位置（PC）またはドラッグ（タッチ）でクロスヘアを動かす。

signal game_finished(clear: bool, score: int)

const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")
const MAG := 5
const MAX_HP := 100
const LANES: Array[float] = [-3.2, 0.0, 3.2]
const WAVES: Array = [
	{"count": 4, "hp": 2, "speed": 1.7, "shoot": 3.0},
	{"count": 6, "hp": 2, "speed": 2.0, "shoot": 2.7},
	{"count": 7, "hp": 3, "speed": 2.3, "shoot": 2.4},
	{"count": 9, "hp": 3, "speed": 2.7, "shoot": 2.1},
	{"count": 11, "hp": 4, "speed": 3.1, "shoot": 1.8},
]

var _cam: Camera3D
var _cam_pos := Vector3(0, 2.7, 5.4)
var _gunner: Node3D
var _gunner_x := 0.0
var _view_rifle: Node3D
var _muzzle: MeshInstance3D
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
var _move_dir := 0
var _btn_left := false
var _btn_right := false

var _aiming := false
var _aim := Vector2.ZERO
var _touch_mode := false
var _hp := MAX_HP
var _score := 0
var _ammo := MAG
var _reloading := false
var _reload_t := 0.0
var _fire_cd := 0.0
var _flash_t := 0.0
var _muzzle_t := 0.0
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
	_build_gunner()
	_build_hud()
	_update_hud()


func _mat(c: Color, emission := Color(0, 0, 0), energy := 0.0, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic
	m.roughness = 0.6
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- ワールド
func _build_world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.7)
	env.ambient_light_energy = 0.75
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -18, 0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.92, 0.8)
	add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 3.2, 3.5)
	fill.light_energy = 0.5
	fill.omni_range = 12.0
	add_child(fill)

	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	_cam.global_position = _cam_pos
	_cam.look_at(Vector3(0, 1.1, -8), Vector3.UP)

	# 地面とレーン
	_box(self, Vector3(70, 0.1, 110), Vector3(0, -0.05, -42), _mat(Color(0.13, 0.14, 0.17)))
	var line_mat := _mat(Color(0.55, 0.58, 0.6))
	for lx in [-1.6, 1.6]:
		for i in 12:
			_box(self, Vector3(0.14, 0.02, 1.6), Vector3(lx, 0.02, -4 - i * 4.0), line_mat)
	# 両側の建物シルエット
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var bmat := _mat(Color(0.09, 0.11, 0.17))
	var bmat2 := _mat(Color(0.12, 0.14, 0.22))
	for side in [-1, 1]:
		for i in 7:
			var h := rng.randf_range(4.0, 10.0)
			_box(self, Vector3(rng.randf_range(2.5, 4.5), h, rng.randf_range(3.0, 6.0)),
				Vector3(side * rng.randf_range(8.5, 12.0), h * 0.5, -6 - i * 7.0),
				bmat if i % 2 == 0 else bmat2)
	# 遠景の壁（敵の出現地点の背後）
	_box(self, Vector3(30, 9, 1), Vector3(0, 4.5, -52), _mat(Color(0.07, 0.09, 0.15)))
	# 土嚢（バリケード）と木箱
	var sand := _mat(Color(0.45, 0.38, 0.27))
	_box(self, Vector3(13, 0.9, 0.8), Vector3(0, 0.45, -1.6), sand)
	_box(self, Vector3(13, 0.35, 0.6), Vector3(0, 1.05, -1.6), _mat(Color(0.4, 0.33, 0.23)))
	var crate := _mat(Color(0.35, 0.25, 0.15))
	_box(self, Vector3(1.1, 1.1, 1.1), Vector3(-5.6, 0.55, -1.2), crate)
	_box(self, Vector3(0.9, 0.9, 0.9), Vector3(5.7, 0.45, -1.3), crate)


# ---------------------------------------------------------------- ガンナー（背後視点用）
func _build_gunner() -> void:
	_gunner = Node3D.new()
	add_child(_gunner)
	var uniform := _mat(Color(0.13, 0.42, 0.48))
	var dark := _mat(Color(0.08, 0.2, 0.24))
	var skin := _mat(Color(0.95, 0.8, 0.68))
	var hair := _mat(Color(0.32, 0.18, 0.1))
	var gun := _mat(Color(0.1, 0.1, 0.12), Color(0, 0, 0), 0.0, 0.5)
	# 脚（土嚢に隠れ気味）・胴・頭
	_box(_gunner, Vector3(0.2, 0.55, 0.24), Vector3(-0.16, 0.28, 0.02), dark)
	_box(_gunner, Vector3(0.2, 0.55, 0.24), Vector3(0.16, 0.28, 0.02), dark)
	_box(_gunner, Vector3(0.62, 0.78, 0.34), Vector3(0, 1.12, 0), uniform)
	_box(_gunner, Vector3(0.5, 0.55, 0.14), Vector3(0, 1.2, 0.24), dark) # バックパック（背中側）
	_box(_gunner, Vector3(0.34, 0.36, 0.34), Vector3(0, 1.72, 0), skin)
	_box(_gunner, Vector3(0.38, 0.52, 0.13), Vector3(0, 1.62, 0.2), hair) # 後ろ髪
	_box(_gunner, Vector3(0.16, 0.55, 0.16), Vector3(0.12, 1.28, 0.26), hair) # ポニーテール
	_box(_gunner, Vector3(0.4, 0.14, 0.4), Vector3(0, 1.94, 0), dark) # ヘルメット
	_box(_gunner, Vector3(0.44, 0.05, 0.44), Vector3(0, 1.88, 0), dark)
	# 腕（ライフルへ）
	var arm_l := _box(_gunner, Vector3(0.14, 0.14, 0.62), Vector3(-0.3, 1.32, -0.3), uniform)
	arm_l.rotation_degrees = Vector3(0, 12, 0)
	var arm_r := _box(_gunner, Vector3(0.14, 0.14, 0.55), Vector3(0.3, 1.3, -0.24), uniform)
	arm_r.rotation_degrees = Vector3(0, -10, 0)
	# ライフル（前方 -Z へ）
	_box(_gunner, Vector3(0.09, 0.13, 1.55), Vector3(0.05, 1.38, -0.85), gun)
	_box(_gunner, Vector3(0.06, 0.1, 0.34), Vector3(0.05, 1.52, -0.75), gun) # スコープ
	_box(_gunner, Vector3(0.12, 0.22, 0.3), Vector3(0.05, 1.24, -0.35), gun) # マガジン
	_muzzle = _box(_gunner, Vector3(0.16, 0.16, 0.16), Vector3(0.05, 1.38, -1.68),
		_mat(Color(1, 0.8, 0.3), Color(1, 0.7, 0.2), 3.0))
	_muzzle.visible = false

	# 一人称用ビューモデル（ライフルだけ）
	_view_rifle = Node3D.new()
	add_child(_view_rifle)
	_box(_view_rifle, Vector3(0.09, 0.13, 1.3), Vector3(0, 0, -0.5), gun)
	_box(_view_rifle, Vector3(0.06, 0.1, 0.3), Vector3(0, 0.12, -0.45), gun)
	_view_rifle.visible = false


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

	# 被ダメージ表示
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.15, 0.1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# スコープ覗き込み（照準中だけ表示する四方の黒帯）
	var scope_col := Color(0, 0, 0, 0.62)
	for spec in [[0, 0, 1, 0.26], [0, 0.74, 1, 1], [0, 0.26, 0.26, 0.74], [0.74, 0.26, 1, 0.74]]:
		var r := ColorRect.new()
		r.color = scope_col
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(r, spec[0], spec[1], spec[2], spec[3], 0, 0, 0, 0)
		r.visible = false
		root.add_child(r)
		_scope_parts.append(r)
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

	# 移動ボタン（左下）
	var bl := _mk_button(root, "◀")
	_place(bl, 0, 1, 0, 1, 24, -96, 104, -24)
	bl.button_down.connect(func() -> void: _btn_left = true)
	bl.button_up.connect(func() -> void: _btn_left = false)
	var br := _mk_button(root, "▶")
	_place(br, 0, 1, 0, 1, 116, -96, 196, -24)
	br.button_down.connect(func() -> void: _btn_right = true)
	br.button_up.connect(func() -> void: _btn_right = false)
	# アクションボタン（右下）
	_aim_btn = _mk_button(root, "照準")
	_place(_aim_btn, 1, 1, 1, 1, -392, -96, -272, -24)
	_aim_btn.pressed.connect(func() -> void: set_aim(not _aiming))
	var shoot := _mk_button(root, "射撃")
	_place(shoot, 1, 1, 1, 1, -260, -96, -148, -24)
	shoot.pressed.connect(fire)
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


# ---------------------------------------------------------------- 敵
func _spawn_enemy() -> void:
	var spec: Dictionary = WAVES[_wave]
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = Vector3(LANES[randi() % LANES.size()], 0, -46)
	add_child(body)
	var hull := _mat(Color(0.24, 0.26, 0.33), Color(0, 0, 0), 0.0, 0.55)
	var dark := _mat(Color(0.12, 0.13, 0.17), Color(0, 0, 0), 0.0, 0.4)
	_box(body, Vector3(0.95, 1.15, 0.55), Vector3(0, 1.05, 0), hull)
	_box(body, Vector3(0.42, 0.42, 0.1), Vector3(0, 1.12, -0.3),
		_mat(Color(0.5, 0.2, 0.05), Color(1, 0.45, 0.1), 1.6)) # コア
	_box(body, Vector3(0.5, 0.42, 0.5), Vector3(0, 1.86, 0), dark)
	_box(body, Vector3(0.34, 0.09, 0.05), Vector3(0, 1.88, -0.26),
		_mat(Color(0.4, 0.05, 0.05), Color(1, 0.15, 0.15), 2.2)) # 目
	_box(body, Vector3(0.16, 0.7, 0.16), Vector3(-0.58, 1.0, 0), dark)
	_box(body, Vector3(0.16, 0.7, 0.16), Vector3(0.58, 1.0, 0), dark)
	_box(body, Vector3(0.2, 0.5, 0.2), Vector3(-0.25, 0.25, 0), dark)
	_box(body, Vector3(0.2, 0.5, 0.2), Vector3(0.25, 0.25, 0), dark)
	_box(body, Vector3(0.04, 0.4, 0.04), Vector3(0.2, 2.25, 0), dark)
	_box(body, Vector3(0.1, 0.1, 0.1), Vector3(0.2, 2.48, 0),
		_mat(Color(0.4, 0.05, 0.05), Color(1, 0.2, 0.2), 2.0))
	# HPバー
	_box(body, Vector3(0.92, 0.1, 0.02), Vector3(0, 2.42, 0), _mat(Color(0, 0, 0)))
	var bar := _box(body, Vector3(0.86, 0.06, 0.03), Vector3(0, 2.42, -0.01),
		_mat(Color(0.2, 0.5, 0.2), Color(0.3, 1, 0.4), 1.2))
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.15, 2.3, 0.75)
	shape.shape = bs
	shape.position = Vector3(0, 1.15, 0)
	body.add_child(shape)
	_enemies.append({
		"node": body, "hp": int(spec["hp"]), "max_hp": int(spec["hp"]),
		"speed": float(spec["speed"]) * randf_range(0.9, 1.1),
		"shoot_t": randf_range(1.2, 2.4), "shoot_iv": float(spec["shoot"]),
		"bar": bar, "phase": randf() * 6.28,
	})
	_spawn_left -= 1


func _kill_enemy(e: Dictionary) -> void:
	_score += 100
	_spawn_spark(e["node"].global_position + Vector3(0, 1.2, 0), 1.6, Color(1, 0.55, 0.2))
	e["node"].queue_free()
	_enemies.erase(e)
	_update_hud()


func _spawn_spark(pos: Vector3, scale_f: float, col: Color) -> void:
	var s := _box(self, Vector3.ONE * 0.3 * scale_f, pos,
		_mat(col, col, 2.5))
	_sparks.append({"node": s, "t": 0.28})


func _enemy_fire(e: Dictionary) -> void:
	var from: Vector3 = e["node"].global_position + Vector3(0, 1.1, 0.4)
	var ball := _box(self, Vector3(0.16, 0.16, 0.16), from,
		_mat(Color(0.5, 0.08, 0.08), Color(1, 0.2, 0.2), 2.6))
	var dir := Vector3(_gunner_x - from.x, 0, -from.z).normalized()
	_shots.append({"node": ball, "vel": dir * 17.0})


# ---------------------------------------------------------------- 公開API（テスト用含む）
func is_aiming() -> bool:
	return _aiming


func set_aim(on: bool) -> void:
	if _finished:
		return
	_aiming = on
	_crosshair.visible = on
	for r in _scope_parts:
		r.visible = on
	_aim_btn.text = "照準解除" if on else "照準"
	if not on:
		_aim = Vector2.ZERO


## 指定したワールド座標へ照準を合わせる（シミュレーション用）
func debug_aim_at(pos: Vector3) -> void:
	var head := Vector3(_gunner_x, 1.55, 0.6)
	var t: float = (head.z - pos.z) / 30.6
	if t <= 0.05:
		return
	_aim.x = clampf((pos.x - head.x) / (18.0 * t), -1.0, 1.0)
	_aim.y = clampf((pos.y - head.y) / (9.0 * t), -1.0, 1.0)


func start_reload() -> void:
	if _finished or _reloading or _ammo == MAG:
		return
	_reloading = true
	_reload_t = 1.4
	_update_hud()


func fire() -> void:
	if _finished or _reloading or _fire_cd > 0.0:
		return
	if _ammo <= 0:
		start_reload()
		return
	_ammo -= 1
	_fire_cd = 0.55 if _aiming else 0.3
	_muzzle_t = 0.06
	_muzzle.visible = true
	var origin := _cam.global_position
	var dir := -_cam.global_transform.basis.z
	if not _aiming:
		var right := _cam.global_transform.basis.x
		var up := _cam.global_transform.basis.y
		dir = (dir + right * randf_range(-0.045, 0.045) + up * randf_range(-0.03, 0.03)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 140.0, 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		for e in _enemies.duplicate():
			if e["node"] == hit["collider"]:
				e["hp"] = int(e["hp"]) - (2 if _aiming else 1)
				_spawn_spark(hit["position"], 0.7, Color(1, 0.8, 0.3))
				if int(e["hp"]) <= 0:
					_kill_enemy(e)
				else:
					var frac: float = float(e["hp"]) / float(e["max_hp"])
					e["bar"].scale.x = frac
					e["bar"].position.x = -0.43 * (1.0 - frac)
				break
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
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and _aiming:
			fire()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_mode = true
	elif event is InputEventScreenDrag and _aiming:
		var sd := event as InputEventScreenDrag
		_aim.x = clampf(_aim.x + sd.relative.x * 0.0035, -1.0, 1.0)
		_aim.y = clampf(_aim.y - sd.relative.y * 0.0035, -1.0, 1.0)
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
	if _muzzle_t > 0.0:
		_muzzle_t -= delta
		if _muzzle_t <= 0.0:
			_muzzle.visible = false
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.4)
	if _reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_reloading = false
			_ammo = MAG
			_update_hud()
	if _finished:
		return

	# 移動
	var dir := 0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or _btn_left:
		dir -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or _btn_right:
		dir += 1
	_gunner_x = clampf(_gunner_x + dir * 6.0 * delta, -4.4, 4.4)
	_gunner.position.x = lerpf(_gunner.position.x, _gunner_x, 1.0 - exp(-14.0 * delta))
	_gunner.position.y = sin(_time * 2.2) * 0.02 # 呼吸っぽい微動

	# 照準（PCはマウス位置に追従）
	if _aiming and not _touch_mode:
		var vp := get_viewport().get_visible_rect().size
		var mp := get_viewport().get_mouse_position()
		if vp.x > 0.0 and vp.y > 0.0:
			_aim.x = clampf((mp.x / vp.x) * 2.0 - 1.0, -1.0, 1.0)
			_aim.y = clampf(1.0 - (mp.y / vp.y) * 2.0, -1.0, 1.0)

	# カメラ
	var gx := _gunner.position.x
	var want_pos: Vector3
	var want_target: Vector3
	var want_fov: float
	if _aiming:
		want_pos = Vector3(gx, 1.55, 0.6)
		want_target = Vector3(gx + _aim.x * 18.0, 1.55 + _aim.y * 9.0, -30.0)
		want_fov = 26.0
	else:
		want_pos = Vector3(gx * 0.85, 2.7, 5.4)
		want_target = Vector3(gx * 0.9, 1.1, -8.0)
		want_fov = 70.0
	_cam_pos = _cam_pos.lerp(want_pos, 1.0 - exp(-10.0 * delta))
	_cam.global_position = _cam_pos
	_cam.look_at(want_target, Vector3.UP)
	_cam.fov = lerpf(_cam.fov, want_fov, 1.0 - exp(-8.0 * delta))
	_gunner.visible = not _aiming
	_view_rifle.visible = _aiming
	if _aiming:
		_view_rifle.global_transform = _cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.24, -0.2, -0.55))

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
		var n: Node3D = e["node"]
		if n.position.z < -10.5:
			n.position.z += float(e["speed"]) * delta
		else:
			e["shoot_t"] = float(e["shoot_t"]) - delta
			if float(e["shoot_t"]) <= 0.0:
				e["shoot_t"] = float(e["shoot_iv"]) * randf_range(0.85, 1.2)
				_enemy_fire(e)
		n.position.y = sin(_time * 2.0 + float(e["phase"])) * 0.05


func _update_shots(delta: float) -> void:
	for s in _shots.duplicate():
		var n: Node3D = s["node"]
		n.position += (s["vel"] as Vector3) * delta
		if n.position.z > 0.4:
			if absf(n.position.x - _gunner_x) < 0.85:
				_damage_player(9)
			n.queue_free()
			_shots.erase(s)
		elif n.position.z > 3.0:
			n.queue_free()
			_shots.erase(s)


func _update_sparks(delta: float) -> void:
	for s in _sparks.duplicate():
		s["t"] = float(s["t"]) - delta
		var n: Node3D = s["node"]
		n.scale *= 1.0 + delta * 6.0
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_sparks.erase(s)
