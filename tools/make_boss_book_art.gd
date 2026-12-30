extends SceneTree
## ボス図鑑の絵を作る（assets_bossmaker/ui/boss_book/faces.png・ui/desktop/home_icon_book.png）。
## 使い方: godot --headless --path . --script res://tools/make_boss_book_art.gd
## faces.png: シールの顔 70×48 ドット（1ドット = 2画素）を15体分（番号の順）横に並べた1枚。戦闘の背景の (200, 90) からの切り抜きの上に、
## カセットのボスの絵を等倍で（大きいぬいぐるみだけ半分の大きさ＝1画素のまま）。

const W := 140
const H := 96
const HALF := ["plush"]
## ボスの絵の中の、窓の左上（絵のドット。負なら、絵の外に余白）
const CROPS := {
	"slime": Vector2i(1, 1), "wolf": Vector2i(-2, -4), "knight": Vector2i(-3, -4), "dragon": Vector2i(-3, -4), "ghost": Vector2i(-1, -4),
	"golem": Vector2i(-1, -4), "musha": Vector2i(-1, -4), "astronaut": Vector2i(-19, -4), "gentleman": Vector2i(0, -4), "plush": Vector2i(-17, -6),
	"hero_boss": Vector2i(-11, -4), "lion": Vector2i(-3, -2), "flower": Vector2i(-7, -4), "lava": Vector2i(4, 4), "clock": Vector2i(-19, -4),
}

func _init() -> void:
	var strip := Image.create(W * CROPS.size(), H, false, Image.FORMAT_RGBA8)
	var n := 0
	for id in CROPS:
		var ground := _image("res://assets_bossmaker/battle/backgrounds/%s/background.png" % id).get_region(Rect2i(200, 90, W / 2, H / 2))
		ground.resize(W, H, Image.INTERPOLATE_NEAREST)
		strip.blit_rect(ground, Rect2i(0, 0, W, H), Vector2i(n * W, 0))
		var boss := _image("res://assets_bossmaker/ui/cassette/boss/boss_%s.png" % id)
		var k := 1 if HALF.has(id) else 2
		boss.resize(boss.get_width() * k, boss.get_height() * k, Image.INTERPOLATE_NEAREST)
		var corner: Vector2i = CROPS[id] * k
		var from := Rect2i(corner, Vector2i(W, H)).intersection(Rect2i(Vector2i.ZERO, boss.get_size()))
		strip.blend_rect(boss, from, Vector2i(n * W, 0) + from.position - corner)
		n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets_bossmaker/ui/boss_book"))
	strip.save_png("res://assets_bossmaker/ui/boss_book/faces.png")
	_icon().save_png("res://assets_bossmaker/ui/desktop/home_icon_book.png")
	print("boss book art: ", strip.get_size())
	quit()

func _image(path: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(path))
	im.convert(Image.FORMAT_RGBA8)
	return im

## ホームのアイコンの表紙の印（HAMAL の羊の頭と、うしろの星座。X = 金の線、o = 星）
const MARK := ["o..............", ".X.XXX...XXX...", "..X...X.X...X..", ".X....XoX....X.", ".X......X....X.", ".X......o....X.", "..X.........X..", "...XXXXXXXXX...", "....X.....X....", "....X.....X....", "....X.....X....", ".....X...X.....", "......X.X......", ".......X......."]

## ホームのアイコン: 緑のシール帳と、表紙の金の印
func _icon() -> Image:
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var ink := Color("2e2620")
	for e in [[5, 2, 23, 28, ink], [4, 3, 25, 26, ink], [5, 3, 23, 25, Color("3f7d5a")], [5, 3, 23, 1, Color("7fc096")], [5, 3, 4, 25, Color("2a5a40")],
			[9, 3, 1, 25, Color("1f4431")], [6, 26, 22, 3, Color("f3ead2")], [6, 27, 22, 1, Color("c9b98f")], [5, 29, 23, 1, Color("2a5a40")],
			[12, 22, 14, 1, Color("e8c65a")]]:
		im.fill_rect(Rect2i(e[0], e[1], e[2], e[3]), e[4])
	for y in MARK.size():
		for x in MARK[y].length():
			if MARK[y][x] != ".":
				im.set_pixel(11 + x, 6 + y, Color("fff3c0") if MARK[y][x] == "o" else Color("f0cf6a"))
	return im
