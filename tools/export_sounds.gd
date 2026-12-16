extends SceneTree
## 합성된 효과음을 .shots/sounds/*.wav 로 내보내고 길이/최대음량/평균음량을 출력한다.
## 실행: Godot_console.exe --headless --path . --script res://tools/export_sounds.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var sfx = root.get_node("Sfx")
	var dir := ProjectSettings.globalize_path("res://.shots/sounds")
	DirAccess.make_dir_recursive_absolute(dir)
	print("%-10s %6s %6s %6s" % ["이름", "길이s", "최대", "평균"])
	for key in sfx._streams:
		var s: AudioStreamWAV = sfx._streams[key]
		var n := s.data.size() / 2
		var peak := 0.0
		var sum := 0.0
		for i in n:
			var v := absf(s.data.decode_s16(i * 2) / 32768.0)
			peak = maxf(peak, v)
			sum += v * v
		var rms := sqrt(sum / maxf(n, 1))
		var flag := ""
		if peak >= 0.97:
			flag = "  <- 클리핑"
		elif peak < 0.05:
			flag = "  <- 너무 작음"
		print("%-10s %6.2f %6.2f %6.3f%s" % [key, float(n) / s.mix_rate, peak, rms, flag])
		s.save_to_wav(dir.path_join(key + ".wav"))
	quit()
