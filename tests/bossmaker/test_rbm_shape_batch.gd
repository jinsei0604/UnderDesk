extends GutTest
## 多角形・折れ線のまとめ描き（rbm_shape_batch.gd、2026-12-25）。エンジンの draw_colored_polygon・draw_polyline と同じ頂点になる事と、
## それを使う演出（宇宙飛行士・技名の帯・足元の影・機械武者の墨・黒竜の覚醒と撃破・登場と退場の粒・紳士とぬいぐるみと宇宙飛行士の退場）が、
## 溜めた物を描き残さず、1コマに数回の描画で済む事。
## 絵そのものが同じ事は実GPUで画素を比べて確かめた。
const Batch := preload("res://src/bossmaker/visuals/rbm_shape_batch.gd")
const AstronautVfx := preload("res://src/bossmaker/visuals/rbm_astronaut_vfx.gd")
const AstronautFx := preload("res://src/bossmaker/visuals/rbm_astronaut_fx.gd")
const SkillBanner := preload("res://src/bossmaker/rbm_battle_skill_banner.gd")
const BattleUi := preload("res://src/bossmaker/rbm_fullscreen_battle_ui.gd")
const InkDirector := preload("res://src/bossmaker/visuals/rbm_musha_ink_director.gd")
const InkDots := preload("res://src/bossmaker/visuals/rbm_musha_ink_dots.gd")
const DragonAwakenFx := preload("res://src/bossmaker/visuals/dragon/rbm_dragon_awaken_fx.gd")
const DragonDefeat := preload("res://src/bossmaker/visuals/encounter/defeat/rbm_defeat_dragon_awakened.gd")
const GentlemanExit := preload("res://src/bossmaker/visuals/encounter/survival/rbm_survival_gentleman.gd")
const PlushExit := preload("res://src/bossmaker/visuals/encounter/survival/rbm_survival_plush_awakened.gd")
const AstronautExit := preload("res://src/bossmaker/visuals/encounter/survival/rbm_survival_astronaut_awakened.gd")

class Counting:
	extends "res://src/bossmaker/visuals/rbm_shape_batch.gd"
	var flushes := 0
	var shapes := 0
	func polygon(p: PackedVector2Array, color: Color) -> void:
		shapes += 1
		super(p, color)
	func polygon_colors(p: PackedVector2Array, colors: PackedColorArray) -> void:
		shapes += 1
		super(p, colors)
	func polyline(p: PackedVector2Array, color: Color, width: float) -> void:
		shapes += 1
		super(p, color, width)
	func polyline_colors(p: PackedVector2Array, colors: PackedColorArray, width: float) -> void:
		shapes += 1
		super(p, colors, width)
	func segment(a: Vector2, b: Vector2, color: Color, width: float) -> void:
		shapes += 1
		super(a, b, color, width)
	func rect(r: Rect2, color: Color) -> void:
		shapes += 1
		super(r, color)
	func circle(at: Vector2, radius: float, color: Color) -> void:
		shapes += 1
		super(at, radius, color)
	func flush(item: CanvasItem) -> void:
		if not is_empty():
			flushes += 1
		super(item)

func test_polygon_uses_the_same_triangles_as_the_engine() -> void:
	var b := Batch.new()
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(5, 4), Vector2(0, 10)])
	b.polygon(shape, Color.RED)
	b.polygon(shape, Color.BLUE)
	var tri := Geometry2D.triangulate_polygon(shape)
	assert_eq(b._points.size(), 10)
	assert_eq(b._colors.size(), 10)
	assert_eq(b._colors[0], Color.RED)
	assert_eq(b._colors[9], Color.BLUE)
	assert_eq(b._indices.size(), tri.size() * 2)
	for i in tri.size():
		assert_eq(b._indices[i], tri[i])
		assert_eq(b._indices[tri.size() + i], tri[i] + 5, "2つ目は点の番号をずらす")

