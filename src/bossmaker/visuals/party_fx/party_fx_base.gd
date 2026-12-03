class_name RBMPartyFxBase
extends RBMDragonFxBase
## 味方の大技のエフェクト1種類の土台（2026-11-30〜12-02 試作 → 2026-12-02 採用。表示専用。戦闘の状態・乱数には触れない）。
## 竜の部品（属性の段階色 ramp8/col・炎の帯・円・塗りの楕円・稲妻）と、ヒーローのエフェクトの部品（RBMHeroFxBase）を使う。
## 座標はステージの2分の1の論理ドット（ワールド）。体は今の技が描くので、ここは位置（足元・胸）だけを受け取る。

## 音: 前のコマの時刻（host が入れる）と、このコマで鳴らす音 [キー, dB]
var cue_prev := -1.0
var cues: Array = []

## 時刻 at をこのコマで越えたら音を鳴らす
func cue_at(t: float, at: float, key: String, db: float = 0.0) -> void:
	if cue_prev < at and t >= at:
		cues.append([key, db])

## 行動している味方の剣の手元・足元（ワールド。対応する技だけが入れる。2026-12-01）
var hand := Vector2.ZERO
var hero := Vector2.ZERO

## ボスの後ろの層（ボスの絵より下・背景より上。z 0）。back はボスと同じ z なのでボスより手前になる
var under: Node2D
## 行動している味方のキー・足元、ボスの足元・胸、パーティー全員のキーと足元（ワールド）
var actor_key := ""
var actor_home := Vector2.ZERO
var boss_foot := Vector2.ZERO
var boss_chest := Vector2.ZERO
var ally_keys: Array = []
var ally_feet: Array = []

## 味方 i の胸のあたり（ワールド）
func ally_chest(i: int) -> Vector2:
	return Vector2(ally_feet[i]) + Vector2(0, -22)

## 行動している味方の番号（ally_keys の中）
func actor_index() -> int:
	return ally_keys.find(actor_key)

## 味方 i を光らせる（lit 0..1・色）と、一瞬の白い光り（flash）。重ねた時は強い方
func ally_glow(i: int, power: float, color: Color, flash: float = 0.0) -> void:
	if i < 0 or i >= 4:
		return
	var v: Dictionary = view["allies"][i]
	v["lit"] = maxf(float(v.get("lit", 0.0)), power)
	v["lit_col"] = color
	v["flash"] = maxf(float(v.get("flash", 0.0)), flash)


## ギザギザの多角形（中心 c・半径 r・頂点 n・乱れ jag・回転 rot）の頂点
static func jag_poly(c: Vector2, r: float, n: int, jag: float, seed_: int, rot: float = 0.0, squash: float = 1.0) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for i in range(n):
		var th := TAU * float(i) / n + rot
		var k := 1.0 - jag + jag * 2.0 * RBMHeroFx.r(i, seed_)
		pts.append(c + Vector2(cos(th), sin(th) * squash) * r * k)
	return pts

## 結晶（細長いひし形）を、根元 base から向き dir へ長さ length・太さ width で。面ごとに明暗を付ける（左上から光）
func crystal(b: RBMHeroFxBatch, base: Vector2, dir: Vector2, length: float, width: float, light: Color, mid: Color, dark: Color, edge: Color = Color(0, 0, 0, 0)) -> void:
	var n := Vector2(-dir.y, dir.x)
	var tip := base + dir * length
	var shoulder := base + dir * length * 0.62
	var l := shoulder + n * width
	var r := shoulder - n * width
	var lit_left := n.dot(Vector2(-0.6, -0.8)) > 0.0
	b.tri(base, l, tip, light if lit_left else mid, light if lit_left else mid, light if lit_left else mid)
	b.tri(base, tip, r, dark if lit_left else mid, dark if lit_left else mid, dark if lit_left else mid)
	if edge.a > 0.0:
		b.line(base, tip, 1.0, edge, Color(edge, 0.0))

