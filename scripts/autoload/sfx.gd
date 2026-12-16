extends Node
## 효과음/환경음. 외부 파일 없이 시작할 때 코드로 합성한다 (AudioStreamWAV, 22kHz 모노).
## 나중에 실제 녹음 파일로 바꾸려면 _streams[이름] 에 load("res://assets/sounds/xxx.wav") 를 넣으면 된다.
##
## 사용: Sfx.play("splash") / Sfx.set_reel(감는중, 장력) / Sfx.set_creak(장력) / Sfx.update_ambience(밤, 비)

const RATE := 22050
const POOL_SIZE := 10

var volume := 0.8:
	set(v):
		volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(0, volume <= 0.001)

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _reel: AudioStreamPlayer
var _creak: AudioStreamPlayer
var _amb_water: AudioStreamPlayer
var _amb_rain: AudioStreamPlayer
var _amb_night: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1234
	_build_streams()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_reel = _loop_player("reel")
	_creak = _loop_player("creak")
	_amb_water = _loop_player("amb_water")
	_amb_rain = _loop_player("amb_rain")
	_amb_night = _loop_player("amb_night")
	volume = volume


func _process(_delta: float) -> void:
	# 일시정지 중엔 낚시 루프음을 멈춘다
	if get_tree().paused:
		set_reel(false, 0.0)
		set_creak(0.0)


# ------------------------------------------------------------------ 재생 API

func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	var s: AudioStream = _streams.get(sound)
	if s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = s
	p.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	p.volume_db = volume_db
	p.play()


## 릴 감는 소리: 감는 중이면 재생, 장력이 높을수록 빠르고 높게
func set_reel(on: bool, tension: float) -> void:
	if on:
		_reel.pitch_scale = lerpf(0.9, 1.5, clampf(tension, 0.0, 1.0))
		if not _reel.playing:
			_reel.play()
	elif _reel.playing:
		_reel.stop()


## 줄이 끊어질 듯한 삐걱임: 장력 0.7부터 점점 크게
func set_creak(tension: float) -> void:
	var k := clampf((tension - 0.7) / 0.3, 0.0, 1.0)
	if k <= 0.0:
		if _creak.playing:
			_creak.stop()
		return
	_creak.volume_db = lerpf(-22.0, -4.0, k)
	_creak.pitch_scale = lerpf(0.9, 1.35, k)
	if not _creak.playing:
		_creak.play()


func update_ambience(night: bool, rain: bool) -> void:
	_fade(_amb_water, -16.0)
	_fade(_amb_rain, -10.0 if rain else -80.0)
	_fade(_amb_night, -20.0 if night and not rain else -80.0)


func _fade(p: AudioStreamPlayer, target_db: float) -> void:
	if not p.playing:
		p.volume_db = -80.0
		p.play()
	p.volume_db = move_toward(p.volume_db, target_db, 0.5)


