class_name HumanModel
extends Node3D
## 코드로 만드는 사람 모양 캐릭터 (외부 모델 파일 없음).
## 관절(골반·가슴·목·어깨·팔꿈치·엉덩이·무릎)이 있는 계층 구조라서
## 걷기/달리기/점프/숨쉬기/눈 깜빡임을 코드로 움직이고, 팔은 2관절 IK 로 낚싯대를 실제로 잡는다.
## 앞쪽은 -Z.

const SKIN := Color(0.94, 0.74, 0.6)
const SKIN_SHADE := Color(0.84, 0.62, 0.5)
const HAIR := Color(0.18, 0.12, 0.08)
const SHIRT := Color(0.24, 0.42, 0.68)
const VEST := Color(0.55, 0.52, 0.36)
const VEST_DARK := Color(0.42, 0.4, 0.27)
const PANTS := Color(0.22, 0.26, 0.34)
const BOOTS := Color(0.32, 0.2, 0.12)
const SOLE := Color(0.12, 0.1, 0.09)
const HAT := Color(0.88, 0.74, 0.42)
const HAT_BAND := Color(0.6, 0.15, 0.12)

## 팔 길이: 위팔(어깨→팔꿈치), 아래팔(팔꿈치→손바닥 중심)
const UPPER_ARM := 0.3
const FOREARM := 0.31
const THIGH := 0.45
const SHIN := 0.44
const HIP_Y := 0.92

var hips: Node3D
var chest: Node3D
var head: Node3D
var shoulders: Array[Node3D] = []   # [왼쪽, 오른쪽]
var elbows: Array[Node3D] = []
var hands: Array[Node3D] = []
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []

var _eyes: Array[Node3D] = []
var _mats := {}
var _phase := 0.0
var _amp := 0.0
var _air := 0.0
var _t := 0.0
var _blink_t := 2.5
var _lean := 0.0


func _init() -> void:
	name = "Model"
	_build()


# ------------------------------------------------------------------ 만들기

func _build() -> void:
	hips = _joint(self, Vector3(0, HIP_Y, 0))
	# 골반(바지) + 벨트
	_mesh(hips, _capsule(0.15, 0.34), "pants", Vector3(0, 0.02, 0), Vector3(1.2, 1, 0.85))
	var belt := _mesh(hips, _cyl(0.158, 0.158, 0.05), "sole", Vector3(0, 0.12, 0), Vector3(1.2, 1, 0.86))
	belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(hips, _box(Vector3(0.07, 0.05, 0.02)), "metal", Vector3(0, 0.12, -0.137))

	chest = _joint(hips, Vector3(0, 0.1, 0))
	# 셔츠 몸통
	_mesh(chest, _capsule(0.165, 0.58), "shirt", Vector3(0, 0.27, 0), Vector3(1.22, 1, 0.82))
	# 낚시 조끼: 셔츠보다 살짝 큰 둥근 몸통, 앞 가운데는 열려서 셔츠가 보인다
	_mesh(chest, _cyl(0.172, 0.165, 0.42), "vest", Vector3(0, 0.245, 0.004), Vector3(1.24, 1, 0.88))
	_mesh(chest, _box(Vector3(0.055, 0.4, 0.02)), "shirt", Vector3(0, 0.25, -0.153))
	for s in [-1, 1]:
		# 가슴/배 주머니 + 덮개
		_mesh(chest, _box(Vector3(0.085, 0.075, 0.03)), "vest_dark", Vector3(0.1 * s, 0.31, -0.152))
		_mesh(chest, _box(Vector3(0.09, 0.02, 0.034)), "vest", Vector3(0.1 * s, 0.35, -0.155))
		_mesh(chest, _box(Vector3(0.095, 0.085, 0.03)), "vest_dark", Vector3(0.1 * s, 0.13, -0.152))
	# 셔츠 깃
	_mesh(chest, _cyl(0.075, 0.09, 0.06), "shirt", Vector3(0, 0.53, 0))
	# 목
	_mesh(chest, _cyl(0.052, 0.058, 0.1), "skin", Vector3(0, 0.565, 0))

	head = _joint(chest, Vector3(0, 0.6, 0))
	head.scale = Vector3.ONE * 1.08
	_build_head()

	for side in [-1, 1]:
		_build_arm(side)
		_build_leg(side)


