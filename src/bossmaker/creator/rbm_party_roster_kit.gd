class_name RBMPartyRosterKit
extends RefCounted

## STEP4「攻略パーティ」（2026-10-17、ユーザーが案C を採用）の部品: 役割・説明・技の短い説明・能力のバー・役割のアイコン。
##
## 役割・説明は、マスターデータ（data_bossmaker/allies/*.json）と戦闘の処理（rbm_battle.gd・rbm_constants.gd）を
## 調べて決めた（推測で決めない）。技の短い説明は、そのキャラクターの今の値（HARDCORE の性能調整の後の値。
## RBMCreatorDraft.effective_character_def()）から作る。
##   勇者      炎  HP650 ATK240 SPD100 SP100  単体×1.5・全体×1.7・炎纏い（自分ATK×1.75、3ターン）・高威力×2.2 → 攻撃役・自己強化
##   老執事    氷  HP450 ATK220 SPD120 SP150  氷魔法×2.5・×2.8・大魔法×4.0、SP回復（自分以外1人+40）  → 魔法攻撃役・SP支援
##   少女      雷  HP800 ATK140 SPD110 SP120  雷×2.0、HP回復（1人+400・全員+200）、全体SP回復（自分以外+40）→ 回復役・SP支援
##   侍        風  HP700 ATK280 SPD 70 SP130  風×2.0・×2.5、居合（次の攻撃×2.5）、カウンター（受けた攻撃を防いで風×3.0）→ 攻撃役・一撃と反撃
##   ハンマー使い 無 HP950 ATK200 SPD140 SP100  強打×1.5（SP0）・渾身×3.0、かばう、防御強化（防御の軽減50→60%）、鉄壁（全員-10%）→ 防御役・かばう
## 役割は色だけで伝えない（アイコン＋文字）。属性も色の点＋文字。

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const Palette := preload("res://src/bossmaker/visuals/rbm_attribute_vfx_palette.gd")

const IDS := ["hero", "butler", "healer", "samurai", "tank"]
const SHORT_NAMES := {"hero": "勇者", "butler": "老執事", "healer": "少女", "samurai": "侍", "tank": "ハンマー使い"}
const ROLE_KIND := {"hero": "attack", "butler": "magic", "healer": "heal", "samurai": "attack", "tank": "defend"}
const ROLE_TEXT := {"attack": "攻撃役", "magic": "魔法攻撃役", "heal": "回復役", "defend": "防御役"}
const DESCRIPTION := {
	"hero": "炎纏いで攻撃力を上げ 炎の剣技で攻め続けます。",
	"butler": "強力な氷魔法で戦い 仲間のSPも回復します。HPは最も低めです。",
	"healer": "味方のHPと全員のSPを回復します。攻撃力は最も低めです。",
	"samurai": "攻撃力が最も高く 居合とカウンターが強力です。速さは最も低めです。",
	"tank": "味方をかばい 防御を固めます。HPと速さが最も高めです。",
}
const STAT_LABEL := {"hp": "HP", "atk": "ATK", "spd": "SPD", "max_sp": "SP"}

static func name_of(id: String) -> String:
	return TranslationServer.translate(str(SHORT_NAMES.get(id, id)))

## 戦闘の味方のカード・技の名前の帯に出す短い名前（「勇者」。属性は色の印で見せる。2026-12-14 ユーザーが採用した 03 の B）。
## 5人以外（知らない id）は、渡された表示名をそのまま翻訳する。
static func card_name(id: String, display_name: String) -> String:
	return name_of(id) if SHORT_NAMES.has(id) else TranslationServer.translate(display_name)

static func role_kind(id: String) -> String:
	return str(ROLE_KIND.get(id, "attack"))

static func role_text(id: String) -> String:
	return TranslationServer.translate(ROLE_TEXT[role_kind(id)])

static func description(id: String) -> String:
	return TranslationServer.translate(str(DESCRIPTION.get(id, "")))

