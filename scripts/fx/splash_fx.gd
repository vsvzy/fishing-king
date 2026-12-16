class_name SplashFX
extends RefCounted
## 물 튀김 이펙트: 튀어 오르는 물방울(파티클) + 퍼지는 물결 링 + 하얀 거품.
## size 0.3(톡) ~ 1.0(퐁당) ~ 2.0(대물 몸부림)

static var _drop_mesh: SphereMesh
static var _drop_mat: StandardMaterial3D


static func spawn(parent: Node, pos: Vector3, size: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var at := Vector3(pos.x, 0.02, pos.z)
	_droplets(parent, at, size)
	_ring(parent, at, size, 0.0)
	if size >= 0.8:
		_ring(parent, at, size * 0.7, 0.18)   # 두 번째 물결
		_foam(parent, at, size)


static func _droplets(parent: Node, at: Vector3, size: float) -> void:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.035
		_drop_mesh.height = 0.07
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		_drop_mat = StandardMaterial3D.new()
		_drop_mat.albedo_color = Color(0.85, 0.93, 1.0, 0.85)
		_drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_drop_mat.emission_enabled = true          # 밤에도 보이도록 살짝 발광
		_drop_mat.emission = Color(0.5, 0.65, 0.8)
		_drop_mat.emission_energy_multiplier = 0.5
		_drop_mat.roughness = 0.1
		_drop_mesh.material = _drop_mat
	var p := CPUParticles3D.new()
	p.mesh = _drop_mesh
	p.amount = int(clampf(18.0 * size, 5, 70))
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.55 + 0.25 * size
	p.direction = Vector3.UP
	p.spread = 28.0 + 8.0 * size
	p.initial_velocity_min = 1.8 * sqrt(size) + 0.6
	p.initial_velocity_max = 3.6 * sqrt(size) + 0.8
	p.gravity = Vector3(0, -9.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12 * size
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4 * clampf(size, 0.8, 2.2)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = curve
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static func _ring(parent: Node, at: Vector3, size: float, delay: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.26
	tm.outer_radius = 0.32
	tm.rings = 24
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.0 if delay > 0.0 else 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = at
	ring.scale = Vector3(0.3, 0.15, 0.3) * size
	var tw := ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_property(mat, "albedo_color:a", 0.6, 0.01)
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(3.2, 0.3, 3.2) * size, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.0)
	tw.chain().tween_callback(ring.queue_free)


## 수면 위 하얀 거품 원반
static func _foam(parent: Node, at: Vector3, size: float) -> void:
	var foam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.01
	foam.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.material_override = mat
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(foam)
	foam.global_position = at + Vector3(0, 0.01, 0)
	foam.scale = Vector3.ONE * 0.4 * size
	var tw := foam.create_tween().set_parallel(true)
	tw.tween_property(foam, "scale", Vector3(1.6, 1, 1.6) * size, 0.7)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(foam.queue_free)
