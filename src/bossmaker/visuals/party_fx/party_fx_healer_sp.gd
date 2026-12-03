extends RBMPartyFxBase
## 少女・全体SP回復「星霊の泉」（2026-12-02 採用。試作 2026-11-30）: 体の動き（杖を掲げる）と回復の確定・音は今の技のまま。
## 杖の先に青い光の粒が渦巻いて集まり、星のように瞬く → 解放で弾け、光の流れが弧を描いて仲間一人ずつへ飛ぶ（光の尾）
## → 届いた所で足元に小さな陣・青い光の輪・立ち上る光の粒、仲間が青く光る → 光の粒が昇って消える。
## 時刻は rbm_healer_sp.gd（解放 0.61・命中 0.97・長さ 1.48）。自分には届かない（sp_recover_all_no_self）。

const REL := 0.61
const HIT := 0.97

var b_back: RBMHeroFxBatch
var b_glow: RBMHeroFxBatch

func duration() -> float:
	return 1.48

func impact() -> float:
	return HIT

func _wand() -> Vector2:
	return actor_home + Vector2(10, -38)

func _build() -> void:
	b_back = batch(back)
	b_glow = batch(front)

## 光の流れ i の位置（0..1）: 杖から仲間の胸へ、上へふくらむ弧
func _stream(i: int, u: float) -> Vector2:
	var a := _wand()
	var b := ally_chest(i)
	var lift := 50.0 + 20.0 * float(i % 2)
	return a.lerp(b, u) + Vector2(0, -lift * sin(u * PI))

func _step(t: float) -> void:
	for b in [b_back, b_glow]:
		(b as RBMHeroFxBatch).reset()
	var blue := Color("#509cf5")
	var blue_hi := Color("#8cc8ff")
	var pale := Color("#cdeaff")
	var white := Color("#ffffff")
	var violet := Color("#a48cff")
	var me := actor_index()
	# 杖に集まる
	var gather := RBMHeroFx.env(t, 0.08, 0.25, REL - 0.04, REL)
	if gather > 0.0:
		inward(b_glow, _wand(), t, 24, 11, 4.0, 52.0, 1.3, Color(blue_hi, 0.9), gather, 2.2)
		for i in range(10):
			var th := t * 5.0 + float(i) * TAU / 10.0
			var r := 16.0 * (1.0 - 0.6 * RBMHeroFx.ramp(t, 0.2, REL))
			b_glow.dot_px(_wand() + Vector2(cos(th) * r, sin(th) * r * 0.7), 1.0 + float(i % 2), Color(violet if i % 3 == 0 else pale, 0.9 * gather))
		star(b_glow, _wand(), 0.5 * gather * (0.8 + 0.2 * sin(t * 30.0)), 8, 13, 14.0, 2.0, [white, pale, blue_hi])
		# 杖の上に青い魔力の玉が育つ（脈打つ）
		var orb := RBMHeroFx.ramp(t, 0.15, REL) * gather
		var pulse := 1.0 + 0.12 * sin(t * 26.0)
		disc(b_glow, _wand(), (5.0 + 9.0 * orb) * pulse * 1.8, (5.0 + 9.0 * orb) * pulse * 1.8, Color(blue, 0.35 * orb), Color(blue, 0.0), 20)
		disc(b_glow, _wand(), (3.0 + 6.0 * orb) * pulse, (3.0 + 6.0 * orb) * pulse, Color(white, 0.95 * orb), Color(blue_hi, 0.3 * orb), 16)
		circle_line(b_glow, _wand(), (9.0 + 8.0 * orb) * pulse, 1.0, Color(pale, 0.7 * orb), 20, 0.9)
	# 解放: 弾けて、光の流れが仲間へ
	var e := t - REL
	if e >= 0.0 and e < 0.12:
		star(b_glow, _wand(), 1.0 - e / 0.12, 10, 15, 30.0, 3.0, [white, pale, blue_hi])
		circle_line(b_glow, _wand(), 6.0 + 30.0 * RBMHeroFx.burst(e, 9.0), 1.4, Color(pale, 1.0 - e / 0.12), 24, 0.8)
		set_post({"flash": 0.12 * (1.0 - e / 0.12), "flash_col": blue_hi})
	for i in range(ally_feet.size()):
		if i == me:
			continue
		var head := RBMHeroFx.ramp(t, REL, HIT)
		var tail := RBMHeroFx.ramp(t, REL + 0.14, HIT + 0.06)
		if head > 0.0 and tail < 1.0:
			var prev := _stream(i, tail)
			var steps := 18
			for k in range(1, steps + 1):
				var u := lerpf(tail, head, float(k) / steps)
				var p := _stream(i, u)
				var kk := float(k) / steps
				var w := 1.5 + 3.5 * kk
				b_glow.line(prev, p, w * 3.0, Color(blue, 0.3 * kk), Color(blue, 0.3 * kk))
				b_glow.line(prev, p, w * 1.6, Color(blue_hi, 0.55 * kk), Color(blue_hi, 0.6 * kk))
				b_glow.line(prev, p, w * 0.6, Color(pale, 0.9 * kk), Color(white, 0.95 * kk))
				prev = p
			var tip := _stream(i, head)
			disc(b_glow, tip, 14.0, 14.0, Color(blue, 0.4), Color(blue, 0.0), 16)
			disc(b_glow, tip, 6.0, 6.0, Color(white, 0.95), Color(blue_hi, 0.3), 12)
			star(b_glow, tip, 0.35 + 0.1 * sin(t * 40.0 + i), 4, 17 + i, 12.0, 1.6, [white, pale])
			# 光の尾からこぼれる粒
			for k in range(6):
				var u := lerpf(tail, head, RBMHeroFx.r(k + i * 6, 21))
				var p := _stream(i, u) + Vector2(0, fmod(t * 40.0 + k * 7.0, 14.0))
				b_glow.dot_px(p, 1.0, Color(pale, 0.7))
		# 届いた所
		var ha := t - HIT - float(i) * 0.03
		if ha >= 0.0 and ha < 0.55:
			var k2 := 1.0 - ha / 0.55
			var foot: Vector2 = ally_feet[i]
			circle_line(b_back, foot + Vector2(0, 2), 8.0 + 26.0 * RBMHeroFx.burst(ha, 8.0), 1.4, Color(blue_hi, 0.9 * k2), 28, 0.35)
			circle_line(b_back, foot + Vector2(0, 2), 4.0 + 16.0 * RBMHeroFx.burst(ha, 10.0), 1.0, Color(pale, 0.8 * k2), 24, 0.35)
			star(b_glow, ally_chest(i), RBMHeroFx.env(ha, 0.0, 0.03, 0.07, 0.25), 6, 31 + i, 20.0, 2.4, [white, pale, blue_hi])
			for j in range(10):
				var q := fmod(ha * 1.1 + RBMHeroFx.r(j + i * 10, 41), 1.0)
				var p := foot + Vector2((RBMHeroFx.r(j + i * 10, 42) - 0.5) * 26.0, -q * 54.0)
				b_glow.dot_px(p, 1.0 + float(j % 2), Color(pale if j % 3 else violet, 0.9 * k2 * sin(q * PI)))
			ally_glow(i, 0.85 * k2, blue_hi, 1.0 if ha < 0.05 else 0.0)
	for b in [b_back, b_glow]:
		(b as RBMHeroFxBatch).commit()
