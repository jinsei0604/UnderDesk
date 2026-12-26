extends RBMDragonFxBase
## 2026-12-26 エフェクトを作り直した（動き・時刻・音・当たりは前と同じ）
## 竜の息吹（2026-11-25 試作 → 2026-11-26 ユーザー承認）。
## 覚醒前・全体「翠鱗の息吹」: 体を起こして息を吸う → 口の前に光が集まって玉になる → 玉がぎゅっと縮んで一瞬止まる
## → 解放（閃光と衝撃の輪）→ 渦を巻く炎の流れが四人を呑み込む → 流れが口から離れて燃え尽き、煙と火の粉が残る。
## 覚醒後・単体「黒焔の一閃」（focused）: 黒い稲妻をまとって玉に集め、縮めて解放 → 細く鋭い光線が一人を貫き、
## 黒紅の螺旋と稲妻が光線を這う → 当たった所で爆炎が続き、最後に大きく弾ける。
## 解放・命中の時刻は今の音（dragon_normal_breath / dragon_awakened_breath）に合わせてある。
## 2026-11-26 ユーザーの指摘で: 炎は口の先の丸い玉からあふれ出す（腹からではない）・何回も当たる（TICK ごと、最後に合計）・
## 覚醒後の単体の爆炎は前の作りのまま（_focused_burst）・全体の細かい動きを落ち着かせた（速さの直し）。

var focused := false

const TN := {"inhale": .24, "ball": .48, "squeeze": .64, "release": .78, "hit": 1.02, "cut": 2.40, "gone": 2.64, "end": 4.05}
const TF := {"inhale": .24, "ball": .50, "squeeze": .66, "release": .82, "hit": 1.04, "cut": 2.68, "gone": 2.90, "end": 4.45}

var b_back: RBMHeroFxBatch
var b_front: RBMHeroFxBatch
var b_dark: RBMHeroFxBatch
var b_smoke: RBMHeroFxBatch
var b_licks: RBMHeroFxBatch
var orb: ColorRect
var outer: ColorRect
var inner: ColorRect
## 相手ごとの爆炎（それぞれ自分の時刻で溶けて消える）
var bursts: Array = []
var light: ColorRect
var gust: ColorRect
var gust2: ColorRect
var finals: Array = []
var flames: Array = []
var kit: Dictionary
var rk: RBMFxSprites
var pf_far: RBMFxSprites
var pf_near: RBMFxSprites

func T(k: String) -> float:
	return float((TF if focused else TN)[k])

func duration() -> float:
	return T("end")

## 何回も当たる（2026-11-26 ユーザー「ブレスの当たりが1回はおかしい」）: 流れが当たっている間 TICK 秒ごとに小さく当たり、
## 流れが口から離れる直前（impact）に最後の一撃で合計を出す（stage.begin_multi_hit と同じ形。戦闘の数値は変えない）。
## 何回も当たる間隔（2026-11-26 速さの直し: 0.28 → 0.34。閃光・火花・小さな数字が出る回数を減らして落ち着かせる）
const TICK := 0.34

func ticks(i: int) -> Array:
	var out := []
	var at := T("hit") + (0.0 if focused else i * 0.035)
	while at < T("cut") - 0.18:
		out.append(at)
		at += TICK
	return out

func impact() -> float:
	return T("cut") - 0.04

func final_share() -> float:
	return 0.25

## 小さな数字・HP の更新の時刻（2026-11-27 ユーザー「案B」）: 当たりの見た目（閃光・火花・のけぞり）は ticks(i) のまま
## 4人へ0.035秒ずつずらすが、数字と HP の更新は一番先に当たる人の時刻に4人同時にまとめる
## （更新が4コマ続くと、バッテリー駆動の時にコマを取りこぼしやすかった）。当たる回数は4人とも同じ。
func multi_plan() -> Dictionary:
	var plan := {}
	var shared := ticks(0)
	for i in range(1 if focused else count):
		plan[i] = shared.duplicate()
	return plan

