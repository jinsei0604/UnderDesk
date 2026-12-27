extends "res://src/bossmaker/visuals/encounter/rbm_intro_stage_base.gd"
## つぎはぎのぬいぐるみ（plush）の登場「縫い直し」（2026-11-17 初版、2026-11-19 ユーザーの指摘で部位ごとの糸に作り直し、
## 同日「糸を縫い付ける演出（初版の針）もいれて」で針が縫い目を縫って回る形を足した。表示専用。戦闘の状態・乱数・保存データには触れない）。
## 意味: 裁縫部屋の床に、頭・胴・両腕・両足がバラバラに散らばっている → 胴の縫い目から部位ごとに赤い糸が飛び、それぞれの部位を刺す
## → 糸が張って、足・腕・頭の順に引き寄せられる（足が付くと胴が立ち上がる）→ 付いた所を、赤い糸を通した1本の針が縫い目に沿って
## 3針ずつ縫い付けて回る（1針ごとに体がびくっと動き、縫い跡が1つずつ増える）→ 頭を縫い終えると針が上へ抜け、糸がぷつっと切れる
## → 全身がそろい、色が戻り、ボタンの目が一瞬だけ赤く光る（覚醒後の不気味さの予告）→ かわいく手を振る → 立ち姿・題字。
## 部位の絵は立ち姿（poses.png のコマ 0）を輪郭で切り分けた物（assets_bossmaker/battle/plush/intro_parts/、
## tools/plush/bake_intro_parts.gd が作る。6つを重ねるとコマ 0 と画素が一致する）。部位は動かすだけで、伸縮・回転しない。
## 全部そろった所で立ち姿のコマ 0 に替える（同じ絵なので見た目は変わらない）。手を振るのは全体攻撃のコマ（57/53）。
## 最後の立ち姿は戦闘中の立ち姿と同じ絵・同じ足元。カメラは寄らない（揺れだけ）。
## 2026-12-27 エフェクトを作り直し: 窓の月明かり・よれた糸・針の光・引きずるほこり・縫い目からこぼれる綿・ランプの暖かい光。流れと時刻は今までと同じ。
## 音は1本（assets_bossmaker/audio/plush/intro.wav、tools/plush/audio/build.mjs。演出の0秒＝音の0秒）。

const Data = preload("res://src/bossmaker/visuals/plush/rbm_plush_data.gd")
const ATLAS_PATH := "res://assets_bossmaker/battle/plush/poses.png"
const PARTS_ROOT := "res://assets_bossmaker/battle/plush/intro_parts/"
## 糸で引き寄せる順（足 → 腕 → 頭）。胴は最初から真ん中にあり、足が付くと立ち上がる。
const ORDER := ["leg_l", "leg_r", "arm_l", "arm_r", "head"]
const SOUNDS := ["game:plush/intro"]
const EXTRA_PATHS := [ATLAS_PATH, PARTS_ROOT + "torso.png", PARTS_ROOT + "head.png", PARTS_ROOT + "arm_l.png", PARTS_ROOT + "arm_r.png", PARTS_ROOT + "leg_l.png", PARTS_ROOT + "leg_r.png"]
## 演出の0秒（画面が黒から出る所。fade_in と同じ）
const LEAD := 0.36
## 構えた後、題字を読めるだけ待つ
const HOLD := 0.3
## 時刻（演出の秒）。音（tools/plush/audio/build.mjs）もここを読む。shoot・pull・travel・sew は ORDER の順。
## sew は針がその縫い目の1針目を刺す時刻。1針ごとに stitch 秒（3針）。needle_in は針が飛んでくる時刻、needle_out は抜けて上へ飛ぶ時刻、snap は糸が切れる時刻。
const T := {
	"shoot": [0.5, 0.57, 0.64, 0.71, 0.78], "shot": 0.22, "tighten": 0.95,
	"pull": [1.05, 1.42, 1.79, 2.16, 2.53], "travel": [0.24, 0.24, 0.24, 0.24, 0.32],
	"needle_in": 1.0, "sew": [1.3, 1.67, 2.04, 2.41, 2.86], "stitch": 0.1, "needle_out": 3.16, "snap": 3.4,
	"whole": 3.2, "alive": 3.25, "eye": 3.55, "wave": [3.95, 4.15, 4.35], "settle": 4.55, "title": 4.05, "end": 5.1
}
## 1つの縫い目の針の数
const STITCHES := 3
## 針が飛んでくる所（画面の右上）
const NEEDLE_FROM := Vector2(1180, 110)
## バラバラの時の置き場所（組み上がった位置からのずれ。ステージの画素）。床に寝かせるように、部位の下端を床の高さへ。
const SCATTER := {
	"torso": Vector2(0, 19), "head": Vector2(-160, 104), "arm_l": Vector2(-57, 41), "arm_r": Vector2(90, 30),
	"leg_l": Vector2(-62, 20), "leg_r": Vector2(54, 18),
}
## 縫い目の点（コマ 0 の中の画素。胴と部位の両方に入る輪郭の中心。bake_intro_parts.gd が出す値）
const SEAM := {"head": Vector2(50, 73), "arm_l": Vector2(17, 100), "arm_r": Vector2(77, 107), "leg_l": Vector2(39, 147), "leg_r": Vector2(69, 146)}
## 縫い目の向き（縫い跡の並ぶ向き）
const SEAM_DIR := {"head": Vector2(1, 0), "arm_l": Vector2(0, 1), "arm_r": Vector2(0, 1), "leg_l": Vector2(1, 0.3), "leg_r": Vector2(1, -0.3)}
## 引き寄せる時に浮く高さ（頭は高く持ち上げてから下ろす）
const HOP := {"head": 46.0, "arm_l": 18.0, "arm_r": 18.0, "leg_l": 12.0, "leg_r": 12.0}
const STAND := 0
const WAVE_POSES := [57, 53, 57]
## 足元からの相対（立ち姿のコマ。右の赤茶のボタンの目）
const EYE_RIGHT := Vector2(13, -128)
## 立ち姿のコマの左上（足元からの相対。ANIMATION.frames[0].offset と同じ）
const FRAME_OFFSET := Vector2(-55, -170)
const THREAD := Color("#b8323f")
const NEEDLE := Color("#d8dde6")
const NEEDLE_DARK := Color("#7d8796")
const FLUFF := Color("#eee0bb")
const CORD_D := Color("#4e0f1a")
const CORD_L := Color("#f07a80")
const MOON := Color(0.66, 0.78, 1.0)
const LAMP := Color(1.0, 0.80, 0.52)
const WHITE := Color("#f6f8ff")

