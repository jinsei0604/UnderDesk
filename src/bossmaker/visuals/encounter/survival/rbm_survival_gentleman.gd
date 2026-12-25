extends "res://src/bossmaker/visuals/encounter/survival/rbm_survival_base.gd"
## 霧の紳士の耐久勝利「硝子越しの別れ」（2026-12-04 採用。表示専用。戦闘の状態・乱数・保存データには触れない）:
## 帽子のつばに手をかけ、帽子を軽く持ち上げて別れのあいさつ → 紳士の前に一枚の硝子があったことが、光の筋で分かる
## → どこからか一発の銃声。硝子の胸の位置に弾痕が入り、ひびが走る → 硝子が砕け、映っていた紳士の姿もかけらと一緒に落ちて消える
## （そこにいたのは硝子に映った姿だった）→ 霧が流れ、遠い奥で赤い目が一度だけ光って消える → 遠くで鐘。
## 撃破（深く一礼して煙と薔薇の花びらにほどける）とは逆に、倒れずに消える。覚醒後は二丁拳銃の姿のまま（帽子の動きなし）。
## 絵: 覚醒前は本番の紳士のコマ（hat_reach・legacy_hat_lift）、覚醒後は覚醒後の立ち姿（ポーズ0）。かけらは伸縮・回転しない（落ちるだけ）。

const SOUNDS := ["enc:gent_bow", "enc:sparkle", "enc:gent_cock", "game:ice_impact_light", "game:ice_burst", "enc:gent_eyes", "enc:gent_bell", "enc:gent_vanish"]
const GMotion = preload("res://src/bossmaker/visuals/rbm_gentleman_motion.gd")
const ShapeBatch = preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
## 使うコマ（事前読み込み。RBMIntroPlayer.frame_paths_of）
const FRAMES := ["hat_reach_00", "hat_reach_15", "legacy_hat_lift", "legacy_hat_replace"]
const UNIT := 160.0 / 94.0
const TIP := 0.15
const LIFT := 0.62
const GLINT := 1.05
const SHOT := 1.42
const BREAK := 1.72
const EYES := 2.45
const RED := Color(1.0, 0.18, 0.22)
var frame := ""
## かけら: {pts, c, v, delay, face: 面の形, rim: 縁の形}
var _shards: Array = []
var _pane := Rect2()
var _hole := Vector2.ZERO

func duration() -> float:
	return 3.1

func setup() -> void:
	super.setup()
	var h := home()
	_pane = Rect2(h.x - 78, h.y - 214, 150, 222)
	_hole = h + Vector2(-6, -118)
	_build_shards()

func advance(t: float, _dt: float) -> void:
	age = t
	var h := home()
	bs.foot = h
	if not awake:
		if t < TIP:
			frame = "hat_reach_00"
		elif t < TIP + 0.32:
			frame = GMotion.key_pose("hat_reach_%02d" % clampi(int((t - TIP) / 0.32 * 16.0), 0, 15))
		elif t < LIFT:
			frame = "hat_reach_15"
		elif t < LIFT + 0.55:
			frame = "legacy_hat_lift"
		else:
			frame = "legacy_hat_replace"
	else:
		frame = ""
		bs.pose = 0
	p.at(TIP, "cloth", func(): p.sfx.play("enc:gent_bow", -6.0))
	p.at(GLINT, "glint", func(): p.sfx.play("enc:sparkle", -10.0, 0.0, -1.0, 1.3))
	p.at(SHOT, "shot", func():
		p.sfx.play("enc:gent_cock", -8.0)
		p.sfx.play("game:ice_impact_light", -4.0, 0.0, -1.0, 1.25)
		p.camera.shake(2, 0.15)
		_build_shard_meshes())
	p.at(BREAK, "break", func():
		p.sfx.play("game:ice_burst", -2.0, 0.0, -1.0, 1.15)
		p.sfx.play("enc:gent_vanish", -8.0)
		p.camera.shake(3, 0.3))
	p.at(EYES, "eyes", func(): p.sfx.play("enc:gent_eyes", -12.0))
	p.at(2.75, "bell", func(): p.sfx.play("enc:gent_bell", -10.0, 0.0, 2.2))
	if t >= BREAK:
		gone = true