static func attribute_text(attribute: String) -> String:
	return TranslationServer.translate(str(RBMDefinitionLoader.ATTRIBUTE_LABELS.get(attribute, "無")))

static func attribute_color(attribute: String) -> Color:
	return Palette.color_for(attribute)

static func skill_by_id(def: Dictionary, skill_id: String) -> Dictionary:
	for s in def.get("skills", []):
		if s is Dictionary and str((s as Dictionary).get("id", "")) == skill_id:
			return s
	return {}

static func skill_name(skill: Dictionary) -> String:
	return TranslationServer.translate(str(skill.get("display_name", skill.get("id", ""))))

static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else String.num(v, 2).rstrip("0").rstrip(".")

## 技の短い説明（その技の今の値から作る）。
static func skill_effect(skill: Dictionary) -> String:
	var mult := _num(float(skill.get("atk_multiplier", skill.get("buff_multiplier", 1.0))))
	var attr := attribute_text(str(skill.get("attribute", "NEUTRAL")))
	var turns := int(skill.get("duration_turns", 1))
	match str(skill.get("effect", "")):
		"damage":
			return TranslationServer.translate("%s・攻撃力×%s") % [attr, mult]
		"heal":
			var n := int(skill.get("heal_amount", 0))
			return (TranslationServer.translate("味方全員のHP+%d") if str(skill.get("target", "")) == "ally_all" else TranslationServer.translate("味方1人のHP+%d")) % n
		"sp_recover_single_no_self":
			return TranslationServer.translate("自分以外の1人のSP+%d") % int(skill.get("sp_amount", 0))
		"sp_recover_all_no_self":
			return TranslationServer.translate("自分以外の全員のSP+%d") % int(skill.get("sp_amount", 0))
		"buff_atk_self":
			return RBMPlural.fix(TranslationServer.translate("自分の攻撃力×%s（%dターン）") % [mult, turns])
		"buff_next_attack":
			return TranslationServer.translate("次の攻撃×%s") % mult
		"counter_stance":
			return TranslationServer.translate("受けた攻撃を防いで%s・攻撃力×%sで反撃") % [attr, mult]
		"guard_redirect":
			return TranslationServer.translate("選んだ味方への攻撃を代わりに受ける")
		"guard_boost":
			return RBMPlural.fix(TranslationServer.translate("防御の軽減を%d%%に（%dターン）") % [int(round(float(skill.get("new_rate", 0.6)) * 100.0)), turns])
		"party_damage_reduction":
			return RBMPlural.fix(TranslationServer.translate("味方全員の被ダメージ-%d%%（%dターン）") % [int(round(float(skill.get("reduction_rate", 0.1)) * 100.0)), turns])
		RBMDataLoader.AWAKENING_EFFECT:
			return RBMPlural.fix(TranslationServer.translate("全能力×%s（%dターン）") % [_num(float(skill.get("awakening_multiplier", 1.5))), int(skill.get("awakening_turns", 3))])
	return ""

static func sp_text(skill: Dictionary) -> String:
	# 味方の覚醒の SP は最大SPの割合。
	if str(skill.get("effect", "")) == RBMDataLoader.AWAKENING_EFFECT:
		return "SP %d%%" % int(skill.get("awakening_sp_percent", 0))
	return "SP %d" % int(skill.get("sp_cost", 0))

# ---------------------------------------------------------------------------
# 見た目の部品（RBMChallengeListStyle と同じ紺＋水色）

## 1行の文。切り詰めの設定を先にしてから大きさと文を入れる（先に文を入れると欄が文の長さまで広がる）。
static func label(parent: Node, text: String, rect: Rect2, size: int, color: Color, node_name: String = "") -> Label:
	var l := S.label(parent, "", rect, size, color, node_name)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = rect.size
	l.text = text
	return l