var _atlas: Texture2D
var _parts := {}
var _foot := Vector2.ZERO
var _te := 0.0
var _shake := Vector2.ZERO

func prepare() -> void:
	super.prepare()
	_atlas = load(ATLAS_PATH) as Texture2D
	for part in ["torso"] + ORDER:
		_parts[part] = load(PARTS_ROOT + part + ".png") as Texture2D
	_foot = p.boss_foot()
	bs = {"pose": 0, "foot": _foot}

func duration() -> float:
	return LEAD + float(T.end) + HOLD

## 部位の i 番目（ORDER の順）の引き寄せの進み具合（0＝置き場所、1＝付いた）
static func pull_k(i: int, t: float) -> float:
	var a := float(T.pull[i])
	var u := clampf((t - a) / float(T.travel[i]), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

## 部位の組み上がった位置からのずれ（t 秒）
static func part_offset(part: String, t: float) -> Vector2:
	if part == "torso":
		# 両足が付く間に立ち上がる
		var u := clampf((t - float(T.pull[0])) / (float(T.pull[1]) + float(T.travel[1]) - float(T.pull[0])), 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		return Vector2(SCATTER["torso"]) * (1.0 - u)
	var i := ORDER.find(part)
	var k := pull_k(i, t)
	var off: Vector2 = Vector2(SCATTER[part]).lerp(Vector2.ZERO, k)
	off.y -= sin(k * PI) * float(HOP[part])
	return off.round()

## 部位が付く時刻（ORDER の順）
static func arrival_times() -> Array:
	var out: Array = []
	for i in range(ORDER.size()):
		out.append(float(T.pull[i]) + float(T.travel[i]))
	return out

## 針が刺す時刻（全部の縫い目の全部の針。ORDER の順）
static func stitch_times() -> Array:
	var out: Array = []
	for i in range(ORDER.size()):
		for k in range(STITCHES):
			out.append(float(T.sew[i]) + float(T.stitch) * k)
	return out

## t 秒（演出の秒）の本体のコマ。全部そろうまでは -1（部位を別々に描く）
static func frame_at(t: float) -> int:
	var wa: Array = T.wave
	if t < float(T.whole):
		return -1
	if t < float(wa[0]):
		return STAND
	if t < float(wa[1]):
		return WAVE_POSES[0]
	if t < float(wa[2]):
		return WAVE_POSES[1]
	if t < float(T.settle):
		return WAVE_POSES[2]
	return STAND

func _rect(id: int) -> Rect2:
	var r: Array = Data.ANIMATION.frames[id].rect
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))