func _build_shards() -> void:
	# 弾痕を中心に、角度と半径で区切ったかけら（硝子の枠で切る）
	var rings := [0.0, 22.0, 52.0, 96.0, 170.0]
	var sectors := 11
	for j in range(rings.size() - 1):
		for i in range(sectors):
			var a0 := TAU * (float(i) + 0.35 * (n1(i, j + 1) - 0.5)) / sectors
			var a1 := TAU * (float(i + 1) + 0.35 * (n1(i + 1, j + 1) - 0.5)) / sectors
			var r0: float = rings[j] * (0.85 + 0.3 * n1(i, j + 7))
			var r1: float = rings[j + 1] * (0.85 + 0.3 * n1(i, j + 8))
			var pts := PackedVector2Array()
			for q in [Vector2(cos(a0), sin(a0)) * r0, Vector2(cos(a1), sin(a1)) * r0, Vector2(cos(a1), sin(a1)) * r1, Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5)) * r1 * 1.05, Vector2(cos(a0), sin(a0)) * r1]:
				var v: Vector2 = _hole + q
				v.x = clampf(v.x, _pane.position.x, _pane.end.x)
				v.y = clampf(v.y, _pane.position.y, _pane.end.y)
				pts.append(v.round())
			var c := Vector2.ZERO
			for v in pts:
				c += v
			c /= pts.size()
			if (pts[2] - pts[0]).length() < 3.0 and (pts[3] - pts[1]).length() < 3.0:
				continue
			var dir := (c - _hole).normalized() if c != _hole else Vector2.UP
			_shards.append({"pts": pts, "c": c, "v": dir * (50.0 + 90.0 * n1(i, j + 20)) + Vector2(20.0 * (n1(i, j + 21) - 0.5), -40.0 * n1(i, j + 22)), "delay": 0.04 * j + 0.03 * n1(i, j + 23)})

## かけらの形を作っておく（1枚ごとに面・色・縁の3つを毎コマ作り直すと、ANGLE で描く PC では1コマ 25 ミリ秒かかった。2026-12-25）。
## 絵の位置（UV）は砕ける時の姿で決まるので、砕ける少し前（銃声）に作る。
func _build_shard_meshes() -> void:
	var tr := _tex_rect()
	var b := ShapeBatch.new()
	for s in _shards:
		var pts: PackedVector2Array = s.pts
		var uvs := PackedVector2Array()
		for v in pts:
			uvs.append((v - tr.position) / tr.size)
		b.polygon(pts, Color.WHITE)
		s.face = b.take_mesh(uvs)
		var closed := pts.duplicate()
		closed.append(pts[0])
		b.polyline(closed, Color.WHITE, 1.0)
		s.rim = b.take_mesh()

func _tex() -> Texture2D:
	return GMotion.texture(frame) if not frame.is_empty() else Sprites.texture(asset, 0)

## 絵の左上と1画素の大きさ（ステージの座標）。
func _tex_rect() -> Rect2:
	var foot: Vector2 = Vector2(bs.foot).round()
	if not frame.is_empty():
		var tex := GMotion.texture(frame)
		return Rect2(foot + Vector2(-72, -112) * UNIT, tex.get_size() * UNIT)
	var m := Sprites.meta(asset)
	return Rect2(Sprites.origin(asset, foot), Vector2(m.canvas) * float(m.scale))

func draw_sprite(ci: CanvasItem, mod: Color) -> void:
	if frame.is_empty():
		Sprites.draw(ci, asset, 0, Vector2(bs.foot), mod)
		return
	ci.draw_set_transform(Vector2(bs.foot).round(), 0.0, Vector2(UNIT, UNIT))
	ci.draw_texture(GMotion.texture(frame), Vector2(-72, -112), mod)
	ci.draw_set_transform(Vector2.ZERO)

func _draw_body(ci: CanvasItem) -> void:
	if not gone:
		draw_sprite(ci, Color.WHITE)
		return
	# 砕けた硝子のかけら（映っていた紳士の姿ごと落ちる）
	var tex := _tex()
	var a := age - BREAK
	if not _shards.is_empty() and not _shards[0].has("face"):
		_build_shard_meshes()
	for s in _shards:
		var la: float = a - float(s.delay)
		var off := Vector2.ZERO
		if la > 0.0:
			off = Vector2(s.v) * la + Vector2(0, 760.0 * la * la)
		var fade := 1.0 - smoothstep(0.45, 0.9, la)
		if fade <= 0.0:
			continue
		# かけらの点はどれも整数の位置なので、動いた量を丸めれば、点を1つずつ丸めた時と同じ位置になる
		var at := Transform2D(0.0, off.round())
		ci.draw_mesh(s.face, tex, at, Color(1, 1, 1, fade))
		# 硝子の面と縁
		ci.draw_mesh(s.face, null, at, Color(0.75, 0.85, 1.0, 0.10 * fade))
		ci.draw_mesh(s.rim, null, at, Color(0.92, 0.97, 1.0, 0.55 * fade))
		if n1(int(s.c.x), int(s.c.y)) > 0.7 and la > 0.0:
			var g := (Vector2(s.c) + off).snapped(Vector2(2, 2))
			ci.draw_rect(Rect2(g, Vector2(2, 2)), Color(1, 1, 1, fade * (0.5 + 0.5 * sin(la * 30.0))))

