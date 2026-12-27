extends GutTest
## 焼いた爆発・煙・しぶきの「本」（RBMFxBook、2026-12-26 覚醒できるボス10体のエフェクトの作り直し）の契約テスト。
## - 一覧に書いた絵とシェーダーが全部あり、大きさ・小さくした絵（ミップマップ。爆発のまわりの光に使う）が合っている
## - 技ごとの一覧（USES）が、本物の再生で実際に使った物とぴったり同じ
##   （書き忘れると初めての再生で止まり、余計に書くと使わない絵を戦闘の間ずっと持つ）。登場・撃破（SCENES）は test_rbm_encounter_scenes.gd
## 見た目そのものは実GPUの動画で確かめる（ここでは測らない）。
const PARTY := ["hero", "butler", "healer", "samurai"]
## [ボス, 種類, 覚醒後か, USES の名前]
const MOVES := [
	["lava", "single", false, "lava:pre_single"], ["lava", "all", false, "lava:pre_all"], ["lava", "awakening", false, "lava:awaken"], ["lava", "single", true, "lava:post_single"], ["lava", "all", true, "lava:post_all"],
	["dragon", "single", false, "dragon:dive"], ["dragon", "all", false, "dragon:breath"], ["dragon", "awakening", false, "dragon:awakening"], ["dragon", "single", true, "dragon:focused_breath"], ["dragon", "all", true, "dragon:meteors"],
	["astronaut", "single", false, "astronaut:single"], ["astronaut", "all", false, "astronaut:all"], ["astronaut", "awakening", false, "astronaut:awakening"], ["astronaut", "single", true, "astronaut:planet"], ["astronaut", "all", true, "astronaut:blackhole"],
	["lion", "single", false, "lion:pre_single"], ["lion", "all", false, "lion:pre_all"], ["lion", "awakening", false, "lion:awaken"], ["lion", "single", true, "lion:post_single"], ["lion", "all", true, "lion:post_all"],
	["flower", "single", false, "flower:pre_single"], ["flower", "all", false, "flower:pre_all"], ["flower", "awakening", false, "flower:awaken"], ["flower", "single", true, "flower:post_single"], ["flower", "all", true, "flower:post_all"],
	["clock", "single", false, "clock:pre_single"], ["clock", "all", false, "clock:pre_all"], ["clock", "awakening", false, "clock:awaken"], ["clock", "single", true, "clock:post_single"], ["clock", "all", true, "clock:post_all"],
	["gentleman", "single", false, "gentleman:single"], ["gentleman", "all", false, "gentleman:all"], ["gentleman", "awakening", false, "gentleman:awakening"], ["gentleman", "single", true, "gentleman:awakened_single"], ["gentleman", "all", true, "gentleman:awakened_all"],
	["hero_boss", "single", false, "hero_boss:blade"], ["hero_boss", "all", false, "hero_boss:array"], ["hero_boss", "awakening", false, "hero_boss:breach"], ["hero_boss", "single", true, "hero_boss:shear"], ["hero_boss", "all", true, "hero_boss:press"],
	["musha", "single", false, "musha:single"], ["musha", "all", false, "musha:all"], ["musha", "awakening", false, "musha:awakening"], ["musha", "single", true, "musha:awakened_single"], ["musha", "all", true, "musha:awakened_all"],
	["plush", "single", false, "plush:normal_single"], ["plush", "all", false, "plush:normal_all"], ["plush", "single", true, "plush:awakened_single"], ["plush", "all", true, "plush:awakened_all"],
]

## 技（USES）と、登場・撃破（SCENES、2026-12-27）
func _keys() -> Array:
	return RBMFxBook.USES.keys() + RBMFxBook.SCENES.keys()

func _row(key: String) -> Array:
	return RBMFxBook.USES[key] if RBMFxBook.USES.has(key) else RBMFxBook.SCENES[key]

func _books_of(key: String) -> Array:
	return Array(str(_row(key)[0]).split(" ", false))

func _shaders_of(key: String) -> Array:
	return Array(str(_row(key)[1]).split(" ", false))

func test_every_book_has_its_picture_in_the_declared_size() -> void:
	assert_gt(RBMFxBook.BOOKS.size(), 15)
	for book: String in RBMFxBook.BOOKS:
		var info: Dictionary = RBMFxBook.BOOKS[book]
		assert_true(ResourceLoader.exists(RBMFxBook.path(book)), book)
		var image := RBMFxBook.tex(book).get_image()
		var rows := ceili(float(info["count"]) / float(info["cols"]))
		assert_eq(Vector2(image.get_size()), Vector2(info["cell"]) * Vector2(info["cols"], rows), "%s: コマの大きさ×並び" % book)
	for key: String in _keys():
		for book: String in _books_of(key):
			if _shaders_of(key).has("book") and not book.begins_with("slab_") and not book in ["puff", "rocks", "giant"]:
				assert_true(RBMFxBook.tex(book).get_image().has_mipmaps(), "%s: 爆発のまわりの光は、小さくした絵を使う" % book)

