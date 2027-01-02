class_name RBMAuthorLetter
extends Control
## HAMALからの挑戦状の画面の右側: 選んだカセットに添えられた1枚の手紙（見た目だけ。2026-12-25 ユーザー決定）。
## 紙・うすい HAMAL の印・カセット・物語・称号のリボン・封蝋・押すボタン。寸法は案の絵（252×318 ドット）の2倍。
## 倒す前 = 物語と封蝋、倒した後 = 物語の続き・金のリボン・倒した日。攻略のヒントと勝利条件は書かない（ユーザー決定）。

signal challenge_pressed
signal title_pressed

const K := RBMDesktop.K
const ART := "res://assets_bossmaker/ui/author/"
const SIZE := Vector2(252, 318)
## 封蝋の真ん中（紙の中のドット）。勝って戻った時は、ここから燃える
const SEAL_CENTER := Vector2(232, 270)
const INK := Color("3a2f25")
const MARK := Color("d9c493")
const STAMP_RED := Color("d6372b")
const STAMP_PAPER := Color("f3e8cd")
## 表の挑戦状の紙は、少し青白い
const FRONT_PAPER := Color(0.90, 0.945, 1.0)

var entry: Dictionary = {}
var beaten := false
var cart: RBMCassette
var stamp: Stamp
var challenge: Button
var wear: Button
var _name: Label
var _story: Label
var _title: Label
var _ribbon: TextureRect
var _seal: TextureRect
var _paper: TextureRect
var _faces: Array[Panel] = []