## エンジンが三角形に切れない形（ねじれた形・点が足りない形）は、エンジンと同じく描かれない
func test_a_shape_that_cannot_be_cut_is_not_drawn() -> void:
	var b := Batch.new()
	var twisted := PackedVector2Array([Vector2(0, 0), Vector2(10, 10), Vector2(10, 0), Vector2(0, 10)])
	assert_true(Geometry2D.triangulate_polygon(twisted).is_empty())
	b.polygon(twisted, Color.RED)
	b.polygon_colors(twisted, PackedColorArray([Color.RED, Color.RED, Color.RED, Color.RED]))
	b.polygon(PackedVector2Array([Vector2(0, 0), Vector2(8, 0)]), Color.RED)
	assert_true(b._points.is_empty() and b._colors.is_empty(), "点も色も残らない")
	b.segment(Vector2(4, 4), Vector2(4, 4), Color.RED, 1.0)
	b.polyline(PackedVector2Array([Vector2(1, 1)]), Color.RED, 1.0)
	assert_true(b.is_empty())

func test_a_line_is_a_box_around_its_two_points() -> void:
	var b := Batch.new()
	b.polyline(PackedVector2Array([Vector2(2, 5), Vector2(12, 5)]), Color.WHITE, 2.0)
	assert_eq(Array(b._points), [Vector2(2, 4), Vector2(2, 6), Vector2(12, 4), Vector2(12, 6)])
	assert_eq(Array(b._indices), [0, 1, 2, 1, 2, 3])

func test_corners_ends_and_closed_lines_follow_the_engine() -> void:
	# 直角の角は、幅の半分ずつ両方の向きへ出る
	var b := Batch.new()
	b.polyline(PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)]), Color.WHITE, 2.0)
	var want := [Vector2(0, -1), Vector2(0, 1), Vector2(11, -1), Vector2(9, 1), Vector2(11, 10), Vector2(9, 10)]
	assert_eq(b._points.size(), 6)
	for i in 6:
		assert_almost_eq(b._points[i].distance_to(want[i]), 0.0, 0.0001, "点 %d" % i)
	assert_eq(Array(b._indices), [0, 1, 2, 1, 2, 3, 2, 3, 4, 3, 4, 5])
	# 閉じた線は、始めと終わりの点も角として扱う
	var ring := Batch.new()
	ring.polyline(PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10), Vector2(0, 0)]), Color.WHITE, 2.0)
	assert_almost_eq(ring._points[0].distance_to(Vector2(-1, -1)), 0.0, 0.0001)
	assert_almost_eq(ring._points[8].distance_to(Vector2(-1, -1)), 0.0, 0.0001)
	# 同じ点が続いても、折り返しても、頂点は点の数の2倍で、おかしな値にならない
	var odd := Batch.new()
	odd.polyline(PackedVector2Array([Vector2(0, 0), Vector2(0, 0), Vector2(8, 0), Vector2(8, 0), Vector2(0, 0), Vector2(3, 1)]), Color.WHITE, 3.0)
	assert_eq(odd._points.size(), 12)
	for p in odd._points:
		assert_true(p.is_finite() and p.length() < 20.0)

func test_circle_is_a_fan_of_64_triangles() -> void:
	var b := Batch.new()
	b.circle(Vector2(5, 5), 4.0, Color.WHITE)
	assert_eq(b._points.size(), 66)
	assert_eq(b._indices.size(), 192)
	assert_eq(b._points[65], Vector2(5, 5))
	assert_almost_eq(b._points[0].distance_to(Vector2(9, 5)), 0.0, 0.0001)