func hits() -> Array:
	var out := []
	for i in range(1 if focused else count):
		for at in ticks(i):
			out.append([float(at), i])
		out.append([impact(), i])
	return out

func body_at(t: float) -> Dictionary:
	var s := {"pose": 0, "off": Vector2.ZERO, "scale": Vector2.ONE}
	var rel := T("release")
	if t < 0.0:
		return s
	if t < T("inhale"):
		s.pose = 1
	elif t < T("ball"):
		s.pose = 4
		s.scale = Vector2(1.0, 1.0 + 0.05 * sin((t - T("inhale")) / (T("ball") - T("inhale")) * PI))
	elif t < T("gone"):
		s.pose = 5 if focused else 2
		# 溜めでわずかに前へ、解放の反動で後ろへ押される
		var lean := -6.0 * RBMHeroFx.ramp(t, T("ball"), rel)
		var kick := 10.0 * RBMHeroFx.env(t, rel, rel + 0.05, rel + 0.12, rel + 0.5)
		s.off = Vector2(lean + kick, 0)
	elif t < T("gone") + 0.25:
		s.pose = 1
	return s

func _build() -> void:
	var pal := ramp8()
	light = light_quad(back, 133.0, {"wall": 0.5})
	if focused:
		gust2 = wave_quad(back, wave5(), {"seed": 5.2, "gaps": .5})
		kit = boom_kit("burst_a", fire9(), smoke7(), {"seed": 6.0, "slab": "slab_slam", "rock": RBMFxBook.CASTLESTONE, "dust": false, "halo_col": glow3(), "lit": glow3() * 0.45})
	b_back = batch(back)
	# 炎の流れは味方の後ろ（back）。味方は炎の中に見え、手前には燃える炎の舌（b_licks）と爆炎を重ねる
	outer = breath_strip(back, pal if focused else [pal[2], pal[2], pal[3], pal[3], pal[4], pal[4], pal[5], pal[6]], {"seed": 3.1 if focused else 1.7})
	pf_far = puff_layer(back, fire9(), smoke7())
	var hot := [pal[3], pal[4], pal[5], pal[5], pal[6], pal[6], pal[7], pal[7]]
	inner = breath_strip(back, hot, {"seed": 7.3})
	pf_near = puff_layer(back, fire9(), smoke7())
	for i in range(1 if focused else count):
		finals.append(book_quad(back, ("air_a" if focused else ["burst_b", "burst_a", "burst_a", "burst_b"][i % 4]), fire9(), smoke7(), {"seed": 9.0 + i * 2.0, "halo": .7, "halo_col": glow3()}))
		flames.append(book_quad(back, "flame", fire9(), smoke7(), {"seed": 3.0 + i, "halo": .4, "halo_col": glow3()}))
	for i in range(3 if focused else count * 2):
		bursts.append(pop_quad(back, i, fire9(), smoke7(), {"halo": .9, "halo_col": glow3()}))
	rk = rock_layer(front, RBMFxBook.CASTLESTONE, fire9())
	gust = wave_quad(front, wave5(), {"seed": 2.6, "gaps": .5})
	b_licks = batch(mid)
	b_smoke = batch(mid, false)
	orb = quad(front, Rect2(0, 0, 96, 96), "orb", {"pal": RBMHeroFx.pal(pal)})
	b_dark = batch(front, false)
	b_front = batch(front)

func _aim() -> Vector2:
	if focused or count <= 1:
		return target_chest(0)
	var a := Vector2.ZERO
	for i in range(count):
		a += target_chest(i)
	return a / float(count)

