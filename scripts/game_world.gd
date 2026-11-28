extends Node3D
## 3D探索パート本体（変更メモ: 新規作成）。
## 暗い迷路をコードで組み立て、一人称プレイヤー・懐中電灯・鍵・出口・追跡者を置く。
## やること: 鍵を拾う → 出口にたどり着けばクリア。追跡者に触れるとゲームオーバー。
## 迷路は文字列マップが正本。#=壁 .=床 S=開始 K=鍵 C=追跡者 E=出口。

signal game_finished(clear: bool)

const Player := preload("res://scripts/player.gd")
const Chaser := preload("res://scripts/chaser.gd")
const Joystick := preload("res://scripts/touch_joystick.gd")
const FONT: Font = preload("res://assets/fonts/MPLUS1p-Regular.ttf")
const SensSlider := preload("res://scripts/sens_slider.gd")

const CELL := 3.0
const WALL_H := 3.4
const MAP: Array[String] = [
	"###################",
	"#S....#.......#...#",
	"#.##..#..###..#.#.#",
	"#..#.....#....#.#.#",
	"#..#.###.#.####.#.#",
	"#....#...#......#.#",
	"####.#.#####.##.#.#",
	"#......#...#....#.#",
	"#.######.#.######.#",
	"#.#......#......#.#",
	"#.#.##########..#.#",
	"#.#..........#..#.#",
	"#.####.#####.#.##.#",
	"#K...#.....C....E.#",
	"###################",
]
const COLS := 19
const ROWS := 15

var _player: CharacterBody3D
var _chaser: CharacterBody3D
var _astar: AStarGrid2D
var _joystick: Control
var _key_node: Node3D
var _exit_pos := Vector3.ZERO
var _exit_light: OmniLight3D
var _door_mat: StandardMaterial3D
var _exit_label: Label3D
var _has_key := false
var _finished := false
var _chaser_on := false
var _elapsed := 0.0
var _exit_warn := 0.0
var _flicker_t := 0.0
var _ceil_lights: Array[OmniLight3D] = []

var _touch_mode := false
var _joy_touch := -1  # 移動スティックに割り当てたタッチ番号
var _look_touch := -1  # 視点に割り当てたタッチ番号
var _look_last := Vector2.ZERO  # 視点の指の前回位置（移動量は位置差分で自前計算する）
var _debug := false  # 入力診断表示（一時停止メニューで切替）
var _debug_label: Label
var _ev_log: Array[String] = []
var _help_label: Label
var _pc_prompt: Label
var _light_btn: Button
var _sprint_btn: Button
var _pause_btn: Button
var _pause_layer: CanvasLayer
var _sens_label: Label

var _objective_label: Label
var _msg_label: Label
var _msg_t := 0.0
var _stamina_label: Label
var _danger: ColorRect


func cell_to_world(cx: int, cz: int) -> Vector3:
	return Vector3((float(cx) - COLS / 2.0 + 0.5) * CELL, 0.0, (float(cz) - ROWS / 2.0 + 0.5) * CELL)


func world_to_cell(p: Vector3) -> Vector2i:
	var cx := clampi(int(floor(p.x / CELL + COLS / 2.0)), 0, COLS - 1)
	var cz := clampi(int(floor(p.z / CELL + ROWS / 2.0)), 0, ROWS - 1)
	return Vector2i(cx, cz)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # 一時停止中もPキーを受け付けるため
	_build_environment()
	_build_maze()
	_build_astar()
	_build_hud()
	_build_pause()
	_touch_mode = DisplayServer.is_touchscreen_available()
	_apply_touch_mode()
	_update_objective()
	show_message("出口の鍵を探そう", 3.5)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.17, 0.21)
	env.ambient_light_energy = 0.55
	we.environment = env
	add_child(we)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


