extends "res://src/bossmaker/visuals/encounter/rbm_defeat_stage_base.gd"
## 忘れ去られたぬいぐるみの撃破の、本体（コマ絵・オーラ）と、はじける綿・布きれ（覚醒前・覚醒後で共通）。

const Data := preload("res://src/bossmaker/visuals/plush/rbm_plush_data.gd")
const POSES := "res://assets_bossmaker/battle/plush/poses.png"
const AURA := "res://assets_bossmaker/battle/plush/aura-v5.png"
const SCRAP := [[Color("#3a2f24"), Color("#b8a27a"), Color("#dccaa0")], [Color("#1c2a2a"), Color("#4d6663"), Color("#7e9a94")], [Color("#2a1a16"), Color("#6c4c40"), Color("#9a7060")], [Color("#38131a"), Color("#8a3a44"), Color("#b8606a")]]
var aw := false
var atlas: Texture2D
var aura_tex: Texture2D
var aura_k := 0.0
## 本体のコマ絵の時刻（秒）
var _t := 0.0

func prepare() -> void:
	aw = asset == "plush_awakened"
	atlas = load(POSES)
	if aw:
		aura_tex = load(AURA)
	aura_k = 0.62 if aw else 0.0
	blow = {"hot": Color("#fff6e4"), "cool": Color("#c090e0") if aw else Color("#ffd9a0"), "light": Color(0.80, 0.72, 1.0) if aw else Color(1.0, 0.90, 0.72), "chips": [], "count": 0, "size": 0.0, "dust": RBMFxBook.ROTCOTTON if aw else RBMFxBook.COTTON, "spark": 14}

func _frame(t: float) -> Dictionary:
	var a: Dictionary = Data.ANIMATION.animations["awakened_defeat" if aw else "normal_defeat"]
	return Data.ANIMATION.frames[int(a.frames[clampi(int(maxf(t, 0.0) * float(a.fps) + 0.00001), 0, a.frames.size() - 1)].id)]

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	var r := _frame(_t)
	var rect := Rect2(r.rect[0], r.rect[1], r.rect[2], r.rect[3])
	ci.draw_texture_rect_region(atlas, Rect2((Vector2(bs.foot) + Vector2(r.offset[0], r.offset[1])).round(), rect.size), rect, mod)

func pose_area(_pose: int, foot: Vector2) -> Rect2:
	var r := _frame(_t)
	return Rect2(foot + Vector2(r.offset[0], r.offset[1]), Vector2(r.rect[2], r.rect[3]))

func _draw_body(ci: CanvasItem) -> void:
	if aura_k <= 0.0 or bs.is_empty():
		return
	var r: Array = Data.AURA.frames[posmod(int(maxf(blow_t, 0.0) * 12.0), 48)]
	ci.draw_texture_rect_region(aura_tex, Rect2((Vector2(bs.foot) - Vector2(160, 286)).round(), Vector2(320, 320)), Rect2(r[0], r[1], 320, 320), Color(1, 1, 1, minf(1.0, aura_k * 1.3)))

## 腹からはじけた綿: 勢いよく出て空気で止まり、左右に揺れながらゆっくり落ちて床に積もる
func _cotton(f: RBMHeroFxBase, o: Vector2, a: float, n: int, seed_: int, power: float, fade_from: float) -> void:
	var g := dot(Vector2(bs.foot))
	for i in range(n):
		var b := a - 0.22 * n1(i, seed_)
		if b <= 0.0:
			continue
		var ang := -PI * 0.5 + (n1(i, seed_ + 1) - 0.5) * PI * 1.5
		var v := (60.0 + 190.0 * n1(i, seed_ + 2)) * power
		var out := (1.0 - exp(-4.6 * b)) / 4.6
		var size_ := 14.0 + 15.0 * pow(n1(i, seed_ + 3), 1.6)
		var fy := g.y + 2.0 + 20.0 * (n1(i, seed_ + 4) - 0.30)
		var fall := maxf(0.0, b - 0.18) * (17.0 + 11.0 * n1(i, seed_ + 5)) * (1.0 - exp(-3.0 * b))
		var q := o + Vector2(cos(ang), sin(ang)) * v * out + Vector2(0, fall)
		var lands := q.y >= fy - size_ * 0.28
		var sway := 5.0 * sin(b * (2.0 + 1.3 * n1(i, seed_ + 6)) + i) * minf(b, 1.0) * (0.0 if lands else 1.0)
		q.x += sway
		q.y = minf(q.y, fy - size_ * 0.28)
		var fade := 1.0 - smoothstep(fade_from, fade_from + 0.6, a - 0.3 * n1(i, seed_ + 7))
		if fade <= 0.02:
			continue
		f.book_puff(f.parts["cotton"] if i % 3 != 0 else f.parts["cotton_b"], q, size_ * (0.55 + 0.45 * minf(b / 0.2, 1.0)), 0.16 + 0.14 * n1(i, seed_ + 8), i, 0.0, 1.0, fade)

## 布きれとボタン・糸くず。ひらひら落ちて床に残る
func _scraps(f: RBMHeroFxBase, o: Vector2, a: float, n: int, seed_: int, power: float, fade: float) -> void:
	var g := dot(Vector2(bs.foot))
	var c: RBMHeroFxBatch = f.parts["cloth"]
	for i in range(n):
		var b := a - 0.14 * n1(i, seed_)
		if b <= 0.0:
			continue
		var ang := -PI * 0.5 + (n1(i, seed_ + 1) - 0.5) * PI * 1.3
		var v := Vector2(cos(ang), sin(ang)) * (90.0 + 150.0 * n1(i, seed_ + 2)) * power
		var fy := g.y + 1.0 + 24.0 * (n1(i, seed_ + 3) - 0.30)
		var out := (1.0 - exp(-3.4 * b)) / 3.4
		var q := o + v * out + Vector2(0, 52.0 * maxf(0.0, b - 0.10) * (1.0 - exp(-2.4 * b)))
		var down := q.y >= fy
		q.y = minf(q.y, fy)
		if not down:
			q.x += 4.0 * sin(b * 5.0 + i)
		if i % 5 == 4:
			# ボタン: 丸い板に穴が2つ
			var r := 3.0
			var flat := 0.42 if down else absf(cos(b * 7.0 + i)) * 0.8 + 0.2
			f.cog(c, q, r, 4, 0.0, flat, [Color("#141018"), Color("#2c3a48"), Color("#52687c"), Color("#8ea6b8")], fade)
			continue
		f.pane(c, q, 3.4 + 2.6 * n1(i, seed_ + 4), i, (b * 4.0 + i) if not down else i * 1.3, (cos(b * 6.0 + i)) if not down else 0.36, SCRAP[i % 4], fade)

## コマ絵（時刻 t の絵）を、足元 foot（ステージ）に立っている形のまま欠片に割る。hub: 細かく割れる所（ステージ）
func cut_frame(parent: Node2D, t: float, foot: Vector2, n: int, seed_: int, hub: Vector2) -> Node2D:
	var keep := _t
	_t = t
	var r := _frame(t)
	_t = keep
	var s := Shards.make(parent, atlas)
	var src := Rect2(r.rect[0], r.rect[1], r.rect[2], r.rect[3])
	s.cut(src, (foot + Vector2(r.offset[0], r.offset[1])) * 0.5 - src.position * 0.5, 0.5, n, seed_, hub * 0.5)
	return s
