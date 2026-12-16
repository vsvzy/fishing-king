class_name World
extends Node3D
## SpotData 로부터 낚시터를 만든다. 레이아웃은 공통:
##   z > 0 : 땅 (높이 0.3)  /  z < 0 : 물 (수면 0)  /  x≈0 에 물 쪽으로 뻗은 부두
## 상점 가판대와 이동 표지판이 있고, 낮/밤·비를 표현한다.

const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const LAND_Y := 0.3
const DOCK_Y := 0.6
const DOCK_HALF_W := 1.5
const DOCK_LEN := 12.0
const SHOP_POS := Vector3(8, LAND_Y, 5)
const SIGN_POS := Vector3(-8, LAND_Y, 5)
const INTERACT_RANGE := 3.0

var spot: SpotData
var spawn_point := Vector3(0, 1.0, 6)

var _content: Node3D
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _rain: GPUParticles3D
var _lanterns: Array[OmniLight3D] = []


func _ready() -> void:
	_build_static()


func _process(_delta: float) -> void:
	_update_lighting()
	Sfx.update_ambience(GameState.is_night(), GameState.is_raining())
	if _rain:
		_rain.emitting = GameState.is_raining()
		var cam := get_viewport().get_camera_3d()
		if cam:
			_rain.global_position = cam.global_position + Vector3(0, 8, 0)


# ------------------------------------------------------------------ 공용

## 환경/조명/비 (낚시터가 바뀌어도 유지)
func _build_static() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_density = 0.004
	_env.glow_enabled = true
	_env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)
	_moon = DirectionalLight3D.new()
	_moon.light_color = Color(0.55, 0.65, 1.0)
	_moon.rotation_degrees = Vector3(-50, 140, 0)
	add_child(_moon)

	_rain = GPUParticles3D.new()
	_rain.amount = 1500
	_rain.lifetime = 1.2
	_rain.visibility_aabb = AABB(Vector3(-25, -20, -25), Vector3(50, 30, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 1, 20)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 14.0
	pm.initial_velocity_max = 18.0
	pm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.35, 0.015)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.75, 0.8, 0.9, 0.5)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = drop_mat
	_rain.draw_pass_1 = drop
	_rain.emitting = false
	add_child(_rain)


func build(new_spot: SpotData) -> void:
	spot = new_spot
	if _content:
		_content.queue_free()
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_lanterns.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot.id)

	# 땅
	var ground_mat := _mat(spot.ground_color, 0.95)
	_box(Vector3(160, 2, 70), Vector3(0, LAND_Y - 1.0, 35), ground_mat, true)
	# 물 바닥 (멀리 보이는 경계용)
	_box(Vector3(220, 1, 160), Vector3(0, -5, -80), _mat(spot.water_color.darkened(0.6), 1.0), false)
	# 물
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(220, 160)
	plane.subdivide_width = 110
	plane.subdivide_depth = 80
	water.mesh = plane
	water.position = Vector3(0, 0, -78)
	var wmat := ShaderMaterial.new()
	wmat.shader = WATER_SHADER
	wmat.set_shader_parameter("water_color", spot.water_color)
	wmat.set_shader_parameter("flow_speed", 0.6 if spot.flowing_water else 0.0)
	water.material_override = wmat
	_content.add_child(water)
	# 멀리 보이는 건너편 언덕
	_box(Vector3(220, 6, 10), Vector3(0, 1.0, -150), _mat(spot.ground_color.darkened(0.3), 1.0), false)

	_build_dock()
	_build_invisible_walls()
	_build_vegetation(rng)
	_build_shop()
	_build_signpost()

	spawn_point = Vector3(0, LAND_Y + 1.0, 6)
	_update_lighting()


func _build_dock() -> void:
	var wood := _mat(Color(0.45, 0.32, 0.2), 0.85)
	_box(Vector3(DOCK_HALF_W * 2, 0.25, DOCK_LEN + 1.0), Vector3(0, DOCK_Y - 0.125, -DOCK_LEN / 2 + 0.5), wood, true)
	# 땅에서 부두로 올라가는 경사로
	var ramp := _box(Vector3(DOCK_HALF_W * 2, 0.2, 2.2), Vector3(0, (LAND_Y + DOCK_Y) / 2 - 0.1, 1.8), wood, true)
	ramp.rotation_degrees.x = 8.0
	var post_mat := _mat(Color(0.32, 0.22, 0.14), 0.9)
	for z in [-2.0, -6.0, -10.0, -DOCK_LEN + 0.2]:
		for x in [-DOCK_HALF_W + 0.1, DOCK_HALF_W - 0.1]:
			var post := CylinderMesh.new()
			post.top_radius = 0.12
			post.bottom_radius = 0.12
			post.height = 3.0
			var mi := MeshInstance3D.new()
			mi.mesh = post
			mi.material_override = post_mat
			mi.position = Vector3(x, DOCK_Y - 1.2, z)
			_content.add_child(mi)
	# 부두 끝 랜턴
	_add_lantern(Vector3(DOCK_HALF_W - 0.1, DOCK_Y, -DOCK_LEN + 0.3))
	_add_lantern(Vector3(-DOCK_HALF_W + 0.1, DOCK_Y, -DOCK_LEN + 0.3))