func test_every_name_in_the_table_exists_and_nothing_is_left_over() -> void:
	var books := {}
	var shaders := {}
	for key: String in RBMFxBook.SCENES:
		assert_false(RBMFxBook.USES.has(key), "技と場面の名前は重ならない: " + key)
	for key: String in _keys():
		var paths: Array[String] = []
		RBMFxBook.add_warm(paths, key)
		assert_gt(paths.size(), 0 if RBMFxBook.SCENES.has(key) else 1, key)
		for path in paths:
			assert_true(ResourceLoader.exists(path), "%s: %s" % [key, path])
		for book: String in _books_of(key):
			books[book] = true
		for name_: String in _shaders_of(key):
			shaders[name_] = true
	for book: String in RBMFxBook.BOOKS:
		assert_true(books.has(book), "使っていない絵を入れない: " + book)
	for file in ResourceLoader.list_directory(RBMFxBook.DIR):
		var name_ := file.get_basename().trim_suffix("_heat")
		assert_true(books.has(name_), "使っていない絵を入れない: " + file)
	for file in ResourceLoader.list_directory(RBMFxBook.SHADERS):
		if file.ends_with(".gdshader"):
			assert_true(shaders.has(file.get_basename()), "使っていないシェーダーを入れない: " + file)

func test_adding_a_move_twice_asks_for_each_picture_once() -> void:
	var paths: Array[String] = []
	RBMFxBook.add_warm(paths, "lava:pre_single")
	var n := paths.size()
	RBMFxBook.add_warm(paths, "lava:pre_single")
	RBMFxBook.add_warm(paths, "no such move")
	assert_eq(paths.size(), n)
	assert_has(paths, RBMFxBook.path("slab_slam_heat"), "割れる床は、赤く光る絵と2枚で1組")

## 演出の部品（描画先の中も）が持っている材質から、本とシェーダーの名前を集める
func _collect(node: Node, books: Dictionary, shaders: Dictionary) -> void:
	if node is CanvasItem and (node as CanvasItem).material is ShaderMaterial:
		var m := (node as CanvasItem).material as ShaderMaterial
		var path := m.shader.resource_path
		if path.begins_with(RBMFxBook.SHADERS):
			shaders[path.get_file().get_basename()] = true
			for uniform_ in ["book", "map"]:
				var tex: Variant = m.get_shader_parameter(uniform_)
				if tex is Texture2D and (tex as Texture2D).resource_path.begins_with(RBMFxBook.DIR):
					books[(tex as Texture2D).resource_path.get_file().get_basename()] = true
	for child in node.get_children(true):
		_collect(child, books, shaders)

func test_the_table_is_exactly_what_each_move_really_uses() -> void:
	assert_eq(MOVES.size(), RBMFxBook.USES.size(), "全部の技を確かめる")
	for move: Array in MOVES:
		var draft := RBMCreatorDraft.new()
		draft.boss_name = "Book QA"
		draft.appearance_id = "appearance_" + str(move[0])
		draft.hp = 3000
		draft.atk = 40
		draft.spd = 1
		for id in PARTY:
			draft.add_party_character(id)
		var target := "all" if move[1] == "all" else "single"
		draft.add_skill({"name": "QA attack", "type": "attack", "target": target, "attribute": "NEUTRAL", "atk_multiplier": 1.0})
		var battle: RBMBattle = RBMDefinitionLoader.start_battle(draft.to_definition(), 20261226).battle
		battle.is_awakened = move[2]
		var stage := RBMBattleStage.new()
		stage.size = Vector2(1280, 720)
		stage.set_meta("fullscreen_formation", true)
		add_child_autoqfree(stage)
		stage.configure(battle, draft.appearance_id)
		stage.set_state(battle.presentation_state())
		var entry := {"actor": "boss", "action": "skill", "skill_id": "preview", "target": 0, "amount": 20}
		var skill := {"effect": "damage", "target": "ally_random_single", "attribute": "NEUTRAL"}
		if move[1] == "all":
			skill["target"] = "ally_all"
			entry.erase("target")
			entry["hits"] = {}
			for unit in battle.party:
				entry["hits"][unit.id] = {"target": unit.id, "amount": 20}
		elif move[1] == "awakening":
			battle.is_awakened = true
			entry = {"actor": "boss", "action": "awakening"}
			skill = {}
		stage.play_entry(entry, skill)
		for i in 900:
			if stage._skill_presentation != null and stage._tween != null and stage._tween.is_valid():
				break
			await get_tree().process_frame
		assert_not_null(stage._skill_presentation, str(move[3]))
		stage._tween.pause()
		var books := {}
		var shaders := {}
		for step in 5:
			_collect(stage._skill_presentation, books, shaders)
			stage._tween.custom_step(0.9)
			if not stage.is_playing():
				break
		var used_books: Array = books.keys()
		var used_shaders: Array = shaders.keys()
		used_books.sort()
		used_shaders.sort()
		assert_eq(" ".join(PackedStringArray(used_books)), str(RBMFxBook.USES[move[3]][0]), "%s: 使う絵" % move[3])
		assert_eq(" ".join(PackedStringArray(used_shaders)), str(RBMFxBook.USES[move[3]][1]), "%s: 使うシェーダー" % move[3])
		stage.queue_free()
		await get_tree().process_frame