func _step(t: float) -> void:
	for b in [b_back, b_front, b_dark, b_smoke, b_licks]:
		(b as RBMHeroFxBatch).reset()
	rk.reset()
	pf_far.reset()
	pf_near.reset()
	var rel := T("release")
	var aim := _aim()
	var dir := (aim - mouth).normalized()
	if dir.x > -0.2:
		dir = Vector2(-1, 0.1).normalized()
	var side := Vector2(-dir.y, dir.x)
	# 玉は口の先（2026-11-26 ユーザー「腹からではなく、口元の先に丸い球体を作ってそこから溢れ出す」）
	var ball := mouth + dir * (24.0 if focused else 22.0)
	var c5 := col(5)
	var c6 := col(6)
	var c7 := col(7)
	# 暗さ（溜めで少し暗くし、息吹を目立たせる）
	var dim := 0.22 * RBMHeroFx.ramp(t, T("inhale"), rel) * (1.0 - RBMHeroFx.ramp(t, T("cut"), T("gone") + 0.6))
	if focused:
		dim = 0.42 * RBMHeroFx.ramp(t, T("inhale"), rel) * (1.0 - RBMHeroFx.ramp(t, T("cut"), T("gone") + 0.7))
		view["dim_col"] = Color(0.07, 0.02, 0.05)
		set_post({"vig": 0.45 * dim, "vig_col": Vector3(0.12, 0.0, 0.03)})
	view["dim"] = dim

	# ---- 溜め: 光が集まる → 玉 → 縮む → 一瞬止まる ----
	var gather := RBMHeroFx.env(t, T("inhale"), T("inhale") + 0.12, rel - 0.06, rel)
	if gather > 0.0:
		inward(b_front, ball, t, 34, 11, 4.0, 78.0, 1.4, Color(c6, 0.95), gather, 2.2)
		for i in range(22):
			var q := fmod(t * (0.75 + 0.4 * RBMHeroFx.r(i, 41)) + RBMHeroFx.r(i, 42), 1.0)
			var th := RBMHeroFx.r(i, 43) * TAU + q * 4.5 * (1 if i % 2 == 0 else -1)
			var rad := lerpf(58.0, 3.0, q * q)
			b_front.dot_px(ball + Vector2.from_angle(th) * Vector2(rad, rad * 0.8), 1.0 + float(i % 2), Color(c6 if i % 3 else c7, sin(q * PI) * gather))
		if focused:
			# 黒い稲妻が玉へ吸い込まれる
			for k in range(3):
				var phase := floorf(t * 8.0) + k * 17.0
				var from := ball + Vector2.from_angle(RBMHeroFx.r(int(phase), 5) * TAU) * (46.0 + 18.0 * RBMHeroFx.r(int(phase), 6))
				black_bolt(b_front, b_dark, from, ball, int(phase) * 3 + k, 1.3, gather * (0.5 + 0.5 * RBMHeroFx.r(int(phase), 7)), Color("#ed274c"), 7, 0.25, false)
	# 玉
	var grow := RBMHeroFx.ramp(t, T("ball"), T("squeeze"))
	var squeeze := RBMHeroFx.ramp(t, T("squeeze"), rel - 0.04)
	# 玉は解放の後も口の先に残り、炎はそこから溢れ出し続ける。流れが離れる時に縮んで消える
	var orb_on := t >= T("ball") and t < T("gone")
	orb.visible = orb_on
	var ball_r := 0.0
	if orb_on:
		var rr := lerpf(0.10, 0.44, grow * grow * (3.0 - 2.0 * grow))
		rr = lerpf(rr, 0.15, squeeze * squeeze) * (1.0 + 0.05 * sin(t * 45.0) * squeeze)
		var sustain := RBMHeroFx.ramp(t, rel, rel + 0.08)
		if t >= rel:
			rr = lerpf(0.15, 0.32, sustain) * (1.0 + 0.06 * sin(t * 14.0))
		rr *= 1.0 - RBMHeroFx.ramp(t, T("cut"), T("gone"))
		ball_r = rr * 48.0
		orb.position = ball - Vector2(48, 48)
		var churn := sustain * (1.0 - RBMHeroFx.ramp(t, T("cut"), T("gone")))
		sp(orb, {"radius": rr, "flow": t * (2.0 + 2.5 * squeeze + 2.5 * churn), "seed": 2.0, "spike": 0.3 + 0.35 * squeeze * (1.0 - sustain), "glow": 0.7 + 1.6 * squeeze + 0.6 * churn, "glow_col": c5, "fade": 1.0})
		# 玉の縁から前へ溢れ出す炎の舌
		if churn > 0.0:
			for k in range(9):
				var ph := t * (5.0 + 2.5 * RBMHeroFx.r(k, 61)) + RBMHeroFx.r(k, 62) * TAU
				var th := dir.angle() + (RBMHeroFx.r(k, 63) - 0.5) * 2.6
				var o := ball + Vector2.from_angle(th) * ball_r * 0.85
				var d := (Vector2.from_angle(th) * 0.4 + dir).normalized()
				var l := ball_r * (0.9 + 0.7 * RBMHeroFx.r(k, 64)) * (0.75 + 0.25 * sin(ph))
				b_front.spike(o, d, l, ball_r * 0.5, Color(col(5), 0.85 * churn), Color(col(4), 0.0))
				b_front.spike(o, d, l * 0.6, ball_r * 0.28, Color(c6, 0.9 * churn), Color(c6, 0.0))
		# 縮める光の弧（外から内へ巻き込みながら締まる。細い真円の線は使わない。解き放ったら消す）
		if squeeze > 0.0 and t < rel:
			for k in range(7):
				var q := fmod(squeeze * 1.9 + k / 7.0, 1.0)
				var rad_ := lerpf(40.0, 8.0, q * (2.0 - q))
				var a0 := RBMHeroFx.r(k, 47) * TAU + q * 3.2
				var span := 0.8 + 0.6 * RBMHeroFx.r(k, 48)
				var al := sin(q * PI) * 0.95 * squeeze
				var prev_ := Vector2.ZERO
				for j in range(10):
					var u := float(j) / 9.0
					var p_ := ball + Vector2.from_angle(a0 + span * u) * rad_ * lerpf(1.16, 0.90, u)
					if j > 0:
						b_front.line(prev_, p_, 0.5 + 2.4 * sin(u * PI) * (0.5 + 0.5 * q), Color(c6, al * u), Color(c7, al * u))
					prev_ = p_
		# 一瞬止まる所: 芯が白く小さく瞬く
		var hold := RBMHeroFx.env(t, rel - 0.06, rel - 0.04, rel - 0.005, rel)
		if hold > 0.0:
			star(b_front, ball, 0.35 * hold, 8, 23, 18.0, 2.5, [c7, c6])
	# ---- 解放 ----
	var e := t - rel
	if e >= 0.0 and e < 0.4:
		flecks(b_front, ball, e, 0.4, 30, 31, 420.0, c7, c5, dir.angle(), 2.6, 60.0, 1.4)
		set_post({"flash": 0.08 * (1.0 - RBMHeroFx.ramp(e, 0.0, 0.14)), "flash_col": c6})
		if focused:
			set_post({"chroma": 0.004 * (1.0 - e / 0.4)})
		view["shake"] = hit_shake(e, 14.0 if focused else 9.0, 90.0, 0.3)
	show_wave(gust, ball, e, {"reach": 150.0, "speed": 7.0, "life": 0.36, "trail": 34.0, "lead": 2.2, "squash": 0.86})
	# ---- 流れ ----
	var head := 0.0
	if e >= 0.0:
		var g := RBMHeroFx.ramp(e, 0.0, 0.11 if focused else 0.2)
		head = 1.03 * (1.0 - pow(1.0 - g, 3.0))
		if not focused: # 先端は粒の進みと同じ速さ
			head = 1.04 * (1.0 - pow(1.0 - minf(1.0, e / 0.46), 1.45))
	var tail := RBMHeroFx.ramp(t, T("cut"), T("gone"))
	var on := e >= 0.0 and tail < 1.0
	outer.visible = on
	inner.visible = on
	var length := maxf(80.0, (ball.x + 60.0) / maxf(-dir.x, 0.15))
	var start := ball
	if on:
		var h := 96.0 if focused else 200.0
		place_strip(outer, start, dir, length, h)
		# 流れの根元の太さを玉の大きさに合わせる（玉から溢れ出して見えるように）
		sp(outer, {"head": head, "tail": tail, "flow": e, "speed": 5.5 if focused else 3.0, "w0": 0.3 if focused else 0.14, "w1": 0.62 if focused else 1.0,
			"rough": 0.22 if focused else 0.34, "core": 0.85 if focused else 0.5, "cool": 0.25 if focused else 0.55, "glow": 0.8, "glow_col": c5, "fade": 1.0})
		place_strip(inner, start, dir, length, h * (0.42 if focused else 0.4))
		sp(inner, {"head": head * 0.98, "tail": tail, "flow": e * 1.2, "speed": 7.0 if focused else 4.2, "w0": 0.42 if focused else 0.22, "w1": 0.55, "rough": 0.2, "core": 1.0, "cool": 0.3, "glow": 0.0, "fade": 1.0})
		# 流れに乗って飛ぶ火の粉
		var alive := 1.0 - tail
		for i in range(54 if focused else 70):
			var u := fmod(e * (1.5 if focused else 0.95) * (0.7 + 0.6 * RBMHeroFx.r(i, 71)) + RBMHeroFx.r(i, 72), 1.0)
			if u > head * 0.98 or u < tail:
				continue
			var half := length * 0.5 * (0.6 if focused else 1.0) * lerpf(0.08, 0.9, pow(u, 0.72)) * (96.0 if focused else 230.0) / length
			var p := start + dir * length * u + side * (RBMHeroFx.r(i, 73) - 0.5) * 2.0 * half
			var cc := c7 if i % 4 == 0 else c6
			cc.a = 0.9 * alive * (1.0 - u * 0.6)
			b_front.streak(p - dir * (8.0 + 10.0 * u), p, 1.6, cc, Color(cc, 0.0))
	if not focused:
		outer.visible = false
		_stream(e, start, dir, side, length)
	if focused and on:
		_focused_extras(t, e, start, dir, side, length, head, tail)
	# ---- 当たり ----
	_impacts(t, dir)
	for b in [b_back, b_front, b_dark, b_smoke, b_licks]:
		(b as RBMHeroFxBatch).commit()
	rk.commit()
	pf_far.commit()
	pf_near.commit()
	ally_hits(t, hits(), 1.2 if focused else 1.0)
	var lit := RBMHeroFx.env(t, T("hit") - 0.05, T("hit"), T("cut"), T("gone") + 0.2)
	ally_light(0.85 * lit, c5, 0.5 * lit)

