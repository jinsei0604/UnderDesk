extends GutTest
## 登場（全15ボス）と HP での撃破（覚醒前15・覚醒後10）の共通の契約テスト（2026-12-27 エフェクトの作り直しから）。
## 本物の挑戦の戦闘画面で、場面を1つずつテストの手で最後まで進める。見た目・音・重さは実GPUと動画で確かめる。
## - 最後まで進む。撃破では体が消える。戦闘の状態は変えず、終われば（やめれば）足した層が全部無くなり、元の見た目へ戻る
## - 撃破の後に床へ残る物は、ユーザーが決めた物だけ（2026-12-27: 宝石・鱗・牙・炎は残さない。騎士は剣だけ）
## - 使う「本」とシェーダーの一覧（RBMFxBook.SCENES）は、実際に使った物とぴったり同じで、事前読み込みに宣言されている
##   （書き忘れると初めての再生で一瞬止まり、余計に書くと使わない絵を戦闘の間ずっと持つ）
const Runner = preload("res://tests/bossmaker/encounter_scene_runner.gd")
const VictoryPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_victory_player.gd")
const IntroPlayer = preload("res://src/bossmaker/visuals/encounter/rbm_intro_player.gd")
## 撃破の後、床に残る物（部品の名前。"pieces" は体から切り出した欠片）。ここに無いボスは何も残らない（2026-12-27 ユーザーの決定）
const STAYS := {
	"knight": ["pieces", "slab"], # 突き立った剣と、割れた石畳
	"dragon": ["add"], # 焼けた床から上る火の粉
	"musha": ["leaves", "pieces"], # 笠と散った葉
	"musha_awakened": ["mound", "pieces", "shadow"], # 灰の山と、突き立った刀
	"gentleman": ["petals2", "pieces"], # 帽子と花びら
	"gentleman_awakened": ["cloth", "pieces"], # 帽子と衣
	"astronaut_awakened": ["add"], # 漂う星の光
	"plush": ["add", "beam", "cloth", "cotton", "cotton_b", "patch"], # 破れた布と綿
	"lion": ["add", "sword", "sword_glow"], "lion_awakened": ["add", "sword", "sword_glow"], # 剣
	"flower": ["flower", "glow", "shaft"], "flower_awakened": ["add", "flower", "petals", "shaft"], # 照らされた一輪
	"lava": ["pieces", "pool"], "lava_awakened": ["pieces", "pool", "steam"], # 岩の山
	"clock": ["add", "chain", "floor", "glass", "shaft", "watch"], "clock_awakened": ["add", "chain", "shaft", "watch"], # 照らされた懐中時計
}
## ふだんの戦闘でもう使っている（だから宣言しない）シェーダー: 本体の絵・覚醒後の常時のオーラ
const ALREADY_IN_USE := ["rbm_encounter_sprite", "sun_aura", "pool", "dark_aura"]
static var _runs := {}

func _collect(node: Node, run: Dictionary) -> void:
	if node is CanvasItem and (node as CanvasItem).material is ShaderMaterial:
		var m := (node as CanvasItem).material as ShaderMaterial
		var path := m.shader.resource_path
		if path.begins_with(RBMFxBook.SHADERS):
			run.shaders[path.get_file().get_basename()] = true
			for uniform_ in ["book", "map"]:
				var tex: Variant = m.get_shader_parameter(uniform_)
				if tex is Texture2D and (tex as Texture2D).resource_path.begins_with(RBMFxBook.DIR):
					run.books[(tex as Texture2D).resource_path.get_file().get_basename()] = true
		elif not path.is_empty():
			run.other[path] = true
	for child in node.get_children(true):
		_collect(child, run)

func _new_run(r: RefCounted) -> Dictionary:
	var run := {"books": {}, "shaders": {}, "other": {}, "r": r}
	run["look"] = func() -> void:
		for n in r.added:
			if is_instance_valid(n):
				_collect(n, run)
	return run

func _close(run: Dictionary) -> void:
	run.erase("look")
	run.erase("r")

func _defeat_run(asset: String) -> Dictionary:
	if _runs.has(asset):
		return _runs[asset]
	var r = Runner.defeat(self, asset.trim_suffix("_awakened"), asset.ends_with("_awakened"))
	var run := _new_run(r)
	run["asset"] = r.asset
	run["gone_before"] = r.player.defeat.gone
	run.look.call()
	r.begin(run.look)
	run["gone_at_begin"] = r.player.defeat.gone
	var d: float = r.player.defeat.duration()
	r.to(d, run.look)
	run["gone"] = r.player.defeat.gone
	run["boss_hidden"] = not r.stage._visuals.boss.visible
	r.to(d + 1.5, run.look)
	run["left"] = r.showing()
	run["untouched"] = r.battle_untouched()
	r.player.cancel()
	await get_tree().process_frame
	await get_tree().process_frame
	run["layers"] = r.leftovers()
	run["restored"] = r.stage._visuals.boss.visible and r.stage.scale == Vector2.ONE and r.allies_at_home()
	_close(run)
	_runs[asset] = run
	return run

