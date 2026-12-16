class_name Player
extends CharacterBody3D
## 3인칭 캐릭터: WASD 이동, 마우스 시점, 낚싯대 표시.
## 낚시 중에는 이동이 막히고 카메라가 어깨 너머로 당겨진다.

const WALK_SPEED := 4.5
const SPRINT_SPEED := 7.5
const JUMP_VELOCITY := 4.5
const GRAVITY := 14.0
const MOUSE_SENS := 0.0025
const CAM_DIST_WALK := 4.5
const CAM_DIST_FISH := 4.0

var fishing_mode := false
var mouse_sensitivity := 1.0
## 근처 상호작용 대상 ("shop" / "travel" / "fish" / ""), Main 이 매 프레임 갱신
var world_interaction := ""

var model: Node3D
var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var rod_pivot: Node3D
var rod_tip: Node3D

var _rod_mesh: MeshInstance3D
var _rod_mats: Array[StandardMaterial3D] = []
var _cam_offset_target := Vector3.ZERO
var _shake := 0.0


func _ready() -> void:
	_build_body()
	_build_camera()
	_build_rod()
	GameState.rod_changed.connect(_apply_rod)
	_apply_rod(GameState.get_rod())


func _build_body() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	add_child(cs)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)

	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var shirt := _mat(Color(0.2, 0.45, 0.75))
	var pants := _mat(Color(0.25, 0.25, 0.3))
	var skin := _mat(Color(0.95, 0.78, 0.62))
	var hat := _mat(Color(0.85, 0.7, 0.3))
	_part(_capsule(0.28, 0.75), shirt, Vector3(0, 1.15, 0))
	_part(_sphere(0.2), skin, Vector3(0, 1.72, 0))
	# 밀짚모자
	var brim := CylinderMesh.new()
	brim.top_radius = 0.38
	brim.bottom_radius = 0.38
	brim.height = 0.03
	_part(brim, hat, Vector3(0, 1.85, 0))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.16
	crown.bottom_radius = 0.2
	crown.height = 0.16
	_part(crown, hat, Vector3(0, 1.93, 0))
	# 다리, 팔
	for x in [-0.12, 0.12]:
		_part(_capsule(0.11, 0.75), pants, Vector3(x, 0.4, 0))
	_part(_capsule(0.08, 0.6), shirt, Vector3(-0.36, 1.15, 0))
	var arm := _part(_capsule(0.08, 0.6), shirt, Vector3(0.33, 1.2, -0.15))
	arm.rotation_degrees.x = 50
	# 앞을 알 수 있도록 배낭
	_part(BoxMesh.new(), _mat(Color(0.45, 0.3, 0.2)), Vector3(0, 1.2, 0.25)).scale = Vector3(0.4, 0.45, 0.18)


func _build_camera() -> void:
	cam_yaw = Node3D.new()
	cam_yaw.name = "CamYaw"
	cam_yaw.top_level = true
	add_child(cam_yaw)
	cam_pitch = Node3D.new()
	cam_pitch.position.y = 1.6
	cam_pitch.rotation.x = deg_to_rad(-15)
	cam_yaw.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = CAM_DIST_WALK
	spring.margin = 0.2
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	spring.add_excluded_object(get_rid())
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70
	camera.current = true
	spring.add_child(camera)


func _build_rod() -> void:
	rod_pivot = Node3D.new()
	rod_pivot.name = "RodPivot"
	rod_pivot.position = Vector3(0.38, 1.0, -0.4)
	model.add_child(rod_pivot)
	var holder := Node3D.new()
	holder.rotation_degrees.x = 55   # 앞쪽 위로 기울임
	rod_pivot.add_child(holder)
	var length := 2.6
	_rod_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.035
	cm.height = length
	_rod_mesh.mesh = cm
	_rod_mesh.rotation_degrees.x = -90
	_rod_mesh.position.z = -length / 2
	holder.add_child(_rod_mesh)
	var rod_mat := StandardMaterial3D.new()
	_rod_mats.append(rod_mat)
	_rod_mesh.material_override = rod_mat
	# 손잡이와 릴, 장식 링
	var accent := StandardMaterial3D.new()
	_rod_mats.append(accent)
	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.045
	gm.bottom_radius = 0.05
	gm.height = 0.45
	grip.mesh = gm
	grip.rotation_degrees.x = -90
	grip.position.z = -0.1
	grip.material_override = accent
	holder.add_child(grip)
	var reel := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.07
	rm.bottom_radius = 0.07
	rm.height = 0.06
	reel.mesh = rm
	reel.rotation_degrees.z = 90
	reel.position = Vector3(0, -0.08, -0.3)
	reel.material_override = accent
	holder.add_child(reel)
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.02
		tm.outer_radius = 0.035
		ring.mesh = tm
		ring.rotation_degrees.x = 90
		ring.position.z = -0.8 - i * 0.6
		ring.material_override = accent
		holder.add_child(ring)
	rod_tip = Node3D.new()
	rod_tip.name = "RodTip"
	rod_tip.position.z = -length
	holder.add_child(rod_tip)


func _apply_rod(rod: RodData) -> void:
	if rod == null:
		return
	var main := _rod_mats[0]
	main.albedo_color = rod.rod_color
	main.metallic = 0.6 if rod.tier >= 3 else 0.2
	main.roughness = 0.25 if rod.tier >= 2 else 0.6
	main.emission_enabled = rod.glow
	main.emission = rod.rod_color
	main.emission_energy_multiplier = 0.6
	var accent := _rod_mats[1]
	accent.albedo_color = rod.accent_color
	accent.metallic = 0.5
	accent.emission_enabled = rod.glow
	accent.emission = rod.accent_color
	accent.emission_energy_multiplier = 1.0


# ------------------------------------------------------------------ 입력/이동

func _unhandled_input(event: InputEvent) -> void:
	if GameState.ui_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := MOUSE_SENS * mouse_sensitivity
		cam_yaw.rotate_y(-event.relative.x * s)
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * s, deg_to_rad(-60), deg_to_rad(25))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var input := Vector2.ZERO
	if not GameState.ui_open and not fishing_mode:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
	var basis_yaw := Basis(Vector3.UP, cam_yaw.rotation.y)
	var dir := basis_yaw * Vector3(input.x, 0, input.y)
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		var target_yaw := atan2(-dir.x, -dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, speed * 8 * delta)
		velocity.z = move_toward(velocity.z, 0, speed * 8 * delta)
	if fishing_mode:
		# 낚시 중엔 카메라가 보는 방향을 바라본다
		model.rotation.y = lerp_angle(model.rotation.y, cam_yaw.rotation.y, 10.0 * delta)
	move_and_slide()


func _process(delta: float) -> void:
	cam_yaw.global_position = global_position
	var target_len := CAM_DIST_FISH if fishing_mode else CAM_DIST_WALK
	spring.spring_length = lerpf(spring.spring_length, target_len, 5.0 * delta)
	_cam_offset_target = Vector3(0.9, 0.9, 0) if fishing_mode else Vector3.ZERO
	spring.position = spring.position.lerp(_cam_offset_target, 5.0 * delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.0)
		camera.h_offset = randf_range(-1, 1) * _shake * 0.08
		camera.v_offset = randf_range(-1, 1) * _shake * 0.08
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	model.rotation.y = 0
	cam_yaw.rotation.y = 0


## 카메라가 보는 수평 방향 (캐스팅 방향)
func aim_direction() -> Vector3:
	var f := -cam_yaw.global_transform.basis.z
	f.y = 0
	return f.normalized()


# ------------------------------------------------------------------ 헬퍼

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	model.add_child(mi)
	return mi


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	return s