## 円の三角形の番号は作っておいた表から写す。ほかの形の後でも、何百個でも、番号は自分の円の点を指す
func test_circles_after_other_shapes_point_at_their_own_corners() -> void:
	var b := Batch.new()
	b.rect(Rect2(0, 0, 4, 4), Color.RED)
	b.circle(Vector2(30, 40), 2.0, Color.GREEN)
	b.rect(Rect2(8, 0, 4, 4), Color.BLUE)
	for i in 40:
		b.circle(Vector2(100 + i, 50), 3.0, Color.WHITE)
	assert_eq(b._points.size(), b._colors.size(), "点と色の数がそろう")
	assert_eq(b._indices.size(), 6 + 192 + 6 + 192 * 40)
	for i in range(6, 6 + 192):
		assert_almost_eq(b._points[b._indices[i]].distance_to(Vector2(30, 40)), 0.0 if i % 3 == 0 else 2.0, 0.001)
		assert_eq(b._colors[b._indices[i]], Color.GREEN)
	assert_eq(b._points[b._indices[6 + 192]], Vector2(8, 0), "円の後の四角も自分の点を指す")
	for k: int in [0, 17, 39]:
		var at := 6 + 192 + 6 + 192 * k
		assert_eq(b._points[b._indices[at]], Vector2(100 + k, 50))
		assert_almost_eq(b._points[b._indices[at + 1]].distance_to(Vector2(103 + k, 50)), 0.0, 0.001)
		assert_almost_eq(b._points[b._indices[at + 191]].distance_to(Vector2(103 + k, 50)), 0.0, 0.001)
		assert_eq(b._colors[b._indices[at + 100]], Color.WHITE)

class CountingFx:
	extends "res://src/bossmaker/visuals/encounter/rbm_encounter_fx.gd"
	func _init() -> void:
		super()
		_batch = Counting.new()

## 登場・撃破・退場の粒（煙・湯気・火花・岩など）: 何百個あっても、線と輪の前で分かれるだけで、数回の描画で済む
func test_the_encounter_particles_are_drawn_with_a_few_calls() -> void:
	var fx := CountingFx.new()
	add_child_autoqfree(fx)
	fx.wisps(Vector2(300, 300), 30, Color(0.9, 0.9, 0.9, 0.5))
	fx.puff(Vector2(200, 300), 20, 60, Color(0.9, 0.9, 0.9, 0.9))
	fx.sparks(Vector2(300, 300), 12, Color.WHITE, Color.ORANGE)
	fx.rocks(Vector2(400, 300), 10, Color.GRAY)
	fx.embers(Vector2(500, 300), 10, Color.ORANGE)
	fx.drops(Vector2(600, 300), 10, Color.GREEN)
	fx.stars(Vector2(600, 200), 5, Color.YELLOW)
	fx.flash(Vector2(300, 300), 40.0, 1.0, Color.WHITE)
	fx.ray_burst(Vector2(300, 300), 8, 80.0, 1.0, Color.WHITE)
	fx.advance(0.1)
	for i in 3:
		await get_tree().process_frame
	var count: Counting = fx._batch
	assert_true(count.is_empty(), "描き残しが無い")
	assert_gt(count.shapes, 200)
	assert_between(count.flushes, 1, 4, "形 %d 個を %d 回で描く" % [count.shapes, count.flushes])
	fx.shock(Vector2(300, 300), 10.0, 90.0, 1.0, Color.WHITE)
	count.flushes = 0
	fx.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(count.is_empty())
	assert_between(count.flushes, 1, 5, "輪の前でも分かれる")

func test_a_filled_box_is_two_triangles() -> void:
	var b := Batch.new()
	b.polygon(PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(0, 8)]), Color.RED)
	b.rect(Rect2(10, 20, 4, 6), Color.BLUE)
	assert_eq(Array(b._points).slice(3), [Vector2(10, 20), Vector2(10, 26), Vector2(14, 26), Vector2(14, 20)])
	assert_eq(Array(b._indices).slice(3), [3, 4, 5, 3, 5, 6])
	assert_eq(b._colors.size(), 7)
	assert_eq(b._colors[6], Color.BLUE)

func test_every_corner_can_have_its_own_colour() -> void:
	var b := Batch.new()
	b.polygon_colors(PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(0, 8)]), PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]))
	assert_eq(Array(b._colors), [Color.RED, Color.GREEN, Color.BLUE])
	b.polyline_colors(PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(16, 0)]), PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]), 2.0)
	assert_eq(Array(b._colors).slice(3), [Color.RED, Color.RED, Color.GREEN, Color.GREEN, Color.BLUE, Color.BLUE], "線の両側は同じ色")
	assert_eq(b._points.size(), b._colors.size())