func _loop_player(sound: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _streams[sound]
	p.volume_db = -80.0 if sound.begins_with("amb") else -6.0
	add_child(p)
	return p


# ------------------------------------------------------------------ 합성

func _build_streams() -> void:
	# 던질 때 휙
	var whoosh := _noise_lp(0.4, 300.0, 2500.0)
	_env(whoosh, 0.25, 0.15)
	_streams.cast = _wav(_gain(whoosh, 0.5))

	# 찌가 떨어질 때 퐁당
	var plop := _sweep(0.12, 900.0, 220.0, 30.0)
	_mix(plop, _decay(_noise_lp(0.3, 1800.0, 600.0), 10.0), 0.35, 0.0)
	_streams.plop = _wav(_gain(plop, 0.7))

	# 가짜 입질: 작은 톡
	_streams.nibble = _wav(_gain(_sweep(0.06, 650.0, 420.0, 60.0), 0.35))

	# 진짜 입질: 묵직한 꿀렁 + 물소리
	var bite := _sweep(0.22, 320.0, 110.0, 14.0)
	_mix(bite, _decay(_noise_lp(0.4, 1200.0, 400.0), 8.0), 0.5, 0.02)
	_streams.bite = _wav(_gain(bite, 0.9))

	# 챔질: 휙 + 줄 튕기는 소리
	var hook := _gain(_decay(_noise_lp(0.15, 3000.0, 800.0), 20.0), 0.5)
	_mix(hook, _decay(_saw(0.35, 196.0), 9.0), 0.35, 0.03)
	_streams.hook = _wav(hook)

	# 큰 물보라 (몸부림/잡았을 때)
	var splash := _decay(_noise_lp(0.8, 2500.0, 500.0), 5.0)
	for i in 6:
		_mix(splash, _sweep(0.05, _rng.randf_range(1200, 2600), _rng.randf_range(500, 900), 50.0), 0.25, _rng.randf_range(0.05, 0.45))
	_streams.splash = _wav(_gain(splash, 0.8))

	# 줄 끊어짐: 딱! + 떨어지는 울림
	var snap := _decay(_noise_lp(0.05, 8000.0, 4000.0), 60.0)
	_mix(snap, _sweep(0.45, 1300.0, 160.0, 7.0), 0.5, 0.01)
	_streams.snap = _wav(_gain(snap, 1.0))

	# 놓침: 힘 빠지는 소리
	_streams.escape = _wav(_gain(_sweep(0.45, 420.0, 140.0, 5.0), 0.5))

	# 낚기 성공 팡파레 / 대물 팡파레 / 도감 등록 반짝
	_streams.catch = _wav(_arpeggio([523.3, 659.3, 784.0, 1046.5], 0.09, 0.45, 0.35))
	var trophy := _arpeggio([392.0, 523.3, 659.3, 784.0, 1046.5, 1318.5], 0.08, 0.8, 0.35)
	_mix(trophy, _arpeggio([784.0, 1046.5, 1568.0], 0.08, 0.6, 0.2), 1.0, 0.5)
	_streams.trophy = _wav(trophy)
	_streams.codex = _wav(_arpeggio([1568.0, 2093.0, 2637.0, 3136.0], 0.05, 0.3, 0.18))

	# 돈 / UI
	var coin := _gain(_decay(_sine(0.08, 988.0), 10.0), 0.3)
	_mix(coin, _decay(_sine(0.3, 1318.5), 9.0), 0.3, 0.07)
	_streams.coin = _wav(coin)
	_streams.click = _wav(_gain(_decay(_sine(0.03, 1500.0), 120.0), 0.25))
	_streams.open = _wav(_gain(_sweep(0.08, 500.0, 900.0, 25.0), 0.2))
	var err := _gain(_decay(_saw(0.12, 150.0), 15.0), 0.25)
	_mix(err, _decay(_saw(0.12, 120.0), 15.0), 0.25, 0.13)
	_streams.error = _wav(err)

	# 루프: 릴 딸깍딸깍
	var reel := _buf(0.3)
	for i in 6:
		_mix(reel, _decay(_noise_lp(0.012, 6000.0, 3000.0), 300.0), 0.9, i * 0.05, false)
		_mix(reel, _decay(_sine(0.015, 2600.0), 250.0), 0.25, i * 0.05, false)
	_streams.reel = _wav(reel, true)

	# 루프: 줄 삐걱임
	var creak := _buf(0.8)
	var ph := 0.0
	for i in creak.size():
		var t := float(i) / RATE
		ph += TAU * (150.0 + 35.0 * sin(TAU * 5.0 * t)) / RATE
		creak[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.12) * (0.6 + 0.4 * sin(TAU * 7.5 * t))
	_streams.creak = _wav(_loopable(_gain(creak, 0.45), 0.1), true)

	# 환경음 루프: 물결 / 비 / 밤 풀벌레
	var water := _noise_lp(4.2, 380.0, 380.0)
	for i in water.size():
		water[i] *= 1.8 * (0.55 + 0.45 * sin(TAU * float(i) / RATE / 2.0))
	_streams.amb_water = _wav(_normalize(_loopable(water, 0.2), 0.5), true)
	var rain := _noise_lp(3.2, 3500.0, 3500.0)
	var low := _noise_lp(3.2, 250.0, 250.0)
	for i in rain.size():
		rain[i] = (rain[i] - low[i] * 0.5) * 0.7
	_streams.amb_rain = _wav(_normalize(_loopable(rain, 0.2), 0.5), true)
	var night := _buf(2.0)
	for chirp in [0.1, 0.7, 1.3]:
		for k in 3:
			_mix(night, _env_copy(_sine(0.025, 4600.0), 0.3, 0.3), 0.2, chirp + k * 0.06, false)
	_streams.amb_night = _wav(night, true)


func _buf(sec: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(sec * RATE))
	return a


func _sine(sec: float, freq: float) -> PackedFloat32Array:
	var a := _buf(sec)
	for i in a.size():
		a[i] = sin(TAU * freq * i / RATE)
	return a


func _saw(sec: float, freq: float) -> PackedFloat32Array:
	var a := _buf(sec)
	for i in a.size():
		a[i] = fmod(freq * i / RATE, 1.0) * 2.0 - 1.0
	return _lowpass(a, 2500.0)


## 주파수가 f0 → f1 로 미끄러지는 사인 (지수 감쇠)
func _sweep(sec: float, f0: float, f1: float, decay: float) -> PackedFloat32Array:
	var a := _buf(sec)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		ph += TAU * f0 * pow(f1 / f0, t) / RATE
		a[i] = sin(ph) * exp(-decay * i / RATE) * minf(1.0, i / 40.0)
	return a


## 컷오프가 c0 → c1 로 바뀌는 저역통과 노이즈
func _noise_lp(sec: float, c0: float, c1: float) -> PackedFloat32Array:
	var a := _buf(sec)
	var y := 0.0
	for i in a.size():
		var fc := lerpf(c0, c1, float(i) / a.size())
		var alpha := 1.0 - exp(-TAU * fc / RATE)
		y += alpha * (_rng.randf_range(-1.0, 1.0) - y)
		a[i] = y * (1.0 + 2500.0 / fc) * 0.5   # 낮은 컷오프의 음량 보정
	return a


func _lowpass(a: PackedFloat32Array, fc: float) -> PackedFloat32Array:
	var alpha := 1.0 - exp(-TAU * fc / RATE)
	var y := 0.0
	for i in a.size():
		y += alpha * (a[i] - y)
		a[i] = y
	return a


func _decay(a: PackedFloat32Array, rate: float) -> PackedFloat32Array:
	for i in a.size():
		a[i] *= exp(-rate * i / RATE) * minf(1.0, i / 30.0)
	return a


## attack/release 비율로 사다리꼴 엔벨로프
func _env(a: PackedFloat32Array, attack: float, release: float) -> void:
	var n := a.size()
	for i in n:
		var t := float(i) / n
		var e := 1.0
		if t < attack:
			e = t / attack
		elif t > 1.0 - release:
			e = (1.0 - t) / release
		a[i] *= e


func _env_copy(a: PackedFloat32Array, attack: float, release: float) -> PackedFloat32Array:
	_env(a, attack, release)
	return a


func _gain(a: PackedFloat32Array, g: float) -> PackedFloat32Array:
	for i in a.size():
		a[i] *= g
	return a


## b 를 a 의 offset 초 지점에 더한다. a 가 짧으면 늘린다 (grow=false 면 넘는 부분을 버림: 루프용)
func _mix(a: PackedFloat32Array, b: PackedFloat32Array, g: float, offset: float, grow: bool = true) -> void:
	var o := int(offset * RATE)
	if grow and o + b.size() > a.size():
		a.resize(o + b.size())   # 새 칸은 0 으로 채워진다
	for i in b.size():
		var j := o + i
		if j >= a.size():
			break
		a[j] += b[i] * g


func _normalize(a: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	return _gain(a, peak / m)


func _arpeggio(freqs: Array, step: float, tail: float, g: float) -> PackedFloat32Array:
	var a := _buf(step * freqs.size() + tail)
	for k in freqs.size():
		var last: bool = k == freqs.size() - 1
		var note := _buf(tail if last else step * 2.5)
		for i in note.size():
			var ph: float = TAU * float(freqs[k]) * i / RATE
			note[i] = (sin(ph) + 0.3 * sin(ph * 2.0) + 0.1 * sin(ph * 3.0)) * exp(-(5.0 if last else 14.0) * i / RATE) * minf(1.0, i / 60.0)
		_mix(a, note, g, k * step)
	return a


## 끝부분을 앞부분에 크로스페이드해서 이음새 없는 루프로 만든다
func _loopable(a: PackedFloat32Array, fade_sec: float) -> PackedFloat32Array:
	var f := int(fade_sec * RATE)
	var n := a.size() - f
	var out := a.slice(0, n)
	for i in f:
		var t := float(i) / f
		out[i] = a[i] * t + a[n + i] * (1.0 - t)
	return out


func _wav(a: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(a.size() * 2)
	for i in a.size():
		bytes.encode_s16(i * 2, int(clampf(a[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = a.size()
	return s