## 箱1個分の静的コリジョン+見た目を追加する
func _add_box(pos: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = material
	body.add_child(mesh_inst)
	add_child(body)


func _build_maze() -> void:
	var wall_mats: Array[StandardMaterial3D] = [
		_mat(Color(0.16, 0.17, 0.21)),
		_mat(Color(0.14, 0.16, 0.20)),
		_mat(Color(0.18, 0.18, 0.22)),
	]
	var start_cell := Vector2i(1, 1)
	var key_cell := Vector2i(1, 13)
	var chaser_cell := Vector2i(11, 13)
	var exit_cell := Vector2i(16, 13)
	for cz in ROWS:
		for cx in COLS:
			var ch := MAP[cz][cx]
			var center := cell_to_world(cx, cz)
			if ch == "#":
				var mi: Material = wall_mats[(cx * 7 + cz * 13) % 3]
				_add_box(center + Vector3(0, WALL_H / 2.0, 0), Vector3(CELL, WALL_H, CELL), mi)
			elif ch == "S":
				start_cell = Vector2i(cx, cz)
			elif ch == "K":
				key_cell = Vector2i(cx, cz)
			elif ch == "C":
				chaser_cell = Vector2i(cx, cz)
			elif ch == "E":
				exit_cell = Vector2i(cx, cz)
	# 床と天井
	_add_box(Vector3(0, -0.1, 0), Vector3(COLS * CELL, 0.2, ROWS * CELL), _mat(Color(0.10, 0.10, 0.12)))
	var ceil := MeshInstance3D.new()
	var ceil_mesh := BoxMesh.new()
	ceil_mesh.size = Vector3(COLS * CELL, 0.2, ROWS * CELL)
	ceil.mesh = ceil_mesh
	ceil.position = Vector3(0, WALL_H + 0.1, 0)
	ceil.material_override = _mat(Color(0.07, 0.07, 0.09))
	add_child(ceil)
	# 天井の弱い明かり（数か所だけ、たまに明滅する）
	for cell in [Vector2i(9, 1), Vector2i(9, 7), Vector2i(7, 11)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.65, 0.72, 1.0)
		lamp.light_energy = 0.55
		lamp.omni_range = 7.0
		lamp.position = cell_to_world(cell.x, cell.y) + Vector3(0, 3.0, 0)
		add_child(lamp)
		_ceil_lights.append(lamp)
	_build_key(key_cell)
	_build_exit(exit_cell)
	# プレイヤー（開始マス、東向き）
	_player = Player.new()
	_player.position = cell_to_world(start_cell.x, start_cell.y)
	_player.rotation.y = -PI / 2.0
	add_child(_player)
	# 追跡者
	_chaser = Chaser.new()
	_chaser.position = cell_to_world(chaser_cell.x, chaser_cell.y)
	add_child(_chaser)


func _build_key(key_cell: Vector2i) -> void:
	_key_node = Node3D.new()
	_key_node.position = cell_to_world(key_cell.x, key_cell.y) + Vector3(0, 1.0, 0)
	var key_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.5, 0.16)
	key_mesh.mesh = bm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.25)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.75, 0.2)
	gold.emission_energy_multiplier = 2.0
	key_mesh.material_override = gold
	key_mesh.rotation.z = 0.5
	_key_node.add_child(key_mesh)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.3)
	lamp.light_energy = 1.4
	lamp.omni_range = 4.5
	_key_node.add_child(lamp)
	add_child(_key_node)


func _build_exit(exit_cell: Vector2i) -> void:
	_exit_pos = cell_to_world(exit_cell.x, exit_cell.y)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.18, 3.1, 2.4)
	door.mesh = dm
	door.position = _exit_pos + Vector3(0.9, 1.55, 0)
	_door_mat = StandardMaterial3D.new()
	_door_mat.albedo_color = Color(0.12, 0.05, 0.05)
	_door_mat.emission_enabled = true
	_door_mat.emission = Color(1.0, 0.2, 0.15)
	_door_mat.emission_energy_multiplier = 0.7
	door.material_override = _door_mat
	add_child(door)
	_exit_light = OmniLight3D.new()
	_exit_light.light_color = Color(1.0, 0.25, 0.2)
	_exit_light.light_energy = 1.1
	_exit_light.omni_range = 5.0
	_exit_light.position = _exit_pos + Vector3(-1.0, 2.4, 0)
	add_child(_exit_light)
	_exit_label = Label3D.new()
	_exit_label.text = "EXIT"
	_exit_label.font = FONT
	_exit_label.font_size = 96
	_exit_label.modulate = Color(1.0, 0.35, 0.3)
	_exit_label.pixel_size = 0.008
	_exit_label.position = _exit_pos + Vector3(0.75, 3.25, 0)
	_exit_label.rotation_degrees.y = -90.0
	add_child(_exit_label)


