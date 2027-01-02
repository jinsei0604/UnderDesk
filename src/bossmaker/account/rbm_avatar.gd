class_name RBMAvatar
extends RefCounted

## アカウントの画像（2026-12-07、ユーザーの依頼「ユーザーのところ画像を入れられるようにしよう。公開したボスの作者名の横に
## そのアカウントの画像も入るようにしたい」→「ゲームの絵から選ぶ」「アカウントの画像に初期のアイコンいれて」）。
## 同じ日に「AとBはいれる」「顔が見切れてたり覚醒後も顔が一緒のボスとかいるからオーラをいれて」で、覚醒の画像を足し、
## 切り出しをアカウントの画像専用にした（行動順の顔 FACE_REGIONS は22pxで目が見えるよう狭いので使わない）。
## - 選べるのは、初期のアイコン（DEFAULT＝空の id）・味方5人・味方の覚醒5・ボス15体・覚醒したボス10体・
##   ボスのしるし15・味方の得物5（体験版はボス・覚醒したボス・ボスのしるしが体験版のボスだけ）。
##   しるしは同じ日に Claude の案をユーザーが採用（「きみの案良すぎる。全部実装しよう」、RBMAvatarSigils）。
## - id は絵の名前（RBMVisualAssets の味方・ボスの id）。覚醒は "<id>_awakened"（味方の覚醒は味方の絵にオーラ、覚醒したボスは
##   覚醒後の絵にオーラ）。サーバー（bosses.author_avatar）には id だけを置き、絵はゲームが出す。
##   知らない id（後の版で増やした画像を前の版が見た時など）は初期のアイコンで出す。
## - 絵は frames/00.png から REGIONS の範囲を切り出して作り、id ごとに1回だけ作って使い回す。
## - 覚醒のオーラは、そのキャラ・ボスの戦闘中の覚醒のオーラの色（AURAS）で、絵の形の周りに立ち上る炎の縁と、
##   下ほどその色が濃い背景と、小さな光の粒をドット（AURA_GRID の格子）で描く。
## 表示専用。戦闘・乱数・保存データ（ステージ）には触れない。

const DEFAULT := ""
## サーバーの形（supabase/functions/_shared/public_boss_query.ts の AUTHOR_AVATAR_PATTERN と同じ）
const MAX_LENGTH := 40
## 初期のアイコンのドット絵の大きさ（32×32 の格子）
const DEFAULT_GRID := 32
const AWAKENED_SUFFIX := "_awakened"
## しるし（キャラを表す品の絵、RBMAvatarSigils）の id は "sigil_" ＋ キャラの id
const SIGIL_PREFIX := "sigil_"
const Sigils := preload("res://src/bossmaker/account/rbm_avatar_sigils.gd")
## オーラを描く格子（切り出した絵をこの数の升に分けて、升ごとに色を塗る）
const AURA_GRID := 48
## 前もって作った画像（tools/make_account_avatars.gd）。名札の180pxで足りる大きさまで（MAX_IMAGE）。
const IMAGE_DIR := "res://assets_bossmaker/ui/avatars/"
const MAX_IMAGE := 256

## アカウントの画像の切り出し（frames/00.png の中。[中心 x, 中心 y, 一辺]。中心は絵の幅・高さに対する割合、一辺は絵の幅に
## 対する割合）。頭が切れず、肩まで少し入る広さ。絵の外にはみ出た所は透明。ここに無い物（味方）は絵の上の真ん中。
const REGIONS := {
	"slime": [0.5, 0.7, 0.56], "wolf": [0.305, 0.435, 0.3], "knight": [0.56, 0.375, 0.28], "dragon": [0.29, 0.56, 0.27],
	"ghost": [0.41, 0.25, 0.3], "golem": [0.47, 0.42, 0.32], "musha": [0.47, 0.335, 0.62], "astronaut": [0.48, 0.33, 0.32],
	"gentleman": [0.48, 0.25, 0.23], "plush": [0.53, 0.36, 0.44], "hero_boss": [0.48, 0.22, 0.32], "lion": [0.285, 0.445, 0.3],
	"flower": [0.47, 0.42, 0.26], "lava": [0.41, 0.43, 0.3], "clock": [0.445, 0.44, 0.24],
	"dragon_awakened": [0.31, 0.53, 0.3], "musha_awakened": [0.52, 0.41, 0.66], "astronaut_awakened": [0.52, 0.34, 0.34],
	"gentleman_awakened": [0.49, 0.25, 0.23], "plush_awakened": [0.49, 0.26, 0.5], "hero_boss_awakened": [0.47, 0.22, 0.34],
	"lion_awakened": [0.19, 0.24, 0.34], "flower_awakened": [0.45, 0.33, 0.3], "lava_awakened": [0.4, 0.33, 0.34],
	"clock_awakened": [0.44, 0.4, 0.24],
}
## 味方の切り出しの余白（頭の上と左右。一辺に対する割合）
const ALLY_PAD := 0.06

