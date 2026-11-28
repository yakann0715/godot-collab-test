extends CharacterBody3D
## 一人称プレイヤー（変更メモ: 新規作成）。
## 移動: WASD/矢印キー + 画面左下のスティック（スマホ用）。
## 視点: マウス（クリックで掴む）+ 画面ドラッグ。Shiftでダッシュ（スタミナ制）。
## 懐中電灯はカメラに付けた SpotLight3D。FキーかHUDボタンでON/OFF。
## 追跡者が近いときは world 側から flicker_target を差し込まれ、ライトが明滅する。

var walk_speed := 4.3
var sprint_speed := 6.8
var external_move := Vector2.ZERO  # スティック入力（world が毎フレーム入れる）
var external_sprint := false  # ダッシュボタン（world のHUDが入れる）
var flicker_target := false  # 追跡者が近いと true になり、ライトが明滅する

var _gravity := 12.0
var _pitch := 0.0
var _stamina := 1.0
var _stamina_lock := false
var _bob_t := 0.0
var _light_on := true
var _look_touch := -1

var _head: Node3D
var _camera: Camera3D
var _spot: SpotLight3D


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	_head = Node3D.new()
	_head.position.y = 1.55
	add_child(_head)
	_camera = Camera3D.new()
	_camera.fov = 72.0
	_head.add_child(_camera)
	# 懐中電灯（スポットライト）
	_spot = SpotLight3D.new()
	_spot.light_color = Color(1.0, 0.95, 0.84)
	_spot.light_energy = 3.2
	_spot.spot_range = 20.0
	_spot.spot_angle = 30.0
	_spot.shadow_enabled = true
	_camera.add_child(_spot)
	# 手元をほんのり照らす補助ライト
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.97, 0.9)
	fill.light_energy = 0.35
	fill.omni_range = 3.0
	_camera.add_child(fill)
	floor_snap_length = 0.3


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0022)
		_pitch = clampf(_pitch - event.relative.y * 0.0022, -1.35, 1.35)
		_head.rotation.x = _pitch
	if event is InputEventScreenTouch:
		# 視点用タッチの取り合い: 画面右側で始めたタッチだけを視点に使う
		# （左側のスティック操作と混ざらないようにする）
		if event.pressed and _look_touch == -1:
			if event.position.x > get_viewport().get_visible_rect().size.x * 0.35:
				_look_touch = event.index
		elif not event.pressed and event.index == _look_touch:
			_look_touch = -1
	if event is InputEventScreenDrag and event.index == _look_touch:
		rotate_y(-event.relative.x * 0.005)
		_pitch = clampf(_pitch - event.relative.y * 0.005, -1.35, 1.35)
		_head.rotation.x = _pitch
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			toggle_flashlight()
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	# 追跡者が近いとライトが明滅する演出
	if _light_on and flicker_target and randf() < 0.18:
		_spot.light_energy = randf_range(0.3, 3.2)
	elif _light_on:
		_spot.light_energy = lerpf(_spot.light_energy, 3.2, delta * 18.0)


func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input_dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input_dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input_dir.x += 1.0
	input_dir += external_move
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	# ダッシュとスタミナ
	var want_sprint := Input.is_physical_key_pressed(KEY_SHIFT) or external_sprint or external_move.length() > 0.92
	var moving := input_dir.length() > 0.05
	if want_sprint and moving and not _stamina_lock:
		_stamina = maxf(_stamina - delta * 0.22, 0.0)
		if _stamina <= 0.0:
			_stamina_lock = true
	else:
		_stamina = minf(_stamina + delta * 0.16, 1.0)
		if _stamina > 0.25:
			_stamina_lock = false
	var speed := walk_speed
	if want_sprint and moving and not _stamina_lock:
		speed = sprint_speed
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.001 else Vector3.ZERO
	velocity.x = direction.x * speed * minf(input_dir.length(), 1.0)
	velocity.z = direction.z * speed * minf(input_dir.length(), 1.0)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	# 歩行時の小さな上下動（ヘッドボブ）
	var h_speed := Vector2(velocity.x, velocity.z).length()
	if h_speed > 0.3 and is_on_floor():
		_bob_t += delta * h_speed * 1.7
		_camera.position.y = sin(_bob_t * 2.0) * 0.028
		_camera.position.x = cos(_bob_t) * 0.014
	else:
		_camera.position = _camera.position.lerp(Vector3.ZERO, delta * 6.0)


func toggle_flashlight() -> void:
	_light_on = not _light_on
	_spot.visible = _light_on


func is_light_on() -> bool:
	return _light_on


func get_stamina() -> float:
	return _stamina