func _build_astar() -> void:
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, COLS, ROWS)
	_astar.cell_size = Vector2(1, 1)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.update()
	for cz in ROWS:
		for cx in COLS:
			if MAP[cz][cx] == "#":
				_astar.set_point_solid(Vector2i(cx, cz), true)
	_chaser.setup(self, _astar, _player)
	_chaser.caught.connect(func() -> void: _finish(false))


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	# 追跡者が近いと画面の縁が赤く脈打つ代わりの全面オーバーレイ
	_danger = ColorRect.new()
	_danger.color = Color(0.6, 0.0, 0.0, 0.0)
	_danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_danger)
	# 照準ドット
	var cross := ColorRect.new()
	cross.color = Color(1, 1, 1, 0.85)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-3, -3)
	cross.size = Vector2(6, 6)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(cross)
	_objective_label = Label.new()
	_objective_label.add_theme_font_override("font", FONT)
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label.add_theme_font_size_override("font_size", 22)
	_objective_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	_objective_label.position = Vector2(18, 12)
	hud.add_child(_objective_label)
	_msg_label = Label.new()
	_msg_label.add_theme_font_override("font", FONT)
	_msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_label.add_theme_font_size_override("font_size", 30)
	_msg_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.78))
	_msg_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_msg_label.offset_top = 64
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_msg_label)
	_stamina_label = Label.new()
	_stamina_label.add_theme_font_override("font", FONT)
	_stamina_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_label.add_theme_font_size_override("font_size", 18)
	_stamina_label.add_theme_color_override("font_color", Color(0.8, 0.85, 0.9))
	_stamina_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_stamina_label.offset_top = -70
	_stamina_label.offset_bottom = -46
	_stamina_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_stamina_label)
	_help_label = Label.new()
	var help := _help_label
	help.text = "左スティック: 移動　画面右側ドラッグ: 視点　（WASD / Shift / F でも操作可）"
	help.add_theme_font_override("font", FONT)
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help.add_theme_font_size_override("font_size", 15)
	help.add_theme_color_override("font_color", Color(0.6, 0.63, 0.7))
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_top = -36
	help.offset_bottom = -12
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(help)
	# ライト切替ボタン（スマホ用）
	_light_btn = Button.new()
	var light_btn := _light_btn
	light_btn.text = "ライト切替"
	light_btn.add_theme_font_override("font", FONT)
	light_btn.add_theme_font_size_override("font_size", 20)
	light_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	light_btn.position = Vector2(-214, -96)
	light_btn.size = Vector2(190, 64)
	light_btn.focus_mode = Control.FOCUS_NONE
	light_btn.pressed.connect(func() -> void: _player.toggle_flashlight())
	hud.add_child(light_btn)
	# ダッシュボタン（スマホ用・押している間だけダッシュ）
	_sprint_btn = Button.new()
	var sprint_btn := _sprint_btn
	sprint_btn.text = "ダッシュ"
	sprint_btn.add_theme_font_override("font", FONT)
	sprint_btn.add_theme_font_size_override("font_size", 20)
	sprint_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sprint_btn.position = Vector2(-214, -176)
	sprint_btn.size = Vector2(190, 64)
	sprint_btn.focus_mode = Control.FOCUS_NONE
	sprint_btn.button_down.connect(func() -> void: _player.external_sprint = true)
	sprint_btn.button_up.connect(func() -> void: _player.external_sprint = false)
	hud.add_child(sprint_btn)
	# バーチャルスティック（スマホ用・左側ゾーン全体が受け口のフローティング式）
	_joystick = Joystick.new()
	_joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joystick.anchor_right = 0.4
	hud.add_child(_joystick)
	# 入力診断ラベル（通常は非表示。一時停止メニューのボタンで表示）
	_debug_label = Label.new()
	_debug_label.add_theme_font_override("font", FONT)
	_debug_label.add_theme_font_size_override("font_size", 15)
	_debug_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	_debug_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_debug_label.offset_left = 12
	_debug_label.offset_top = 118
	_debug_label.offset_right = -12
	_debug_label.offset_bottom = 190
	_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_label.visible = false
	hud.add_child(_debug_label)
	# 一時停止ボタン（右上・両対応）
	_pause_btn = Button.new()
	_pause_btn.text = "一時停止"
	_pause_btn.add_theme_font_override("font", FONT)
	_pause_btn.add_theme_font_size_override("font_size", 18)
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.position = Vector2(-140, 12)
	_pause_btn.size = Vector2(124, 48)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.pressed.connect(func() -> void: set_pause(true))
	hud.add_child(_pause_btn)
	# PC用: マウス未ロック時の案内（中央）
	_pc_prompt = Label.new()
	_pc_prompt.text = "クリックで視点操作をはじめる"
	_pc_prompt.add_theme_font_override("font", FONT)
	_pc_prompt.add_theme_font_size_override("font_size", 26)
	_pc_prompt.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	_pc_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_pc_prompt.position = Vector2(-260, 60)
	_pc_prompt.size = Vector2(520, 40)
	_pc_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pc_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_pc_prompt)


