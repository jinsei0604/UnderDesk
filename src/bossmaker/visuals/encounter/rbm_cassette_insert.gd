extends RefCounted
## 挑戦の戦闘への入り（rbm_tv_entry.gd）の、カセットをゲーム機に差し込む場面の時間割と動き（表示専用。2026-12-21 ユーザーが動画で決めた案A）。
##   「はこのうら」の画面が閉じる → 画面のカセットがそのまま飛んで、暗い部屋のゲーム機の上へ → 差し込む（カチッ） → 電源 → テレビがつく
## - カメラ・カセットの場所・光は、始めてからの秒だけで決まる（pose()）。部屋のコマ画像を作る道具
##   （prototypes/cassette_world_2026-12-21/tools/bake_insert_plates.gd）とゲームの中の両方がこの pose() を使うので、
##   コマ画像の上に描くカセットと画面の絵がずれない。値を変えたら、コマ画像も作り直す。
## - 座標: 1単位=約10cm。x=右、y=上（0=台の上）、z=手前。テレビの前面が z=0。

const T_CLOSE := 0.30                          # 今の画面が閉じる（ScreenClose.DURATION と同じ）
const T_DROP := 0.96                           # 差し込み始め
const T_LAND := 1.14                           # カチッ（奥まで入った）
const T_SW := 1.32                             # 電源
const T_ON := 1.40                             # 映り始め
const T_NEAR := T_ON + 0.36                    # テレビへ近づき始める
const T_HOLD := T_NEAR + 0.28                  # 枠が画面に収まる近さで止まる
const T_PRESS := T_HOLD + 0.28                 # 看板が押される（まだテレビの中）
const T_DIVE := T_PRESS + 0.30                 # 押し終わり。画面の中へ入る
const T_READY := T_DIVE + 0.34                 # 題の画面が画面いっぱい
const FPS := 60.0
## 部屋が見えるコマ（T_CLOSE から）と、題の画面へ重ねてつなぐ最後の2コマ。
const FIRST_FRAME := 18
const FRAMES := 178

const LENS := 5.0
## カセットの樹脂の色（SIMPLE=灰、HARDCORE=黒、HAMALからの挑戦状=金）。
const GRAY := Color(0.44, 0.435, 0.45)
const BLACK := Color(0.060, 0.057, 0.070)
const GOLD := Color(0.46, 0.295, 0.062)
const SILVER := Color(0.50, 0.535, 0.60)
## 始まりの場所: 画面の 640×360 のドットでのカセットの中心と、1単位のドット数（「はこのうら」の大きいカセットと同じ）。
const START := Vector3(149.0, 158.0, 100.0)
const SCREEN_CENTER := Vector3(-0.55, 3.90, -0.42)
const ELEVATION := 0.26
const HOVER := Vector3(-0.55, 3.25, 1.93)
const INSERTED := Vector3(-0.55, 1.15, 1.93)

static func _depth(dots_per_unit: float) -> float:
	return LENS * 180.0 / dots_per_unit

static func frame_of(age: float) -> int:
	return clampi(int(floorf(age * FPS + 0.001)), 0, FRAMES - 1)