## 技名の帯: 氷のつららや石のかけら（数十〜百個）も、2回の描画で済む
func test_the_skill_banner_draws_its_pieces_in_two_calls() -> void:
	for kind: String in ["FIRE", "ICE", "LIGHTNING", "WIND", "NEUTRAL", ""]:
		var banner: Control = SkillBanner.new()
		var count := Counting.new()
		banner._batch = count
		add_child_autoqfree(banner)
		banner._content = {"message": false}
		banner._kind = kind
		banner._make_bits()
		banner._age = 0.45
		banner._leave_at = 5.0
		banner.visible = true
		banner.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_between(count.flushes, 1, 2, "%s: 形 %d 個を %d 回で描く" % [kind, count.shapes, count.flushes])
		assert_true(count.is_empty(), "描き残しが無い")
		if kind == "ICE":
			assert_gt(count.shapes, 60)

class ShadowStage:
	extends Control
	var _party_keys: Array = ["0", "1"]
	var _visuals := {}
	var _homes := {}

## 足元の影: 止まっている間は描き直さない。動いた時・隠れた時だけ描き直す
func test_the_ground_shadows_are_drawn_again_only_when_they_change() -> void:
	var stage := ShadowStage.new()
	add_child_autoqfree(stage)
	for key in stage._party_keys:
		var actor := Control.new()
		actor.position = Vector2(100.0 + 80.0 * int(key), 300)
		stage.add_child(actor)
		stage._visuals[key] = actor
		stage._homes[key] = actor.position
	var shadows: Control = BattleUi.GroundShadows.new()
	shadows.stage = stage
	var draws := [0]
	shadows.draw.connect(func() -> void: draws[0] += 1)
	stage.add_child(shadows)
	await wait_physics_frames(4)
	assert_eq(shadows._shown.size(), 2)
	assert_eq(shadows._shown[0], [Vector2(100, 298), 1.0])
	var before: int = draws[0]
	await wait_physics_frames(6)
	assert_eq(draws[0], before, "止まっている間は描き直さない")
	stage._visuals["1"].position.x += 40.0
	stage._visuals["1"].position.y -= 60.0
	await wait_physics_frames(4)
	assert_gt(draws[0], before, "動いたら描き直す")
	assert_eq(shadows._shown[1][0], Vector2(220, 298), "跳んでも影は地面に残る")
	stage._visuals["0"].visible = false
	await wait_seconds(0.3)
	assert_eq(shadows._shown.size(), 1, "隠れた味方の影は消える")

## 機械武者の墨: 短い間に色が変わる間は1つのまとまりのまま、長く続いた後は1色のまとまりとして出す
func test_the_ink_keeps_short_colour_changes_in_one_bundle() -> void:
	var ink = autofree(InkDirector.new())
	var paper: Node2D = autofree(Node2D.new())
	var piece := PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(0, 8)])
	ink._polygon(paper, piece, ink.INK)
	ink._circle(paper, Vector2(4, 4), 2.0, ink.GLOSS)
	ink._polygon(paper, piece, ink.INK)
	assert_eq(ink._batch.size(), 3 + 192 + 3, "色が変わってもまとめ続ける")
	assert_eq(ink._batch_colors.size(), 3 + 192, "色が変わる前までの色")
	assert_eq(ink._batch_colors[2], ink.INK)
	assert_eq(ink._batch_colors[3], ink.GLOSS)
	ink._flush()
	assert_true(ink._batch.is_empty() and ink._batch_colors.is_empty())
	for i in 13:
		ink._circle(paper, Vector2(4, 4), 2.0, ink.GLOSS)
	ink._polygon(paper, piece, ink.INK)
	assert_eq(ink._batch.size(), 3, "長く続いた色は、先に1色で出してある")
	assert_true(ink._batch_colors.is_empty())
	ink._flush()

