class_name RBMBlackCard
extends Control
## 黒と金の会員証（2026-12-25 ユーザーが動画で決めた、称号を付けた時の会員証）。称号をくれたボスの金の浮き彫りがうしろに入る
## （全部倒した時の特別な称号は、金の HAMAL の印）。寸法は案の絵（553×182 ドット）の2倍。
## 表示だけの部品。3つのボタン（名前・画像・称号を変える）の動きは、使う側（RBMAccountPage）がつなぐ。

const MetalText := preload("res://src/bossmaker/author/fx/rbm_metal_text.gd")
const SHINE := preload("res://src/bossmaker/account/rbm_card_shine.gdshader")
const K := RBMDesktop.K
const ART := "res://assets_bossmaker/ui/author/"
const SIZE := Vector2(553, 182)
const GOLD := Color("e6b944")
const GOLD_LIGHT := Color("f8df82")
const TAN := Color("b79a6a")
## うしろのボスは、ここより左へ出ない（名前・称号・回数の字と重ならない）
const TEXT_END := 322.0
const LEFT := 144.0
## 称号の幅（英語の18文字まで、大きい字で入る。ボスのこの高さの所は、もう少し右にある）
const TITLE_ROOM := 182.0
## 光が走る長さ（コマ）
const SHINE_FRAMES := 50.0

var rename: Button
var change: Button
var retitle: Button
var _shine: ColorRect
var _shine_material: ShaderMaterial
var _shine_age := INF
## 表の称号（銀）の会員証か
var silver := false
var _gold := GOLD
var _light := GOLD_LIGHT
var _tan := TAN

## values: アカウントページの値、title_id: 付けている称号、language: 称号の言語（RBMAuthorChallenges.title()）
static func create(values: Dictionary, title_id: String, language: String) -> RBMBlackCard:
	var out := RBMBlackCard.new()
	out._build(values, title_id, language)
	return out

func _init() -> void:
	size = SIZE * K
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _build(values: Dictionary, title_id: String, language: String) -> void:
	silver = RBMAuthorChallenges.is_silver(title_id)
	_gold = Color("c9d2de") if silver else GOLD
	_light = Color("f1f5fa") if silver else GOLD_LIGHT
	_tan = Color("9aa3b5") if silver else TAN
	var picture := ART + "card_%s.png" % title_id
	if not ResourceLoader.exists(picture):
		picture = ART + "card_fleece.png"
	var body := load(picture) as Texture2D
	_picture("CardBody", Rect2(Vector2.ZERO, SIZE), body)
	var face := RBMAvatar.build(str(values.get("avatar", RBMAvatar.DEFAULT)), 108 * K, "Avatar") as TextureRect
	face.position = Vector2(19, 37) * K
	face.size = Vector2(108, 128) * K
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(face)
	_picture("CardFrame", Rect2(Vector2.ZERO, SIZE), load(ART + ("card_frame_front.png" if silver else "card_frame.png")))
	_words("CardMakers", "MAKERS & CHALLENGERS", 36, 10, _gold, true)
	var badge := tr("会員証")
	_words("CardBadge", badge, SIZE.x - 36 - RBMDesktop.text_width(badge, true), 10, _gold, true)
	# 名前（41ドットの高さの中で、入る大きさを選ぶ）と称号
	var player_name := RBMAccountStats.sanitize_name(str(values.get("name", "")))
	var name_text := MetalText.new()
	name_text.name = "PlayerNameLabel"
	name_text.as_silver(silver)
	var shown := player_name if not player_name.is_empty() else tr("無名")
	if MetalText.width_of(shown, 12, 1) <= TEXT_END - LEFT:
		name_text.setup_fit(shown, [[12, 3], [12, 2], [12, 1]], TEXT_END - LEFT)
	else:
		name_text.setup_fit(shown, [[10, 1]], 410.0 - LEFT)
	name_text.position = Vector2(LEFT, 32.0 + floorf((41.0 - name_text.dots().y) / 2.0)) * K
	add_child(name_text)
	var title_text := MetalText.new()
	title_text.name = "CardTitle"
	title_text.as_silver(silver)
	title_text.setup_fit(RBMAuthorChallenges.title(title_id, language), [[12, 2], [10, 2], [12, 1], [10, 1]], TITLE_ROOM)
	title_text.position = Vector2(LEFT + 1, 74.0 + floorf((29.0 - title_text.dots().y) / 2.0)) * K
	add_child(title_text)
	_counts(values)
	_stats(values)
	var i := 0
	var made: Array[Button] = []
	for q: Array in [["ChangeNameButton", "名前を変える"], ["ChangeAvatarButton", "画像を変える"], ["ChangeTitleButton", "称号を変える"]]:
		var b := Button.new()
		b.name = q[0]
		b.text = tr(q[1])
		b.position = Vector2(410, 36 + i * 26) * K
		b.size = Vector2(126, 20) * K
		style_button(b, true)
		add_child(b)
		made.append(b)
		i += 1
	rename = made[0]
	change = made[1]
	retitle = made[2]
	_shine_material = ShaderMaterial.new()
	_shine_material.shader = SHINE
	_shine_material.set_shader_parameter("card", body)
	_shine = ColorRect.new()
	_shine.name = "CardShine"
	_shine.size = SIZE * K
	_shine.material = _shine_material
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shine.visible = false
	add_child(_shine)

