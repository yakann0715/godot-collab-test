extends CharacterBody3D
## 追跡者（変更メモ: 新規作成）。
## 迷路のマス目で経路探索（AStarGrid2D）してプレイヤーを追い続ける。
## 黒い体に赤く光る目と赤いライトが目印。近づくと caught シグナルを出す。
## 鍵を取られると world 側から speed を上げられる（怒りで速くなる）。

signal caught

const MODEL_PATH := "res://assets/models/chaser.glb"
const MODEL_SCALE := 0.7
var active := false
var speed := 3.0

var _world: Node  # game_world.gd（座標変換と経路探索を持つ）
var _target: Node3D
var _astar: AStarGrid2D
var _path: Array[Vector2i] = []
var _repath := 0.0
var _caught_sent := false
var _t := 0.0
var _model: Node3D
var _body: MeshInstance3D
var _lamp: OmniLight3D


func setup(world: Node, astar: AStarGrid2D, target: Node3D) -> void:
	_world = world
	_astar = astar
	_target = target



func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 2.1
	shape.shape = capsule
	shape.position.y = 1.05
	add_child(shape)

	# 見た目: 実モデルがあれば差し替え、なければダミー形状
	if ResourceLoader.exists(MODEL_PATH):
		_model = (load(MODEL_PATH) as PackedScene).instantiate()
		_model.scale = Vector3.ONE * MODEL_SCALE
		_model.rotation.y = PI
		add_child(_model)

		_body = MeshInstance3D.new()
		add_child(_body)
	else:
		# 黒い体
		_body = MeshInstance3D.new()
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.42
		body_mesh.height = 2.2
		_body.mesh = body_mesh
		_body.position.y = 1.1
		_body.material_override = _mat(Color(0.02, 0.02, 0.03))
		add_child(_body)

		# 頭
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.27
		head_mesh.height = 0.54
		head.mesh = head_mesh
		head.position.y = 2.15
		head.material_override = _mat(Color(0.03, 0.03, 0.04))
		add_child(head)

	# 赤く光る両目（顔の正面 -Z 側）
	for side in [-0.1, 0.1]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.045
		eye_mesh.height = 0.09
		eye.mesh = eye_mesh
		eye.position = Vector3(side, 2.2, -0.23)

		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = Color(1, 0.1, 0.08)
		eye_mat.emission_enabled = true
		eye_mat.emission = Color(1, 0.08, 0.05)
		eye_mat.emission_energy_multiplier = 4.0
		eye.material_override = eye_mat

		add_child(eye)

	# 赤いライト（近づくと壁が赤く染まる）
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.16, 0.1)
	_lamp.light_energy = 1.1
	_lamp.omni_range = 6.5
	_lamp.position.y = 1.7
	add_child(_lamp)

	floor_snap_length = 0.3

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	return m


func _physics_process(delta: float) -> void:
	if not active or _target == null or _world == null:
		return
	_t += delta
	# 体をわずかに揺らし、ライトを脈打たせる
	_body.rotation.z = sin(_t * 2.3) * 0.045
	_lamp.light_energy = 1.0 + sin(_t * 7.0) * 0.25
	# 経路の再計算（0.4秒ごと）
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.4
		_recompute_path()
	var goal := _target.global_position
	if not _path.is_empty():
		var wp: Vector3 = _world.cell_to_world(_path[0].x, _path[0].y)
		wp.y = global_position.y
		if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 0.45:
			_path.pop_front()
		else:
			goal = wp
	var to_goal := Vector2(goal.x - global_position.x, goal.z - global_position.z)
	var dir := Vector3.ZERO
	if to_goal.length() > 0.05:
		dir = Vector3(to_goal.x, 0, to_goal.y).normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 12.0 * delta
	move_and_slide()
	# 進む方向を向く
	if Vector2(velocity.x, velocity.z).length() > 0.2:
		var look := global_position + Vector3(velocity.x, 0, velocity.z)
		look_at(Vector3(look.x, global_position.y, look.z), Vector3.UP)
	# 捕獲判定
	var dist := Vector2(_target.global_position.x - global_position.x, _target.global_position.z - global_position.z).length()
	if dist < 1.25 and not _caught_sent:
		_caught_sent = true
		active = false
		caught.emit()

func _process(delta: float) -> void:
	_t += delta
	# 3: 呼吸（大きさの脈打ち）と、移動中の揺れ
	if _model != null:
		var breath := 1.0 + sin(_t * 1.6) * 0.02
		_model.scale = Vector3.ONE * MODEL_SCALE * breath
		if velocity.length() > 0.1:
			_model.rotation.z = sin(_t * 5.0) * 0.03
			_model.position.y = absf(sin(_t * 5.0)) * 0.04
		else:
			_model.rotation.z = 0.0
			_model.position.y = 0.0
	# 4: 近づくほどカメラが細かく震える
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var dist := global_position.distance_to(cam.global_position)
		var prox := clampf((7.0 - dist) / 7.0, 0.0, 1.0)
		cam.h_offset = randf_range(-1.0, 1.0) * 0.04 * prox * prox
		cam.v_offset = randf_range(-1.0, 1.0) * 0.04 * prox * prox

func _recompute_path() -> void:
	var from_cell: Vector2i = _world.world_to_cell(global_position)
	var to_cell: Vector2i = _world.world_to_cell(_target.global_position)
	var ids := _astar.get_id_path(from_cell, to_cell)
	_path.clear()
	for i in range(1, ids.size()):
		_path.append(Vector2i(roundi(ids[i].x), roundi(ids[i].y)))