## 黒い円は「並べる描き方」に入り、ほかの色が入った後の円は、重なりの順を守るため三角形で描く
func test_black_ink_circles_are_placed_as_copies_of_one_circle() -> void:
	assert_eq(InkDots.INK, InkDirector.INK, "同じ黒")
	var ink = autofree(InkDirector.new())
	var paper: Node2D = autofree(Node2D.new())
	var dots := InkDots.new()
	ink._dots = dots
	dots.begin()
	ink._circle(paper, Vector2(30, 40), 2.5, ink.INK)
	ink._polygon(paper, PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(0, 8)]), ink.INK)
	ink._chain(paper, [Vector2(0, 0), Vector2(10, 0)], [3.0, 3.0])
	assert_eq(dots._count, 1 + 6 + 1, "2px ごとの円と終わりの円")
	assert_eq(ink._batch.size(), 3, "三角形は多角形の分だけ")
	assert_eq(Array(dots._data.slice(0, 8)), [2.5, 0.0, 0.0, 30.0, 0.0, 2.5, 0.0, 40.0])
	ink._circle(paper, Vector2(4, 4), 1.0, ink.GLOSS)
	ink._circle(paper, Vector2(4, 4), 3.0, ink.INK)
	assert_eq(dots._count, 8, "照りの後の黒い円は、照りより上に描くので並べる方には入れない")
	ink._flush()
	assert_true(dots.is_empty() and ink._batch.is_empty())
	assert_eq(dots._pool[0].visible_instance_count, 8)
	assert_eq(dots._pool[0].instance_count, 64)
	for i in 70:
		ink._circle(paper, Vector2(i, 0), 2.0, ink.INK)
	ink._flush()
	assert_eq(dots._pool.size(), 2, "同じコマの中では別の入れ物")
	assert_eq(dots._pool[1].visible_instance_count, 70)
	dots.begin()
	ink._circle(paper, Vector2(1, 2), 2.0, ink.INK)
	ink._flush()
	assert_eq(dots._pool.size(), 2, "次のコマは初めの入れ物を使い直す")
	assert_eq(dots._pool[0].visible_instance_count, 1)
	ink._dots = null

## 見えている部品（1つ＝1回の描画）の数と、その中の形（粒・線・破片）の数
func _drawn(layers: Array) -> Dictionary:
	var out := {"calls": 0, "shapes": 0}
	for layer: Node in layers:
		for node in layer.find_children("*", "CanvasItem", true, false):
			if not (node as CanvasItem).is_visible_in_tree():
				continue
			if node is RBMFxSprites:
				out.calls += int(not node._p.is_empty())
				out.shapes += node._p.size() / 6
			elif node is RBMHeroFxBatch:
				out.calls += int(not node._p.is_empty())
				out.shapes += node._p.size() / 3
			elif node is ColorRect and ((node as ColorRect).color.a > 0.0 or (node as ColorRect).material != null):
				out.calls += 1
	return out

## 宇宙飛行士の操作盤・照準・落ちてくる物の光・覚醒の星・支援の光: 1コマの形を数回の描画にまとめ、描き残しが無い
func test_the_astronaut_draws_its_shapes_with_a_few_calls() -> void:
	var most := 0
	for spec: Array in [["single", 1.5, 8], ["single", 2.6, 10], ["all", 2.0, 8], ["awakening", 5.0, 400], ["heal", 1.6, 60], ["buff", 1.6, 60]]:
		var vfx: Node2D = AstronautVfx.new()
		var count := Counting.new()
		vfx._batch = count
		vfx.kind = str(spec[0])
		vfx.boss = Vector2(440, 270)
		vfx.target = Vector2(200, 270)
		vfx.age = float(spec[1])
		add_child_autoqfree(vfx)
		for i in 3:
			await get_tree().process_frame
		assert_gt(count.shapes, int(spec[2]), str(spec[0]))
		assert_between(count.flushes, 1, 4, "%s: 形 %d 個を %d 回で描く" % [spec[0], count.shapes, count.flushes])
		assert_true(count.is_empty(), "描き残しが無い")
		most = maxi(most, count.shapes)
		vfx.queue_free()
	assert_gt(most, 400)