## 氷の結晶の色（明るい面・中の面・影の面。上＝肩、下＝根元。先の面・縁・輪郭）
## 地面の氷の板（ギザギザの楕円。中ほど明るい）
func ice_floor(fill: RBMHeroFxBatch, glow: RBMHeroFxBatch, c: Vector2, r: float, squash: float, alpha: float, seed_: int) -> void:
	if r <= 1.0 or alpha <= 0.0:
		return
	var pts := jag_poly(c, r, 22, 0.22, seed_, 0.0, squash)
	var inner := Color("#cfeeff", 0.55 * alpha)
	var outer := Color("#5aa6e8", 0.35 * alpha)
	for i in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		fill.tri(c, p0, p1, inner, outer, outer)
		glow.line(p0, p1, 1.0, Color(1, 1, 1, 0.5 * alpha), Color(1, 1, 1, 0.5 * alpha))
	# 放射状の霜の筋
	for k in range(9):
		var th := TAU * float(k) / 9.0 + RBMHeroFx.r(k, seed_ + 5) * 0.4
		var q := c + Vector2(cos(th), sin(th) * squash) * r * (0.55 + 0.35 * RBMHeroFx.r(k, seed_ + 6))
		glow.line(c, q, 1.0, Color(1, 1, 1, 0.45 * alpha), Color(0.8, 0.93, 1.0, 0.0))


## 冷気の爆炎の段階色（暗い紺 → 青 → 水色 → 白）
const ICE_BLAST := ["#3468b4", "#4884d0", "#62a2e4", "#84c4f4", "#aadcff", "#d2f0ff", "#f0fbff", "#ffffff"]
## 風の爆発（暗い青緑 → 淡い緑 → 白）
const WIND_BLAST := ["#4a9c84", "#62b498", "#80caae", "#a2dcc4", "#c4ecdb", "#e2f8ef", "#f6fffb", "#ffffff"]