## 覚醒のオーラの色（外側の縁・中の縁・内側の縁・光の粒の4色。続けて2色あれば背景の上と下の色）。戦闘中の覚醒のオーラから取った色。
## 味方: 覚醒のオーラの色（勇者=赤・老執事=青・少女=黄・侍=緑・ハンマー使い=灰）。
## ボス: 竜=赤い雷（rbm_dragon_aura）・機械武者=墨（戦場が墨絵になるので、紙の色の背景に墨のにじみ）・宇宙飛行士=宇宙（rbm_astronaut_cosmos）・異形紳士=紫の煙と紅
## （rbm_gentleman_smoke）・ぬいぐるみ=くすんだ紫（rbm_plush_data の AURA）・ヒーロー=暗い紅（RBMHeroFx.AURA_DARK）・
## 金環の聖獣=金・白磁のカラー=喪華の深紅紫・熔鉱炉の番人=溶岩・振り子の給仕長=青い光（各 *_sun_aura の PAL）。
const AURAS := {
	"hero": ["5c1214", "a8262a", "ef4847", "ffb4ae"],
	"butler": ["10305c", "2a64b8", "509cf5", "c4e0ff"],
	"healer": ["5a4210", "a8861e", "f2cd55", "fff2bc"],
	"samurai": ["2c4a10", "5e9a22", "a4f255", "e4ffc4"],
	"tank": ["34383e", "6c7078", "b7bbc2", "f0f2f6"],
	"dragon": ["3a0610", "8f0716", "f21a2e", "ff8a94"],
	"musha": ["8a8478", "2c2a27", "0d0c0b", "1a1816", "e8e2d4", "a8a090"],
	"astronaut": ["120f3c", "3a2a8a", "4a6ed9", "b4c8ff"],
	"gentleman": ["0f0a1b", "3a2f5c", "706399", "e0303c"],
	"plush": ["160c22", "3e2652", "6e4c88", "c49ad8"],
	"hero_boss": ["3a0f33", "a0132f", "ed274c", "ffc0b0"],
	"lion": ["8a2a0c", "d0581a", "f29424", "ffe88c"],
	"flower": ["3a0820", "a02e64", "c858a0", "fcdcef"],
	"lava": ["4a0c04", "d84a14", "f68a1e", "ffd060"],
	"clock": ["0c2a40", "145a78", "2aa0c0", "9ae8f0"],
}

static var _default_texture: Texture2D
static var _textures: Dictionary = {}
## 裏で読み始めた画像（id → 置き場所）
static var _requested: Dictionary = {}

## 選べる画像の id（選ぶ画面の並び順: 初期のアイコン → 味方 → 味方の覚醒 → ボス → 覚醒したボス → ボスのしるし → 味方の得物）。
static func choices() -> Array[String]:
	var out: Array[String] = [DEFAULT]
	out.append_array(ally_choices())
	out.append_array(ally_awakened_choices())
	out.append_array(boss_choices())
	out.append_array(boss_awakened_choices())
	out.append_array(boss_sigil_choices())
	out.append_array(ally_sigil_choices())
	return out

## ボスのしるし（体験版は体験版のボスだけ）。
static func boss_sigil_choices() -> Array[String]:
	var out: Array[String] = []
	for id in boss_choices():
		if Sigils.has(id):
			out.append(SIGIL_PREFIX + id)
	return out