func _init() -> void:
	name = "AuthorLetter"
	size = SIZE * K
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 影・紙・印は、この部品が描く字（_draw）より後ろ
	var shadow := ColorRect.new()
	shadow.name = "AuthorPaperShadow"
	shadow.position = Vector2(5, 6) * K
	shadow.size = SIZE * K
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true
	add_child(shadow)
	_paper = _picture("AuthorPaper", Rect2(Vector2.ZERO, SIZE), load(ART + "paper.png"))
	_paper.show_behind_parent = true
	var mark := _picture("AuthorMark", Rect2(94, 123, 60, 70), load(ART + "mark.png"))
	mark.modulate = MARK
	mark.show_behind_parent = true
	cart = RBMCassette.new().setup("", "", "AUTHOR", 50)
	cart.name = "AuthorLetterCassette"
	cart.position = Vector2(14, 14) * K
	add_child(cart)
	stamp = Stamp.new()
	stamp.position = Vector2(minf(112.0, 131.0 - stamp.width() / K / 2.0), 26) * K
	add_child(stamp)
	_name = _label("AuthorBossName", Rect2(136, 32, 106, 34), RBMDesktop.INK, true)
	_name.max_lines_visible = 2
	_story = _label("AuthorStory", Rect2(16, 132, 222, 66), INK)
	_ribbon = _picture("AuthorRibbon", Rect2(16, 230, 220, 22), null)
	_title = _label("AuthorTitle", Rect2(24, 231, 204, 16), RBMDesktop.INK, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	wear = _button("AuthorWearTitleButton", Rect2(48, 255, 156, 19), "sub")
	wear.pressed.connect(title_pressed.emit)
	challenge = _button("AuthorChallengeButton", Rect2(16, 284, 220, 22), "red")
	challenge.icon = RBMDesktop.icon_texture("R", Color.WHITE)
	challenge.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	RBMDesktop.icon_beside_text(challenge)
	challenge.pressed.connect(challenge_pressed.emit)
	_seal = _picture("AuthorSeal", Rect2(SEAL_CENTER - Vector2(22, 22), Vector2(44, 44)), load(ART + "seal.png"))

## 中身を入れ替える。e: RBMAuthorRecord.entries() の1つ、worn: つけている称号の id。
func show_entry(e: Dictionary, p_beaten: bool, worn: String) -> void:
	entry = e
	beaten = p_beaten
	var front := str(e.get("side", "back")) == "front"
	cart.mode = "FRONT" if front else "AUTHOR"
	_paper.modulate = FRONT_PAPER if front else Color.WHITE
	cart.boss_id = e.boss
	cart.boss_name = e.name
	stamp.visible = beaten
	_write_name(str(e.name))
	_story.position.y = (136.0 if front and not beaten else 132.0) * K  # 「ヒント」の札の下から
	_fit(_story, str(e.after if beaten else (e.hint if front else e.story)), 4)
	for f in _faces:
		f.queue_free()
	_faces.clear()
	for i in e.party.size():
		var f := _face(e.party[i], Rect2(Vector2(135 + i * 23, 82) * K, Vector2(22, 22) * K))
		add_child(f)
		_faces.append(f)
	_ribbon.texture = load(ART + (("front_ribbon_on.png" if front else "ribbon_on.png") if beaten else "ribbon_off.png"))
	_seal.texture = load(ART + ("front_seal.png" if front else "seal.png"))
	RBMDesktop.style_label(_title, (Color("141a2a") if front else Color("2a1c06")) if beaten else Color("5d5545"), true)
	_title.text = e.title
	_seal.visible = not beaten
	wear.visible = beaten
	wear.disabled = worn == str(e.id)
	wear.text = tr("つけている称号") if wear.disabled else tr("この称号をつける")
	challenge.text = tr("もう一度挑戦する") if beaten else tr("このカセットで挑戦する")
	queue_redraw()

func _draw() -> void:
	if entry.is_empty():
		return
	var front := str(entry.get("side", "back")) == "front"
	# 表の紙は少し青く暗いので、薄い文字を濃くする（4.5:1 以上）
	var muted := Color("5f554a") if front else RBMDesktop.GRAY
	RBMDesktop.draw_text(self, 136, 16, tr("最後の挑戦状") if entry.secret else (tr("表の挑戦状　その%d") if front else tr("裏の挑戦状　その%d")) % entry.number, 10, Color("4b5f86") if front else Color("8a6a35"))
	if front and not beaten:
		RBMDesktop.round_rect(self, 16, 121, 40, 13, Color("3c5488"), 1)
		RBMDesktop.draw_text(self, 16, 122, tr("ヒント"), 10, Color("f4f8fc"), false, HORIZONTAL_ALIGNMENT_CENTER, 40)
	RBMDesktop.rect(self, 136, 29, 102, 1, Color("c9ad74"))
	RBMDesktop.draw_text(self, 136, 70, tr("仲間"), 10, muted)
	var tries := int(entry.get("tries", 0))
	var at := int(entry.get("at", 0))
	if tries > 0:
		RBMDesktop.draw_text(self, 136, 107 - _zh_gap(), tr("挑んだ回数 %d") % tries, 10, muted)
	if beaten and at > 0:
		RBMDesktop.draw_text(self, 136, (118 if tries > 0 else 107) + _zh_gap(), tr("倒した日 %s") % RBMAccountPage.date_text(at), 10, muted)
	RBMDesktop.draw_text(self, 16, 200, tr("HAMALより"), 10, Color("625338") if front else Color("7d6a4c"), false, HORIZONTAL_ALIGNMENT_RIGHT, 222)
	RBMDesktop.draw_text(self, 16, 217, tr("手に入れた称号") if beaten else tr("倒すともらえる称号"), 10, muted)

# --- 部品 ---------------------------------------------------------------------
## 中国語の小さい字は日本語より縦に大きいので、上下の行を1ドットずつ離す
static func _zh_gap() -> int:
	return 1 if TranslationServer.get_locale().begins_with("zh") else 0

func _label(node_name: String, r: Rect2, color: Color, bold := false) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = r.position * K
	l.size = r.size * K
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(l, color, bold)
	add_child(l)
	return l

func _picture(node_name: String, r: Rect2, texture: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.name = node_name
	t.texture = texture
	t.position = r.position * K
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = r.size * K
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

func _button(node_name: String, r: Rect2, kind: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.position = r.position * K
	b.size = r.size * K
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	RBMDesktop.style_button(b, kind)
	add_child(b)
	return b

## 仲間の顔。小さい枠なので、アカウントの画像（胸まで）の顔の所だけに寄せる。
func _face(id: String, r: Rect2) -> Panel:
	var f := RBMAvatar.build_framed(id, r, RBMDesktop.INK, "AuthorAlly_%s" % id, K)
	var shown := f.get_node("Picture") as TextureRect
	var close := AtlasTexture.new()
	close.atlas = shown.texture
	close.region = Rect2(shown.texture.get_size() * Vector2(0.2, 0.04), shown.texture.get_size() * 0.6)
	shown.texture = close
	return f

## 1行に入らない日本語の名前は、言葉の切れ目（の・い・る の後ろ）のうち真ん中に近い所で2行にする（1字だけ次の行に残さない）。
func _two_lines(text: String, width: float) -> String:
	if text.contains(" ") or RBMDesktop.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE).x <= width:
		return text
	var best := -1
	for i in range(1, text.length()):
		if "のいる".contains(text[i - 1]) and (best < 0 or absf(i - text.length() / 2.0) < absf(best - text.length() / 2.0)):
			best = i
	return text if best < 0 else text.left(best) + "\n" + text.substr(best)

## ボスの名前。2行に入らない長い名前（英語の裏のボスなど）は、小さい字で3行にする（3行目が切れて読めなくならないように）。
func _write_name(text: String) -> void:
	for small: bool in [false, true]:
		RBMDesktop.style_label(_name, RBMDesktop.INK, true, small)
		_name.add_theme_constant_override("line_spacing", 0 if small else 3)
		_name.max_lines_visible = 3 if small else 2
		_name.text = text if small else _two_lines(text, _name.size.x)
		if _name.get_line_count() <= _name.max_lines_visible:
			return

## 決まった行数に収まらない文（英語など）は、小さい字にする。
func _fit(l: Label, text: String, most: int) -> void:
	for small: bool in [false, true]:
		RBMDesktop.style_label(l, INK, false, small)
		l.add_theme_constant_override("line_spacing", 6 if small else 8)
		l.text = "\n".join(lines(text, l.get_theme_font("font"), l.get_theme_font_size("font_size"), l.size.x))
		if l.get_line_count() <= most:
			return
	l.text = text

## 手紙の文を行に分ける: 1文ずつ次の行へ。1行に入らない文は、まん中に近い言葉の切れ目で2行にする（1文字だけの行を残さない）。
static func lines(text: String, font: Font, px: int, room: float) -> PackedStringArray:
	var out := PackedStringArray()
	var fits := func(s: String) -> bool: return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room
	for part in RBMDesktop.cut_after(text, ["。", ". ", ".' ", ".\" "]):
		var s := part.strip_edges()
		if s.is_empty():
			continue
		var best := 0
		var far := INF
		if not fits.call(s):
			for i in range(2, s.length() - 1):
				var d := _cut_cost(s, i) + absf(i - s.length() / 2.0)
				if d < far and fits.call(s.left(i).strip_edges()) and fits.call(s.substr(i)):
					best = i
					far = d
		if best > 0:
			out.append(s.left(best).strip_edges())
		out.append(s.substr(best))
	return out

## 終わりに残したくない短い英語
const WEAK_WORDS := ["a", "an", "the", "i", "it", "to", "of", "in", "on", "at", "for", "who", "that", "and", "is", "was", "has", "no", "so", "its", "with", "there"]

## i 文字目の前で行を替えるのが、どれくらい不自然か（INF = 替えない）。英語は空白、日本語は助詞の後ろ。区切りの後ろが一番よい。
static func _cut_cost(s: String, i: int) -> float:
	var head := s.left(i).strip_edges()
	if s.contains(" "):
		if s[i - 1] != " ":
			return INF
		if head.trim_suffix("\"").ends_with(","):
			return -12.0
		return 12.0 if WEAK_WORDS.has(head.get_slice(" ", head.get_slice_count(" ") - 1).to_lower()) else 0.0
	if TranslationServer.get_locale().begins_with("zh"):
		if "，。、！？）」：；".contains(s[i]) or "（「".contains(s[i - 1]):
			return INF
		return -12.0 if "，：；、".contains(s[i - 1]) else 4.0
	if "をにはがのてともでねかな、。っゃゅょーん".contains(s[i]) or (s[i - 1] == "て" and s[i] == "い"):
		return INF
	return -12.0 if s[i - 1] == "、" else (0.0 if "をにはがてともで".contains(s[i - 1]) or head.ends_with("から") else INF)

## 「撃破」の判子（紙の色の地に赤い枠と字、少し傾いている）。position は真ん中。
class Stamp:
	extends Control
	var small := false
	var _t := 1.0

	func _init() -> void:
		name = "ClearedStamp"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		visible = false
		set_process(false)

	## 上から押される（4コマ。称号をもらう演出の動画と同じ速さ）。
	func press() -> void:
		visible = true
		_t = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_t = minf(1.0, _t + delta / 0.067)
		if _t >= 1.0:
			set_process(false)
		queue_redraw()

	func _font() -> Font:
		return RBMDesktop.font_small() if small else RBMDesktop.font_bold()

	func _px() -> int:
		return RBMDesktop.SIZE_SMALL if small else RBMDesktop.SIZE

	## 枠の幅（論理の px）
	func width() -> float:
		return _font().get_string_size(tr("撃破"), HORIZONTAL_ALIGNMENT_LEFT, -1, _px()).x + 20.0

	func _draw() -> void:
		var text := tr("撃破")
		var font := _font()
		var px := _px()
		var w := width()
		var h := px + 16.0
		var grow := lerpf(2.1, 1.0, _t)
		draw_set_transform(Vector2.ZERO, deg_to_rad(-14.0 if small else -12.0), Vector2(grow, grow))
		var box := Rect2(-w * 0.5, -h * 0.5, w, h)
		draw_rect(box, STAMP_RED, true, -1.0, true)
		draw_rect(box.grow(-4.0), STAMP_PAPER)
		var base := -font.get_height(px) * 0.5 + font.get_ascent(px)
		draw_string(font, Vector2(-w * 0.5 + 10.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, STAMP_RED)
		draw_set_transform(Vector2.ZERO)