## 挑戦した回数・勝った回数（桁が多くてボスにかかる時は、見出しを小さい字にする）
func _counts(values: Dictionary) -> void:
	var lines := [[tr("挑戦した回数"), str(int(values.get("challenges", 0))), "Challenges"], [tr("勝った回数"), str(int(values.get("wins", 0))), "Wins"]]
	var small := false
	for size_now: int in [12, 10]:
		small = size_now == 10
		var end := 147.0
		for l: Array in lines:
			end += _width(l[0], size_now) + (4.0 if small else 7.0) + _width(l[1], 12) + (8.0 if small else 14.0)
		if end - (8.0 if small else 14.0) <= TEXT_END:
			break
	var x := 147.0
	for l: Array in lines:
		var cap := _words("Line%sCaption" % l[2], l[0], x, 106 if small else 104, _tan, false, small)
		x += cap.size.x / K + (4.0 if small else 7.0)
		x += _words("Line%sValue" % l[2], l[1], x, 104, _light, true).size.x / K + (8.0 if small else 14.0)

## 討伐記録の3つの箱
func _stats(values: Dictionary) -> void:
	var counts: Dictionary = values.get("counts", {})
	var japanese := RBMDesktop.wide_script()
	var i := 0
	for q: Array in [["StatSimple", "SIMPLE", "simple", Color("7fc0f0"), Color("2f6f9e")], ["StatHardcore", "HARDCORE", "hardcore", Color("f08070"), Color("a83a2e")],
			["StatHard", tr("難関ボス討伐"), "hard", _light, Color("b98a2c")]]:
		var x := 146.0 + i * 132.0
		var box := Panel.new()
		box.name = q[0]
		box.position = Vector2(x, 125) * K
		box.size = Vector2(124, 42) * K
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var look := StyleBoxFlat.new()
		look.bg_color = Color("0b090e")
		look.border_color = q[4]
		look.set_border_width_all(K)
		look.anti_aliasing = false
		box.add_theme_stylebox_override("panel", look)
		add_child(box)
		_words("CaptionLabel", q[1], 7, 4, q[3], i < 2 or not japanese, false, box)
		# 英語などの「Brutal Clears」だけでは基準がわからないので、クリア率の意味を添える（2026-10-17 ユーザー指定）
		var under := "≤5%" if i == 2 and not japanese else tr("倒したボス", "stat_card")
		_words("RareClearThreshold" if i == 2 and not japanese else "SubLabel", under, 7, 23, Color("a8977a"), false, _width(under, 12) > 84.0, box)
		var value := _words("ValueLabel", str(int(counts.get(q[2], 0))), 0, 21, q[3], true, false, box)
		value.position.x = 112.0 * K - value.size.x
		i += 1

func _width(text: String, size_now: int) -> float:
	return RBMDesktop.font_for(size_now, false).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now * K).x / K

