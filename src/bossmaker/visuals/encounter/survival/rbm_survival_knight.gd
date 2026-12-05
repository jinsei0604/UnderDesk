extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 黒鉄の騎士団長の耐久勝利「誓いの石像」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 正面を向いたまま剣を地に突き立て、柄に両手を置いて立つ（金属音・火花）→ 兜の奥の紫の光がゆっくり消えていく
## → 足元から石像に変わっていく（色が抜け、境目に白い石の粉がきらめく）→ 頭まで石になる → 足元から苔が這い上がり、斜めの光が差す。
## 石像はそのまま戦場に残る（倒れない・崩れない）。2026-12-04 ユーザー「後ろを向くのをやめて正面のまま」「ゴーレムと同じように石になって草が生えるように」。
## ポーズ: 0=構え 7=剣を突き立てて柄に両手（どちらも正面。7 は左右反転して描く）

const SOUNDS := ["enc:knight_plant", "enc:knight_ring", "enc:knight_fade", "enc:golem_rumble", "enc:golem_crack", "enc:golem_pebbles"]
const PURPLE := Color(0.72, 0.42, 1.0)
const STONE := Color(1.85, 1.8, 1.7)
const MOSS := [Color("3f6b34"), Color("56873f"), Color("74a64c"), Color("9cc766")]
const PLANT := 0.3
const PET0 := 0.85
const PET1 := 2.05
var visor := 1.0
var front_y := INF
var moss := 0.0
var light := 0.0

func duration() -> float:
	return 3.0

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	bs.pose = 0 if t < PLANT else 7
	# 突き立ててからは左右反転（剣が構えと同じ左側に来る）。2026-12-04 ユーザー「左右反転した状態で石に」
	flip = t >= PLANT
	p.at(PLANT, "plant", func():
		p.sfx.play("enc:knight_plant", -2.0)
		p.camera.shake(2, 0.22)
		var tip := _sword_tip()
		p.fx.sparks(tip, 12, Color(1, 0.95, 0.85), Color(0.8, 0.5, 1.0), -PI / 2, PI * 0.8, 0.7)
		p.fx_back.puff(tip, 6, 40, Color(0.55, 0.5, 0.6, 0.7), 0.6))
	p.at(PLANT + 0.25, "ring", func(): p.sfx.play("enc:knight_ring", -10.0))
	# 兜の奥の光: 少し強まってから、石になるのに合わせて消える
	visor = 1.0 + 0.6 * smoothstep(PLANT, PLANT + 0.3, t) - 1.6 * smoothstep(PET0 + 0.4, PET1, t)
	p.at(PET0, "stone", func():
		p.sfx.play("enc:knight_fade", -10.0)
		p.sfx.play("enc:golem_rumble", -9.0, 0.0, 1.3)
		p.sfx.play("enc:golem_crack", -13.0, 0.0, -1.0, 0.9))
	var r := Sprites.pose_rect(asset, 7, h)
	var q := smoothstep(PET0, PET1, t)
	front_y = lerpf(h.y + 4.0, r.position.y - 6.0, q) if t >= PET0 else INF
	for k in [1.1, 1.45, 1.8]:
		p.at(k, "flake%s" % k, func():
			p.sfx.play("enc:golem_pebbles", -17.0, 0.0, 0.5)
			p.fx.rocks(Vector2(h.x + p.fx.rng.randf_range(-30, 30), front_y), 3, Color(0.7, 0.68, 0.66), 0.35, 0.7, h.y + 4))
	p.at(PET1, "done", func():
		p.sfx.play("enc:golem_crack", -7.0, 0.0, -1.0, 0.75)
		p.camera.shake(1, 0.2))
	moss = smoothstep(PET1 - 0.1, 2.8, t)
	light = smoothstep(2.1, 2.8, t)

func _sword_tip() -> Vector2:
	var r := Sprites.pose_rect(asset, 7, home())
	var x := r.position.x + r.size.x * 0.62
	if flip:
		x = 2.0 * home().x - x
	return Vector2(x, home().y - 2)

