extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 紅玉スライムの耐久勝利「分かれて逃げる」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 息が切れてぷるぷる震える → 地面へ沈み込んで力をためる → ぽんっと7匹の小さなスライムに分かれる
## → それぞれ跳ねながら右の奥へ逃げていく → 1匹だけ取り残され、振り返ってから慌てて跳ねて追いかける。

const SOUNDS := ["enc:slime_wobble", "enc:slime_splat", "enc:slime_bubble", "enc:slime_drip", "enc:slime_stretch"]
const BODY := Color("d95a4f")
const SHADE := Color("a8383a")
const DEEP := Color("7a2229")
const LIGHT := Color("ffb39c")
const LINE := Color("3a1216")
const EYE := Color("2a0b0f")
const SPLIT := 0.62
const D := 2.0
## 7匹: [出る所(体の幅の割合), 大きさ(ドット), 跳ぶ距離, 高さ, 跳ぶ時間, 最初の待ち, 跳ぶ回数]
const MINIS := [
	[0.26, 30.0, 170.0, 70.0, 0.42, 0.00, 4],
	[0.58, 36.0, 190.0, 60.0, 0.46, 0.05, 4],
	[0.84, 26.0, 175.0, 78.0, 0.38, 0.02, 4],
	[0.44, 24.0, 160.0, 54.0, 0.36, 0.09, 5],
	[0.72, 28.0, 170.0, 66.0, 0.40, 0.12, 4],
	[0.10, 22.0, 150.0, 50.0, 0.34, 0.07, 5],
]
## 取り残される1匹（いちばん小さい）
const LAST := [0.48, 20.0]
const LAST_LOOK := 1.25
const LAST_GO := 1.62

func duration() -> float:
	return 2.75

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	p.at(0.02, "wobble", func(): p.sfx.play("enc:slime_wobble", -3.0))
	if t < SPLIT:
		# 息が切れて震える（><の顔と丸い顔を細かく切り替える）→ 上へ伸びて力をためる → 平たくつぶれる
		if t < 0.40:
			bs.pose = 11 if int(t / 0.07) % 2 == 0 else 7
			bs.foot = h + Vector2(2.0 if int(t / 0.035) % 2 == 0 else -2.0, 0)
		elif t < 0.5:
			bs.pose = 4
			bs.foot = h
		else:
			bs.pose = 3
			bs.foot = h
		p.at(0.18, "sweat", func():
			var r := body_rect()
			p.fx.drops(Vector2(r.position.x + r.size.x * 0.3, r.position.y + 10), 3, LIGHT, 0.35, h.y, 0.6)
			p.fx.drops(Vector2(r.position.x + r.size.x * 0.72, r.position.y + 18), 2, LIGHT, 0.3, h.y, 0.6))
		p.at(0.50, "squeeze", func(): p.sfx.play("enc:slime_stretch", -6.0, 0.0, 0.3))
		return
	p.at(SPLIT, "split", func():
		var r := body_rect()
		p.sfx.play("enc:slime_splat", -1.0)
		p.camera.shake(2, 0.18)
		p.fx.drops(r.get_center() + Vector2(0, 10), 26, BODY, 1.15, h.y, 1.0)
		p.fx.drops(r.get_center() + Vector2(0, 24), 10, LIGHT, 0.8, h.y, 0.8)
		p.fx_back.puff(h, 10, 60, Color(0.85, 0.45, 0.42, 0.45), 0.6))
	gone = true
	# 跳ねる音（着地ごと、少しずつ高さを変える）
	for i in range(MINIS.size()):
		var m: Array = MINIS[i]
		for k in range(int(m[6])):
			var land := SPLIT + float(m[5]) + float(k + 1) * (float(m[4]) + 0.08) - 0.08
			p.at(land, "land%d_%d" % [i, k], func():
				if k < 2:
					p.sfx.play("enc:slime_bubble", -12.0 - 2.0 * k, 0.0, 0.22, 1.1 + 0.08 * i))
	p.at(LAST_LOOK, "look", func(): p.sfx.play("enc:slime_drip", -6.0, 0.0, -1.0, 1.35))
	p.at(LAST_GO, "go", func(): p.sfx.play("enc:slime_bubble", -8.0, 0.0, 0.25, 1.5))

## 1匹の今の足元・つぶれ方・向き。 [foot, sx, sy, look]
func _mini_state(start: Vector2, dist: float, height: float, hop: float, wait: float, hops: int, t: float) -> Array:
	var x := t - SPLIT - wait
	if x < 0.0:
		return [start, 1.25, 0.75, 0.0]
	var cycle := hop + 0.08
	var k := int(x / cycle)
	if k >= hops:
		return [start + Vector2(dist * hops, 0), 1.0, 1.0, 1.0]
	var q := x - k * cycle
	var base := start + Vector2(dist * k, 0)
	if q > hop:
		# 着地してつぶれる
		return [base + Vector2(dist, 0), 1.3, 0.7, 1.0]
	var u := q / hop
	var pos := base + Vector2(dist * u, -4.0 * height * u * (1.0 - u))
	var sx := 0.85 if u > 0.1 and u < 0.9 else 1.15
	var sy := 1.15 if u > 0.1 and u < 0.9 else 0.85
	return [pos, sx, sy, 1.0]