func _intro_run(boss: String) -> Dictionary:
	var key := "intro:" + boss
	if _runs.has(key):
		return _runs[key]
	var r = Runner.intro(self, boss)
	var run := _new_run(r)
	run.look.call()
	var d: float = r.player.duration
	r.to(d - 0.02, run.look)
	run["boss_hidden"] = not r.stage._visuals.boss.visible
	r.to(d + 2.0)
	run["state"] = str(r.player.state)
	run["untouched"] = r.battle_untouched()
	await get_tree().process_frame
	await get_tree().process_frame
	run["restored"] = r.stage._visuals.boss.visible and r.stage.scale == Vector2.ONE and r.allies_at_home()
	run["layers"] = r.leftovers()
	_close(run)
	_runs[key] = run
	return run

func test_every_defeat_ends_without_the_body_and_cancel_restores_the_stage() -> void:
	assert_eq(VictoryPlayer.DEFEAT.size(), 25)
	for asset: String in VictoryPlayer.DEFEAT:
		var run: Dictionary = await _defeat_run(asset)
		assert_eq(run.asset, asset, "the stage shows the form that is defeated")
		assert_false(run.gone_before, "%s: still standing at the final blow" % asset)
		assert_true(run.boss_hidden, "%s: only the defeat draws the body" % asset)
		# ぬいぐるみの覚醒前だけは、破れた布と綿が床に残る（2026-12-27 採用）
		assert_eq(run.gone, asset != "plush", "%s: the body is gone at the end" % asset)
		assert_true(run.untouched, "%s: the battle state is untouched" % asset)
		assert_eq(run.layers, [], "%s: no layer remains after leaving" % asset)
		assert_true(run.restored, "%s: the boss, the camera and the allies are back" % asset)

func test_only_the_chosen_things_stay_on_the_floor() -> void:
	for asset: String in VictoryPlayer.DEFEAT:
		var run: Dictionary = await _defeat_run(asset)
		assert_eq(run.left, STAYS.get(asset, []), "%s: what is left behind" % asset)

func test_every_entrance_hands_the_battle_over() -> void:
	assert_eq(IntroPlayer.CHOREO.size(), 15)
	for boss: String in IntroPlayer.CHOREO:
		var run: Dictionary = await _intro_run(boss)
		assert_eq(run.state, "done", "%s: plays to the end" % boss)
		assert_true(run.boss_hidden, "%s: only the entrance draws the body" % boss)
		assert_true(run.untouched, "%s: the battle state is untouched" % boss)
		assert_true(run.restored, "%s: the boss, the camera and the allies are ready" % boss)
		assert_eq(run.layers, [], "%s: no layer remains in the battle" % boss)

func test_leaving_in_the_middle_of_an_entrance_leaves_nothing() -> void:
	for boss: String in IntroPlayer.CHOREO:
		var r = Runner.intro(self, boss)
		r.to(r.player.duration * 0.6)
		assert_false(r.leftovers().is_empty(), boss)
		r.player.cancel()
		await get_tree().process_frame
		await get_tree().process_frame
		assert_eq(r.leftovers(), [], "%s: no layer remains" % boss)
		assert_true(r.stage._visuals.boss.visible, boss)
		assert_true(r.allies_at_home(), "%s: the allies are back" % boss)

func test_the_scene_table_is_exactly_what_each_scene_draws_with() -> void:
	var scenes := {}
	for asset: String in VictoryPlayer.DEFEAT:
		scenes["defeat:" + asset] = await _defeat_run(asset)
	for boss: String in IntroPlayer.CHOREO:
		scenes["intro:" + boss] = await _intro_run(boss)
	for key: String in RBMFxBook.SCENES:
		assert_true(scenes.has(key), "no line for a scene that does not exist: " + key)
	for key: String in scenes:
		var run: Dictionary = scenes[key]
		var used_books: Array = run.books.keys()
		var used_shaders: Array = run.shaders.keys()
		used_books.sort()
		used_shaders.sort()
		var line: Array = RBMFxBook.SCENES.get(key, ["", ""])
		assert_eq(" ".join(PackedStringArray(used_books)), str(line[0]), "%s: books" % key)
		assert_eq(" ".join(PackedStringArray(used_shaders)), str(line[1]), "%s: shaders" % key)
		var id := key.get_slice(":", 1)
		var warm: Array = VictoryPlayer.warm_paths(id, Runner.PARTY) if key.begins_with("defeat:") else IntroPlayer.warm_paths(id, Runner.PARTY)
		for path: String in warm:
			assert_true(ResourceLoader.exists(path), "%s: %s" % [key, path])
		for path: String in run.other:
			if not ALREADY_IN_USE.has(path.get_file().get_basename()):
				assert_has(warm, path, "%s: prepared before the scene starts" % key)
