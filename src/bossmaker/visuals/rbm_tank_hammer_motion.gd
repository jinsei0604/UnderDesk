extends RefCounted
## ハンマー使いの「渾身の一撃」の体の動き（表示専用）。放してからの秒 t → 足元・姿勢・ハンマーの頭の場所。
## 振りかぶったまま踏み切って小さく跳び、足とハンマーが同時に地面へ着く（t = CONTACT）。余韻の終わりに元の場所へ跳んで戻る。

## 踏み切りから当たるまで: 既存の移動の 0.17 秒 ＋ 振り下ろし（rbm_tank_hammer_finish.gd の SWING_DURATION）
const TRAVEL := 0.17
const CONTACT := TRAVEL + 0.16
## 姿勢4（振りかぶり）・5（振り下ろし）の、足元から見た肩とハンマーの頭の中心（絵を測った値。tank/frames/04・05）
const SHOULDER := Vector2(6, -52)
const HEAD_UP := Vector2(-28, -90)
const HEAD_DOWN := Vector2(54, -12)
const HOP := 42.0
## 振り始めから当たるまで
const SWING := 0.115
## ハンマーが通った跡の長さ（秒）
const TRAIL := 0.07
## 戻る動き（当たってからの秒）と、その前に体を起こす時
const STAND := 0.86
const BACK := 1.14
const BACK_TIME := 0.34
const BACK_HOP := 22.0

## ハンマーの頭が相手の足元に落ちる立ち位置
static func landing(target_foot: Vector2) -> Vector2:
	return target_foot + Vector2(-HEAD_DOWN.x - 2.0, 2.0)

## 地面の上の位置（跳んだ高さを入れない。影はここに落ちる）
static func ground(t: float, home: Vector2, land: Vector2) -> Vector2:
	var back := smoothstep(CONTACT + BACK, CONTACT + BACK + BACK_TIME, t)
	if back > 0.0:
		return land.lerp(home, back)
	return home.lerp(land, 1.0 - pow(1.0 - clampf(t / CONTACT, 0.0, 1.0), 1.5))

static func height(t: float) -> float:
	if t < CONTACT:
		return HOP * sin(PI * pow(clampf(t / CONTACT, 0.0, 1.0), 1.25))
	return BACK_HOP * sin(PI * clampf((t - CONTACT - BACK) / BACK_TIME, 0.0, 1.0))

static func foot(t: float, home: Vector2, land: Vector2) -> Vector2:
	return ground(t, home, land) - Vector2(0, height(t))

## 振り下ろしの進み（0 = 振りかぶったまま、1 = 地面）。終わりほど速い
static func swing(t: float) -> float:
	return pow(clampf((t - CONTACT + SWING) / SWING, 0.0, 1.0), 1.9)

static func pose(t: float) -> int:
	if t < CONTACT:
		return 5 if swing(t) > 0.72 else 4
	if t < CONTACT + STAND:
		return 5
	if t < CONTACT + BACK:
		return 6
	return 3 if t < CONTACT + BACK + BACK_TIME else 0

static func head(t: float, home: Vector2, land: Vector2) -> Vector2:
	var k := swing(t)
	var up := HEAD_UP - SHOULDER
	var down := HEAD_DOWN - SHOULDER
	# 頭の上を通って前へ（画面の角度で -132度 → 39度）
	var angle := lerpf(up.angle(), down.angle(), k)
	return foot(t, home, land) + SHOULDER + Vector2.from_angle(angle) * lerpf(up.length(), down.length(), k)

## 今のハンマーの頭から後ろへの、通った跡（新しい順）。当たった後は後ろが追いついて短くなり、なくなる
static func trail(t: float, home: Vector2, land: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var newest := minf(t, CONTACT)
	var oldest := maxf(t - TRAIL, CONTACT - SWING)
	if newest - oldest < 0.004:
		return points
	for i in 11:
		points.append(head(lerpf(newest, oldest, i / 10.0), home, land))
	return points