func _top_left(id: int) -> Vector2:
	var o: Array = Data.ANIMATION.frames[id].offset
	return (_foot + _shake + Vector2(float(o[0]), float(o[1]))).round()

## 部位の左上（ステージの画素）
func _part_top_left(part: String, t: float) -> Vector2:
	var off := part_offset(part, t)
	if t >= float(T.pull[0]) or part == "torso":
		off += _shake
	return (_foot + FRAME_OFFSET + off).round()

## 縫い目の点（部位の側・胴の側）
func _seam_on(part: String, owner: String, t: float) -> Vector2:
	return _part_top_left(owner, t) + Vector2(SEAM[part]) + Vector2(0.5, 0.5)

## 縫い目の k 番目の針の点（組み上がった体の上。縫い目の向きに 7 画素ずつ）
func _stitch_point(i: int, k: int) -> Vector2:
	var part: String = ORDER[i]
	var d: Vector2 = Vector2(SEAM_DIR[part]).normalized()
	return (_foot + _shake + FRAME_OFFSET + Vector2(SEAM[part]) + d * 7.0 * float(k - 1)).round() + Vector2(0.5, 0.5)

## 針の位置と向き（t 秒）。出ていなければ空。初版の針の縫い方: 刺した所で一瞬止まり、浮き上がって次の点へ移る。
func _needle(te: float) -> Array:
	var sew: Array = T.sew
	var st := float(T.stitch)
	var first := _stitch_point(0, 0)
	if te < float(T.needle_in):
		return []
	if te < float(sew[0]):
		# 右上から弧を描いて最初の縫い目へ飛んでくる
		var u := RBMHeroFx.ramp(te, float(T.needle_in), float(sew[0]))
		u = u * u * (3.0 - 2.0 * u)
		var mid := NEEDLE_FROM.lerp(first, 0.5) + Vector2(0, -80)
		var a := NEEDLE_FROM.lerp(mid, u)
		var b := mid.lerp(first, u)
		var dir := (b - a).normalized() if a.distance_to(b) > 0.5 else (first - NEEDLE_FROM).normalized()
		return [a.lerp(b, u), dir]
	for i in range(ORDER.size()):
		var s0 := float(sew[i])
		var e0 := s0 + st * STITCHES
		var next_start := float(sew[i + 1]) if i + 1 < ORDER.size() else float(T.needle_out)
		if te < s0 or te >= next_start:
			continue
		if te < e0:
			# k 針目: 刺す（一瞬止まる）→ 浮き上がって次の点へ
			var k := mini(int((te - s0) / st), STITCHES - 1)
			var a := te - s0 - st * k
			var here := _stitch_point(i, k)
			var there := _stitch_point(i, k + 1) if k + 1 < STITCHES else here + Vector2(6, -10)
			if a < st * 0.3:
				return [here, Vector2(0.45, 1.0).normalized()]
			var u := RBMHeroFx.ramp(a, st * 0.3, st)
			var lift := sin(u * PI) * 10.0
			var pos := here.lerp(there, u) + Vector2(0, -lift)
			return [pos, (there - here + Vector2(0, -lift)).normalized() if here.distance_to(there) > 0.5 else Vector2(0, -1)]
		# 次の縫い目へ跳ぶ（弧）。最後の後は上へ抜ける所へ
		var from := _stitch_point(i, STITCHES - 1) + Vector2(6, -10)
		var to := _stitch_point(i + 1, 0) if i + 1 < ORDER.size() else from
		var u2 := RBMHeroFx.ramp(te, e0, next_start)
		var lift2 := sin(u2 * PI) * 26.0
		return [from.lerp(to, u2) + Vector2(0, -lift2), (to - from).normalized() if from.distance_to(to) > 0.5 else Vector2(0, -1)]
	# 頭を縫い終えたら真上へ抜ける
	var last := _stitch_point(ORDER.size() - 1, STITCHES - 1) + Vector2(6, -10)
	var u3 := RBMHeroFx.ramp(te, float(T.needle_out), float(T.snap))
	if u3 >= 1.0:
		return []
	return [last.lerp(Vector2(last.x + 20.0, -40.0), u3 * u3), Vector2(0.1, -1.0).normalized()]