## 味方の得物。
static func ally_sigil_choices() -> Array[String]:
	var out: Array[String] = []
	for id in ally_choices():
		if Sigils.has(id):
			out.append(SIGIL_PREFIX + id)
	return out

## しるしの画像か。
static func is_sigil(id: String) -> bool:
	return id.begins_with(SIGIL_PREFIX) and Sigils.has(id.trim_prefix(SIGIL_PREFIX))

static func ally_choices() -> Array[String]:
	var out: Array[String] = []
	for id in RBMVisualAssets.ALLY_IDS:
		out.append(str(id))
	return out

static func ally_awakened_choices() -> Array[String]:
	var out: Array[String] = []
	for id in ally_choices():
		out.append(id + AWAKENED_SUFFIX)
	return out

## 体験版は体験版で使えるボス（RBMEdition.DEMO_APPEARANCES）だけ。
static func boss_choices() -> Array[String]:
	var out: Array[String] = []
	for id in RBMVisualAssets.BOSS_IDS:
		if RBMEdition.allows_appearance("appearance_" + str(id)):
			out.append(str(id))
	return out

## 覚醒後の絵があるボスだけ（体験版は体験版のボスだけ）。
static func boss_awakened_choices() -> Array[String]:
	var out: Array[String] = []
	for id in boss_choices():
		if AURAS.has(id) and RBMVisualAssets.has_awakened_design(id):
			out.append(id + AWAKENED_SUFFIX)
	return out

## 覚醒の画像か（味方の覚醒・覚醒したボス）。
static func is_awakened(id: String) -> bool:
	return id.ends_with(AWAKENED_SUFFIX) and _base(id) != ""

## 絵を出せる id か（初期のアイコンを含む）。
static func is_known(id: String) -> bool:
	if id == DEFAULT or RBMVisualAssets.ALLY_IDS.has(id) or RBMVisualAssets.BOSS_IDS.has(id):
		return true
	return is_awakened(id) or is_sigil(id)

## 保存・送る値: 知らない id・形が違う値は初期のアイコン（空）。
static func normalize(id: String) -> String:
	var v := id.strip_edges()
	return v if is_known(v) and v.length() <= MAX_LENGTH else DEFAULT

## 画面に出す名前（選ぶ画面の「選んでいる画像」）。
static func display_name(id: String) -> String:
	if is_sigil(id):
		return TranslationServer.translate(Sigils.name_of(id.trim_prefix(SIGIL_PREFIX)))
	if is_awakened(id):
		return TranslationServer.translate("%s（覚醒後）") % display_name(_base(id))
	if RBMVisualAssets.ALLY_IDS.has(id):
		return TranslationServer.translate(str(RBMPartyRosterKit.SHORT_NAMES.get(id, id)))
	if RBMVisualAssets.BOSS_IDS.has(id):
		return RBMCreatorAppearanceCatalog.display_name("appearance_" + id)
	return TranslationServer.translate("初期のアイコン")

## 覚醒の画像の縁の色（オーラの色）。覚醒でない物は空の色（呼ぶ側の色を使う）。
static func aura_color(id: String) -> Color:
	var v := normalize(id)
	if not is_awakened(v):
		return Color(0, 0, 0, 0)
	return Color(str((AURAS[_base(v)] as Array)[2]))