func _build_head() -> void:
	# 얼굴: 살짝 세로로 긴 구 + 턱
	_mesh(head, _sphere(0.115), "skin", Vector3(0, 0.12, 0), Vector3(0.9, 1.06, 0.98))
	_mesh(head, _sphere(0.075), "skin", Vector3(0, 0.055, -0.035), Vector3(1.0, 0.8, 1.0))
	# 귀
	for s in [-1, 1]:
		_mesh(head, _sphere(0.028), "skin_shade", Vector3(0.105 * s, 0.115, 0.005), Vector3(0.45, 1.0, 0.75))
	# 코
	_mesh(head, _sphere(0.016), "skin_shade", Vector3(0, 0.104, -0.108), Vector3(0.8, 1.2, 0.9))
	# 눈 (흰자 + 눈동자). 깜빡일 때 y 스케일을 줄인다
	for s in [-1, 1]:
		var eye := _joint(head, Vector3(0.04 * s, 0.135, -0.093))
		_mesh(eye, _sphere(0.019), "eye_white", Vector3.ZERO, Vector3(1.1, 0.85, 0.5))
		_mesh(eye, _sphere(0.0105), "pupil", Vector3(0, -0.001, -0.008), Vector3(1, 1, 0.5))
		_eyes.append(eye)
		# 눈썹
		var brow := _mesh(head, _box(Vector3(0.042, 0.009, 0.012)), "hair", Vector3(0.042 * s, 0.167, -0.1))
		brow.rotation.z = -0.12 * s
		# 볼 (살짝 붉게)
		_mesh(head, _sphere(0.02), "cheek", Vector3(0.062 * s, 0.09, -0.083), Vector3(1, 0.7, 0.4))
	# 입
	_mesh(head, _box(Vector3(0.036, 0.007, 0.01)), "mouth", Vector3(0, 0.062, -0.11))
	# 머리카락: 뒤통수·옆머리 + 앞머리
	_mesh(head, _sphere(0.118), "hair", Vector3(0, 0.135, 0.018), Vector3(0.95, 1.04, 0.98))
	_mesh(head, _box(Vector3(0.17, 0.035, 0.05)), "hair", Vector3(0, 0.205, -0.082)).rotation.x = 0.35
	for s in [-1, 1]:
		_mesh(head, _capsule(0.012, 0.06), "hair", Vector3(0.098 * s, 0.12, -0.035))
	# 밀짚모자: 챙 + 꼭대기 + 띠
	_mesh(head, _cyl(0.24, 0.25, 0.018), "hat", Vector3(0, 0.215, 0)).rotation.x = -0.06
	_mesh(head, _cyl(0.105, 0.125, 0.11), "hat", Vector3(0, 0.27, 0.004))
	_mesh(head, _cyl(0.127, 0.127, 0.03), "hat_band", Vector3(0, 0.24, 0.004))


func _build_arm(side: int) -> void:
	var sh := _joint(chest, Vector3(0.205 * side, 0.47, 0.0))
	# 어깨 둥글게
	_mesh(sh, _sphere(0.06), "shirt", Vector3(0, -0.015, 0))
	_mesh(sh, _capsule(0.056, UPPER_ARM + 0.06), "shirt", Vector3(0, -UPPER_ARM * 0.5, 0))
	var el := _joint(sh, Vector3(0, -UPPER_ARM, 0))
	# 걷어 올린 소매 + 아래팔(맨살)
	_mesh(el, _cyl(0.058, 0.058, 0.07), "shirt", Vector3(0, -0.02, 0))
	_mesh(el, _capsule(0.045, 0.27), "skin", Vector3(0, -0.13, 0))
	var hand := _joint(el, Vector3(0, -FOREARM, 0))
	# 손: 손바닥 + 엄지
	_mesh(hand, _box(Vector3(0.07, 0.09, 0.035)), "skin", Vector3(0, 0.0, 0))
	_mesh(hand, _capsule(0.016, 0.06), "skin", Vector3(-0.036 * side, 0.015, -0.015)).rotation.z = 0.5 * side
	_mesh(hand, _capsule(0.03, 0.07), "skin", Vector3(0, -0.05, -0.008)).scale = Vector3(1.1, 1, 0.6)
	shoulders.append(sh)
	elbows.append(el)
	hands.append(hand)