func _build_invisible_walls() -> void:
	var walls := [
		# 물가: 부두 양옆
		[Vector3(78, 4, 0.4), Vector3(-DOCK_HALF_W - 39 - 0.05, 2, -0.3)],
		[Vector3(78, 4, 0.4), Vector3(DOCK_HALF_W + 39 + 0.05, 2, -0.3)],
		# 부두 난간
		[Vector3(0.2, 4, DOCK_LEN), Vector3(-DOCK_HALF_W - 0.1, 2, -DOCK_LEN / 2)],
		[Vector3(0.2, 4, DOCK_LEN), Vector3(DOCK_HALF_W + 0.1, 2, -DOCK_LEN / 2)],
		[Vector3(DOCK_HALF_W * 2 + 0.4, 4, 0.2), Vector3(0, 2, -DOCK_LEN - 0.1)],
		# 맵 경계
		[Vector3(160, 8, 0.4), Vector3(0, 4, 55)],
		[Vector3(0.4, 8, 70), Vector3(-60, 4, 25)],
		[Vector3(0.4, 8, 70), Vector3(60, 4, 25)],
	]
	for w in walls:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = w[0]
		cs.shape = shape
		body.add_child(cs)
		body.position = w[1]
		_content.add_child(body)


func _build_vegetation(rng: RandomNumberGenerator) -> void:
	var trunk_mat := _mat(Color(0.38, 0.27, 0.18), 1.0)
	var leaf_mat := _mat(spot.foliage_color, 0.9)
	var rock_mat := _mat(Color(0.45, 0.45, 0.47), 1.0)
	for i in 70:
		var p := Vector3(rng.randf_range(-58, 58), LAND_Y, rng.randf_range(4, 52))
		if absf(p.x) < 4.0 and p.z < 14.0:
			continue   # 부두 앞 길은 비워둔다
		if p.distance_to(SHOP_POS) < 4.0 or p.distance_to(SIGN_POS) < 3.0:
			continue
		var tree := Node3D.new()
		tree.position = p
		var s := rng.randf_range(0.8, 1.5)
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.15 * s
		tm.bottom_radius = 0.25 * s
		tm.height = (4.0 if spot.beach else 2.2) * s
		trunk.mesh = tm
		trunk.material_override = trunk_mat
		trunk.position.y = tm.height / 2
		tree.add_child(trunk)
		var leaf := MeshInstance3D.new()
		if spot.beach:
			var lm := SphereMesh.new()
			lm.radius = 1.3 * s
			lm.height = 0.8 * s
			leaf.mesh = lm
		else:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 1.3 * s
			cm.height = 3.0 * s
			leaf.mesh = cm
		leaf.material_override = leaf_mat
		leaf.position.y = tm.height + (0.0 if spot.beach else 1.2 * s)
		tree.add_child(leaf)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.3 * s
		cyl.height = 4.0
		cs.shape = cyl
		cs.position.y = 2.0
		body.add_child(cs)
		tree.add_child(body)
		_content.add_child(tree)
	# 물가 바위
	for i in 14:
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := rng.randf_range(0.3, 0.9)
		sm.radius = r
		sm.height = r * 1.2
		rock.mesh = sm
		rock.material_override = rock_mat
		var x := rng.randf_range(4, 50) * (1 if rng.randf() < 0.5 else -1)
		rock.position = Vector3(x, LAND_Y, rng.randf_range(0.3, 2.5))
		_content.add_child(rock)


func _build_shop() -> void:
	var root := Node3D.new()
	root.position = SHOP_POS
	_content.add_child(root)
	_box(Vector3(3, 1.1, 1.4), Vector3(0, 0.55, 0), _mat(Color(0.55, 0.38, 0.22), 0.9), true, root)
	_box(Vector3(3.4, 0.12, 2.0), Vector3(0, 2.4, 0.1), _mat(Color(0.8, 0.2, 0.2), 0.8), false, root)
	for x in [-1.4, 1.4]:
		_box(Vector3(0.12, 2.4, 0.12), Vector3(x, 1.2, 0.6), _mat(Color(0.4, 0.28, 0.16), 0.9), false, root)
	# 진열된 물고기 장식
	var deco := FishDatabase.get_fish("carp")
	if deco:
		var m := FishModel.build(deco, 0.5)
		m.position = Vector3(0, 1.25, 0)
		root.add_child(m)
	_label3d("상점", Vector3(0, 3.0, 0), root)