## 始めてから t 秒のカメラ・カセット・光。start は始まりの場所（START の形）。
static func pose(t: float, night: bool, start: Vector3 = START) -> Dictionary:
	var target := Vector3(-0.10, 2.40, 0.0)
	var cam0 := target + Vector3(0.0, sin(ELEVATION), cos(ELEVATION)) * _depth(46.0)
	var forward := (target - cam0).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward)
	var from := cam0 + forward * _depth(start.z) + right * ((start.x - 320.0) / start.z) + up * ((180.0 - start.y) / start.z)
	# カセットの動き: 手元（画面の中）→ 差し込み口の上 → 差し込む
	var fly := smoothstep(0.04, 0.84, t)
	var pos := from.lerp(HOVER, fly)
	pos.y += 0.35 * sin(PI * fly)
	var rot := Vector3(-ELEVATION, 0.0, 0.0).lerp(Vector3.ZERO, smoothstep(0.10, 0.80, t)) \
		+ Vector3(0.0, 0.42 * sin(PI * smoothstep(0.05, 0.82, t)), -0.06 * sin(PI * fly))
	var sink := 0.0
	if t >= T_DROP:
		# 口まで下ろす → 一度引っかかる → ぐっと押し込む
		var a := clampf((t - T_DROP) / 0.09, 0.0, 1.0)
		var b := clampf((t - T_DROP - 0.13) / 0.05, 0.0, 1.0)
		pos = HOVER.lerp(HOVER.lerp(INSERTED, 0.74), a * a).lerp(INSERTED, b)
		rot = Vector3.ZERO
		if t >= T_LAND - 0.02:
			var q := t - T_LAND + 0.02
			sink = 0.055 * exp(-q / 0.05) * cos(q * 40.0) if q < 0.22 else 0.0
			pos.y -= sink
	# 奥まで入った時に、少しだけ揺れる
	var shake := 0.0
	for s in [[0.0, 0.035], [0.034, -0.025], [0.067, 0.012]]:
		if t >= T_LAND + s[0] and t < T_LAND + s[0] + 0.034:
			shake = s[1]
	var near := smoothstep(T_NEAR, T_HOLD, t)
	var dive := pow(clampf((t - T_DIVE) / (T_READY - T_DIVE), 0.0, 1.0), 2.0)
	var elevation := ELEVATION * (1.0 - near)
	var scale := lerpf(lerpf(46.0, 91.6, near), 122.1, dive) * (1.0 + 0.05 * smoothstep(0.3, T_LAND, t) * (1.0 - near))
	var look := target.lerp(SCREEN_CENTER, near)
	var cam := look + Vector3(0.0, sin(elevation), cos(elevation)) * _depth(scale)
	# 光: 画面の明るさ → 暗い部屋 → テレビがつく
	var dayk := 0.0 if night else 1.0
	var expo := 1.25 if night else 0.86
	var mixk := smoothstep(0.02, 0.28, t)
	var lit := ceilf(clampf((t - T_CLOSE) / 0.18, 0.0, 1.0) * 5.0) / 5.0
	var on := clampf((t - T_ON) / 0.12, 0.0, 1.0)
	var in_room := t >= T_CLOSE - 0.0005
	return {
		"in_room": in_room,
		"cam": cam + Vector3(0, shake, 0), "tar": look + Vector3(0, shake, 0),
		"cpos": pos, "crot": rot, "press_sink": sink,
		"sw": smoothstep(T_SW, T_SW + 0.05, t), "led": 1.0 if t >= T_SW + 0.04 else 0.0,
		"power": 1.0 if t >= T_ON else 0.0, "tube_y": clampf(0.02 + on * on, 0.02, 1.0),
		"noise_k": 1.0 - smoothstep(T_ON + 0.06, T_ON + 0.26, t) if t >= T_ON else 0.0, "pic_zoom": dive,
		"room": ((0.80 if night else 0.84) * lit + 0.20 * ceilf(on * 3.0) / 3.0) if in_room else lerpf(1.0, 0.0, mixk),
		"day": dayk if in_room else lerpf(1.0, dayk, mixk), "expo": expo if in_room else lerpf(0.58, expo, mixk),
		"lab_k": lerpf(1.45, 0.95, smoothstep(0.0, 0.45, t)),
		"spot": lerpf(0.2, lerpf(1.25 if night else 1.5, 0.55 if night else 0.7, smoothstep(0.28, 0.62, t)), mixk) * (1.0 - 0.75 * smoothstep(T_LAND, T_ON, t)),
		"tstart": clampf(minf((look - cam).length() - 8.0, (pos - cam).length() - 2.5), 0.0, 40.0),
	}

## 3次元の点が画面の 1280×720 のどこに映るか（pose() の cam・tar で）。
static func project(p: Vector3, cam: Vector3, tar: Vector3) -> Vector2:
	var f := (tar - cam).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f)
	var d := p - cam
	var z := maxf(0.01, d.dot(f))
	return Vector2(640.0 + d.dot(r) / z * LENS * 360.0, 360.0 - d.dot(u) / z * LENS * 360.0)

## カセットが映る四角（1280×720。4の倍数にそろえ、画面の外は切る）。映らなければ大きさ0。
static func cassette_rect(at: Dictionary) -> Rect2:
	var basis := Basis.from_euler(Vector3.ZERO)
	var rot: Vector3 = at.crot
	basis = Basis(Vector3.RIGHT, rot.x) * Basis(Vector3.UP, rot.y) * Basis(Vector3.BACK, rot.z)
	var lo := Vector2(INF, INF)
	var hi := -lo
	for i in 8:
		var c := Vector3(1.16 if i & 1 else -1.16, 1.04 if i & 2 else -1.04, 0.18 if i & 4 else -0.18)
		var q := project((at.cpos as Vector3) + basis * c, at.cam, at.tar)
		lo = lo.min(q)
		hi = hi.max(q)
	lo = ((lo - Vector2(4, 4)) / 4.0).floor() * 4.0
	hi = ((hi + Vector2(4, 4)) / 4.0).ceil() * 4.0
	return Rect2(lo, hi - lo).intersection(Rect2(0, 0, 1280, 720))