func draw_top(ci: CanvasItem) -> void:
	var D := 2.0
	# 硝子の存在が光の筋で分かる（斜めの照り返しが横切る）
	if age > GLINT and age < BREAK:
		var k := smoothstep(GLINT, GLINT + 0.15, age)
		ci.draw_rect(_pane, Color(0.75, 0.85, 1.0, 0.06 * k))
		ci.draw_rect(Rect2(_pane.position, Vector2(_pane.size.x, 2)), Color(0.9, 0.95, 1.0, 0.35 * k))
		ci.draw_rect(Rect2(Vector2(_pane.position.x, _pane.end.y - 2), Vector2(_pane.size.x, 2)), Color(0.9, 0.95, 1.0, 0.25 * k))
		ci.draw_rect(Rect2(_pane.position, Vector2(2, _pane.size.y)), Color(0.9, 0.95, 1.0, 0.3 * k))
		ci.draw_rect(Rect2(Vector2(_pane.end.x - 2, _pane.position.y), Vector2(2, _pane.size.y)), Color(0.9, 0.95, 1.0, 0.3 * k))
		var q := clampf((age - GLINT) / 0.4, 0.0, 1.0)
		if q < 1.0:
			var x := lerpf(_pane.position.x - 40.0, _pane.end.x + 40.0, q)
			for w in [[18.0, 0.18], [6.0, 0.4]]:
				var pts := PackedVector2Array()
				for v in [Vector2(x - w[0], _pane.end.y), Vector2(x + w[0], _pane.end.y), Vector2(x + w[0] + 90, _pane.position.y), Vector2(x - w[0] + 90, _pane.position.y)]:
					pts.append(Vector2(clampf(v.x, _pane.position.x, _pane.end.x), v.y))
				ci.draw_colored_polygon(pts, Color(1, 1, 1, float(w[1]) * sin(PI * q)))
	# 弾痕とひび（銃声の後、砕けるまで）
	if age > SHOT and age < BREAK:
		var g := clampf((age - SHOT) / 0.2, 0.0, 1.0)
		ci.draw_rect(Rect2((_hole - Vector2(3, 3)).snapped(Vector2(D, D)), Vector2(6, 6)), Color(0.02, 0.02, 0.05, 0.9))
		ci.draw_rect(Rect2((_hole - Vector2(5, 1)).snapped(Vector2(D, D)), Vector2(10, 2)), Color(1, 1, 1, 0.6))
		for s in _shards:
			var pts: PackedVector2Array = s.pts
			var reach := 30.0 + 160.0 * g
			for i in range(pts.size()):
				var a2: Vector2 = pts[i]
				var b2: Vector2 = pts[(i + 1) % pts.size()]
				if a2.distance_to(_hole) > reach and b2.distance_to(_hole) > reach:
					continue
				ci.draw_line(a2, b2, Color(0.95, 0.98, 1.0, 0.7), 1.0)
		if age < SHOT + 0.08:
			ci.draw_circle(_hole, 14.0, Color(1.0, 0.9, 0.8, 0.5))
	# 霧の奥の赤い目（一度だけ光って消える）
	var e := age - EYES
	if e > 0.0 and e < 0.5:
		var k2 := sin(PI * e / 0.5)
		var c := Vector2(home().x + 300.0, home().y - 230.0)
		for s in [-1.0, 1.0]:
			var at := (c + Vector2(s * 5.0, 0)).snapped(Vector2(D, D))
			ci.draw_rect(Rect2(at - Vector2(10, 4), Vector2(20, 8)), Color(RED, 0.12 * k2))
			ci.draw_rect(Rect2(at - Vector2(2, 1), Vector2(4, 2)), Color(1.0, 0.6, 0.6, k2))