## 覚醒後の光線: 黒紅の螺旋・進む環・光線を這う黒い稲妻
func _focused_extras(t: float, e: float, start: Vector2, dir: Vector2, side: Vector2, length: float, head: float, tail: float) -> void:
	var reach := length * head
	var red := Color("#ed274c")
	for strand in range(2):
		var prev := Vector2.ZERO
		for j in range(33):
			var u := float(j) / 32.0
			if u > head or u < tail:
				prev = Vector2.ZERO
				continue
			var radius := 7.0 + 18.0 * u
			var p := start + dir * reach * u + side * sin(u * 16.0 - e * 18.0 + strand * PI) * radius
			if prev != Vector2.ZERO:
				var cc := red if strand == 0 else col(6)
				cc.a = 0.85 * (1.0 - tail)
				b_front.line(prev, p, 1.6, cc, cc)
			prev = p
	for k in range(3):
		var phase := int(floor(t * 9.0)) * 3 + k
		var u0 := RBMHeroFx.r(phase, 31) * head * 0.9
		var u1 := u0 + 0.12 + 0.1 * RBMHeroFx.r(phase, 32)
		if u0 < tail:
			continue
		var off0 := side * (RBMHeroFx.r(phase, 33) - 0.5) * 30.0
		var off1 := side * (RBMHeroFx.r(phase, 34) - 0.5) * 40.0
		black_bolt(b_front, b_dark, start + dir * reach * u0 + off0, start + dir * reach * minf(u1, head) + off1, phase, 1.2, 0.9 * (1.0 - tail), red, 7, 0.3, false)