## ギザギザの氷の破片（とがった不規則な形。光の面と影の面を、それぞれ 2 段の色で塗り分ける＝セル調）。
## fill は普通の塗り、glow は加算（白い縁・にじむ光）。opts: alpha, seed, glow（にじみの強さ）, broken（先が折れた形）
const SHARD_LIT := [Color("#bfe6ff"), Color("#f2fbff")]
const SHARD_DARK := [Color("#1d4590"), Color("#3a7fd2")]
func ice_shard(fill: RBMHeroFxBatch, glow: RBMHeroFxBatch, base: Vector2, dir: Vector2, length: float, w: float, opts: Dictionary = {}) -> void:
	if length <= 2.0 or w <= 0.5:
		return
	var a: float = opts.get("alpha", 1.0)
	var sd: int = opts.get("seed", 1)
	var g: float = opts.get("glow", 1.0)
	var broken: bool = opts.get("broken", false)
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var plus_lit := n.dot(Vector2(-0.6, -0.8)) > 0.0
	var lit_s := 1.0 if plus_lit else -1.0
	# 外形（左右それぞれ根元・2つの折れ・先）
	var top_u := 1.0 if not broken else 0.55 + 0.15 * RBMHeroFx.r(sd, 9)
	var tip := base + d * length * top_u + n * w * (RBMHeroFx.r(sd, 1) - 0.5) * 0.5
	var us := [0.0, 0.32 + 0.1 * RBMHeroFx.r(sd, 2), 0.64 + 0.1 * RBMHeroFx.r(sd, 3)]
	var lit_pts: Array[Vector2] = []
	var dark_pts: Array[Vector2] = []
	var ridge: Array[Vector2] = []
	for k in range(3):
		var u: float = us[k] * top_u
		var wu := w * pow(1.0 - u, 0.75)
		var jl := (RBMHeroFx.r(sd * 3 + k, 4) - 0.5) * 0.35 * w * float(k > 0)
		var jd := (RBMHeroFx.r(sd * 3 + k, 5) - 0.5) * 0.35 * w * float(k > 0)
		var c := base + d * length * u
		lit_pts.append(c + n * lit_s * (wu + jl))
		dark_pts.append(c - n * lit_s * (wu + jd))
		ridge.append(c + n * lit_s * wu * (0.25 + 0.15 * RBMHeroFx.r(sd + k, 6)))
	# にじむ光（加算、形を太らせた淡い面）
	if g > 0.0:
		var halo := Color(0.45, 0.8, 1.0, 0.16 * g * a)
		glow.tri(base + n * w * 1.9, base - n * w * 1.9, tip + d * w * 0.8, halo, halo, Color(halo, 0.0))
	# 面: 根元の段（暗め）と上の段（明るめ）。光の面＝ ridge と lit 輪郭の間、影の面＝ ridge と dark 輪郭の間
	for k in range(2):
		var cl: Color = SHARD_LIT[0] if k == 0 else SHARD_LIT[1]
		var cd: Color = SHARD_DARK[0] if k == 0 else SHARD_DARK[1]
		cl.a = a
		cd.a = a
		fill.quad(ridge[k], lit_pts[k], lit_pts[k + 1], ridge[k + 1], cl, cl, cl, cl)
		fill.quad(ridge[k], ridge[k + 1], dark_pts[k + 1], dark_pts[k], cd, cd, cd, cd)
	var top_l := Color(SHARD_LIT[1], a)
	var top_d := Color(SHARD_DARK[1].lightened(0.1), a)
	if broken:
		fill.tri(ridge[2], lit_pts[2], tip, top_l, top_l, Color(1, 1, 1, a))
		fill.tri(ridge[2], tip, dark_pts[2], top_d, Color(1, 1, 1, a), top_d)
	else:
		fill.tri(ridge[2], lit_pts[2], tip, top_l, top_l, top_l)
		fill.tri(ridge[2], tip, dark_pts[2], top_d, top_d, top_d)
	# 影の側の輪郭（濃紺）
	var ol := Color("#0b1c44", 0.9 * a)
	for k in range(2):
		fill.line(dark_pts[k], dark_pts[k + 1], 1.2, ol, ol)
	fill.line(dark_pts[2], tip, 1.2, ol, ol)
	# 白い縁（光の側の輪郭と稜線）・先のきらめき
	var wh := Color(1, 1, 1, 0.95 * a)
	for k in range(2):
		glow.line(lit_pts[k], lit_pts[k + 1], 1.4, wh, wh)
		glow.line(ridge[k], ridge[k + 1], 1.0, Color(1, 1, 1, 0.55 * a), Color(1, 1, 1, 0.75 * a))
	glow.line(lit_pts[2], tip, 1.4, wh, wh)
	glow.line(ridge[2], tip, 1.0, Color(1, 1, 1, 0.75 * a), wh)
	if not broken:
		var gp := base.lerp(tip, 0.82) + n * lit_s * w * 0.12
		glow.quad(gp + d * 3.0, gp + n * 1.4, gp - d * 3.0, gp - n * 1.4, wh, wh, wh, wh)


## ---- 勇者の炎（2026-12-02。party_fx_flame.gdshader）----
## アニメ・ゲームの炎の作り方: 炎の舌（根元が太く先が細い）を足し合わせて流れる形にし、上へ流れるノイズで削って
## 硬い段の色に切る。削られた先は離れたかけらになって昇る。暗い紅の輪郭、中は赤→朱→橙→黄→白い芯。
const FLAME_SHADER := preload("res://src/bossmaker/visuals/party_fx/party_fx_flame.gdshader")
const FLAME_PAL := ["#5a0a14", "#c4161c", "#f0401c", "#ff8424", "#ffd04e", "#fff6d6"]
const FLAME_MAX := 48

## 炎を描く矩形（層 parent に置く。半分の解像度で描いて重ねる）
func flame_quad(parent: Node, params: Dictionary = {}) -> ColorRect:
	var q := ColorRect.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = FLAME_SHADER
	q.material = m
	q.visible = false
	sp(q, {"pal": RBMHeroFx.pal(FLAME_PAL)})
	sp(q, params)
	parent.add_child(q)
	RBMHeroFxHalfRes.wrap(parent, q)
	return q