## 兜の目の白い線（ポーズ7の頭の所の明るい画素の重心、ポーズの画像の画素）。VISOR_COLOR・VISOR_TOL・VISOR_REGION の find_color() の結果を
## 前もって数えた値（2026-12-04。戦闘中に数えると止まるため）。絵を変えたら test_rbm_survival_exit が数え直して知らせる。
const VISOR_COLOR := Color(0.92, 0.92, 0.95)
const VISOR_TOL := 0.35
const VISOR_REGION := Rect2(184, 152, 148, 70)
const VISOR_7 := Vector2(268.5, 189.5)
func _visor_point() -> Vector2:
	return canvas_to_stage(VISOR_7)

func _draw_body(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	draw_sprite_band(ci, Color.WHITE, -INF, front_y)

func _draw_flat(_ci: CanvasItem) -> void:
	pass

## 石になった下の部分（色を抜く）
func _draw_dissolve(ci: CanvasItem) -> void:
	if bs.is_empty() or front_y == INF:
		return
	p.shader(p.boss_dissolve, "threshold", 0.0)
	p.shader(p.boss_dissolve, "desat", 1.0)
	p.shader(p.boss_dissolve, "rise", 0.0)
	draw_sprite_band(ci, STONE, front_y, INF)

func draw_top(ci: CanvasItem) -> void:
	if bs.is_empty():
		return
	var D := 2.0
	# 兜の奥の紫の光
	if visor > 0.0:
		var c := _visor_point()
		var k := clampf(visor, 0.0, 1.6)
		ci.draw_rect(Rect2(c - Vector2(5, 1), Vector2(10, 2)), Color(PURPLE.lightened(0.4), minf(1.0, k)))
		ci.draw_rect(Rect2(c - Vector2(8, 3), Vector2(16, 6)), Color(PURPLE, 0.25 * k))
	# 石になる境目: 白い石の粉のきらめき
	if front_y != INF and age < PET1 + 0.1:
		var cy := stage_to_canvas(Vector2(0, front_y)).y
		for i in range(60):
			var cc := Vector2(150.0 + 220.0 * n1(i, int(age * 12.0)), cy + 6.0 * (n1(i, 3) - 0.5))
			if not opaque_at(cc, 7):
				continue
			var at := canvas_to_stage(cc).snapped(Vector2(D, D))
			ci.draw_rect(Rect2(at, Vector2(D, D)), Color(1.0, 0.98, 0.92, 0.5 + 0.5 * n1(i, int(age * 20.0) + 7)))
	# 苔と草（足元から這い上がる。絵の不透明な所だけ）
	if moss > 0.0:
		var top := 460.0 - 170.0 * moss
		for i in range(420):
			var cc := Vector2(184.0 + 148.0 * n1(i, 11), 460.0 - 190.0 * pow(n1(i, 12), 1.4))
			if cc.y < top or not opaque_at(cc, 7):
				continue
			var grow := clampf((cc.y - top) / 26.0, 0.0, 1.0)
			var col: Color = MOSS[int(n1(i, 13) * 4.0) % 4]
			var at := canvas_to_stage(cc).snapped(Vector2(D, D))
			ci.draw_rect(Rect2(at, Vector2(D * (1.0 + float(n1(i, 14) > 0.4)), D * (1.0 + float(n1(i, 15) > 0.6)))), Color(col, grow))
		# 足元の草（地面から伸びる細い葉）
		var h := home()
		for i in range(14):
			var gx := h.x - 46.0 + 92.0 * n1(i, 21)
			var gh := (6.0 + 10.0 * n1(i, 22)) * moss
			ci.draw_rect(Rect2(Vector2(gx, h.y - gh).snapped(Vector2(D, D)), Vector2(D, gh).snapped(Vector2(D, D))), Color(MOSS[i % 4], 0.9))
	# 斜めに差す光（左上から）
	if light > 0.0:
		var rr := Sprites.pose_rect(asset, 7, home())
		var c := rr.get_center() + Vector2(0, -20)
		if flip:
			c.x = 2.0 * home().x - c.x
		for k in range(5):
			var w := 30.0 - 5.0 * k
			var a0 := c + Vector2(-260 + 12 * k, -320)
			var a1 := c + Vector2(40 + 12 * k, 140)
			var n := (a1 - a0).normalized().orthogonal() * w
			ci.draw_colored_polygon(PackedVector2Array([a0 - n, a0 + n, a1 + n, a1 - n]), Color(1.0, 0.95, 0.8, 0.035 * light))