## 全体の息吹の流れ: 玉からあふれた炎の粒が、広がりながら四人を呑み込み、外側と先から冷えて煙になる。
## 流れが切れた後に出た粒は無いので、最後は口から離れて流れ去る。
func _stream(e: float, start: Vector2, dir: Vector2, side: Vector2, length: float) -> void:
	const LIFE := 0.46
	const STEP := 0.0056
	var last_born := T("cut") - T("release")
	if e < 0.0 or e > last_born + LIFE:
		return
	var k1 := int(e / STEP)
	var k0 := maxi(0, int((e - LIFE) / STEP))
	for k in range(k0, k1 + 1):
		var born := k * STEP
		if born > last_born:
			break
		var u := (e - born) / LIFE
		if u >= 1.0 or u <= 0.0:
			continue
		var s := 1.04 * (1.0 - pow(1.0 - u, 1.45))
		var lat := (RBMHeroFx.r(k, 201) - 0.5) * 2.0
		var near := k % 3 == 0
		if near:
			lat *= 0.45
		var half := lerpf(4.0, 72.0, pow(s, 0.80))
		var curl := sin(k * 0.9 + e * 5.0) * 5.0 * s
		var p := start + dir * length * s + side * (lat * half + curl) + Vector2(0, -10.0 * s * s)
		var size_ := lerpf(26.0, 138.0, pow(s, 0.70)) * (0.72 + 0.5 * RBMHeroFx.r(k, 202))
		var cool := s * 0.62 + absf(lat) * absf(lat) * 0.42 * minf(1.0, s * 2.4)
		var idx_u := clampf(0.12 + 0.34 * s + 0.14 * absf(lat) * s + 0.16 * u * u, 0.0, 0.97)
		if near:
			book_puff(pf_near, p, size_ * 0.70, idx_u * 0.85, k, 1.42 - 0.85 * cool, 1.0)
		else:
			book_puff(pf_far, p, size_, idx_u, k, 1.22 - 0.95 * cool, 1.1)

