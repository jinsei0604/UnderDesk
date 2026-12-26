extends SceneTree
## 覚醒後の宇宙飛行士の全身のオーラ（rbm_astronaut_cosmos.gd）用に、体の輪郭からの距離を焼く。
## 絵は 66ドットの体を 116px で表示し、オーラは 2px の格子で描くので、体の形を先に 2px の格子へ写してから測る。
## 使い方: godot --headless --path . --script res://tools/astronaut/bake_aura_fields.gd
## → assets_bossmaker/battle/astronaut_awakened/aura_fields/<番号>.res と pre_02.res（覚醒前の構え。覚醒の演出の途中だけ使う）
const Cosmos := preload("res://src/bossmaker/visuals/rbm_astronaut_cosmos.gd")
const BATTLE := "res://assets_bossmaker/battle/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Cosmos.FIELDS))
	var failures := 0
	for i in range(12):
		failures += _bake("astronaut_awakened", i, "%02d" % i)
	failures += _bake("astronaut", 2, "pre_02")
	print("ASTRONAUT_AURA failures=%d" % failures)
	quit(1 if failures > 0 else 0)

func _bake(asset: String, pose: int, name_: String) -> int:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BATTLE + asset + "/frames.json"))
	var foot := Vector2(meta["foot"][0], meta["foot"][1])
	var k := RBMVisualAssets.display_height(asset) / float(meta["body_height"]) * 0.5
	var img := Image.load_from_file(ProjectSettings.globalize_path(BATTLE + asset + "/frames/%02d.png" % pose))
	img.convert(Image.FORMAT_RGBA8)
	var mask := Image.create_empty(Cosmos.CELLS.x, Cosmos.CELLS.y, false, Image.FORMAT_RGBA8)
	var lost := 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.5 and not Rect2i(Vector2i.ZERO, Cosmos.CELLS).has_point(Vector2i(((Vector2(x, y) - foot) * k).floor()) + Cosmos.FOOT):
				lost += 1
	for y in range(Cosmos.CELLS.y):
		for x in range(Cosmos.CELLS.x):
			var p := Vector2i((foot + (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(Cosmos.FOOT)) / k).floor())
			if Rect2i(0, 0, img.get_width(), img.get_height()).has_point(p) and img.get_pixelv(p).a > 0.5:
				mask.set_pixel(x, y, Color.WHITE)
	var field := RBMHeroDarkAura.compute_field(mask.get_data(), Cosmos.CELLS.x, 0, 0, Cosmos.CELLS.x, Cosmos.CELLS.y)
	print("  ", name_, " 枠の外に出た画素=", lost)
	return 0 if ResourceSaver.save(ImageTexture.create_from_image(field), Cosmos.FIELDS + name_ + ".res", ResourceSaver.FLAG_COMPRESS) == OK else 1
