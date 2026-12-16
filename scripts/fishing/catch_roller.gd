class_name CatchRoller
extends RefCounted
## 어떤 물고기가, 얼마나 크게 걸릴지 결정한다.
## 낚싯대 luck → 희귀 등급 확률 ↑, power → 크기 분포 ↑ + 대물 확률 ↑

const RARITY_BASE_WEIGHT := [60.0, 25.0, 10.0, 3.0, 0.8]
## luck 1당 가중치 증가 비율 (희귀할수록 크게)
const RARITY_LUCK_FACTOR := [0.0, 0.5, 1.0, 1.6, 2.4]
## 크기 쏠림 강도
const POWER_SKEW := 0.8
## 기본 대물 기준(크기 상위 5%)
const TROPHY_THRESHOLD := 0.95
const MAX_REFERENCE_KG := 300.0


## 시간/날씨 조건에 맞는 물고기 중 가중치 랜덤 선택
## spot_fish: 그 낚시터의 FishData 목록 (FishDatabase.fish_for_spot)
static func pick_fish(spot_fish: Array, luck: float, night: bool, rain: bool, rng: RandomNumberGenerator) -> FishData:
	var candidates: Array = []
	var weights: Array = []
	var total := 0.0
	for f: FishData in spot_fish:
		if f.time_of_day == FishData.TimeOfDay.DAY and night:
			continue
		if f.time_of_day == FishData.TimeOfDay.NIGHT and not night:
			continue
		var w: float = RARITY_BASE_WEIGHT[f.rarity] * (1.0 + luck * RARITY_LUCK_FACTOR[f.rarity])
		if rain:
			w *= f.rain_bonus
		candidates.append(f)
		weights.append(w)
		total += w
	if candidates.is_empty():
		return null
	var r := rng.randf() * total
	for i in candidates.size():
		r -= weights[i]
		if r <= 0.0:
			return candidates[i]
	return candidates[-1]


## 물고기 한 마리 결정. bonus = {luck, power, bite} (미끼 등), cast_power 0~1 (멀리 던질수록 약간 큼)
static func roll(spot_fish: Array, rod: RodData, bonus: Dictionary, night: bool, rain: bool,
		cast_power: float, rng: RandomNumberGenerator) -> Dictionary:
	var luck: float = rod.luck + bonus.get("luck", 0.0) + (rod.night_bonus if night else 0.0)
	var power: float = rod.power + bonus.get("power", 0.0) + cast_power * 0.15
	var fish := pick_fish(spot_fish, luck, night, rain, rng)
	if fish == null:
		return {}
	# 0~1 값을 위로 쏠리게 비튼다: 지수 < 1 이면 1 쪽으로 몰린다
	var r := pow(rng.randf(), 1.0 / (1.0 + power * POWER_SKEW))
	var length := lerpf(fish.min_length, fish.max_length, r)
	var trophy := r >= TROPHY_THRESHOLD - 0.02 * power
	if trophy:
		length *= rng.randf_range(1.0, 1.12)   # 대물은 최대치를 살짝 넘을 수 있다
	var kg := fish.weight_for_length(length)
	return {
		"fish_id": fish.id,
		"length": snappedf(length, 0.1),
		"weight": snappedf(kg, 0.01),
		"size_ratio": r,
		"trophy": trophy,
		"difficulty": difficulty(fish, kg, trophy),
	}


## 0(아주 쉬움) ~ 1(극악). 무게(로그) 70% + 물고기 힘 30% + 대물 보정
static func difficulty(fish: FishData, kg: float, trophy: bool) -> float:
	var w := log(1.0 + kg) / log(1.0 + MAX_REFERENCE_KG)
	var d := w * 0.7 + fish.strength * 0.3 + (0.1 if trophy else 0.0)
	return clampf(d, 0.0, 1.0)


## 입질 대기 시간 (초)
static func wait_time(rod: RodData, bonus: Dictionary, rng: RandomNumberGenerator) -> float:
	var speed := clampf(rod.bite_speed + bonus.get("bite", 0.0), 0.0, 0.8)
	return rng.randf_range(3.0, 10.0) * (1.0 - speed * 0.6)


## 챔질 판정 시간(초): 작은 물고기 ~1.1초, 대물 ~0.45초
static func hook_window(difficulty_value: float) -> float:
	return lerpf(1.1, 0.45, difficulty_value)