## 炎の舌を1本足す（ワールド座標）。ang は度（上=0・右が正）、hw は太さの半分、bend は先が横へ曲がる量（長さに対する割合）
static func flame(list: Array, base: Vector2, ang: float, length: float, hw: float, power: float = 1.0, seed_: float = 0.0, bend: float = 0.0) -> void:
	if power <= 0.01 or length <= 0.5 or hw <= 0.3:
		return
	list.append([Vector4(base.x, base.y, length, hw), Vector4(deg_to_rad(ang), power, seed_, bend)])

## このコマの炎の舌を矩形へ渡す。矩形は炎が届く範囲だけに縮める。ノイズの時間は 30 コマ／秒で進める（手描きの2コマ打ち）
func show_flames(q: ColorRect, list: Array, t: float, params: Dictionary = {}) -> void:
	if list.is_empty():
		q.visible = false
		return
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in range(mini(list.size(), FLAME_MAX)):
		var A: Vector4 = list[i][0]
		var B: Vector4 = list[i][1]
		a.append(A)
		b.append(B)
		var base := Vector2(A.x, A.y)
		var tip := base + Vector2(sin(B.x), -cos(B.x)) * A.z
		var m := A.w * 2.2 + absf(B.w) * A.z + 4.0
		lo = lo.min(base.min(tip) - Vector2(m, m))
		hi = hi.max(base.max(tip) + Vector2(m, m))
	var W := RBMHeroFx.WORLD
	lo = lo.floor().max(W.position)
	hi = hi.ceil().min(W.end)
	if hi.x <= lo.x or hi.y <= lo.y:
		q.visible = false
		return
	q.visible = true
	q.position = lo
	q.size = hi - lo
	var p := {"fa": a, "fb": b, "count": a.size(), "flow": floor(t * 30.0) / 30.0, "origin": lo, "size": hi - lo}
	p.merge(params, true)
	sp(q, p)

## 剣の炎: 手元から剣先まで（少し先まで）炎の舌を並べる。fire は 0..1（手元から剣先へ火が走る）、vel は剣先の速さ（炎は動きと逆へなびく）
func blade_flames(list: Array, t: float, fire: float, size_: float, vel: Vector2, power: float = 1.0) -> void:
	if fire <= 0.0 or hand == Vector2.ZERO or mouth == Vector2.ZERO:
		return
	var bd := mouth - hand
	var lean := clampf(-vel.x * 0.09, -55.0, 55.0)
	var drag := clampf(vel.y * 0.04, -12.0, 20.0)
	for k in range(6):
		var u := 0.18 + 0.19 * float(k)
		var on := clampf((fire * 1.25 - u) / 0.2, 0.0, 1.0)
		if on <= 0.0:
			continue
		var p := hand + bd * u
		var ln := (10.0 + 5.0 * float(k)) * size_ * on * (0.88 + 0.12 * sin(t * 19.0 + float(k) * 2.1))
		flame(list, p, lean + 6.0 * sin(t * 6.0 + float(k)), ln + maxf(drag, 0.0), (3.6 + 0.45 * float(k)) * sqrt(size_), power * on, float(k) * 1.7, 0.0)

## ---- 何回も当たる攻撃（2026-12-02 ユーザー「ボス側に連続の当たりがあるのにパーティー側に無いのはおかしい。ボス側と同じやり方で」）----
## 最後の一撃より前の当たりの時刻（この演出の時刻 t）。再生役が stage.begin_multi_hit() に渡し、当たるたびに小さな数字、
## 最後の一撃（今の技の命中）で合計を出す（表示だけ。戦闘の計算・記録は変えない）。何回も当たらない技は空のまま。
func hits() -> Array:
	return []

## 最後の一撃が受け持つ割合（残りを途中の当たりで同じだけ分ける。ボス側の多くと同じ 0.4）
func final_share() -> float:
	return 0.4

## 最後の一撃（合計の数字が出る命中）の時刻。途中の当たりでひるんだボスを元の姿勢へ戻すのは、これより前だけ
func strike_time() -> float:
	return impact()