func _update_objective() -> void:
	_objective_label.text = "目標： 出口まで逃げ切れ！" if _has_key else "目標： 出口の鍵を探そう"


func show_message(text: String, dur: float) -> void:
	_msg_label.text = text
	_msg_label.modulate.a = 1.0
	_msg_t = dur


func _process(delta: float) -> void:
	if _finished or get_tree().paused:
		return
	_pc_prompt.visible = not _touch_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if _debug:
		_debug_label.text = "診断 FPS=%d joy指=%d look指=%d スティック=(%.2f,%.2f) 伝達=(%.2f,%.2f)\n速度=(%.1f,%.1f) 位置=(%.1f,%.1f) 床=%s\n入力履歴: %s" % [
			Engine.get_frames_per_second(), _joy_touch, _look_touch, _joystick.value.x, _joystick.value.y,
			_player.external_move.x, _player.external_move.y,
			_player.velocity.x, _player.velocity.z,
			_player.global_position.x, _player.global_position.z,
			str(_player.is_on_floor()), " ".join(_ev_log)]
	_elapsed += delta
	_player.external_move = _joystick.value
	# 開始6秒後に追跡者が動き出す
	if not _chaser_on and _elapsed > 6.0:
		_activate_chaser()
		show_message("……何か、近づいてくる！", 3.0)
	# 鍵の回転と上下動
	if _key_node != null:
		_key_node.rotate_y(delta * 1.8)
		_key_node.position.y = 1.0 + sin(_elapsed * 2.5) * 0.12
		if _h_dist(_player.global_position, _key_node.global_position) < 1.5:
			_collect_key()
	# 出口の判定
	_exit_warn = maxf(_exit_warn - delta, 0.0)
	if _h_dist(_player.global_position, _exit_pos) < 1.3:
		if _has_key:
			_finish(true)
			return
		elif _exit_warn <= 0.0:
			show_message("出口の鍵が必要だ", 1.6)
			_exit_warn = 2.6
	# 追跡者の接近演出（赤い縁＋ライトの明滅）
	if _chaser_on:
		var d := _h_dist(_player.global_position, _chaser.global_position)
		_danger.color.a = clampf(1.0 - d / 10.0, 0.0, 1.0) * 0.38
		_player.flicker_target = d < 6.5
	# 天井ライトの明滅
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		_flicker_t = randf_range(0.06, 0.5)
		var lamp: OmniLight3D = _ceil_lights[randi() % _ceil_lights.size()]
		lamp.light_energy = randf_range(0.15, 0.6)
	# メッセージのフェード
	if _msg_t > 0.0:
		_msg_t -= delta
		_msg_label.modulate.a = clampf(_msg_t, 0.0, 1.0)
	# スタミナ表示
	var st: float = _player.get_stamina()
	var blocks := ""
	for i in 5:
		blocks += "●" if float(i) < st * 5.0 else "○"
	_stamina_label.text = "スタミナ " + blocks