func act(t: float, _dt: float) -> void:
	fade_in(t, LEAD, 0.25)
	bars(t, 0.30)
	p.se(LEAD, "game:plush/intro", 1.0)
	var te := maxf(0.0, t - LEAD)
	_te = te
	# 部位が付くたび・縫う1針ごとに、付いた体が小さく揺れる（びくっと引かれる）
	_shake = Vector2.ZERO
	for at in stitch_times() + arrival_times():
		var a := te - float(at)
		if a >= 0.0 and a < 0.07:
			_shake = Vector2(2.0 if int(a * 60.0) % 2 == 0 else -2.0, 0.0)
	# 部屋が少し暗い → そろうと明るさが戻る
	dark_bg = 0.32 * (1.0 - RBMHeroFx.ramp(te, float(T.alive), float(T.settle)))
	dark_bg_color = Color(0.03, 0.02, 0.04)
	# 体の色: 命の無い間は色が褪せている → そろうと戻る
	var life := RBMHeroFx.ramp(te, float(T.alive), float(T.alive) + 0.35)
	bs = {"pose": 0, "foot": _foot, "mod": Color(0.6, 0.58, 0.62).lerp(Color.WHITE, life)}
	white = 0.0
	eye = 0.0
	# 頭が付いた時の小さな揺れ（カメラ）
	var la := te - (float(T.pull[4]) + float(T.travel[4]))
	if la >= 0.0 and la < 0.25:
		var k := 1.0 - la / 0.25
		p.camera._offset = (Vector2(sin(la * 70.0), cos(la * 55.0) * 0.5) * 6.0 * k * k * p.camera.shake_strength()).snapped(Vector2(2, 2))
	else:
		p.camera._offset = Vector2.ZERO
	p.camera.apply()
	p.at(LEAD + float(T.whole), "plush_whole", func(): allies_brace(true, 2.0))
	p.at(LEAD + float(T.settle), "plush_relax", func(): allies_brace(false))
	title_card(t, LEAD + float(T.title), Color(0.9, 0.55, 0.5))
	p.body.queue_redraw()
	p.top.queue_redraw()

## 描く順: バラバラの間は奥（下端が上）から手前へ。動いている部位はいちばん前。
func _draw_order(te: float) -> Array:
	var order: Array = ["arm_l", "arm_r", "torso", "head", "leg_r", "leg_l"]
	for i in range(ORDER.size()):
		var k := pull_k(i, te)
		if k > 0.0 and k < 1.0:
			order.erase(ORDER[i])
			order.append(ORDER[i])
	return order

## 本体: バラバラの部位、またはそろった後の承認済みのコマを、等倍・足元で描く（伸縮・回転しない）
func draw_body(ci: CanvasItem) -> void:
	var mod: Color = bs.get("mod", Color.WHITE)
	var id := frame_at(_te)
	if id >= 0:
		if _atlas != null:
			ci.draw_texture_rect_region(_atlas, Rect2(_top_left(id), _rect(id).size), _rect(id), mod)
		return
	for part in _draw_order(_te):
		var tex: Texture2D = _parts.get(part)
		if tex != null:
			ci.draw_texture(tex, _part_top_left(part, _te), mod)

func draw_flat(_ci: CanvasItem) -> void:
	pass

# --- エフェクト（論理ドット＝ステージの半分）-------------------------------------