func _build_leg(side: int) -> void:
	var th := _joint(hips, Vector3(0.1 * side, 0.0, 0))
	_mesh(th, _capsule(0.078, THIGH + 0.06), "pants", Vector3(0, -THIGH * 0.5, 0))
	var kn := _joint(th, Vector3(0, -THIGH, 0))
	_mesh(kn, _capsule(0.066, SHIN - 0.08), "pants", Vector3(0, -SHIN * 0.42, 0))
	# 장화: 발목 + 발 + 밑창
	_mesh(kn, _cyl(0.07, 0.072, 0.16), "boots", Vector3(0, -SHIN + 0.1, 0))
	_mesh(kn, _box(Vector3(0.11, 0.08, 0.23)), "boots", Vector3(0, -SHIN + 0.02, -0.045))
	_mesh(kn, _box(Vector3(0.115, 0.022, 0.24)), "sole", Vector3(0, -SHIN - 0.025, -0.045))
	thighs.append(th)
	knees.append(kn)


# ------------------------------------------------------------------ 움직이기

## 매 프레임 호출. speed = 수평 속도(m/s), rod_grip/rod_butt = 손이 잡을 낚싯대 지점(없으면 null)
func animate(delta: float, speed: float, on_floor: bool, fishing: bool, rod_grip: Node3D, rod_butt: Node3D) -> void:
	_t += delta
	var target_amp := clampf(speed / 7.5, 0.0, 1.0) if on_floor else 0.0
	_amp = lerpf(_amp, target_amp, 10.0 * delta)
	_air = lerpf(_air, 0.0 if on_floor else 1.0, 12.0 * delta)
	_phase += delta * (4.0 + speed * 1.15) * (1.0 if _amp > 0.02 else 0.0)

	# 다리: 앞뒤로 흔들고, 뒤로 갈 때 무릎을 굽힌다
	for i in 2:
		var ph := _phase + PI * i
		var swing := sin(ph) * 0.75 * _amp
		var bend := maxf(0.0, -cos(ph)) * 1.1 * _amp + 0.05
		thighs[i].rotation.x = lerpf(swing, 0.55, _air)
		knees[i].rotation.x = -lerpf(bend, 0.9, _air)

	# 골반 위아래 + 숨쉬기
	var bob := absf(sin(_phase)) * 0.045 * _amp
	var breath := sin(_t * 1.7) * 0.006
	hips.position.y = HIP_Y + bob - 0.02 * _amp - 0.06 * _air * 0.5
	hips.rotation.y = sin(_phase) * 0.12 * _amp
	_lean = lerpf(_lean, (0.1 if fishing else 0.0) + 0.12 * _amp, 6.0 * delta)
	chest.rotation.x = -_lean
	chest.rotation.y = -hips.rotation.y * 1.4
	chest.position.y = 0.1 + breath
	# 머리는 몸이 흔들려도 앞을 본다 + 가끔 두리번
	head.rotation.x = _lean * 0.7 + sin(_t * 0.37) * 0.04
	head.rotation.y = -chest.rotation.y * 0.8 + sin(_t * 0.23) * 0.12 * (1.0 - _amp)

	_blink(delta)

	# 오른손은 항상 낚싯대 손잡이, 왼손은 낚시 중엔 손잡이 끝, 걸을 땐 팔 흔들기
	if rod_grip:
		_ik_arm(1, rod_grip.global_position, Vector3(0.6, -1.0, 0.5))
	if fishing and rod_butt:
		_ik_arm(0, rod_butt.global_position, Vector3(-0.6, -1.0, 0.4))
	else:
		var arm_swing := -sin(_phase) * 0.7 * _amp
		shoulders[0].rotation = Vector3(arm_swing + 0.05, 0, -0.12 - 0.3 * _air)
		elbows[0].rotation = Vector3(0.25 + 0.45 * _amp + 0.6 * _air, 0, 0)