func _build_signpost() -> void:
	var root := Node3D.new()
	root.position = SIGN_POS
	_content.add_child(root)
	_box(Vector3(0.15, 2.2, 0.15), Vector3(0, 1.1, 0), _mat(Color(0.4, 0.28, 0.16), 0.9), true, root)
	_box(Vector3(1.6, 0.5, 0.08), Vector3(0, 1.9, 0), _mat(Color(0.6, 0.45, 0.28), 0.9), false, root)
	_label3d("낚시터 이동", Vector3(0, 2.7, 0), root)


func _add_lantern(pos: Vector3) -> void:
	_box(Vector3(0.08, 1.2, 0.08), pos + Vector3(0, 0.6, 0), _mat(Color(0.2, 0.2, 0.2), 0.8), false)
	var glow := _mat(Color(1.0, 0.8, 0.4), 0.5)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.75, 0.35)
	glow.emission_energy_multiplier = 2.0
	_box(Vector3(0.22, 0.25, 0.22), pos + Vector3(0, 1.3, 0), glow, false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.omni_range = 9.0
	light.position = pos + Vector3(0, 1.3, 0)
	_content.add_child(light)
	_lanterns.append(light)


# ------------------------------------------------------------------ 낮/밤

func _update_lighting() -> void:
	if spot == null:
		return
	var night := GameState.is_night()
	var h := GameState.hour
	# 해: 6시 동쪽 → 12시 머리 위 → 18시 서쪽
	var day_t := clampf((h - 6.0) / 12.0, 0.0, 1.0)
	var elevation := sin(day_t * PI)
	_sun.rotation_degrees = Vector3(-lerpf(5.0, 70.0, elevation), lerpf(-80.0, 80.0, day_t), 0)
	var sun_energy := 0.0 if night else clampf(elevation * 1.6, 0.15, 1.2)
	var rain := GameState.is_raining()
	if rain:
		sun_energy *= 0.45
	_sun.light_energy = sun_energy
	_sun.light_color = Color(1.0, 0.85, 0.7).lerp(Color(1, 0.98, 0.95), elevation)
	_moon.light_energy = 0.35 if night else 0.0
	_moon.visible = night

	var top: Color
	var horizon: Color
	if night:
		top = Color(0.02, 0.03, 0.1)
		horizon = Color(0.08, 0.08, 0.2)
		if spot.always_night:
			horizon = Color(0.15, 0.1, 0.3)
	else:
		top = Color(0.25, 0.5, 0.9).lerp(Color(0.35, 0.3, 0.55), 1.0 - elevation)
		horizon = Color(0.7, 0.8, 0.95).lerp(Color(1.0, 0.6, 0.4), clampf(1.0 - elevation * 2.0, 0.0, 1.0))
	if rain:
		top = top.lerp(Color(0.35, 0.37, 0.4), 0.7 if not night else 0.3)
		horizon = horizon.lerp(Color(0.45, 0.47, 0.5), 0.7 if not night else 0.3)
	_sky_mat.sky_top_color = top
	_sky_mat.sky_horizon_color = horizon
	_sky_mat.ground_horizon_color = horizon
	_sky_mat.ground_bottom_color = top.darkened(0.5)
	_env.ambient_light_energy = 0.35 if night else 1.0
	_env.fog_light_color = horizon
	_env.fog_density = (0.012 if rain else 0.004)
	for l in _lanterns:
		l.light_energy = 1.6 if night else 0.0


# ------------------------------------------------------------------ 질의

## 해당 지점이 낚싯대를 던질 수 있는 물인지
func is_water(p: Vector3) -> bool:
	if p.z > -0.8 or p.z < -140.0 or absf(p.x) > 100.0:
		return false
	if absf(p.x) < DOCK_HALF_W + 0.3 and p.z > -DOCK_LEN - 0.3:
		return false   # 부두 위
	return true


## 낚시를 시작할 수 있는 위치인지 (물가 또는 부두 위)
func can_fish_from(p: Vector3) -> bool:
	if absf(p.x) < DOCK_HALF_W + 0.2 and p.z < 0.5:
		return true
	return p.z < 1.6


## 근처 상호작용 대상: "shop" / "travel" / "fish" / ""
func interaction_at(p: Vector3) -> String:
	var flat := Vector3(p.x, LAND_Y, p.z)
	if flat.distance_to(SHOP_POS) < INTERACT_RANGE:
		return "shop"
	if flat.distance_to(SIGN_POS) < INTERACT_RANGE:
		return "travel"
	if can_fish_from(p):
		return "fish"
	return ""


# ------------------------------------------------------------------ 헬퍼

func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, collide: bool, parent: Node3D = null) -> Node3D:
	var target: Node3D = parent if parent else _content
	var node: Node3D
	if collide:
		node = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		node.add_child(cs)
	else:
		node = Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	node.add_child(mi)
	node.position = pos
	target.add_child(node)
	return node


func _label3d(text: String, pos: Vector3, parent: Node3D) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 12
	l.position = pos
	l.no_depth_test = false
	parent.add_child(l)