func build(f: RBMHeroFxBase) -> void:
	f.parts["patch"] = f.live(f.pixel_batch(f.back, false))
	f.parts["beam"] = f.live(f.pixel_batch(f.back))
	f.parts["dust_b"] = f.book_quad(f.back, "dust_back", RBMFxBook.COTTONLIT, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
	f.parts["drag"] = f.live(f.puff_layer(f.back, RBMFxBook.COTTONLIT, RBMFxBook.ATTICDUST))
	f.parts["cotton_b"] = f.live(f.puff_layer(f.back, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["cotton"] = f.live(f.puff_layer(f.front, RBMFxBook.COTTONLIT, RBMFxBook.COTTON))
	f.parts["cord"] = f.live(f.pixel_batch(f.front, false))
	f.parts["dust_f"] = f.book_quad(f.front, "dust_front", RBMFxBook.COTTONLIT, RBMFxBook.ATTICDUST, {"seed": 2.0, "halo": 0.0})
	f.parts["add"] = f.live(f.pixel_batch(f.front))

func step(f: RBMHeroFxBase, t: float) -> void:
	var te := _te
	var g := dot(_foot)
	var out := tail(t)
	var warm := RBMHeroFx.ramp(te, float(T.alive), float(T.alive) + 0.45)
	_moonbeam(f, te, g, smoothstep(0.0, 0.35, te) * (0.95 - 0.65 * warm) * out)
	f.lamp(g + Vector2(26, 0), 56.0, 150.0, LAMP, 0.30 * warm * out)
	_threads(f, te)
	_stitches(f, te)
	_joins(f, te, g)
	# 全部そろって命が宿る: 床に暖かい光がひろがり、綿くずがふわりと浮く
	var a := te - float(T.alive)
	if a >= 0.0:
		f.ripple(g, 12.0 + 170.0 * (1.0 - exp(-3.2 * a)), 0.20 * exp(-3.8 * a), Color(0.70, 0.82, 1.0))
		f.lamp(g, 30.0, 120.0, LAMP, 0.42 * exp(-3.2 * a))
		for i in range(22):
			var u := (a - 0.16 * n1(i, 331)) / (0.8 + 0.5 * n1(i, 332))
			if u <= 0.0 or u >= 1.0:
				continue
			var q := g + Vector2((n1(i, 333) - 0.5) * 92.0 + 4.0 * sin(u * 7.0 + i), -4.0 - (18.0 + 62.0 * n1(i, 334)) * (1.0 - pow(1.0 - u, 1.8)))
			(f.parts["add"] as RBMHeroFxBatch).dot_px(q, 1.0 if i % 3 != 0 else 1.6, Color(1.0, 0.92, 0.76, 0.95 * sin(PI * u)))
	# ボタンの目が一瞬だけ赤く光る（覚醒後の予告。小さな光）
	var ea := te - float(T.eye)
	if ea >= 0.0 and ea < 0.4:
		var k := RBMHeroFx.env(ea, 0.0, 0.04, 0.16, 0.4)
		var at := dot(_foot + EYE_RIGHT)
		RBMHeroRooftop.glow(f.parts["add"], at, 6.5, Color(1.0, 0.08, 0.12, 0.75 * k))
		f.twinkle(f.parts["add"], at, 6.0 * k, Color(1.0, 0.40, 0.40, k))
		f.lamp(g, 30.0, 70.0, Color(1.0, 0.16, 0.18), 0.16 * k)

## 窓から部位の散らばる床へ射す月明かり（桟の影が2本）と、床に落ちた窓の形、漂うほこり
func _moonbeam(f: RBMHeroFxBase, t: float, g: Vector2, power: float) -> void:
	if power <= 0.01:
		return
	var b: RBMHeroFxBatch = f.parts["beam"]
	var src := Vector2(424, -6)
	for i in range(28):
		var u0 := float(i) / 28.0
		var u1 := float(i + 1) / 28.0
		var k0 := power * _bars_k(u0, t)
		var k1 := power * _bars_k(u1, t)
		var a0 := src + Vector2(lerpf(-34, 34, u0), 0)
		var a1 := src + Vector2(lerpf(-34, 34, u1), 0)
		var c0 := g + Vector2(lerpf(-62, 52, u0), 5.0 - 9.0 * absf(u0 - 0.5))
		var c1 := g + Vector2(lerpf(-62, 52, u1), 5.0 - 9.0 * absf(u1 - 0.5))
		b.quad(a0, a1, c1, c0, Color(MOON, 0.08 * k0), Color(MOON, 0.08 * k1), Color(MOON, 0.24 * k1), Color(MOON, 0.24 * k0))
	var pb: RBMHeroFxBatch = f.parts["patch"]
	var c := g + Vector2(-6, 3)
	for r in range(2):
		for i in range(4):
			var x0 := -44.0 + 23.0 * i
			var y0 := -11.0 + 13.0 * r
			var col := Color(0.66, 0.72, 0.98, (0.42 if i == 1 or i == 2 else 0.28) * minf(power, 1.0))
			var a := c + Vector2(x0 - y0 * 0.9, y0)
			var d := c + Vector2(x0 - (y0 + 11.0) * 0.9, y0 + 11.0)
			pb.quad(a, a + Vector2(20, 0), d + Vector2(20, 0), d, col, col, col, col)
	f.lamp(g, 30.0, 100.0, MOON, 0.15 * power)
	for i in range(34):
		var s := fmod(t * (0.05 + 0.05 * n1(i, 601)) + n1(i, 602), 1.0)
		var u := n1(i, 603)
		var q := src.lerp(g, s) + Vector2(lerpf(-34, 34, u) + (u - 0.5) * 46.0 * s + 5.0 * sin(t * 0.8 + i), 0)
		(f.parts["add"] as RBMHeroFxBatch).dot_px(q, 1.0 if i % 3 != 0 else 1.6, Color(WHITE, power * 0.75 * sin(PI * s) * (0.6 + 0.4 * sin(t * 2.2 + i * 2.0))))

static func _bars_k(u: float, t: float) -> float:
	var soft := smoothstep(0.0, 0.26, u) * smoothstep(1.0, 0.74, u)
	var bars_ := 1.0 - 0.45 * exp(-pow((u - 0.36) / 0.045, 2.0)) - 0.45 * exp(-pow((u - 0.64) / 0.045, 2.0))
	return soft * bars_ * (0.88 + 0.12 * sin(t * 1.3 + u * 9.0))

## よれた赤い糸（影・糸・撚り目の照り）
func _cord(f: RBMHeroFxBase, pts: PackedVector2Array, fade: float = 1.0) -> void:
	var b: RBMHeroFxBatch = f.parts["cord"]
	for i in range(pts.size() - 1):
		b.line(pts[i] + Vector2(0, 0.8), pts[i + 1] + Vector2(0, 0.8), 0.9, Color(CORD_D, fade), Color(CORD_D, fade))
	for i in range(pts.size() - 1):
		b.line(pts[i], pts[i + 1], 0.9, Color(THREAD, fade), Color(THREAD, fade))
	var run := 0.0
	for i in range(pts.size() - 1):
		var d := pts[i].distance_to(pts[i + 1])
		if d <= 0.01:
			continue
		var s := fposmod(6.0 - run, 6.0)
		while s < d:
			b.dot_px(pts[i].lerp(pts[i + 1], s / d), 0.5, Color(CORD_L, fade * 0.8))
			s += 6.0
		run += d

## 針（軸の陰影・照り・糸穴）。was: 少し前の位置（速く動く間は光の尾を引く）
func _draw_needle(f: RBMHeroFxBase, tip: Vector2, dir: Vector2, was: Vector2, length: float = 15.0) -> void:
	var b: RBMHeroFxBatch = f.parts["cord"]
	var add: RBMHeroFxBatch = f.parts["add"]
	var tail_ := tip - dir * length
	var side := dir.orthogonal()
	if tip.distance_to(was) > 5.0:
		add.streak(was - dir * length, tail_, 1.6, Color(0.80, 0.88, 1.0, 0.0), Color(0.86, 0.92, 1.0, 0.75))
	b.line(tail_, tip, 2.6, Color("#2c3240"), Color("#2c3240"))
	b.line(tail_, tip - dir * 1.0, 1.4, NEEDLE_DARK, NEEDLE)
	b.line(tail_ + side * -0.5, tip - dir * 3.0 + side * -0.5, 0.7, NEEDLE, Color.WHITE)
	b.line(tail_ - dir * 3.4 - side * 1.3, tail_ - side * 1.3, 1.0, NEEDLE_DARK, NEEDLE)
	b.line(tail_ - dir * 3.4 + side * 1.3, tail_ + side * 1.3, 1.0, NEEDLE_DARK, NEEDLE)
	b.line(tail_ - dir * 3.4 - side * 1.3, tail_ - dir * 3.4 + side * 1.3, 1.0, NEEDLE, NEEDLE)

## 胴の縫い目から部位ごとに飛ぶ糸: 針が先を行く → たるんだ糸が張って震える → 引き寄せる間は縮む
func _threads(f: RBMHeroFxBase, te: float) -> void:
	if te >= float(T.whole):
		return
	var add: RBMHeroFxBatch = f.parts["add"]
	for i in range(ORDER.size()):
		var part: String = ORDER[i]
		var s := float(T.shoot[i])
		if te < s or te >= float(T.pull[i]) + float(T.travel[i]):
			continue
		var from := dot(_seam_on(part, "torso", te))
		var to := dot(_seam_on(part, part, te))
		var grow := RBMHeroFx.ramp(te, s, s + float(T.shot))
		var tip := from.lerp(to, grow)
		var tight := float(T.tighten) + 0.03 * i
		var slack := 1.0 - RBMHeroFx.ramp(te, tight, tight + 0.09)
		var sag := 6.0 * slack * grow
		var ring_ := 2.4 * exp(-9.0 * maxf(te - tight - 0.09, 0.0)) * sin(te * 92.0) * float(te >= tight + 0.09)
		var n := (to - from).normalized().orthogonal()
		var pts := PackedVector2Array()
		for k in range(13):
			var u := float(k) / 12.0
			pts.append(from.lerp(tip, u) + Vector2(0, sin(u * PI) * sag) + n * sin(u * PI) * ring_)
		_cord(f, pts)
		if grow < 1.0:
			var dir := (to - from).normalized()
			_draw_needle(f, tip, dir, from.lerp(to, maxf(0.0, grow - 0.16)), 8.0)
		# 刺さった瞬間: 光と、綿がひとつこぼれる
		var pa := te - (s + float(T.shot))
		if pa >= 0.0 and pa < 0.16:
			f.twinkle(add, to, 9.0 * (1.0 - pa / 0.16), Color(1.0, 0.96, 0.90, 1.0))
		_fluff(f, to, pa, 3, 401 + i * 11, 0.5, true)
		# 糸が張り切った瞬間の小さな光
		var ta := te - tight - 0.09
		if ta >= 0.0 and ta < 0.12:
			f.twinkle(add, from.lerp(to, 0.5), 7.0 * (1.0 - ta / 0.12), Color(1.0, 0.80, 0.80, 0.9))

## 縫い付ける針と縫い跡
func _stitches(f: RBMHeroFxBase, te: float) -> void:
	var b: RBMHeroFxBatch = f.parts["cord"]
	var add: RBMHeroFxBatch = f.parts["add"]
	var mark := 1.0 - RBMHeroFx.ramp(te, float(T.alive) + 0.2, float(T.alive) + 0.8)
	var last := Vector2.INF
	for i in range(ORDER.size()):
		for k in range(STITCHES):
			var at := float(T.sew[i]) + float(T.stitch) * k
			if te < at:
				continue
			var m := dot(_stitch_point(i, k))
			last = m
			if mark > 0.0:
				for d in [Vector2(1.5, 1.0), Vector2(1.5, -1.0)]:
					var v: Vector2 = d
					b.line(m - v, m + v, 0.9, Color(CORD_D, mark), Color(THREAD, mark))
			var ga := te - at
			if ga < 0.12:
				f.twinkle(add, m, 8.0 * (1.0 - ga / 0.12), Color(1.0, 0.95, 0.88, 1.0))
			_fluff(f, m, ga, 2, 501 + i * 17 + k * 5, 0.45, true)
	var needle := _needle(te)
	if not needle.is_empty():
		var npos := dot(Vector2(needle[0]))
		var ndir: Vector2 = needle[1]
		var before := _needle(te - 0.035)
		var was := dot(Vector2(before[0])) if not before.is_empty() else npos
		var eye_pt := npos - ndir * 17.0
		var pts := PackedVector2Array()
		if last == Vector2.INF:
			# 飛んでくる間は、糸が後ろにたなびく
			for k in range(9):
				var u := float(k) / 8.0
				pts.append(eye_pt - ndir * 40.0 * u + ndir.orthogonal() * sin(u * 7.0 - te * 26.0) * 5.0 * u + Vector2(0, 6.0 * u * u))
			_cord(f, pts)
		elif te < float(T.snap):
			var slack := 5.0 * (1.0 - RBMHeroFx.ramp(te, float(T.needle_out), float(T.needle_out) + 0.08))
			for k in range(9):
				var u := float(k) / 8.0
				pts.append(last.lerp(eye_pt, u) + Vector2(0, sin(u * PI) * slack))
			_cord(f, pts)
		_draw_needle(f, npos, ndir, was)
	# 糸がぷつっと切れて、切れ端が丸まりながら縮む
	var sa := te - float(T.snap)
	if sa >= 0.0 and sa < 0.45 and last != Vector2.INF:
		var pts := PackedVector2Array()
		var len_ := 17.0 * (1.0 - RBMHeroFx.ramp(sa, 0.0, 0.45))
		for k in range(8):
			var u := float(k) / 7.0
			pts.append(last + Vector2(2.0 * u + 4.0 * sin(u * 5.0 + sa * 22.0) * u, -len_ * u))
		_cord(f, pts, 1.0 - RBMHeroFx.ramp(sa, 0.25, 0.45))
		if sa < 0.16:
			f.twinkle(add, last + Vector2(3, -18), 11.0 * (1.0 - sa / 0.16), Color(1.0, 0.92, 0.88, 1.0))

## 部位を引きずる床のほこり・付いた所からこぼれる綿。頭は大きく
func _joins(f: RBMHeroFxBase, te: float, g: Vector2) -> void:
	for i in range(ORDER.size()):
		var part: String = ORDER[i]
		var a := te - float(T.pull[i])
		var tex: Texture2D = _parts.get(part)
		if a > 0.0 and a < 0.9 and tex != null:
			var lay := Vector2(dot(_part_center(part)).x, g.y + 3.0)
			for j in range(4 if part == "head" else 3):
				var u := (a - 0.022 * j) / (0.40 + 0.20 * n1(j, 341 + i))
				if u <= 0.0 or u >= 1.0:
					continue
				var way := signf(g.x - lay.x)
				f.book_puff(f.parts["drag"], lay + Vector2(way * (3.0 + 7.0 * j) + (n1(j, 342 + i) - 0.5) * 9.0 - way * 8.0 * u, -2.0 - 8.0 * u), (17.0 + 9.0 * n1(j, 343 + i)) * (0.55 + 0.65 * sqrt(u)), 0.16 + 0.70 * u, i * 5 + j, 0.0, 0.82)
		var aa := te - (float(T.pull[i]) + float(T.travel[i]))
		if aa < 0.0:
			continue
		var head := part == "head"
		var c := dot(_foot + FRAME_OFFSET + Vector2(SEAM[part]))
		_fluff(f, c, aa, 16 if head else 8, 601 + i * 19, 1.3 if head else 1.0)
		if aa < 0.3:
			f.lamp(g, 30.0, 90.0, Color(1.0, 0.92, 0.80), (0.42 if head else 0.20) * exp(-9.0 * aa))
		if head:
			var o := {"fade": 0.48, "speed": 1.45, "start": 0.05, "kick": 0.10, "light": 0.92, "erode": RBMHeroFx.ramp(aa, 0.16, 0.62)}
			f.show_book(f.parts["dust_b"], g + Vector2(0, 3), 0.44, aa, o)
			f.show_book(f.parts["dust_f"], g + Vector2(0, 5), 0.44, aa, o)

func _part_center(part: String) -> Vector2:
	return _foot + FRAME_OFFSET + Vector2(SCATTER[part]) + Vector2(SEAM[part])

## こぼれる綿: ぽんと出て空気で止まり、左右に揺れながらゆっくり落ちて、小さくなって消える
func _fluff(f: RBMHeroFxBase, o: Vector2, a: float, n: int, seed_: int, power: float, dots: bool = false) -> void:
	if a <= 0.0 or a > 1.7:
		return
	var add: RBMHeroFxBatch = f.parts["add"]
	for i in range(n):
		var b := a - 0.05 * n1(i, seed_)
		var life := 0.75 + 0.75 * n1(i, seed_ + 1)
		if b <= 0.0 or b >= life:
			continue
		var u := b / life
		# 体の中心から外へ向けて飛ぶ（体の前に溜まらない）
		var away := signf(o.x - dot(_foot).x) if absf(o.x - dot(_foot).x) > 4.0 else (1.0 if i % 2 == 0 else -1.0)
		var ang := -PI * 0.5 + away * PI * (0.10 + 0.52 * n1(i, seed_ + 2))
		var v := (110.0 + 190.0 * n1(i, seed_ + 3)) * power
		var q := o + Vector2(cos(ang), sin(ang)) * v * (1.0 - exp(-6.0 * b)) / 6.0 + Vector2(4.0 * sin(b * 4.0 + i) * minf(b * 2.0, 1.0), 15.0 * b * b)
		var size_ := (9.0 + 9.0 * n1(i, seed_ + 4)) * sqrt(power) * (0.5 + 0.5 * minf(b / 0.12, 1.0)) * (1.0 - smoothstep(0.70, 1.0, u))
		if not dots and i % 2 == 0 and size_ > 4.0:
			f.book_puff(f.parts["cotton"] if i % 6 == 0 else f.parts["cotton_b"], q, size_ * 1.25, 0.14 + 0.12 * n1(i, seed_ + 5), i + seed_, 0.0, 1.0)
		else:
			add.dot_px(q, 1.4, Color(1.0, 0.95, 0.82, 0.85 * (1.0 - smoothstep(0.6, 1.0, u))))

## 目の位置（共通の目の光で使う。ここでは使わない）
func eye_points() -> Array:
	return [_foot + EYE_RIGHT]