func _blink(delta: float) -> void:
	_blink_t -= delta
	var open := 1.0
	if _blink_t < 0.0:
		open = clampf(absf(_blink_t + 0.07) / 0.07, 0.08, 1.0)
		if _blink_t < -0.14:
			_blink_t = randf_range(2.0, 5.0)
	for e in _eyes:
		e.scale.y = open


## 2관절 IK: 어깨→팔꿈치→손이 target 에 닿도록. pole_local = 팔꿈치가 향할 방향 (모델 기준)
func _ik_arm(i: int, target: Vector3, pole_local: Vector3) -> void:
	var sh := shoulders[i]
	var s := sh.global_position
	var to := target - s
	var dist := clampf(to.length(), 0.08, UPPER_ARM + FOREARM - 0.002)
	var dir := to.normalized()
	var pole := (global_basis * pole_local).normalized()
	var axis := dir.cross(pole)
	if axis.length_squared() < 0.0001:
		axis = global_basis.x
	axis = axis.normalized()
	# 코사인 법칙: 어깨에서 위팔이 목표 방향과 이루는 각
	var cos_a := (UPPER_ARM * UPPER_ARM + dist * dist - FOREARM * FOREARM) / (2.0 * UPPER_ARM * dist)
	var a := acos(clampf(cos_a, -1.0, 1.0))
	var upper := dir.rotated(axis, a)
	var elbow_pos := s + upper * UPPER_ARM
	var lower := (s + dir * dist - elbow_pos).normalized()
	sh.global_basis = _down_basis(upper, axis)
	elbows[i].global_basis = _down_basis(lower, axis)
	hands[i].rotation = Vector3(0.3, 0, 0)


## -Y 축이 v 를 향하는 회전. x 축은 굽힘 축
static func _down_basis(v: Vector3, x_axis: Vector3) -> Basis:
	var y := -v
	var z := x_axis.cross(y).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


# ------------------------------------------------------------------ 헬퍼

func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var colors := {
		"skin": SKIN, "skin_shade": SKIN_SHADE, "hair": HAIR, "shirt": SHIRT, "vest": VEST,
		"vest_dark": VEST_DARK, "pants": PANTS, "boots": BOOTS, "sole": SOLE, "hat": HAT,
		"hat_band": HAT_BAND, "eye_white": Color(0.97, 0.97, 0.95), "pupil": Color(0.08, 0.06, 0.05),
		"mouth": Color(0.62, 0.3, 0.28), "cheek": Color(0.95, 0.6, 0.55), "metal": Color(0.75, 0.72, 0.6),
	}
	var m := StandardMaterial3D.new()
	m.albedo_color = colors.get(key, Color.MAGENTA)
	m.roughness = 0.85
	match key:
		"skin", "skin_shade", "cheek":
			m.roughness = 0.6
			m.rim_enabled = true      # 피부 가장자리에 은은한 빛 → 덜 플라스틱 같게
			m.rim = 0.25
			m.rim_tint = 0.6
		"eye_white", "pupil":
			m.roughness = 0.15
		"metal":
			m.metallic = 0.8
			m.roughness = 0.35
		"hair":
			m.roughness = 0.7
	_mats[key] = m
	return m


func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _mesh(parent: Node3D, mesh: Mesh, mat_key: String, pos: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(mat_key)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 24
	c.rings = 8
	return c


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 24
	s.rings = 12
	return s


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 24
	return c


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b