## 宇宙飛行士の爆発・岩・砂ぼこり・ブラックホール（2026-12-26 から rbm_astronaut_fx.gd）: 何百個の粒も、層ごとに1回の描画にまとまる
func test_the_astronaut_explosions_are_drawn_with_a_few_calls() -> void:
	for spec: Array in [["single", 3.45], ["all", 3.45], ["planet", 4.4], ["blackhole", 5.3], ["awakening", 6.7]]:
		var layers: Array = []
		for i in 5:
			layers.append(add_child_autoqfree(Node2D.new()))
		var fx = AstronautFx.new()
		fx.kind = str(spec[0])
		fx.under = layers[1]
		fx.mid = layers[2]
		fx.top = layers[4]
		fx.hits = [Vector2(105, 150), Vector2(173, 172), Vector2(108, 210), Vector2(173, 228)]
		layers[0].add_child(fx)
		fx.setup(layers[0], layers[3], [])
		fx.advance(float(spec[1]), "normal", Vector2(390, 238))
		await get_tree().process_frame
		var drawn := _drawn(layers)
		assert_gt(drawn.shapes, 60, str(spec[0]))
		assert_between(drawn.calls, 4, 30, "%s: 形 %d 個を %d 回で描く" % [spec[0], drawn.shapes, drawn.calls])

## 黒竜の覚醒（2026-12-26 から dragon/rbm_dragon_awaken_fx.gd）: 炎・煙・岩・火の粉（数百個）は、層ごとに1回の描画にまとまる
func test_the_dragon_awakening_draws_its_flames_with_a_few_calls() -> void:
	var back: Node2D = add_child_autoqfree(Node2D.new())
	var front: Node2D = add_child_autoqfree(Node2D.new())
	var fx = DragonAwakenFx.new()
	fx.awakened = true
	fx.mid = front
	fx.home = Vector2(480, 260)
	fx.mouth = Vector2(440, 170)
	fx.eye = Vector2(446, 176)
	back.add_child(fx)
	fx.setup(back, front, [])
	var most := 0
	for at: float in [0.6, 0.95, 1.4, 1.8, 2.2, 3.1, 3.3, 3.9]:
		fx.advance(at, "", fx.home)
		await get_tree().process_frame
		var drawn := _drawn([back, front])
		assert_gt(drawn.shapes, 5, "%.2f 秒" % at)
		assert_between(drawn.calls, 1, 26, "%.2f 秒: 形 %d 個を %d 回で描く" % [at, drawn.shapes, drawn.calls])
		most = maxi(most, drawn.shapes)
	assert_gt(most, 100)

class DefeatPlayer:
	extends RefCounted
	func boss_foot() -> Vector2:
		return Vector2(960, 520)

## 黒竜の撃破（覚醒後）: 光の筋・輪・火の粉（200個ほど）を数回の描画にまとめ、描き残しが無い
func test_the_dragon_explosion_draws_its_sparks_with_a_few_calls() -> void:
	var most := 0
	for at: float in [0.3, 0.55, 0.62, 0.8, 1.1, 1.6, 2.4]:
		var defeat = DragonDefeat.new()
		var count := Counting.new()
		defeat._batch = count
		defeat.p = DefeatPlayer.new()
		defeat.active = true
		defeat.core = Vector2(970, 430)
		defeat._make_cloud_shapes()
		defeat.age = at
		var paper: Node2D = add_child_autoqfree(Node2D.new())
		paper.draw.connect(func() -> void: defeat.draw_top(paper))
		for i in 3:
			await get_tree().process_frame
		assert_between(count.flushes, 1, 4, "%.2f 秒: 形 %d 個を %d 回で描く" % [at, count.shapes, count.flushes])
		assert_true(count.is_empty(), "描き残しが無い")
		most = maxi(most, count.shapes)
	assert_gt(most, 100)