func _draw_body(ci: CanvasItem) -> void:
	if not gone:
		if bs.is_empty():
			return
		draw_sprite(ci, Color.WHITE)
		return
	var h := home()
	var r := Sprites.pose_rect(asset, 0, h)
	var items: Array = []
	for i in range(MINIS.size()):
		var m: Array = MINIS[i]
		var start := Vector2(r.position.x + r.size.x * float(m[0]), h.y)
		var st := _mini_state(start, float(m[2]), float(m[3]), float(m[4]), float(m[5]), int(m[6]), age)
		items.append([st, float(m[1])])
	# 取り残された1匹: 出た所で止まって左右を見る → 振り返る → 大きく2回跳ねて追いかける
	var ls := Vector2(r.position.x + r.size.x * float(LAST[0]), h.y)
	var lst: Array
	if age < LAST_GO:
		var look := 0.0
		if age > SPLIT + 0.35:
			look = -1.0 if int((age - SPLIT - 0.35) / 0.22) % 2 == 0 else 1.0
		if age > LAST_LOOK:
			look = -1.0
		var bob := 2.0 if age > LAST_LOOK and age < LAST_LOOK + 0.12 else 0.0
		lst = [ls + Vector2(0, -bob), 1.0, 1.0, look]
		if age < SPLIT + 0.12:
			lst = [ls, 1.3, 0.7, 0.0]
	else:
		lst = _mini_state(ls, 230.0, 80.0, 0.36, LAST_GO - SPLIT, 3, age)
	items.append([lst, float(LAST[1])])
	# 影 → 本体
	for it in items:
		var st: Array = it[0]
		var foot: Vector2 = st[0]
		var w: float = it[1]
		var air := clampf((h.y - foot.y) / 80.0, 0.0, 1.0)
		var sw := w * D * (1.0 - 0.4 * air)
		ci.draw_rect(Rect2(Vector2(foot.x - sw * 0.5, h.y - 2).snapped(Vector2(D, D)), Vector2(sw, D * 2).snapped(Vector2(D, D))), Color(0.05, 0.02, 0.04, 0.28 * (1.0 - 0.5 * air)))
	for it in items:
		var st: Array = it[0]
		_mini(ci, st[0], float(it[1]) * float(st[1]), float(it[1]) * 0.72 * float(st[2]), float(st[3]))

## 小さなスライム1匹（ドット絵。下辺の中央が足元）。w・h はドット数、look は目の向き（-1 左・+1 右）。
## 親と同じ形（左へ傾いたしずくの先・下の段の影・左上の照り・怒った目）を小さく描き直した物（親の絵は伸縮しない）。
func _mini(ci: CanvasItem, foot: Vector2, w: float, h: float, look: float) -> void:
	if foot.x > 1400.0:
		return
	var wd := maxi(8, int(roundf(w)))
	var hd := maxi(6, int(roundf(h)))
	var f := foot.snapped(Vector2(D, D))
	_dome(ci, f, wd + 2, hd + 1, LINE, false, 1)
	_dome(ci, f + Vector2(0, -D), wd, hd, BODY, true, 0)
	var top := f.y - (hd + 1) * D
	# 照り（左上の細長い楕円＋白い点）
	var hl := Vector2(f.x - wd * 0.16 * D, top + hd * 0.34 * D).snapped(Vector2(D, D))
	var hw := maxf(3.0, roundf(wd * 0.2))
	ci.draw_rect(Rect2(hl - Vector2(hw * 0.5 * D, 0).snapped(Vector2(D, D)), Vector2(hw * D, D * 2)), LIGHT)
	ci.draw_rect(Rect2(hl + Vector2(-hw * 0.5 * D - D, D * 2).snapped(Vector2(D, D)), Vector2(D * 3, D)), LIGHT)
	ci.draw_rect(Rect2(hl + Vector2(-D * 2, 0), Vector2(D * 2, D)), Color(1, 0.88, 0.8))
	# 目（怒った目＝内側の上が下がる。向きで1ドットずらす）
	var ey := roundf((f.y - hd * D * 0.46) / D) * D
	var ex := roundf(wd * 0.16) * D
	var lx := roundf(look) * D
	for sgn in [-1.0, 1.0]:
		var cx: float = roundf((f.x + sgn * ex + lx) / D) * D
		ci.draw_rect(Rect2(Vector2(cx - D, ey), Vector2(D * 3, D * 2)), EYE)
		ci.draw_rect(Rect2(Vector2(cx - D - sgn * D * 1.0 + (D if sgn > 0 else 0.0), ey - D), Vector2(D * 2, D)), EYE)

## しずくの形（下が平ら、先が左へ傾く）。shade=true なら下と右に影の段を付ける。
func _dome(ci: CanvasItem, foot: Vector2, wd: int, hd: int, col: Color, shade: bool, grow: int) -> void:
	for row in range(hd):
		var u := 1.0 - (float(row) + 0.5) / float(hd)
		var half := float(wd) * 0.5 * pow(maxf(0.0, 1.0 - u * u), 0.55 + 0.35 * u)
		var hw := maxf(1.0 + grow, roundf(half))
		var lean := roundf(-u * u * float(wd) * 0.12)
		var y := foot.y - float(hd - row) * D
		var x0 := (roundf(foot.x / D - hw) + lean) * D
		ci.draw_rect(Rect2(Vector2(x0, y), Vector2(hw * 2.0 * D, D)), col)
		if shade:
			if row >= hd - 2:
				ci.draw_rect(Rect2(Vector2(x0 + D, y), Vector2(hw * 2.0 * D - D * 2, D)), SHADE if row == hd - 2 else DEEP)
			else:
				var sw := maxf(1.0, roundf(hw * 0.38))
				ci.draw_rect(Rect2(Vector2(x0 + (hw * 2.0 - sw) * D, y), Vector2(sw * D, D)), SHADE)