func _h_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _activate_chaser() -> void:
	_chaser_on = true
	_chaser.active = true


func _collect_key() -> void:
	_has_key = true
	_key_node.queue_free()
	_key_node = null
	# 出口が開く色に変わる
	_door_mat.albedo_color = Color(0.05, 0.14, 0.08)
	_door_mat.emission = Color(0.25, 1.0, 0.5)
	_door_mat.emission_energy_multiplier = 2.0
	_exit_light.light_color = Color(0.3, 1.0, 0.55)
	_exit_label.modulate = Color(0.45, 1.0, 0.65)
	# 追跡者が速くなる＆まだなら動き出す
	_chaser.speed = 3.6
	if not _chaser_on:
		_activate_chaser()
	show_message("出口の鍵を手に入れた！　出口へ急げ！", 3.5)
	_update_objective()


func _finish(clear: bool) -> void:
	if _finished:
		return
	_finished = true
	_joy_touch = -1
	_look_touch = -1
	_joystick.release_touch()
	_chaser.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game_finished.emit(clear)


## 入力の振り分け。タッチは指ごとに役割（移動／視点）を割り当てて一元管理する
## （Control の _gui_input では二本指の同時ドラッグを受けられないため）。
## Pキーで一時停止の切り替え。タッチされたらタッチ用表示に切り替える
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_P:
		if not _finished:
			set_pause(not get_tree().paused)
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _touch_mode:
			_touch_mode = true
			_apply_touch_mode()
		_log_ev(("P" if event.pressed else "R") + str(event.index) + "@" + str(Vector2i(event.position)))
		if get_tree().paused or _finished:
			return
		if event.pressed:
			if _is_on_hud_button(event.position):
				return
			var border := get_viewport().get_visible_rect().size.x * 0.4
			if event.position.x < border and _joy_touch == -1:
				_joy_touch = event.index
				_joystick.press_at(event.position)
			elif event.position.x >= border and _look_touch == -1:
				_look_touch = event.index
				_look_last = event.position
		else:
			if event.index == _joy_touch:
				_joy_touch = -1
				_joystick.release_touch()
			elif event.index == _look_touch:
				_look_touch = -1
	elif event is InputEventScreenDrag:
		_log_ev("D" + str(event.index))
		if get_tree().paused or _finished:
			return
		if event.index == _joy_touch:
			_joystick.drag_to(event.position)
		elif event.index == _look_touch:
			# 移動量は event.relative を使わず、指の現在位置と前回位置の差分で出す。
			# Web実機では二本指のとき relative が他方の指と混ざって壊れるため
			var d: Vector2 = event.position - _look_last
			_look_last = event.position
			if d.length() > 80.0:
				d = d.normalized() * 80.0
			_player.apply_look(d, 0.005)
		elif _joy_touch == -1 and event.position.x < get_viewport().get_visible_rect().size.x * 0.4:
			# 押下を取りこぼした指はドラッグから割り当て直す（実機対策）
			_joy_touch = event.index
			_joystick.press_at(event.position)
		elif _look_touch == -1 and event.position.x >= get_viewport().get_visible_rect().size.x * 0.4 and not _is_on_hud_button(event.position):
			_look_touch = event.index
			_look_last = event.position