## 溜めた形は、位置と色を変えて何度も描ける形（ArrayMesh）にして取っておける
func test_a_bundle_can_be_kept_as_a_shape_to_draw_again() -> void:
	var b := Batch.new()
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(8, 8), Vector2(0, 8)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	b.polygon(shape, Color.RED)
	var mesh := b.take_mesh(uvs)
	assert_true(b.is_empty(), "取った後は空になる")
	assert_eq(mesh.get_surface_count(), 1)
	var data := mesh.surface_get_arrays(0)
	assert_eq((data[Mesh.ARRAY_VERTEX] as PackedVector2Array if data[Mesh.ARRAY_VERTEX] is PackedVector2Array else data[Mesh.ARRAY_VERTEX]).size(), 4)
	assert_eq((data[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 6)
	assert_eq((data[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size(), 4)
	assert_null(data[Mesh.ARRAY_COLOR], "色は描く時に決める")
	b.polygon(shape, Color.BLUE)
	assert_eq(b._points.size(), 4, "取った後も続けて使える")
	assert_eq(mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size(), 6, "取った形は変わらない")
	assert_eq(Batch.new().take_mesh().get_surface_count(), 0, "何も無い時は空の形")

## 霧の紳士の耐久勝利: 砕ける硝子のかけらは、形を1度だけ作って、毎コマは位置と色だけで描く
func test_the_glass_shards_are_made_once() -> void:
	var exit = GentlemanExit.new()
	exit.p = DefeatPlayer.new()
	exit.asset = "gentleman"
	exit.bs = {"pose": 0, "foot": Vector2(960, 520)}
	exit.frame = "legacy_hat_replace"
	exit._pane = Rect2(882, 306, 150, 222)
	exit._hole = Vector2(954, 402)
	exit._build_shards()
	assert_gt(exit._shards.size(), 25)
	exit._build_shard_meshes()
	var faces: Array = []
	for s: Dictionary in exit._shards:
		assert_lte(s.face.get_surface_count(), 1)
		assert_eq(s.rim.get_surface_count(), 1, "縁はどのかけらにもある")
		faces.append(s.face)
	assert_gt(faces.filter(func(m): return m.get_surface_count() == 1).size(), 25)
	exit.gone = true
	var paper: Node2D = add_child_autoqfree(Node2D.new())
	var draws := [0]
	paper.draw.connect(func() -> void:
		draws[0] += 1
		exit._draw_body(paper))
	for at: float in [0.0, 0.2, 0.5, 1.2]:
		exit.age = GentlemanExit.BREAK + at
		paper.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
	assert_gt(draws[0], 3)
	for i in faces.size():
		assert_same(exit._shards[i].face, faces[i], "描くたびに作り直さない")

## ぬいぐるみ（覚醒後）の綿と布の切れ端・宇宙飛行士（覚醒後）のブラックホール: 1回の描画にまとめ、描き残しが無い
func test_the_exits_draw_their_pieces_with_one_call() -> void:
	for spec: Array in [[PlushExit, "plush_awakened", 3.0, 100], [PlushExit, "plush_awakened", 2.2, 20], [AstronautExit, "astronaut_awakened", 1.5, 20]]:
		var exit = spec[0].new()
		var count := Counting.new()
		exit._batch = count
		exit.p = DefeatPlayer.new()
		exit.asset = spec[1]
		exit.bs = {"pose": 0, "foot": Vector2(960, 520)}
		exit.age = spec[2]
		if spec[0] == AstronautExit:
			exit._r = 60.0
			exit._pull = 0.9
		var paper: Node2D = add_child_autoqfree(Node2D.new())
		var draws := [0]
		paper.draw.connect(func() -> void:
			draws[0] += 1
			exit.draw_top(paper))
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(draws[0], 1)
		assert_eq(count.flushes, 1, "%s %.1f 秒" % [spec[1], spec[2]])
		assert_gt(count.shapes, int(spec[3]))
		assert_true(count.is_empty(), "描き残しが無い")
