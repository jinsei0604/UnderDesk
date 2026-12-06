extends SceneTree
## 戦闘背景の小さな動き（RBMBattleBackgroundAnim）の絵を本番の置き場所へ作る道具。
##   godot --headless --path . -s res://tools/make_battle_background_anim.gd [-- --bosses=ghost,plush]
## その後、取り込み（godot --headless --path . --editor --import --quit）をする。
##
## 1. 印（light・motion、雲を流すボスは sky・cloud、振り子のボスは rig・rigbase）を、試作で作った
##    prototypes/bg_anim_2026-12-05/masks/<boss>_<種類>.png から assets_bossmaker/battle/backgrounds/<boss>/anim/<種類>.png へ写す。
##    印そのものを作り直す時は、先に試作の make_masks.gd を流す（決まりは試作の specs.gd の "masks"）。
##    試作のフォルダ（prototypes/ は git に入らない）が無い時は、今ある anim/ の印をそのまま使い、2. だけを行う。
## 2. 光の筋（fx の beam）と霧（fog）の点描の絵を、台本（rbm_battle_background_anim_specs.gd）から作る（anim/beam_<番号>.png・fog_<番号>.png）。
##    戦闘の開始で毎回作ると 10〜40ms かかるため、前もって画像にしておく。作り方は試作の bg_anim_fx.gd と同じ。

const Anim := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim.gd")
const Specs := preload("res://src/bossmaker/visuals/battle_background/rbm_battle_background_anim_specs.gd")
const MASKS := "res://prototypes/bg_anim_2026-12-05/masks/%s_%s.png"
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

func _initialize() -> void:
	var bosses: Array = Specs.BOSSES.duplicate()
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--bosses="):
			bosses = Array(str(arg).trim_prefix("--bosses=").split(",", false))
	var failed := 0
	for boss in bosses:
		failed += make(str(boss))
	print("MAKE_BG_ANIM done, failed=%d" % failed)
	quit(1 if failed > 0 else 0)

func make(boss: String) -> int:
	var spec := Specs.spec(boss)
	if spec.is_empty():
		push_error("台本が無い: " + boss)
		return 1
	var dir := ProjectSettings.globalize_path(Anim.asset_dir(boss))
	DirAccess.make_dir_recursive_absolute(dir)
	var made := PackedStringArray()
	for kind in Anim.required_assets(boss):
		if kind.begins_with("beam_") or kind.begins_with("fog_"):
			continue
		var src := ProjectSettings.globalize_path(MASKS % [boss, kind])
		if not FileAccess.file_exists(src):
			if FileAccess.file_exists(dir.path_join(kind + ".png")):
				continue
			push_error("印が無い: " + src)
			return 1
		var img := Image.load_from_file(src)
		if img == null:
			push_error("印を読めない: " + src)
			return 1
		img.save_png(dir.path_join(kind + ".png"))
		made.append(kind)
	var fx: Array = spec.get("fx", [])
	for i in fx.size():
		var f: Dictionary = fx[i]
		match str(f.type):
			"beam":
				make_beam(f).save_png(dir.path_join("beam_%d.png" % i))
				made.append("beam_%d" % i)
			"fog":
				make_fog(f, boss).save_png(dir.path_join("fog_%d.png" % i))
				made.append("fog_%d" % i)
	print("MAKE_BG_ANIM %s: %s" % [boss, ", ".join(made)])
	return 0

## 光の筋を背景のドットの格子で作る。縦は alphas の上→下へ薄く、横の縁はやわらかく、濃さは4段階の点描。
## 置く位置・濃さは RBMBattleBackgroundAnim.beam_layout と同じ。
static func make_beam(f: Dictionary) -> Image:
	var pts := PackedVector2Array()
	for p in f.points:
		pts.append(Vector2(float(p[0]), float(p[1])))
	var layout := Anim.beam_layout(f)
	var origin: Vector2 = layout.origin
	var size: Vector2 = layout.size
	var top: float = layout.top
	var bottom := (pts[2].y + pts[3].y) * 0.5
	var a_top := float(f.alphas[0])
	var a_bottom := float(f.alphas[2])
	var max_a: float = layout.max_alpha
	var img := Image.create(int(size.x), int(size.y), false, Image.FORMAT_RGBA8)
	for y in int(size.y):
		for x in int(size.x):
			var q := origin + Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(q, pts):
				continue
			var u := clampf((q.y - top) / maxf(1.0, bottom - top), 0.0, 1.0)
			var d_left := _dist_to_segment(q, pts[0], pts[3])
			var d_right := _dist_to_segment(q, pts[1], pts[2])
			var soft := clampf(minf(d_left, d_right) / (4.0 + u * 14.0), 0.0, 1.0)
			var v := lerpf(a_top, a_bottom, u) / max_a * soft * soft * (3.0 - 2.0 * soft)
			var lv := v * 4.0
			var base := floorf(lv)
			if (lv - base) * 16.0 > float(BAYER[(y % 4) * 4 + (x % 4)]):
				base += 1.0
			if base > 0.0:
				img.set_pixel(x, y, Color(1, 1, 1, base / 4.0))
	return img

static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

## 霧: 雑音を点描にした帯。横につながるよう、円筒に巻いた座標で雑音を取る。
static func make_fog(f: Dictionary, boss: String) -> Image:
	var r: Array = f.rect
	var w := int(r[2] - r[0])
	var h := int(r[3] - r[1])
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = hash(boss) % 1000
	noise.frequency = 1.0 / float(f.get("scale", 40.0))
	noise.fractal_octaves = 3
	for y in h:
		var edge := sin(PI * float(y) / float(h))
		for x in w:
			var ang := TAU * float(x) / float(w)
			var v := noise.get_noise_3d(cos(ang) * w / TAU, sin(ang) * w / TAU, float(y) * 1.6) * 0.5 + 0.5
			v = clampf((v - 0.35) / 0.5, 0.0, 1.0) * edge
			var lv := v * 3.0
			var base := floorf(lv)
			if (lv - base) * 16.0 > float(BAYER[(y % 4) * 4 + (x % 4)]):
				base += 1.0
			img.set_pixel(x, y, Color(1, 1, 1, base / 3.0))
	return img