## 折り返す文（折り返しを先に設定する）。
static func wrap_label(parent: Node, text: String, rect: Rect2, size: int, color: Color, node_name: String = "") -> Label:
	var l := S.label(parent, "", rect, size, color, node_name)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.text = text
	avoid_orphan(l)
	return l

## 名前の途中で折り返さない（文字の間に U+2060 WORD JOINER を入れる。見えず、幅も0）。「・」で並べた技の名前の一覧に使う
## （2026-12-11。前は「…炎属性高威力単｜体攻撃」と名前の途中で折り返していた）。空白の所では今までどおり折り返す。
static func no_break(text: String) -> String:
	var out := ""
	for i in text.length():
		out += text[i]
		if i < text.length() - 1 and text[i] != " " and text[i + 1] != " ":
			out += "\u2060"
	return out

## 折り返した最後の行が1〜2文字だけになる時（「…攻め続け｜る。」）、折り返す幅を少し狭めて行の長さをそろえる
## （行の数は同じ。文字は変えない。2026-12-11）。幅は文字の部品の右の余白で狭める。
static func avoid_orphan(l: Label) -> void:
	if not l.is_inside_tree():
		l.tree_entered.connect(func(): avoid_orphan(l), CONNECT_ONE_SHOT)
		return
	var font := l.get_theme_font("font")
	var font_size := l.get_theme_font_size("font_size")
	var width := l.size.x
	var lines := _wrapped_lines(l.text, font, font_size, width)
	if lines.size() < 2 or lines[lines.size() - 1].strip_edges().length() > 2:
		return
	var lo := width * 0.5
	var hi := width
	for i in 12:
		var mid := (lo + hi) * 0.5
		if _wrapped_lines(l.text, font, font_size, mid).size() > lines.size():
			lo = mid
		else:
			hi = mid
	var margin := StyleBoxEmpty.new()
	margin.content_margin_right = floorf(width - hi)
	l.add_theme_stylebox_override("normal", margin)

## Label（AUTOWRAP_WORD_SMART）と同じ折り返し方で組んだ各行
static func _wrapped_lines(text: String, font: Font, font_size: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in text.split("\n"):
		var p := TextParagraph.new()
		p.add_string(para, font, font_size)
		p.width = width
		p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		for i in p.get_line_count():
			var r := p.get_line_range(i)
			out.append(para.substr(r.x, r.y - r.x))
	return out

static func panel(parent: Node, rect: Rect2, fill: Color, edge: Color, node_name: String = "") -> Panel:
	var p := Panel.new()
	if not node_name.is_empty():
		p.name = node_name
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", S.box(fill, edge))
	parent.add_child(p)
	return p

## ドット絵（足元の影つき）。rect の中に収め、下端をそろえる。
static func sprite(parent: Node, id: String, rect: Rect2, dim: bool = false, node_name: String = "") -> TextureRect:
	var tex := S.fitted_sprite(id, rect.size)
	var fit := S.fitted_size(tex, rect.size)
	S.floor_shadow(parent, Rect2(rect.position.x + rect.size.x * 0.5 - fit.x * 0.42, rect.end.y - 9, fit.x * 0.84, 14))
	var r := TextureRect.new()
	if not node_name.is_empty():
		r.name = node_name
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture = tex
	r.position = Vector2(rect.position.x + (rect.size.x - fit.x) * 0.5, rect.end.y - fit.y)
	r.size = fit
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		r.modulate = Color(0.55, 0.6, 0.64, 0.85)
	parent.add_child(r)
	return r

static func button(parent: Node, text: String, rect: Rect2, primary: bool, node_name: String, callback: Callable, font_size: int = 14) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	S.button_style(b, primary)
	b.position = rect.position
	b.focus_mode = Control.FOCUS_ALL
	parent.add_child(b)
	b.size = Vector2(maxf(rect.size.x, b.get_combined_minimum_size().x), rect.size.y)
	b.pressed.connect(callback)
	return b