func _picture(node_name: String, r: Rect2, texture: Texture2D) -> void:
	var t := TextureRect.new()
	t.name = node_name
	t.texture = texture
	t.position = r.position * K
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = r.size * K
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)

## 字（x,y = 左上のドット。大きさは字に合わせる）
func _words(node_name: String, text: String, x: float, y: float, color: Color, bold := false, small := false, to: Control = null) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold, small)
	l.text = text
	(to if to != null else self as Control).add_child(l)
	l.size = Vector2.ZERO
	# 字の上の空き（Label は行の高さの分だけ下がる）を引いて、案の絵と同じ高さにする
	var font := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	l.position = Vector2(x * K, y * K + px * 11.0 / 12.0 - font.get_ascent(px))
	l.size = Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, font.get_height(px))
	return l

# --- 黒と金のボタン ------------------------------------------------------------
static var _boxes: Dictionary = {}

## 黒い地に金のふち。乗せる・選ぶと、赤い地と明るい金になる。
static func style_button(b: Button, lined := false) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_text = true
	var quiet := _box(Color("8d5d18"), Color("17121a") if lined else Color("14100f"), Color("4a3f5c") if lined else Color("14100f"))
	var hot := _box(Color("d9a93e"), Color("3a0c14"), Color("7a2430"))
	for state: Array in [["normal", quiet], ["hover", hot], ["pressed", hot], ["hover_pressed", hot], ["disabled", quiet], ["focus", _box(Color("fff3c0"), Color.TRANSPARENT, Color.TRANSPARENT)]]:
		b.add_theme_stylebox_override(state[0], state[1])
	var light := Color("ffe9a6")
	b.add_theme_color_override("font_color", Color("f0d48a") if lined else Color("b79a6a"))
	for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, light)
	b.add_theme_color_override("font_disabled_color", Color("6a5a40"))
	b.add_theme_font_override("font", RBMDesktop.font_at(RBMDesktop.SIZE, false))
	b.add_theme_font_size_override("font_size", RBMDesktop.SIZE)

## いつも明るい方（押してほしいボタン）にする。
static func style_main_button(b: Button) -> void:
	style_button(b)
	b.add_theme_stylebox_override("normal", _box(Color("d9a93e"), Color("3a0c14"), Color("7a2430")))
	b.add_theme_stylebox_override("hover", _box(Color("ffe9a6"), Color("5a1420"), Color("a03a48")))
	b.add_theme_color_override("font_color", Color("ffe9a6"))
	b.add_theme_font_override("font", RBMDesktop.font_at(RBMDesktop.SIZE, true))

static func _box(edge: Color, fill: Color, top: Color) -> StyleBoxTexture:
	var key := "%s|%s|%s" % [edge.to_html(), fill.to_html(), top.to_html()]
	if not _boxes.has(key):
		var p := RBMDesktop.Pix.new(6, 6)
		for r: Array in [[0, 0, 6, 1], [0, 5, 6, 1], [0, 0, 1, 6], [5, 0, 1, 6]]:
			p.r(r[0], r[1], r[2], r[3], edge)
		if fill.a > 0.0:
			p.r(1, 1, 4, 4, fill)
			p.r(2, 1, 2, 1, top)
		var s := RBMDesktop._texture_box(p, [2, 2, 2, 2], [6, 2, 6, 2])
		s.draw_center = fill.a > 0.0
		_boxes[key] = s
	return _boxes[key]

# --- 光 -----------------------------------------------------------------------
## 斜めの光を1回走らせる。
func shine() -> void:
	_shine_age = 0.0
	set_process(true)

## 光の所を決める（演出の時刻で動かす時。k = 0〜1、範囲の外なら出さない）。
func shine_at(k: float) -> void:
	_shine.visible = k > 0.0 and k < 1.0
	_shine_material.set_shader_parameter("pos", lerpf(-60.0, 760.0, k))

func _ready() -> void:
	set_process(_shine_age < INF)

func _process(delta: float) -> void:
	_shine_age += minf(delta, 0.05) * 60.0
	shine_at(_shine_age / SHINE_FRAMES)
	if _shine_age >= SHINE_FRAMES:
		_shine_age = INF
		set_process(false)