## 画像（size×size）。知らない id は初期のアイコン。
static func build(id: String, size: float, node_name: String) -> Control:
	var t := TextureRect.new()
	t.name = node_name
	t.custom_minimum_size = Vector2(size, size)
	t.size = Vector2(size, size)
	t.texture = texture(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## 枠つきの画像（作者名の横・一覧の行に置く小さな物）。枠の中に inset だけ空けて画像を置く。覚醒の画像の枠はオーラの色。
static func build_framed(id: String, rect: Rect2, edge: Color, node_name: String, inset: float = 1.0) -> Panel:
	var frame := Panel.new()
	frame.name = node_name
	frame.position = rect.position
	frame.size = rect.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color("101c24")
	var aura := aura_color(id)
	box.border_color = Color(aura, 0.75) if aura.a > 0.0 else edge
	box.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", box)
	var pic := build(id, rect.size.x - inset * 2.0, "Picture")
	pic.position = Vector2(inset, inset)
	pic.size = rect.size - Vector2(inset, inset) * 2.0
	frame.add_child(pic)
	return frame

## 画像の絵（id ごとに1回だけ読んで使い回す）。前もって作った画像（IMAGE_DIR、tools/make_account_avatars.gd で作る）を読む。
## 無い時だけその場で作る（全部をその場で作ると約0.2秒止まるため）。知らない id・絵が無い時は初期のアイコン。
static func texture(id: String) -> Texture2D:
	var v := normalize(id)
	if v == DEFAULT:
		return default_texture()
	if not _textures.has(v):
		var path := image_path(v)
		var t: Texture2D = null
		if _requested.has(v):
			t = ResourceLoader.load_threaded_get(path) as Texture2D
			_requested.erase(v)
		elif ResourceLoader.exists(path, "Texture2D"):
			t = load(path) as Texture2D
		if t == null:
			var img := image(v)
			t = ImageTexture.create_from_image(img) if img != null else default_texture()
		_textures[v] = t
	return _textures[v] as Texture2D

## 前もって作った画像の置き場所（初期のアイコンはその場で描くので無い）。
static func image_path(id: String) -> String:
	return IMAGE_DIR + id + ".png"

static func clear_cache() -> void:
	_textures.clear()

## 選べる画像を裏で読み始める（アカウントページを開いた時に呼ぶ。36枚を一度に読むと約40ms止まるため）。
## 読み終わる前に texture() で使う時は、その1枚の読み終わりを待つ。
static func preload_choices() -> void:
	for id in choices():
		if id == DEFAULT or _textures.has(id) or _requested.has(id):
			continue
		var path := image_path(id)
		if ResourceLoader.exists(path, "Texture2D") and ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
			_requested[id] = path

## 画像の中身を作る（切り出した絵。覚醒はオーラつき。一辺が MAX_IMAGE を超える物は整数分の1に縮める）。絵が読めない時は null。
static func image(id: String) -> Image:
	var v := normalize(id)
	if v == DEFAULT:
		return default_image()
	if is_sigil(v):
		return Sigils.image(v.trim_prefix(SIGIL_PREFIX))
	var asset := _asset(v)
	var src := _source_image(asset)
	if src == null:
		return null
	var out := _crop(src, _region(asset, src))
	if is_awakened(v):
		out = _with_aura(out, AURAS[_base(v)])
	if out.get_width() > MAX_IMAGE:
		var k := ceili(out.get_width() / float(MAX_IMAGE))
		out.resize(out.get_width() / k, out.get_height() / k, Image.INTERPOLATE_NEAREST)
	return out

## 元の絵（frames/00.png）。開発中は PNG をそのまま読む（GPU から読み出さない・headless でも読める）。
## 書き出した版は取り込んだ絵から読む。
static func _source_image(asset: String) -> Image:
	var path := RBMVisualAssets.frame_path(asset, 0)
	var src: Image = null
	if not path.is_empty() and FileAccess.file_exists(path):
		src = Image.load_from_file(ProjectSettings.globalize_path(path))
	if src == null or src.is_empty():
		var tex := RBMVisualAssets.texture(asset)
		src = tex.get_image() if tex != null else null
	if src == null or src.is_empty():
		return null
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	return src

## 覚醒の画像の元の id（"hero_awakened" → "hero"）。覚醒でない・知らない物は空。
static func _base(id: String) -> String:
	if not id.ends_with(AWAKENED_SUFFIX):
		return ""
	var base := id.substr(0, id.length() - AWAKENED_SUFFIX.length())
	if RBMVisualAssets.ALLY_IDS.has(base):
		return base
	if RBMVisualAssets.BOSS_IDS.has(base) and AURAS.has(base):
		return base
	return ""

## 絵の id（味方の覚醒は味方の絵、覚醒したボスは覚醒後の絵）。
static func _asset(id: String) -> String:
	if is_awakened(id):
		var base := _base(id)
		return base if RBMVisualAssets.ALLY_IDS.has(base) else id
	return id

static func _region(asset: String, src: Image) -> Rect2i:
	var w := float(src.get_width())
	var h := float(src.get_height())
	if REGIONS.has(asset):
		var f: Array = REGIONS[asset]
		var side := roundi(w * float(f[2]))
		return Rect2i(roundi(w * float(f[0]) - side * 0.5), roundi(h * float(f[1]) - side * 0.5), side, side)
	var used := src.get_used_rect()
	var s := mini(used.size.x, int(used.size.y * 0.5))
	var pad := roundi(s * ALLY_PAD)
	return Rect2i(used.position.x + (used.size.x - s) / 2 - pad, used.position.y - pad, s + pad * 2, s + pad * 2)

static func _crop(src: Image, region: Rect2i) -> Image:
	var out := Image.create(region.size.x, region.size.y, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var inside := region.intersection(Rect2i(Vector2i.ZERO, src.get_size()))
	if inside.has_area():
		out.blit_rect(src, inside, inside.position - region.position)
	return out

## オーラ: 背景（下ほどオーラの暗い色）→ 絵の形の周りの縁（内側ほど明るい）と上へ立ち上る炎 → 光の粒 → 絵。
static func _with_aura(crop: Image, colors: Array) -> Image:
	var n := crop.get_width()
	var g := mini(AURA_GRID, n)
	var cell := float(n) / float(g)
	var pal: Array[Color] = []
	for c in colors:
		pal.append(Color(str(c)))
	# 升ごとの絵の有無（升の中の5点のうち2点以上が不透明なら絵）
	var mask := PackedByteArray()
	mask.resize(g * g)
	for gy in range(g):
		for gx in range(g):
			var hits := 0
			for q in [Vector2(0.5, 0.5), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
				var px := mini(n - 1, int((gx + q.x) * cell))
				var py := mini(n - 1, int((gy + q.y) * cell))
				if crop.get_pixel(px, py).a > 0.5:
					hits += 1
			mask[gy * g + gx] = 1 if hits >= 2 else 0
	# 絵からの距離（升。面取りで近似）
	var dist := _distance(mask, g)
	# 上へ立ち上る炎: 下の升の距離に「上った分」を足した値と比べて近い方。上った分の重さを列ごとに変えて、舌の長さをばらす。
	var reach := maxi(2, int(g * 0.14))
	var lift := PackedFloat32Array()
	lift.resize(g * g)
	for gx in range(g):
		var w := 0.28 + 0.9 * _hash01(gx / 2, 7) * (0.5 + 0.5 * _hash01(gx, 11))
		for gy in range(g):
			var i := gy * g + gx
			var v := dist[i]
			for k in range(1, reach + 1):
				if gy + k >= g:
					break
				v = minf(v, dist[i + k * g] + k * w)
			lift[i] = v
	var r1 := maxf(1.0, g * 0.025)
	var r2 := r1 + maxf(1.0, g * 0.035)
	var r3 := r2 + maxf(1.0, g * 0.045)
	var back: Array = colors.slice(4, 6) if colors.size() >= 6 else []
	var back_top := Color(str(back[0])) if not back.is_empty() else Color("0b1218")
	var back_bottom := Color(str(back[1])) if not back.is_empty() else back_top.lerp(pal[0], 0.62)
	var out := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for gy in range(g):
		var band := float(mini(5, gy * 6 / g)) / 5.0
		var bg := back_top.lerp(back_bottom, 0.2 + 0.8 * band)
		for gx in range(g):
			var col := bg
			var i := gy * g + gx
			if mask[i] == 0:
				var d := lift[i]
				if d <= r1:
					col = pal[2]
				elif d <= r2:
					col = pal[1]
				elif d <= r3:
					col = bg.lerp(pal[0], 0.85)
			var x0 := int(gx * cell)
			var y0 := int(gy * cell)
			out.fill_rect(Rect2i(x0, y0, int((gx + 1) * cell) - x0, int((gy + 1) * cell) - y0), col)
	# 立ち上る光の粒（上の半分を多めに、炎の外だけ）
	for k in range(10):
		var gx := int(_hash01(k, 31) * (g - 2)) + 1
		var gy := int(pow(_hash01(k, 37), 1.6) * (g - 2)) + 1
		if mask[gy * g + gx] == 1 or lift[gy * g + gx] <= r3:
			continue
		var x0 := int(gx * cell)
		var y0 := int(gy * cell)
		out.fill_rect(Rect2i(x0, y0, maxi(1, int((gx + 1) * cell) - x0), maxi(1, int((gy + 1) * cell) - y0)), pal[3])
	out.blend_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i.ZERO)
	return out

## 升の絵からの距離（升の数。絵の中は0）。
static func _distance(mask: PackedByteArray, g: int) -> PackedFloat32Array:
	var big := 1.0e6
	var d := PackedFloat32Array()
	d.resize(g * g)
	for i in range(g * g):
		d[i] = 0.0 if mask[i] == 1 else big
	for y in range(g):
		for x in range(g):
			var i := y * g + x
			var v := d[i]
			if x > 0:
				v = minf(v, d[i - 1] + 1.0)
			if y > 0:
				v = minf(v, d[i - g] + 1.0)
				if x > 0:
					v = minf(v, d[i - g - 1] + 1.4)
				if x < g - 1:
					v = minf(v, d[i - g + 1] + 1.4)
			d[i] = v
	for y in range(g - 1, -1, -1):
		for x in range(g - 1, -1, -1):
			var i := y * g + x
			var v := d[i]
			if x < g - 1:
				v = minf(v, d[i + 1] + 1.0)
			if y < g - 1:
				v = minf(v, d[i + g] + 1.0)
				if x < g - 1:
					v = minf(v, d[i + g + 1] + 1.4)
				if x > 0:
					v = minf(v, d[i + g - 1] + 1.4)
			d[i] = v
	return d

## 決まった数から 0〜1 の値（毎回同じ形のオーラにする）。
static func _hash01(a: int, b: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995
	h = ((h >> 13) ^ h) * 1274126177
	h = (h >> 16) ^ h
	return float(h & 0xFFFF) / 65535.0

## 初期のアイコン: 頭と肩の人の形（ドット絵、32×32 の格子を拡大して出す）。色は UI の青緑。光は左上から。
## 顔の画像と同じく枠いっぱいに見えるよう、後ろに段々の暗い青緑を敷く。
static func default_texture() -> Texture2D:
	if _default_texture == null:
		_default_texture = ImageTexture.create_from_image(default_image())
	return _default_texture

static func default_image() -> Image:
	var n := DEFAULT_GRID
	var back := [Color("1a3a44"), Color("173440"), Color("142d37"), Color("11262f"), Color("0e2028")]
	var outline := Color("0a171c")
	var shadow := Color("2f6470")
	var base := Color("478896")
	var light := Color("66a8b3")
	var shine := Color("a3dce2")
	var inside := func(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= n or y >= n:
			return y >= n and x >= 0 and x < n
		var px := x + 0.5
		var py := y + 0.5
		var head := pow((px - 16.0) / 7.4, 2.0) + pow((py - 12.6) / 7.4, 2.0) <= 1.0
		var shoulders := py >= 21.5 and pow((px - 16.0) / 14.6, 2.0) + pow((py - 33.5) / 12.0, 2.0) <= 1.0
		return head or shoulders
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		var band: Color = back[mini(back.size() - 1, y * back.size() / n)]
		for x in range(n):
			img.set_pixel(x, y, band)
	for y in range(n):
		for x in range(n):
			if not inside.call(x, y):
				continue
			var col := base
			if not (inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1)):
				col = outline
			elif not inside.call(x + 2, y) or not inside.call(x + 2, y + 2) or not inside.call(x, y + 3):
				col = shadow
			elif not inside.call(x - 2, y) or not inside.call(x - 2, y - 2) or not inside.call(x, y - 2):
				col = light
			img.set_pixel(x, y, col)
	# 頭の左上の光
	for p in [Vector2i(12, 8), Vector2i(13, 8), Vector2i(12, 9), Vector2i(11, 9)]:
		img.set_pixelv(p, shine)
	return img
