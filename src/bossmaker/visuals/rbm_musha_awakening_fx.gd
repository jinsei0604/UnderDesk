extends "res://src/bossmaker/visuals/rbm_musha_awakened_fx.gd"
## 朽ちた機械武者の覚醒「封剣機構・解放」のエフェクト（2026-12-26）。座標は 640×360 のドット。
## 姿が現れるまで: 錠が外れる白い火花とにじむ墨、闇の中で浮く小石、体へ巻き込まれていく笹の葉と空気。
## 姿が現れる瞬間からは元の演出のまま（風圧は rbm_musha_awakened_vfx.gd の wind_release、飛び散る墨は
## rbm_musha_ink_director.gd の _draw_awakening_burst）。ここでは、浮いていた小石と葉がその風で吹き飛ばされるだけ。
const AwMotion := preload("res://src/bossmaker/visuals/rbm_musha_awakened_motion.gd")
const HOVER_START := 2.7
const WHIRL_START := 2.9
const LEAVES := 22

func _build() -> void:
	b_leaf = pixel_batch(back, false)
	rk = rock_layer(back, RBMFxBook.COURTROCK, RBMFxBook.COURTFIRE)
	rkf = rock_layer(front, RBMFxBook.COURTROCK, RBMFxBook.COURTFIRE)
	lq = RBMFxLiquid.make(front, RBMHeroFx.pal(RBMFxBook.INKLIQUID), {"glow": 0.0, "shine": 0.6})
	b_leaf_f = pixel_batch(front, false)
	b = pixel_batch(front, true)

func _step(t: float) -> void:
	var layers := [rk, rkf, b_leaf, b_leaf_f, b, lq]
	for x in layers:
		x.reset()
	_awake(t)
	for x in layers:
		x.commit()

## 暗がり（rbm_musha_awakened_vfx.gd の _draw_awakening）と同じ濃さ。手前に描く石や葉も、その分だけ暗くする。
static func darkness(t: float) -> float:
	var p := smoothstep(1.4, 4.4, t) * (1.0 - smoothstep(4.8, 6.2, t)) * 0.72
	var e := smoothstep(3.3, 4.6, t) * 0.78 if t > 3.3 and t < 4.8 else 0.0
	return 1.0 - (1.0 - p) * (1.0 - e)

func _awake(t: float) -> void:
	var af := t - AwMotion.AWAKENING_RELEASE
	var lit := 1.0 - 0.92 * darkness(t)
	# 錠が一つずつ外れる: 白い火花と、にじみ出る墨
	for i in range(6):
		var a := t - AwMotion.LOCK_START - i * AwMotion.LOCK_INTERVAL
		if a < 0.0 or a > 0.9:
			continue
		var p: Vector2 = home + Vector2(AwMotion.LOCK_OFFSETS[i]) * 0.5
		var side := -1.0 if i % 2 == 0 else 1.0
		if a < 0.10:
			b.dot_px(p.round(), 2.0, Color(1, 1, 1, 1.0 - a / 0.10))
		flecks(b, p, a, 0.34, 11, 970 + i, 190.0, Color.WHITE, STEEL_TAIL, -0.35 if side > 0.0 else PI + 0.35, PI * 0.5, 320.0, 1.0)
		drops(lq, p, a, 4, 980 + i * 3, {"speed": 80.0, "size": 2.6, "life": 0.9, "spread": PI, "area": Vector2(2, 2), "grav": 520.0, "floor": home.y + 3.0})
	# 闇の中で小石が浮き、笹の葉と空気が体へ巻き込まれていく
	_hover(home, t - HOVER_START, af if af >= 0.0 else -1.0, 18, 1.35, lit)
	if af >= 0.0:
		_blown(af, lit)
	elif t > WHIRL_START:
		var g := smoothstep(2.9, 4.6, t)
		inward(b, home + Vector2(0, -46), t, 46, 610, 26.0, 190.0, 1.0, COOL, 0.30 * g, 1.1 + 0.9 * g)
		for i in range(LEAVES):
			var s := _whirl(i, t - WHIRL_START)
			_leaf(i, s[0], s[1], lit, sin(float(s[2]) * PI) * g, s[3])

## 体のまわりを回りながら引き寄せられる葉 [場所, 向き, 進み具合, 体の手前か]
func _whirl(i: int, a: float) -> Array:
	var q := fposmod(a / 1.5 + _r(i, 991), 1.0)
	var rr := lerpf(150.0, 30.0, pow(q, 1.3)) * (0.7 + 0.5 * _r(i, 992))
	var th := i * 2.399 + a * 1.2 + q * q * 5.0
	var p := home + Vector2(cos(th) * rr, sin(th) * rr * 0.28 - 8.0 - 92.0 * _r(i, 993) * smoothstep(0.0, 1.0, q))
	return [p, Vector2(-sin(th), cos(th) * 0.28).rotated(sin(a * 6.0 + i) * 0.5), q, sin(th) > 0.0]

## 姿が現れた瞬間の風で、集まっていた葉が外へ吹き飛ばされる
func _blown(a: float, lit: float) -> void:
	if a > 1.5:
		return
	var c := home + Vector2(0, -46)
	var k := (1.0 - exp(-2.3 * a)) / 2.3
	for i in range(LEAVES):
		var s := _whirl(i, AwMotion.AWAKENING_RELEASE - WHIRL_START)
		var out: Vector2 = Vector2(s[0]) - c
		var v := (out.normalized() * Vector2(1.0, 0.7) + Vector2(0, -0.12)) * (430.0 + 420.0 * _r(i, 996))
		var p := Vector2(s[0]) + v * k + Vector2(0, sin(a * 7.0 + i) * 5.0 * minf(1.0, a * 2.0) + 26.0 * a * a)
		_leaf(i, p, Vector2(s[1]).rotated(a * (6.0 + 5.0 * _r(i, 997)) * (1.0 if i % 2 == 0 else -1.0) * exp(-0.6 * a)), lit, 1.0 - smoothstep(0.7, 1.5, a), s[3])

func _leaf(i: int, p: Vector2, dir: Vector2, lit: float, alpha: float, near: bool) -> void:
	var dv := dir * (3.0 + 2.0 * _r(i, 994))
	var nn := Vector2(-dv.y, dv.x).normalized() * 1.1
	var c := Color("#4c6a2c").lerp(Color("#8aa648"), _r(i, 995)) * lit
	c.a = alpha
	var bb: RBMHeroFxBatch = b_leaf_f if near else b_leaf
	bb.tri(p - dv, p + nn, p + dv, c, c, c)
	bb.tri(p - dv, p - nn, p + dv, c, c, c)