## 診断用: 直近の入力イベントを短く記録する
func _log_ev(s: String) -> void:
	_ev_log.append(s)
	while _ev_log.size() > 14:
		_ev_log.pop_front()


## ボタンの上のタッチはボタン操作として扱い、移動・視点に割り当てない
func _is_on_hud_button(pos: Vector2) -> bool:
	for b in [_sprint_btn, _light_btn, _pause_btn]:
		if b != null and b.visible and b.get_global_rect().has_point(pos):
			return true
	return false


## スマホ/パソコンでHUDの出し分けをする
func _apply_touch_mode() -> void:
	_joystick.visible = _touch_mode
	_light_btn.visible = _touch_mode
	_sprint_btn.visible = _touch_mode
	if _touch_mode:
		_help_label.text = "左側タッチ: 移動スティック　右側ドラッグ: 視点　横画面がおすすめ"
		_pc_prompt.visible = false
	else:
		_help_label.text = "WASD: 移動　マウス: 視点　Shift: ダッシュ　F: ライト　P: 一時停止"


func set_pause(v: bool) -> void:
	if v:
		_joy_touch = -1
		_look_touch = -1
		_joystick.release_touch()
	get_tree().paused = v
	_pause_layer.visible = v
	if v:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## 一時停止メニュー（再開 / 最初から / 視点の速さ）
func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	add_child(_pause_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(dim)
	var title := Label.new()
	title.text = "一時停止中"
	title.add_theme_font_override("font", FONT)
	title.add_theme_font_size_override("font_size", 40)
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.position = Vector2(-160, -190)
	title.size = Vector2(320, 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_layer.add_child(title)
	var resume := Button.new()
	resume.text = "つづける"
	resume.add_theme_font_override("font", FONT)
	resume.add_theme_font_size_override("font_size", 24)
	resume.set_anchors_preset(Control.PRESET_CENTER)
	resume.position = Vector2(-120, -100)
	resume.size = Vector2(240, 56)
	resume.focus_mode = Control.FOCUS_NONE
	resume.pressed.connect(func() -> void: set_pause(false))
	_pause_layer.add_child(resume)
	var restart := Button.new()
	restart.text = "最初から"
	restart.add_theme_font_override("font", FONT)
	restart.add_theme_font_size_override("font_size", 24)
	restart.set_anchors_preset(Control.PRESET_CENTER)
	restart.position = Vector2(-120, -28)
	restart.size = Vector2(240, 56)
	restart.focus_mode = Control.FOCUS_NONE
	restart.pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	_pause_layer.add_child(restart)
	_sens_label = Label.new()
	_sens_label.text = "視点の速さ ×1.0"
	_sens_label.add_theme_font_override("font", FONT)
	_sens_label.add_theme_font_size_override("font_size", 20)
	_sens_label.set_anchors_preset(Control.PRESET_CENTER)
	_sens_label.position = Vector2(-160, 52)
	_sens_label.size = Vector2(320, 32)
	_sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_layer.add_child(_sens_label)
	var slider: Control = SensSlider.new()
	slider.set_anchors_preset(Control.PRESET_CENTER)
	slider.position = Vector2(-160, 86)
	slider.size = Vector2(320, 44)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v: float) -> void:
		_player.look_scale = v
		_sens_label.text = "視点の速さ ×%.1f" % v
	)
	_pause_layer.add_child(slider)
	var dbg := Button.new()
	dbg.text = "入力デバッグ表示: OFF"
	dbg.add_theme_font_override("font", FONT)
	dbg.add_theme_font_size_override("font_size", 20)
	dbg.set_anchors_preset(Control.PRESET_CENTER)
	dbg.position = Vector2(-160, 150)
	dbg.size = Vector2(320, 48)
	dbg.focus_mode = Control.FOCUS_NONE
	dbg.pressed.connect(func() -> void:
		_debug = not _debug
		_debug_label.visible = _debug
		dbg.text = "入力デバッグ表示: ON" if _debug else "入力デバッグ表示: OFF"
	)
	_pause_layer.add_child(dbg)