## 当たり: TICK ごとに相手の所で小さく弾け（熱いまま消えて、味方を隠さない）、最後の一撃で大きく爆ぜて煙になる。
## 燃えている間は、相手の後ろから炎が立ち上る。
func _impacts(t: float, dir: Vector2) -> void:
	var af := t - impact()
	var lights := []
	var on := RBMHeroFx.env(t, T("release"), T("release") + 0.1, T("cut"), T("gone"))
	if on > 0.0:
		lights.append([mouth.lerp(target_chest(0), 0.45) + Vector2(0, 26), 26.0, 150.0, Color(glow3().x, glow3().y, glow3().z), 0.9 * on])
	for i in range(1 if focused else count):
		var tl: Array = ticks(i)
		var p := target_chest(i) + Vector2(2, 2)
		var last := -1
		for k in range(tl.size()):
			if t >= float(tl[k]):
				last = k
		var pool := 3 if focused else 2
		for s in range(pool):
			var q: ColorRect = bursts[i * pool + s]
			var k := last - posmod(last - s, pool)
			if last < 0 or k < 0:
				q.visible = false
				continue
			var la := t - float(tl[k])
			var side := Vector2(RBMHeroFx.r(k, 91 + i) - 0.5, RBMHeroFx.r(k, 95 + i) - 0.5) * (12.0 if focused else 9.0)
			show_pop(q, p + side, (1.02 if focused else 0.62) * (1.12 if k == 0 else 1.0), la, {"life": 0.62 if focused else 0.34, "speed": 1.9, "start": 0.08, "heat": 1.0 - (0.45 if focused else 0.15) * RBMHeroFx.ramp(la, 0.12, 0.45), "light": 0.95, "flip": k % 2 == 1})
		if last >= 0:
			var lb := t - float(tl[last])
			flecks(b_front, p, lb, 0.5, 14 if focused else 8, 400 + i * 9 + last, 260.0, col(7), col(5), dir.angle(), 2.2, 160.0, 1.4)
			if i < 4:
				lights.append([Vector2(targets[i]) + Vector2(0, 4), 18.0, 80.0, Color(glow3().x, glow3().y, glow3().z), 0.5 * on + 0.9 * exp(-7.0 * lb)])
		var burn := RBMHeroFx.env(t, float(tl[0]), float(tl[0]) + 0.12, T("cut"), T("gone") + 0.2)
		show_flame(flames[i], target_chest(i) + Vector2(2, 14), Vector2(-0.35 * dir.x, 1.0).normalized(), 0.46 if focused else 0.40, t + i * 0.21, {"heat": 1.0, "fade": burn, "light": 0.9})
		if focused:
			var g := Vector2(targets[i]) + Vector2(0, 5)
			show_book(finals[i], p + Vector2(-2, -12), 1.45, af, {"speed": 1.45, "start": 0.09, "kick": 0.13, "heat": 1.0 - 0.55 * RBMHeroFx.ramp(af, 0.14, 0.5), "erode": RBMHeroFx.ramp(af, 0.28, 0.95), "light": 0.95})
			show_kit(kit, g, 1.75, af, {"life": 1.15, "out": 1.0 - RBMHeroFx.ramp(af, 1.0, 1.4), "dust": 1.35, "speed": 1.2, "heat": 1.0, "cool": 0.7})
			show_wave(gust2, g, af, {"reach": 400.0, "speed": 4.0, "life": 0.75, "trail": 76.0, "lead": 3.0})
			debris(rk, null, g, af, 16, 500, {"speed": 190.0, "up": 350.0, "size": 8.0, "life": 1.1, "area": Vector2(28, 9), "hot": 0.3})
			flecks(b_front, p, af, 0.8, 50, 777, 620.0, col(7), col(4), 0.0, TAU, 170.0, 1.5)
			if af >= 0.0:
				lights.append([g, 28.0, 170.0, Color(glow3().x, glow3().y, glow3().z), 1.8 * exp(-3.0 * af)])
		else:
			show_book(finals[i], Vector2(targets[i]) + Vector2(0, 5), [1.02, 1.12, 1.06, 1.18][i % 4], af - 0.03 * float(i % 3), {"speed": 1.35, "start": 0.09, "kick": 0.13, "heat": 1.0 - 0.6 * RBMHeroFx.ramp(af, 0.12, 0.5), "erode": RBMHeroFx.ramp(af, 0.42, 1.25), "light": 0.95, "flip": i % 2 == 1})
			flecks(b_front, p, af, 0.7, 20, 470 + i * 7, 420.0, col(7), col(5), 0.0, TAU, 170.0, 1.4)
			embers(b_front, Rect2(Vector2(targets[i]) + Vector2(-26, -10), Vector2(52, 10)), t, 10, 800 + i * 9, 70.0, col(6), RBMHeroFx.env(af, 0.0, 0.2, 0.8, 1.6), 1.5, 8.0)
	show_lights(light, lights, [[Vector2(targets[0]) + Vector2(0, 5), 30.0 + 420.0 * (1.0 - exp(-3.4 * af)), 0.8 * exp(-3.6 * af)]] if af >= 0.0 else [], {"wave_col": glow3()})
