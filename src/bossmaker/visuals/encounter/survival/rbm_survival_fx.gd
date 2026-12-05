extends RBMHeroFxBase
## 耐久勝利の退場のエフェクトの入れ物（2026-12-04 採用）。ヒーロー・聖獣と同じ部品（RBMHeroFxBase の爆炎・帯・輪・粒）を使う。
## 中身は各ボスの退場のスクリプトの関数（build_fn(fx)・step_fn(fx, t)）。座標は 640×360 の論理ドット（ステージの半分）。

var build_fn: Callable
var step_fn: Callable
var parts := {}

func _build() -> void:
	if build_fn.is_valid():
		build_fn.call(self)

func _step(t: float) -> void:
	if step_fn.is_valid():
		step_fn.call(self, t)

static func pal8(hexes: Array) -> Array:
	return hexes

## 立ち上る煙の柱の玉（ワールド矩形内の座標）。foot は柱の根元（論理ドット）、wid は半分の幅、height は高さ。
## a は始まってからの時間、grow は 0〜1（柱が伸びる量）。heat は色の明るさの中心。
func column(foot_: Vector2, a: float, n: int, seed_: int, wid: float, height: float, grow: float, base_r: float, heat: float, rise_speed: float = 40.0) -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in range(n):
		var fr := RBMHeroFx.r(i, seed_)
		var life := 0.9 + 0.6 * RBMHeroFx.r(i, seed_ + 1)
		var la := fmod(a + life * RBMHeroFx.r(i, seed_ + 2), life)
		var y := foot_.y - height * grow * fr - rise_speed * la
		var sway := sin(la * 3.0 + i) * wid * 0.25
		var x := foot_.x + (RBMHeroFx.r(i, seed_ + 3) - 0.5) * 2.0 * wid * (0.6 + 0.4 * fr) + sway
		var rad := base_r * (0.6 + 0.7 * RBMHeroFx.r(i, seed_ + 4)) * (0.7 + 0.5 * grow) * (1.0 + 0.4 * la)
		var h := clampf(heat + (RBMHeroFx.r(i, seed_ + 5) - 0.5) * 0.3 - 0.2 * fr, 0.02, 1.0)
		out.append(Vector4(x - RBMHeroFx.WORLD.position.x, y - RBMHeroFx.WORLD.position.y, rad, h))
	return out
