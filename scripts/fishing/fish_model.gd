class_name FishModel
extends RefCounted
## 임시 물고기 3D 모델(기본 도형 조합). 나중에 실제 모델로 교체하기 쉽도록 한 곳에 모아둠.


static func build(fish: FishData, length_m: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = fish.color
	body_mat.metallic = 0.35
	body_mat.roughness = 0.35
	if fish.rarity >= FishData.Rarity.LEGENDARY:
		body_mat.emission_enabled = true
		body_mat.emission = fish.color
		body_mat.emission_energy_multiplier = 0.35
	var belly_mat := StandardMaterial3D.new()
	belly_mat.albedo_color = fish.color.lightened(0.45)
	belly_mat.roughness = 0.5
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = fish.color.darkened(0.25)
	fin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 몸통 (X축이 머리 방향)
	var body := _mesh(SphereMesh.new(), body_mat)
	body.scale = Vector3(0.5, 0.2, 0.11)
	root.add_child(body)
	var belly := _mesh(SphereMesh.new(), belly_mat)
	belly.scale = Vector3(0.42, 0.12, 0.1)
	belly.position = Vector3(0.02, -0.06, 0)
	root.add_child(belly)
	# 꼬리
	var tail_mesh := PrismMesh.new()
	tail_mesh.size = Vector3(0.28, 0.22, 0.02)
	var tail := _mesh(tail_mesh, fin_mat)
	tail.position = Vector3(-0.3, 0, 0)
	tail.rotation_degrees = Vector3(0, 0, 90)
	root.add_child(tail)
	# 등지느러미
	var dorsal_mesh := PrismMesh.new()
	dorsal_mesh.size = Vector3(0.22, 0.1, 0.015)
	var dorsal := _mesh(dorsal_mesh, fin_mat)
	dorsal.position = Vector3(0.0, 0.12, 0)
	root.add_child(dorsal)
	# 청새치는 뾰족한 주둥이
	if fish.id == "marlin":
		var bill_mesh := CylinderMesh.new()
		bill_mesh.top_radius = 0.0
		bill_mesh.bottom_radius = 0.015
		bill_mesh.height = 0.3
		var bill := _mesh(bill_mesh, fin_mat)
		bill.position = Vector3(0.38, 0.02, 0)
		bill.rotation_degrees = Vector3(0, 0, -90)
		root.add_child(bill)
	# 눈
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color.BLACK
	eye_mat.roughness = 0.1
	for z in [-1, 1]:
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.018
		eye_mesh.height = 0.036
		var eye := _mesh(eye_mesh, eye_mat)
		eye.position = Vector3(0.18, 0.035, 0.045 * z)
		root.add_child(eye)

	root.scale = Vector3.ONE * length_m * 1.7   # 기본 모델 길이 ≈ 0.59m
	return root


static func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi
