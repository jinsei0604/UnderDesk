class_name RBMBattleUiKit
extends RefCounted

const HudStyle = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
const BattleLogView = preload("res://src/bossmaker/rbm_battle_log_view.gd")

## Phase 3.5 Step 4 — 戦闘UI・情報表示 第一次完成。
##
## TEST BATTLE / Clear Check / CHALLENGEの3画面が共有する「戦闘UIの語彙」
## （ログ/最新情報の日本語整形、状態表示ラベル、行動順、スキル詳細、対象の
## 弱点/耐性判定）と、3画面が同一構造で必要とする再利用可能なControl生成
## ヘルパーをここへ集約する。
##
## §21の指示（「可能な範囲で共通Battle UIコンポーネントへ整理」「戦闘ロジック
## の全面リファクタリング指示ではない」「リスクが想定以上に大きい場合は無理に
## 全面共通化せず報告」）を踏まえた設計判断:
## - RBMBattle/RBMCreatorTestSession/RBMChallengeSessionには一切触れない
##   （このクラスは読み取り専用——battle.party/battle.boss等の既存public
##   フィールドを読むだけで、状態を変更する呼び出しは一切行わない）。
## - このクラス自体はRefCountedのstatic関数群として実装し、3画面が持つ
##   セッション差分（REWINDの有無・確認ダイアログの文言・結果画面のボタン
##   構成等）には一切関与しない——それらは各Viewが従来どおり個別に持つ
##   （このファイル群が既に明示している「意図的な複製」方針を、セッション
##   固有の責務についてはそのまま踏襲する）。
## - 状態を持つ「累積戦闘ログ履歴」自体（Array[Dictionary]の保持・REWINDに
##   合わせた切り詰め）は、3画面それぞれが自分自身のインスタンス変数として
##   個別に持つ（4〜5行程度の極小ロジックのため、共有ステートフルオブジェクト
##   を新設するコストに見合わない）——ただしその中身をどう日本語へ整形するか
##   （このファイルの主要な役割）は完全に共通化する。
##
## Phase 3.5 Step 4 §10/§18: RBMBattleが返す各ログentryは、Step 4のこの回で
## 追加された"turn"キー（そのentryが実際に発生したcurrent_turn値、表示専用の
## 追加メタデータ——rbm_battle.gd._log_entry()参照）を必ず持つ。このファイルの
## 関数群はこの値を、REWIND後に「巻き戻した未来側のログ行」を正確に除去する
## ためだけに使う（表示テキスト自体には含めない）。

# =============================================================================
# 基礎ヘルパー（既存3Viewが個別に複製していたものの共通化）
# =============================================================================

## Phase 3.5 Step 4で導入した永続コンテナ（毎refresh()で作り直さず、中身の
## Buttonだけを毎回総入れ替えするパターン——_main_command_row/_skill_list_
## panel/turn_order_panelの各List等）の子を安全にクリアするための共通
## ヘルパー。
## 単純にqueue_free()だけだと、次フレームまで実際にはツリーに残るため、
## 同一フレーム内でrefresh()が2回呼ばれた場合に新しい同名の子（"AttackButton"
## 等、固定名）が旧・削除待ちの子と衝突し、Godotが新しい方を自動リネーム
## してしまう（RBMChallengeEntry._refresh_list()が既に踏み、free()で解決
## 済みの既知のクラスの不具合）。
## 単純にfree()だけだと、逆に「まさにそのButtonのpressed信号ハンドラの中で、
## そのButton自身を含む親の子をクリアする」という、このファイル群の全
## コマンドボタン（act_attack等）に共通する呼び出しパターンで
## "Attempted to free a locked object (calling or emitting)"実行時エラーに
## なる（シグナル発火中のオブジェクトは直接freeできないというGodotの制約）。
## remove_child()（即座にツリーから外す——名前衝突を回避）と、実際の破棄は
## 次のアイドル処理まで遅延させるqueue_free()（シグナル発火中のfreeを回避）
## を組み合わせることで、両方の問題を同時に解決する。
static func clear_children_safely(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

## 技の一覧（「スキル」を押すまで隠れている）は、行動の演出が終わって操作が戻るコマでは作らず、次のコマで作る
## （2026-12-11。操作が戻るコマの約4ms＝技のボタン約6個と説明の文字の組み立て。見た目は同じ。行動順・HUD は
## 16ca4c6 で軽くしたので、残りの大きな物がこれだった）。次のコマより先に要る時（「スキル」が押された）は ensure_skill_list() で
## その場で作る。3つの戦闘画面（TEST BATTLE・クリアチェック・挑戦）が持つ _skill_list_pending・_build_skill_list(unit)・
## _unit_by_id(id)・_is_presenting()・_set_presentation_input_locked(bool)・_build_pending_skill_list() を使う。
static func queue_skill_list(view: Control) -> void:
	view.set("_skill_list_pending", true)
	var tree := view.get_tree()
	if tree == null:
		ensure_skill_list(view)
		return
	var build := Callable(view, "_build_pending_skill_list")
	if not tree.process_frame.is_connected(build):
		tree.process_frame.connect(build, CONNECT_ONE_SHOT)

## 技の一覧がまだなら今作る。見た目（walk と案C）は、一覧が見えた時の HUD の更新（visibility_changed → update、
## rbm_fullscreen_battle_ui.gd）が付ける（前から開くたびに付け直していた）。ここで HUD 全体を付け直すと、味方のカードの名前の
## 大きさが変わってしまう（名前の大きさ合わせが今の幅で測り直すため。見た目を変えないよう付け直さない）。
static func ensure_skill_list(view: Control) -> void:
	if not is_instance_valid(view) or not bool(view.get("_skill_list_pending")):
		return
	# 行動の演出の途中（操作が戻った直後に別の行動を選んだ時）は作らない。演出の後の refresh() で作り直す。
	if bool(view.call("_is_presenting")):
		return
	view.set("_skill_list_pending", false)
	var session = view.get("session")
	if session == null or session.battle == null or session.battle.battle_over or not session.is_waiting_for_ally_action():
		return
	var unit: RBMUnit = view.call("_unit_by_id", session.pending_ally_id())
	if unit == null:
		return
	view.call("_build_skill_list", unit)
	_widen_hidden_skill_list(view)
	# 登場・勝利演出の間は、ほかのコマンドと同じく押せないようにする（refresh() の終わりと同じ）
	var encounter = view.get("_encounter")
	if is_instance_valid(encounter) and encounter.is_playing():
		view.call("_set_presentation_input_locked", true)

## 一覧は隠れている間に作るので、開くまで並べられず、技のボタンは文字の最小の幅のまま。開いた時にその幅で見た目を付けると、技の名前が
## 縦に折り返した高さで測られて描かれるまで直らず、余白があるのに、説明の一番上の技の名前が「収まらない」と省かれていた
## （fit_skill_detail。登場の後に初めて開いた時など）。一覧とボタンを、先に窓の幅にしておく（2026-12-24）。
static func _widen_hidden_skill_list(view: Control) -> void:
	var panel := view.get("_skill_list_panel") as Control
	var scroll := _enclosing_scroll(panel)
	if scroll == null:
		return
	panel.size.x = maxf(panel.size.x, scroll.size.x)
	for child in panel.get_children():
		if child is Button and str(child.name).begins_with("SkillButton_"):
			(child as Button).size.x = maxf((child as Button).size.x, scroll.size.x)

## Phase 3.5 タイトル画面UI新設 §9/§10: 各戦闘View（TEST/Clear Check/
## CHALLENGE）自身のルートはbareなControlで、元々自前の背景を一切持たない
## （StyleBoxを描くPanel/PanelContainerではないため）。Theme適用だけでは
## この根本のルートControlに背景色は付かず、実スクリーンショットで確認した
## ところGodotの既定clear color（無地グレー、タイトル画面の背景やパネルの
## 濃紺と全く馴染まない）がそのまま透けて見えていた——タイトル画面の
## _title_background_fallbackと同じ考え方で、各Viewのルートへこの共有
## ヘルパーで同じCOLOR_BACKGROUNDを敷く（新しい色を増やさず、既存の背景色を
## 再利用するだけ）。
static func add_root_background(parent: Control) -> ColorRect:
	var bg := ColorRect.new()
	bg.name = "RootBackground"
	bg.color = RBMUiTheme.COLOR_BACKGROUND
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	return bg

static func unit_by_id(battle: RBMBattle, unit_id: int) -> RBMUnit:
	for unit in battle.party:
		if unit.id == unit_id:
			return unit
	return null

static func find_skill_on_unit(unit: RBMUnit, skill_id: String) -> Dictionary:
	for skill in unit.skills:
		if str(skill.get("id", "")) == skill_id:
			return skill
	return {}

## ボスの名前はユーザーが自由入力する固有名のため翻訳しない（CSVに一致
## しない文字列はTranslationServer.translate()を通しても無変換で返る
## だけなので、味方側と同じ経路に通しても安全ではあるが、ここでは意図を
## 明確にするためボス側だけ素通しする）。味方側は固定5キャラの
## display_name（allies/*.json）のため翻訳対象——単一のこの関数を
## 経由することで、戦闘ログ全体の味方名表示をまとめて翻訳できる。
static func actor_display_name(actor, battle: RBMBattle) -> String:
	if str(actor) == "boss":
		return battle.boss.display_name
	var unit := unit_by_id(battle, int(actor))
	return TranslationServer.translate(unit.display_name) if unit != null else TranslationServer.translate("？")

## entryの行動者が使ったskill_idから、その行動者(actor)自身のスキル一覧を
## 検索する（ボスならboss.skills、味方ならそのunitのskills）。
static func find_skill_for_actor(actor, skill_id: String, battle: RBMBattle) -> Dictionary:
	var unit: RBMUnit = battle.boss if str(actor) == "boss" else unit_by_id(battle, int(actor))
	if unit == null:
		return {}
	return find_skill_on_unit(unit, skill_id)

# =============================================================================
# 弱点/耐性判定 (§9/§11: ログ/最新情報には「弱点！」等の発動有無のみを表示し、
# 倍率(×1.2/×0.8)は一切表示しない)
# =============================================================================

## skill(attacker側が使った、attribute フィールドを持つ攻撃スキル)がtargetに
## 命中した際、弱点/耐性のどちらに触れたかを返す（"weak"/"resist"/""）。
## RBMConstants.attribute_multiplier_for_lists()と同じ判定基準を、表示専用に
## 再利用する（RBMBattle自身の判定結果を再計算するのではなく、同じ入力—
## skillのattribute・targetのweak_attributes/resist_attributes—から同じ結論を
## 導く。数値計算そのもの(ダメージ量)には一切関与しない）。
static func attribute_hit_kind(skill: Dictionary, target: RBMUnit) -> String:
	if not skill.has("attribute"):
		return ""
	var attribute: RBMConstants.Attribute = RBMConstants.attribute_from_name(str(skill.get("attribute", "NEUTRAL")))
	if target.weak_attributes.has(attribute):
		return "weak"
	if target.resist_attributes.has(attribute):
		return "resist"
	return ""

# =============================================================================
# ログ/最新戦闘情報の日本語整形 (§9/§10/§11)
# =============================================================================

## 値は表示用文字列——キー(unspecified_action等)は内部の失敗理由IDのため
## 翻訳対象ではない。呼び出し側でTranslationServer.translate()を適用する。
const REASON_LABELS := {
	"unspecified_action": "行動が指定されていません",
	"invalid_action": "不正な行動です",
	"unknown_skill": "不明なスキルです",
	"invalid_target": "対象が無効です",
	"insufficient_sp": "SPが足りません",
	"target_downed": "対象は戦闘不能です",
	"already_awakened": "すでに覚醒しています",
}

## 値は表示用文字列——キー(heal等)は内部のeffect IDのため翻訳対象では
## ない。既定値"ダメージ"を含め、呼び出し側でTranslationServer.translate()を適用する。
const AMOUNT_UNIT_BY_EFFECT := {
	"heal": "回復",
	"sp_recover_single_no_self": "SP回復",
	"sp_recover_all_no_self": "SP回復",
}

## 1件のログentryを構造化して返す。
##   actor_name: String
##   headline: String — "氷属性単体魔法" / "通常攻撃" / "防御" / "行動失敗（理由）" / "行動しなかった"
##   result_lines: Array[String] — 「弱点！」「ボスに184ダメージ」等、0件以上
## §9で明示的に禁止された内容（SP増減数値・弱点/耐性倍率・内部計算式）は
## どのフィールドにも一切含めない。
static func describe_entry(entry: Dictionary, battle: RBMBattle) -> Dictionary:
	var actor_name := actor_display_name(entry.get("actor"), battle)
	if bool(entry.get("failed", false)):
		var reason := str(entry.get("reason", ""))
		return {
			"actor_name": actor_name,
			"headline": TranslationServer.translate("行動失敗（%s）") % TranslationServer.translate(str(REASON_LABELS.get(reason, reason))),
			"result_lines": [],
		}
	var action := str(entry.get("action", ""))
	match action:
		"attack":
			return {
				"actor_name": actor_name,
				"headline": TranslationServer.translate("通常攻撃"),
				"result_lines": [TranslationServer.translate("%s に %d ダメージ") % [actor_display_name(entry.get("target", "boss"), battle), int(entry.get("amount", 0))]],
			}
		"defend":
			return {"actor_name": actor_name, "headline": TranslationServer.translate("防御"), "result_lines": []}
		"none":
			return {"actor_name": actor_name, "headline": TranslationServer.translate("行動しなかった"), "result_lines": []}
		"awakening_end":
			return {"actor_name": actor_name, "headline": TranslationServer.translate("覚醒が解けた"), "result_lines": []}
		"awakening":
			# ボスの覚醒（2027-01-01）: 強化の倍率と回復した量も残す
			var lines: Array[String] = []
			var tags := {}
			var boost := boost_of(entry, {})
			if not boost.is_empty():
				lines.append(boost_line(boost))
				tags[lines[-1]] = "boost"
			if int(entry.get("heal_amount", 0)) > 0:
				lines.append(_hp_healed_line(actor_name, int(entry["heal_amount"])))
				tags[lines[-1]] = "heal"
			return {"actor_name": actor_name, "headline": TranslationServer.translate("覚醒した！"), "result_lines": lines, "tags": tags}
		"endure":
			# HARDCORE の勝利条件「指定ターンを生き残る」のボスの HP が初めて0になった時（2026-10-29）。話し手の名前は付けない。
			return {"actor_name": "", "headline": TranslationServer.translate("まだ%sは倒れない…！！") % battle.boss.display_name, "result_lines": []}
		"survived":
			# 「指定ターンを生き残る」で勝った時（2026-10-29）。必要なターン数は書かない（非公開の勝利条件を明かさない）。
			return {"actor_name": "", "headline": TranslationServer.translate("耐久成功！"), "result_lines": []}
		"skill":
			return _describe_skill_entry(entry, actor_name, battle)
		_:
			return {"actor_name": actor_name, "headline": "", "result_lines": []}

static func _describe_skill_entry(entry: Dictionary, actor_name: String, battle: RBMBattle) -> Dictionary:
	var actor = entry.get("actor")
	var skill_id := str(entry.get("skill_id", ""))
	var skill := find_skill_for_actor(actor, skill_id, battle)
	## この関数はボス/味方どちらのスキル使用ログも扱う。ボス側スキル名は
	## ユーザー入力の固有名（CSVに一致しなければ無変換で返るだけ）、味方
	## 側は固定5キャラのdisplay_name（翻訳対象）——同じ経路を安全に通せる。
	var headline := TranslationServer.translate(str(skill.get("display_name", skill_id)))
	var result_lines: Array[String] = []
	var line_tags := {}

	if entry.has("hits"):
		# ボスの全体攻撃: hits = {unit_id -> amount}。各対象ごとに弱点/耐性を
		# 個別判定する（対象ごとに違う場合があるため一括では扱えない）。
		var hits: Dictionary = entry["hits"]
		for uid in hits.keys():
			var hit: Dictionary = hits[uid] if hits[uid] is Dictionary else {"target": uid, "amount": hits[uid]}
			var target := unit_by_id(battle, int(hit.get("target", uid)))
			if target != null:
				_append_weak_resist_line(result_lines, skill, target)
			result_lines.append(TranslationServer.translate("%s に %d ダメージ") % [actor_display_name(hit.get("target", uid), battle), int(hit.get("amount", 0))])
			if bool(hit.get("counter", false)):
				result_lines.append(TranslationServer.translate("攻撃を防いだ！ 反撃！ %s に %d ダメージ") % [battle.boss.display_name, int(hit.get("reflected", 0))])
	elif entry.has("healed"):
		var healed: Dictionary = entry["healed"]
		for uid in healed.keys():
			result_lines.append(TranslationServer.translate("%s に %d 回復") % [actor_display_name(uid, battle), int(healed[uid])])
	elif entry.has("recovered"):
		var recovered: Dictionary = entry["recovered"]
		for uid in recovered.keys():
			result_lines.append(TranslationServer.translate("%s に %d SP回復") % [actor_display_name(uid, battle), int(recovered[uid])])
	elif str(actor) == "boss" and entry.has("amount") and str(skill.get("effect", "")) == "heal":
		result_lines.append(_hp_healed_line(actor_name, int(entry["amount"])))
		line_tags[result_lines[-1]] = "heal"
	elif not boost_of(entry, skill).is_empty():
		result_lines.append(boost_line(boost_of(entry, skill)))
		line_tags[result_lines[-1]] = "boost"
	elif entry.has("amount"):
		# 比較は翻訳前の内部ラベル("ダメージ"固定値)で行い、表示直前だけ
		# TranslationServer.translate()を適用する——言語切替がこの分岐ロジック自体に影響しない
		# ようにするため。
		var unit_label_raw := str(AMOUNT_UNIT_BY_EFFECT.get(str(skill.get("effect", "")), "ダメージ"))
		var unit_label := TranslationServer.translate(unit_label_raw)
		var target_variant = entry.get("target")
		var target_unit: RBMUnit = null
		if target_variant != null and str(target_variant) != "boss":
			target_unit = unit_by_id(battle, int(target_variant))
		elif str(target_variant) == "boss":
			target_unit = battle.boss
		if target_unit != null and unit_label_raw == "ダメージ":
			_append_weak_resist_line(result_lines, skill, target_unit)
		if entry.has("target"):
			result_lines.append(_amount_line(actor_display_name(entry["target"], battle), int(entry["amount"]), unit_label_raw, unit_label))
		else:
			result_lines.append(_amount_line("", int(entry["amount"]), unit_label_raw, unit_label))
	elif entry.has("protecting"):
		result_lines.append(TranslationServer.translate("%s をかばう") % actor_display_name(entry["protecting"], battle))
	elif entry.has("awakening_multiplier"):
		result_lines.append(RBMPlural.fix(TranslationServer.translate("覚醒！ 能力 ×%s　%dターン") % [_format_multiplier(float(entry["awakening_multiplier"])), int(entry.get("awakening_turns", 0))]))

	# カウンター（ブロック＋反射）: §11「カウンター発動」。ブロックした事実と
	# 反射ダメージの両方を表示する。反射側の弱点/耐性は、反射に使われた
	# active_counter_skillのattributeを直接は追跡していないため（entry自体が
	# 保持しない）、今回は反射ダメージの数値のみを表示する——数値を捏造せず、
	# 確実に取得できる情報だけを表示する方針。
	if bool(entry.get("counter", false)) and bool(entry.get("blocked", false)):
		result_lines.append(TranslationServer.translate("%s の攻撃を防いだ！") % (TranslationServer.translate("ボス") if str(actor) == "boss" else TranslationServer.translate("味方")))
		if entry.has("reflected"):
			result_lines.append(TranslationServer.translate("反撃！ %s に %d ダメージ") % [actor_display_name("boss", battle), int(entry["reflected"])])

	return {"actor_name": actor_name, "headline": headline, "result_lines": result_lines, "tags": line_tags}

## 攻撃力の強化（自己強化の技・覚醒）。強化でなければ空。{"multiplier", "turns"}
static func boost_of(entry: Dictionary, skill: Dictionary) -> Dictionary:
	if str(entry.get("action", "")) == "awakening" and entry.has("buff_multiplier"):
		return {"multiplier": float(entry["buff_multiplier"]), "turns": int(entry.get("buff_duration_turns", 1))}
	if str(entry.get("action", "")) == "skill" and str(skill.get("effect", "")) == "buff_atk_self" and not bool(entry.get("failed", false)):
		return {"multiplier": float(skill.get("buff_multiplier", 1.0)), "turns": int(skill.get("duration_turns", 1))}
	return {}

## 「攻撃力 3倍」（2027-01-01 ユーザー「〜倍のほうがいい」）
static func boost_text(multiplier: float) -> String:
	return TranslationServer.translate("攻撃力 %s倍") % _format_multiplier(multiplier)

static func boost_line(boost: Dictionary) -> String:
	return RBMPlural.fix(TranslationServer.translate("%s（%dターン）") % [boost_text(float(boost["multiplier"])), int(boost["turns"])])

static func _hp_healed_line(target_name: String, amount: int) -> String:
	return TranslationServer.translate("%s のHPが %s 回復") % [target_name, preload("res://src/bossmaker/rbm_battle_hud_pixel.gd").commas(amount)]

## 「話し手：見出し」の1行。話し手が無い行（"endure" など）は見出しだけ。
static func _headline_line(described: Dictionary) -> String:
	if str(described.get("actor_name", "")).is_empty():
		return str(described.get("headline", ""))
	return TranslationServer.translate("%s：%s") % [described["actor_name"], described["headline"]]

## 技の命中・回復の1行。日本語は「%s に %d %s」と同じ文字（「勇者 に 120 回復」）。
## 英語は「ダメージ」「回復」「SP回復」ごとの文（"%s takes %d damage" など、通常攻撃・全体攻撃と同じ表）を使う
## （2026-12-11。以前は「%s: %d %s」に単位の日本語がそのまま入り、英語の画面で「Test Boss: 422 ダメージ」と出ていた）。
## 対象の無い行（ボスの自己回復など。target_name が空）は「%d 回復」（日本語は前の「%d %s」と同じ文字）。
static func _amount_line(target_name: String, amount: int, unit_raw: String, unit_label: String) -> String:
	if target_name.is_empty():
		var short_key := "%d " + unit_raw
		var short_sentence := TranslationServer.translate(short_key)
		if short_sentence != short_key or TranslationServer.get_locale().begins_with("ja"):
			return short_sentence % amount
		return "%d %s" % [amount, unit_label]
	var key := "%s に %d " + unit_raw
	var sentence := TranslationServer.translate(key)
	if sentence != key or TranslationServer.get_locale().begins_with("ja"):
		return sentence % [target_name, amount]
	return TranslationServer.translate("%s に %d %s") % [target_name, amount, unit_label]

static func _append_weak_resist_line(result_lines: Array, skill: Dictionary, target: RBMUnit) -> void:
	match attribute_hit_kind(skill, target):
		"weak":
			result_lines.append(TranslationServer.translate("弱点！"))
		"resist":
			result_lines.append(TranslationServer.translate("耐性！"))
		_:
			pass

## §9: 最新戦闘情報——直近の1バッチの最後の"意味のある"entryを、2〜3行程度の
## 簡潔なブロックとして整形する。バッチの末尾が「行動可能なスキルが無い等で
## ボスが何もしなかった」（action=="none"、_pick_boss_normal_action()が
## candidates空で{}を返した場合の"actor":"boss","action":"none"）で終わる
## ケースがあり、これをそのまま採用すると「最新の戦闘情報: ボスは行動
## しなかった」という無意味な表示になってしまう——末尾から遡って
## action!="none"の最初のentryを採用し、見当たらなければ（全entryが
## none、通常起こり得ない極端なケース）最後のentryへフォールバックする。
static func format_latest_info(entries: Array, battle: RBMBattle) -> String:
	if entries.is_empty():
		return ""
	var chosen: Dictionary = entries[-1]
	for i in range(entries.size() - 1, -1, -1):
		# 味方の覚醒が解けた（"awakening_end"）は、その直前の行動の結果を隠さないように選ばない（ログには残る）。
		if not str((entries[i] as Dictionary).get("action", "")) in ["none", "awakening_end"]:
			chosen = entries[i]
			break
	var described := describe_entry(chosen, battle)
	var lines: Array[String] = []
	lines.append(_headline_line(described))
	var result_rows := _pack_result_lines(described["result_lines"] as Array)
	if not result_rows.is_empty():
		# 見出しと結果の間の空行は、結果が2行以内の時だけ（欄の高さ112pxに全員分が収まるように。QA-07）
		if result_rows.size() <= 2:
			lines.append("")
		lines.append_array(result_rows)
	return "\n".join(lines)

## 最新の行動の結果の欄（高さ112px、約4行）に全員分が収まるよう、短い結果の行は2つずつ1行に並べる
## （QA-07・プレイ体験監査 PX-06: 全体攻撃で4人に当たると、3人目以降の結果が欄の外へ隠れていた）。
## 並べた時の幅は文字の数で見積もる（日本語などの全角は2、半角は1。欄の幅700pxに収まる目安）。
## 文の中身・順番は変えない。全行は LOG（戦闘記録）でも読める。
const LATEST_INFO_PAIR_WIDTH_UNITS := 74
const LATEST_INFO_PAIR_SEPARATOR := "　　"

static func _pack_result_lines(result_lines: Array) -> Array[String]:
	var out: Array[String] = []
	var i := 0
	while i < result_lines.size():
		var a := str(result_lines[i])
		if i + 1 < result_lines.size():
			var b := str(result_lines[i + 1])
			if _text_width_units(a) + _text_width_units(b) + 4 <= LATEST_INFO_PAIR_WIDTH_UNITS:
				out.append(a + LATEST_INFO_PAIR_SEPARATOR + b)
				i += 2
				continue
		out.append(a)
		i += 1
	return out

static func _text_width_units(text: String) -> int:
	var units := 0
	for i in range(text.length()):
		units += 1 if text.unicode_at(i) < 0x2E80 else 2
	return units

## §10/§11: 累積ログ——1バッチに含まれる全entryを、行動宣言＋"→"付き結果行
## の並びとして整形する（履歴ウィンドウが複数バッチ分をそのまま連結して
## 表示できるよう、フラットなArray[String]で返す）。
static func format_log_lines_for_batch(entries: Array, battle: RBMBattle) -> Array[String]:
	var lines: Array[String] = []
	for entry in entries:
		var described := describe_entry(entry, battle)
		lines.append(_headline_line(described))
		for line in described["result_lines"]:
			lines.append(TranslationServer.translate("→ %s") % str(line))
	return lines

## §10: 累積ログ全体（複数ターンにまたがる、REWINDで既に未来側が除去済みの
## history配列）を、"TURN N"見出し付きでまとめてテキスト化する。
## history内の各entryは"turn"キー（rbm_battle.gd._log_entry()が付与）を必ず
## 持つ——このキーは見出しのグルーピングにのみ使い、本文には出力しない。
static func format_log_window_text(history: Array[Dictionary], battle: RBMBattle) -> String:
	if history.is_empty():
		return TranslationServer.translate("まだ戦闘記録がありません")
	var blocks: Array[String] = []
	var current_turn := -1
	var current_lines: Array[String] = []
	for entry in history:
		var entry_turn := int(entry.get("turn", 1))
		if entry_turn != current_turn:
			if current_turn != -1:
				blocks.append("TURN %d\n\n%s" % [current_turn, "\n".join(current_lines)])
			current_turn = entry_turn
			current_lines = []
		var described := describe_entry(entry, battle)
		current_lines.append(_headline_line(described))
		for line in described["result_lines"]:
			current_lines.append(TranslationServer.translate("→ %s") % str(line))
	if current_turn != -1:
		blocks.append("TURN %d\n\n%s" % [current_turn, "\n".join(current_lines)])
	return "\n\n".join(blocks)

## 戦闘ログの窓の行（2026-12-14 ユーザーが採用した 04 の C。rbm_battle_log_view.gd が描く）。文の中身は
## format_log_window_text() と同じ describe_entry() から作る。
##   {"type": "turn", "turn": n} / {"type": "action", "actor", "is_boss", "text"} / {"type": "result", "text", "tag": "" | "weak" | "resist"}
static func log_window_rows(history: Array[Dictionary], battle: RBMBattle) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var turn := -1
	var weak := TranslationServer.translate("弱点！")
	var resist := TranslationServer.translate("耐性！")
	for entry in history:
		var entry_turn := int(entry.get("turn", 1))
		if entry_turn != turn:
			turn = entry_turn
			rows.append({"type": "turn", "turn": turn})
		var described := describe_entry(entry, battle)
		rows.append({"type": "action", "actor": str(described["actor_name"]), "is_boss": str(entry.get("actor", "")) == "boss", "text": str(described["headline"])})
		var tags: Dictionary = described.get("tags", {})
		for line in described["result_lines"]:
			rows.append({"type": "result", "text": str(line), "tag": "weak" if str(line) == weak else ("resist" if str(line) == resist else str(tags.get(line, "")))})
	return rows

## 戦闘ログの窓に、列をそろえて描く部品（BattleLogView）を入れる。文字だけの Label は中身の記録として残し、見せない。
static func attach_log_view(scroll: ScrollContainer, body_label: Label) -> void:
	var log_view := BattleLogView.new()
	log_view.name = "LogWindowRows"
	scroll.add_child(log_view)
	body_label.visible = false
	body_label.set_meta("log_view", log_view)

## 戦闘ログの窓の中身を入れ直す。to_end: 窓を開いた時（一番新しい行から見せる）。
static func show_log_window(body_label: Label, history: Array[Dictionary], battle: RBMBattle, to_end := false) -> void:
	body_label.text = format_log_window_text(history, battle)
	var log_view = body_label.get_meta("log_view", null)
	if is_instance_valid(log_view):
		log_view.set_rows(log_window_rows(history, battle), body_label.text, to_end)

## REWINDで戻った先(target_turn)より後のターンのログ行を除去した、新しい
## history配列を返す（§18「巻き戻した未来側のログが残らないようにする」の
## 直接実装）。target_turn自体は「まだ何も処理されていない、そのTurnの
## 純粋な開始地点」を指すため、target_turn以降のentryはすべて除去する
## （< target_turnのentryだけを残す）。
static func history_truncated_for_rewind(history: Array[Dictionary], target_turn: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in history:
		if int(entry.get("turn", 1)) < target_turn:
			out.append(entry)
	return out

# =============================================================================
# 行動順 (§7/§8)
# =============================================================================

const TURN_ORDER_STATUS_ACTED := "acted"
const TURN_ORDER_STATUS_CURRENT := "current"
const TURN_ORDER_STATUS_UPCOMING := "upcoming"

## battle.turn_order（SPD順、戦闘開始時に一度だけ確定・以後変化しない）と
## battle.round_cursor()（現在のラウンドで何番目まで処理済みか）から、
## 「単純な固定SPD一覧」ではなく実際の戦闘状態と矛盾しない行動順リストを
## 構築する。各要素: {display_name, status, is_boss, is_downed}。
## round_cursorはUI（Session経由でadvance_to_next_decision()を回した後）へ
## 制御が戻る時点で、必ず「生存する味方の入力待ち」か「battle_over」の
## いずれかで静止している（rbm_battle.gdクラス冒頭コメント参照）——このため
## 「acted」/「current」/「upcoming」の3値だけで現在の状態を過不足なく
## 表現できる。
static func turn_order_entries(battle: RBMBattle) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cursor := battle.round_cursor()
	for i in range(battle.turn_order.size()):
		var token: String = battle.turn_order[i]
		var is_boss := token == "boss"
		var unit: RBMUnit = battle.boss if is_boss else unit_by_id(battle, int(token.substr(5)))
		if unit == null:
			continue
		var status := TURN_ORDER_STATUS_UPCOMING
		if i < cursor:
			status = TURN_ORDER_STATUS_ACTED
		elif i == cursor and not battle.battle_over:
			status = TURN_ORDER_STATUS_CURRENT
		out.append({
			"display_name": TranslationServer.translate(unit.display_name),
			"status": status,
			"is_boss": is_boss,
			"is_downed": unit.is_downed(),
			# 顔の写真を出す画面のため（味方はキャラクター、ボスは画面側がステージの今の外見から決める）
			"character_id": "" if is_boss else str(unit.character_id),
		})
	return out

# =============================================================================
# 状態表示 (§4/§5: 味方/ボス詳細ウィンドウの「現在の状態」)
# =============================================================================

## 現在有効なtimed_effect（"atk_buff"等）の残りターン数——RBMConstants.
## timed_effect_active()と同じ基準（applied_at_turn+duration_turns-1が最後の
## 有効ターン）。
static func _remaining_turns(effects: Dictionary, key: String, current_turn: int) -> int:
	if not RBMConstants.timed_effect_active(effects, key, current_turn):
		return 0
	var entry: Dictionary = effects[key]
	return int(entry["applied_at_turn"]) + int(entry["duration_turns"]) - current_turn

## §4: 味方1人の「現在の状態」——内部変数名(is_defending/timed_effects等)を
## 一切表示せず、プレイヤーが理解できる日本語の状態名＋残りターンのみを返す。
## 状態が1つも無ければ空配列（呼び出し側が「現在の状態：なし」を表示する）。
static func unit_state_lines(unit: RBMUnit, battle: RBMBattle) -> Array[String]:
	var lines: Array[String] = []
	if unit.awakened:
		lines.append(RBMPlural.fix(TranslationServer.translate("覚醒 ×%s　残り%dターン") % [_format_multiplier(unit.awakening_multiplier), unit.awakening_turns_left]))
	if RBMConstants.timed_effect_active(unit.timed_effects, "atk_buff", battle.current_turn):
		var mult := float(RBMConstants.timed_effect_value(unit.timed_effects, "atk_buff", battle.current_turn, 1.0))
		lines.append(RBMPlural.fix(TranslationServer.translate("ATK強化 ×%s　残り%dターン") % [_format_multiplier(mult), _remaining_turns(unit.timed_effects, "atk_buff", battle.current_turn)]))
	if unit.is_defending:
		lines.append(TranslationServer.translate("防御"))
	if RBMConstants.timed_effect_active(battle.party_timed_effects, "guard_boost", battle.current_turn):
		lines.append(RBMPlural.fix(TranslationServer.translate("防御強化　残り%dターン") % _remaining_turns(battle.party_timed_effects, "guard_boost", battle.current_turn)))
	if RBMConstants.timed_effect_active(battle.party_timed_effects, "iron_wall", battle.current_turn):
		lines.append(RBMPlural.fix(TranslationServer.translate("鉄壁　残り%dターン") % _remaining_turns(battle.party_timed_effects, "iron_wall", battle.current_turn)))
	if unit.next_attack_bonus_multiplier != 1.0:
		lines.append(TranslationServer.translate("居合の構え"))
	if unit.counter_pending_this_turn:
		lines.append(TranslationServer.translate("カウンター待機"))
	if unit.protecting_ally_id != -1:
		var protected_unit := unit_by_id(battle, unit.protecting_ally_id)
		if protected_unit != null:
			lines.append(TranslationServer.translate("%s をかばう") % TranslationServer.translate(protected_unit.display_name))
	# かばう対象: 自分が「かばわれている」側かどうか(他ユニットのprotecting_ally_idが自分)。
	for other in battle.party:
		if other.id != unit.id and other.protecting_ally_id == unit.id and not other.is_downed():
			lines.append(TranslationServer.translate("%s にかばわれている") % TranslationServer.translate(other.display_name))
	return lines

## §5: ボスの「現在の状態」——このエンジンでボスが実際に持ちうる時限効果は
## atk_buff（buff_atk_selfスキル由来）のみ（防御/防御強化/鉄壁はRBMBattle.
## _damage_reduction_multiplier()により味方専用の仕組みで、ボスには構造的に
## 適用され得ない——存在しないゲームルールをここで新設・表示しない）。
static func boss_state_lines(battle: RBMBattle) -> Array[String]:
	var lines: Array[String] = []
	var boss := battle.boss
	if RBMConstants.timed_effect_active(boss.timed_effects, "atk_buff", battle.current_turn):
		var mult := float(RBMConstants.timed_effect_value(boss.timed_effects, "atk_buff", battle.current_turn, 1.0))
		lines.append(RBMPlural.fix(TranslationServer.translate("ATK強化 ×%s　残り%dターン") % [_format_multiplier(mult), _remaining_turns(boss.timed_effects, "atk_buff", battle.current_turn)]))
	return lines

static func _format_multiplier(value: float) -> String:
	# 1.75 -> "1.75", 2.0 -> "2" の見た目差はプレイヤーへの実害が無いため、
	# 単純に小数点以下2桁までを表示しつつ末尾の不要な0/.を削る。
	var text := "%.2f" % value
	while text.ends_with("0"):
		text = text.substr(0, text.length() - 1)
	if text.ends_with("."):
		text = text.substr(0, text.length() - 1)
	return text

# =============================================================================
# スキル詳細 (§16)
# =============================================================================

## 値は表示用文字列——キー(FIRE/ICE/...、boss/ally_all/...)は内部の
## 属性・対象IDのため翻訳対象ではない。呼び出し側でTranslationServer.translate()を適用する。
const ATTRIBUTE_DISPLAY_NAMES := {
	"FIRE": "炎", "ICE": "氷", "LIGHTNING": "雷", "WIND": "風", "NEUTRAL": "無",
}

const SKILL_TARGET_DISPLAY_NAMES := {
	"boss": "ボス",
	"ally_all": "味方全体",
	"ally_chosen": "味方単体（自分含む）",
	"ally_chosen_no_self": "味方単体（自分以外）",
	"ally_random_single": "味方単体（ランダム）",
}

## §16: 現在のマスターデータに実在するフィールドだけを使い、スキル1つの
## 詳細を表示用の行配列として返す。存在しないフィールドは行ごと省略する
## （推測・捏造しない）。is_allyがtrueの時だけSP消費を表示する（ボス
## スキルはSPを消費しない——RBMDataLoader.unit_from_boss_def()参照）。
static func skill_detail_lines(skill: Dictionary, is_ally: bool) -> Array[String]:
	var lines: Array[String] = []
	if is_ally and skill.has("sp_cost"):
		lines.append(TranslationServer.translate("消費SP：%d") % int(skill["sp_cost"]))
	if skill.has("target"):
		var target_key := str(skill["target"])
		lines.append(TranslationServer.translate("対象：%s") % TranslationServer.translate(str(SKILL_TARGET_DISPLAY_NAMES.get(target_key, target_key))))
	if skill.has("attribute"):
		lines.append(TranslationServer.translate("属性：%s") % TranslationServer.translate(str(ATTRIBUTE_DISPLAY_NAMES.get(str(skill["attribute"]), str(skill["attribute"])))))
	if skill.has("atk_multiplier"):
		lines.append(TranslationServer.translate("威力：%s倍") % _format_multiplier(float(skill["atk_multiplier"])))
	if skill.has("heal_amount"):
		lines.append(TranslationServer.translate("回復量：%d") % int(skill["heal_amount"]))
	if skill.has("sp_amount"):
		lines.append(TranslationServer.translate("回復SP：%d") % int(skill["sp_amount"]))
	if skill.has("buff_multiplier"):
		lines.append(TranslationServer.translate("効果：ATK ×%s") % _format_multiplier(float(skill["buff_multiplier"])))
	if skill.has("duration_turns"):
		lines.append(RBMPlural.fix(TranslationServer.translate("効果時間：%dターン") % int(skill["duration_turns"])))
	match str(skill.get("effect", "")):
		"buff_next_attack":
			lines.append(TranslationServer.translate("効果：次の攻撃スキルのダメージを強化（居合の構え）"))
		"counter_stance":
			lines.append(TranslationServer.translate("効果：次に受ける攻撃を無効化し反撃（カウンター待機）"))
		"guard_boost":
			lines.append(TranslationServer.translate("効果：味方全体の防御軽減率を強化（防御強化）"))
		"party_damage_reduction":
			lines.append(TranslationServer.translate("効果：味方全体のダメージを継続軽減（鉄壁）"))
		"guard_redirect":
			lines.append(TranslationServer.translate("効果：指定した味方への攻撃をかばう"))
		RBMDataLoader.AWAKENING_EFFECT:
			lines.append_array(awakening_detail_lines(skill))
		_:
			pass
	return lines

## 味方の覚醒の技の説明（戦闘・ボス作成の画面で共通）。戦闘の中の技は sp_cost（最大SPの割合から計算済み）を持ち、
## 消費SPは上の行で数値として出るので、割合の行は sp_cost を持たない時（ボス作成の画面）だけ出す。
static func awakening_detail_lines(skill: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if not skill.has("sp_cost"):
		lines.append(TranslationServer.translate("消費SP：最大SPの%d%%") % int(skill.get("awakening_sp_percent", 0)))
	lines.append(TranslationServer.translate("効果：全能力 ×%s") % _format_multiplier(float(skill.get("awakening_multiplier", 1.0))))
	lines.append(RBMPlural.fix(TranslationServer.translate("効果時間：%dターン（次の自分の行動から）") % int(skill.get("awakening_turns", 0))))
	return lines

## 技の一覧の下の説明（3つの戦闘画面で共通）。2026-12-11 ユーザーが案Cを採用: 技の名前の下に「見出し｜値」の表
## （見出しは薄い13px、値は15px）。label の文字は技の名前だけにして、表は label の子（SkillDetailTable）として名前の下に置き、
## label の高さに表の分を足す。技の一覧が見える範囲（戦闘画面の右下の枠）に収まらない時だけ、短い項目を2つずつ1行に
## 並べる（2026-10-18。技が5つのハンマー使い・説明の長い侍の技で、一覧の一番下の「戻る」が枠の外に隠れていた）。
static func show_skill_detail(label: Label, skill: Dictionary) -> void:
	if label == null:
		return
	label.set_meta("skill_detail", skill)
	_layout_skill_detail(label, skill, skill_detail_lines(skill, true), false, true)
	fit_skill_detail.call_deferred(label)

static func skill_detail_text(skill: Dictionary) -> String:
	var lines: Array[String] = [TranslationServer.translate(str(skill.get("display_name", skill.get("id", ""))))]
	lines.append_array(skill_detail_lines(skill, true))
	return "\n".join(lines)

## 一覧が枠に収まるかを見て、収まらなければ短い項目を2つずつ1行にまとめる。一覧を開いた時（枠の大きさが
## 決まった後）にも呼ばれる（rbm_fullscreen_battle_ui.gd）。
## 引数は型を付けない: 後回しの呼び出し（call_deferred）の前に文字が消えた時、Label の型では呼ぶ前の変換で失敗し、下の
## is_instance_valid まで届かない（2026-12-11。技の一覧を次のコマで作るようにして、作った直後に画面ごと消える場合が出た）。
static func fit_skill_detail(target) -> void:
	if not is_instance_valid(target) or not (target is Label) or not target.has_meta("skill_detail"):
		return
	var label := target as Label
	var skill: Dictionary = label.get_meta("skill_detail")
	var details := skill_detail_lines(skill, true)
	_layout_skill_detail(label, skill, details, false, true)
	var panel := label.get_parent() as Control
	var scroll := _enclosing_scroll(panel)
	if panel == null or scroll == null or not panel.is_visible_in_tree() or label.size.x <= 0.0:
		return
	if panel.get_combined_minimum_size().y <= scroll.size.y:
		return
	_layout_skill_detail(label, skill, details, true, true)
	if panel.get_combined_minimum_size().y <= scroll.size.y:
		return
	# まだ収まらなければ、効果の説明の最後の括弧書き（「（鉄壁）」など、すぐ上の行の技の名前と同じことが多い）を省く
	if skill.has("effect") and not details.is_empty():
		var last := details[details.size() - 1]
		for pair in [["（", "）"], [" (", ")"]]:
			var open_at := last.rfind(pair[0])
			if open_at > 0 and last.ends_with(pair[1]):
				details[details.size() - 1] = last.substr(0, open_at)
				break
		_layout_skill_detail(label, skill, details, true, true)
	if panel.get_combined_minimum_size().y <= scroll.size.y:
		return
	# それでも収まらなければ、一番上の技の名前の行を省く（選んでいるボタンと同じ文字。英語の長い説明の時）
	_layout_skill_detail(label, skill, details, true, false)
	# まだ収まらなければ、消費SPの行も省く（同じ数字が技のボタンの右にある。中国語の小さな字は日本語より大きく、行も高い。2027-01-02）
	if panel.get_combined_minimum_size().y > scroll.size.y and skill.has("sp_cost") and details.size() > 1:
		details.remove_at(0)
		_layout_skill_detail(label, skill, details, true, false)

const SKILL_DETAIL_TABLE := "SkillDetailTable"
const _DETAIL_KEY_SIZE := 13
const _DETAIL_VALUE_SIZE := 15
const _DETAIL_KEY_GAP := 18.0
const _DETAIL_PAIR_GAP := 24.0
const _DETAIL_ROW_GAP := 2.0
const _DETAIL_INSET := 4.0

## 説明の1項目を「見出し・区切り・値」に分ける（「消費SP：15」→ 消費SP／：／15。英語は「SP Cost: 15」）。区切りが無ければ値だけ。
static func split_detail_line(line: String) -> PackedStringArray:
	for sep in ["：", ": "]:
		var at := line.find(sep)
		if at > 0:
			return PackedStringArray([line.substr(0, at), sep, line.substr(at + sep.length())])
	return PackedStringArray(["", "", line])

## 今見えている説明（名前の行＋表の各行。項目は「見出し＋区切り＋値」、2つ並んだ行は全角の空白でつなぐ）。テストと確認用。
static func skill_detail_shown_text(label: Label) -> String:
	var lines: Array[String] = []
	if not label.text.is_empty():
		lines.append(label.text)
	var table := label.get_node_or_null(SKILL_DETAIL_TABLE)
	if table != null:
		for row in table.get_meta("rows", []):
			var items: Array[String] = []
			for item in row:
				items.append(str(item))
			lines.append("　".join(items))
	return "\n".join(lines)

## 名前（show_name の時）と表を置き、label の高さを表の分だけ伸ばす。pack の時は1行に収まる短い項目を2つずつ並べる。
static func _layout_skill_detail(label: Label, skill: Dictionary, details: Array[String], pack: bool, show_name: bool) -> void:
	label.text = TranslationServer.translate(str(skill.get("display_name", skill.get("id", "")))) if show_name else ""
	var font := label.get_theme_font("font")
	var box := label.get_theme_stylebox("normal")
	var left := (box.content_margin_left if box != null and box.content_margin_left >= 0.0 else 0.0) + _DETAIL_INSET
	var right := box.content_margin_right if box != null and box.content_margin_right >= 0.0 else 0.0
	var top := box.content_margin_top if box != null and box.content_margin_top >= 0.0 else 0.0
	var bottom := box.content_margin_bottom if box != null and box.content_margin_bottom >= 0.0 else 0.0
	var width := maxf(120.0, label.size.x - left - right)
	var table := label.get_node_or_null(SKILL_DETAIL_TABLE) as Control
	# ドット絵の窓の戦闘画面（rbm_battle_hud_pixel.gd）では、見出しも値も PixelMplus10 の 20px（字のドットの2倍）。
	var px: bool = label.get_meta("px_hud", false)
	var key_size := RBMBattleHudPixel.SMALL_SIZE if px else _DETAIL_KEY_SIZE
	var value_size := RBMBattleHudPixel.SMALL_SIZE if px else _DETAIL_VALUE_SIZE
	# 同じ技・同じ項目・同じ形・同じ幅と余白・同じ文字の大きさなら作り直さない（出した直後の「収まるか」の確認で、同じ表を
	# もう1回作っていた。文字の部品を作るたびに日本語の文字の組み立てがかかる。2026-12-11）
	# 項目は写しを覚える（同じ配列のままだと、後で項目を省いた時に「前と同じ」と見なされて作り直されない。2027-01-02）
	var layout_key := [str(skill.get("id", "")), details.duplicate(), pack, show_name, width, left, top, bottom, label.get_theme_font_size("font_size"), font, px]
	if table != null and table.get_meta("layout_key", []) == layout_key:
		return
	if table == null:
		table = Control.new()
		table.name = SKILL_DETAIL_TABLE
		table.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_child(table)
	for child in table.get_children():
		table.remove_child(child)
		child.queue_free()
	table.set_meta("layout_key", layout_key)
	var items: Array = []
	var key_width := 0.0
	for line in details:
		var parts := split_detail_line(line)
		items.append(parts)
		if not parts[0].is_empty():
			key_width = maxf(key_width, font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, key_size).x)
	key_width = ceilf(key_width)
	# 行に分ける（pack の時は、見出し＋値の2つ分が表の幅に1行で収まる時だけ並べる）
	var rows: Array = []
	var i := 0
	while i < items.size():
		if pack and i + 1 < items.size():
			var w0 := _detail_item_width(font, items[i], key_width, value_size)
			var w1 := _detail_item_width(font, items[i + 1], key_width, value_size)
			if w0 + _DETAIL_PAIR_GAP + w1 <= width:
				rows.append([items[i], items[i + 1]])
				i += 2
				continue
		rows.append([items[i]])
		i += 1
	var y := 0.0
	var shown_rows: Array = []
	for row in rows:
		var x := 0.0
		var row_height := 0.0
		var shown: Array[String] = []
		for n in row.size():
			var parts: PackedStringArray = row[n]
			var value_x := x
			if not parts[0].is_empty():
				var key := _detail_label(table, parts[0], key_size, RBMBattleHudPixel.LIGHT if px else Color(HudStyle.MUTED, 0.95), px)
				key.position = Vector2(x, y + 2.0)
				key.size = Vector2(key_width, key.get_minimum_size().y)
				row_height = maxf(row_height, key.size.y + 2.0)
				value_x = x + key_width + _DETAIL_KEY_GAP
			var last_in_row: bool = n == row.size() - 1
			var value := _detail_label(table, parts[2], value_size, RBMBattleHudPixel.WHITE if px else HudStyle.TEXT, px, last_in_row)
			var value_width: float = width - value_x if last_in_row else ceilf(font.get_string_size(parts[2], HORIZONTAL_ALIGNMENT_LEFT, -1, value_size).x)
			value.position = Vector2(value_x, y)
			value.size = Vector2(maxf(1.0, value_width), 0.0)
			value.size.y = value.get_minimum_size().y
			row_height = maxf(row_height, value.size.y)
			x = value_x + value_width + _DETAIL_PAIR_GAP
			shown.append(parts[0] + parts[1] + parts[2])
		shown_rows.append(shown)
		y += row_height + _DETAIL_ROW_GAP
	var table_height := maxf(0.0, y - _DETAIL_ROW_GAP)
	var name_height := label.get_line_height() + 4.0 if show_name else 0.0
	table.position = Vector2(left, top + name_height)
	table.size = Vector2(width, table_height)
	table.set_meta("rows", shown_rows)
	label.custom_minimum_size.y = top + name_height + table_height + bottom

static func _detail_item_width(font: Font, parts: PackedStringArray, key_width: float, value_size := _DETAIL_VALUE_SIZE) -> float:
	var w := font.get_string_size(parts[2], HORIZONTAL_ALIGNMENT_LEFT, -1, value_size).x
	return (key_width + _DETAIL_KEY_GAP if not parts[0].is_empty() else 0.0) + w

## wrap（折り返し）は、画面に足す前に入れる。足した後に入れると、足した時に測った「折り返さない幅」より狭くできず、長い説明が
## 折り返されずに窓の右端で切れる（2026-12-24。覚醒の効果時間・居合の構え・ハンマー使いの技など）。
static func _detail_label(parent: Control, text: String, font_size: int, color: Color, px := false, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if px:
		RBMBattleHudPixel.label(l, RBMBattleHudPixel.small(), font_size, color)
	else:
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

static func _enclosing_scroll(node: Node) -> ScrollContainer:
	var n := node
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	return null

# =============================================================================
# スキルコマンド行 (§15)
# =============================================================================

## §15/Phase 3.5 Step 3: SP不足なら選択不可＋テキストへ補足——Step 3で確定した
## 唯一の判定条件(unit.sp < sp_cost)をそのまま踏襲する。
static func skill_is_disabled(skill: Dictionary, unit: RBMUnit) -> bool:
	# 味方の覚醒: 覚醒している間は重ねて使えない。
	if _awakening_blocked(skill, unit):
		return true
	var sp_cost := int(skill.get("sp_cost", 0))
	return unit.has_sp_resource() and unit.sp < sp_cost

static func _awakening_blocked(skill: Dictionary, unit: RBMUnit) -> bool:
	return str(skill.get("effect", "")) == RBMDataLoader.AWAKENING_EFFECT and unit.awakened

static func skill_row_text(skill: Dictionary, unit: RBMUnit) -> String:
	var sp_cost := int(skill.get("sp_cost", 0))
	## 味方(固定5キャラ)のスキルdisplay_nameは翻訳対象。ボス側のスキル名
	## （ユーザー入力）はこの関数を経由しない（ボス側UIはskill_performance_
	## line()等、別の表示経路を使う）ため、ここは常に味方スキルとして
	## 翻訳してよい。
	var display_name := TranslationServer.translate(str(skill.get("display_name", skill.get("id", ""))))
	var suffix: String = ""
	if _awakening_blocked(skill, unit):
		suffix = TranslationServer.translate("（覚醒中）")
	elif skill_is_disabled(skill, unit):
		suffix = TranslationServer.translate("（SP不足）")
	return TranslationServer.translate("%s　SP %d%s") % [display_name, sp_cost, suffix]

## 技の一覧の1行（3つの戦闘画面で共通。2026-12-11 ユーザーが案Cを採用）: 技の名前（と「（SP不足）」「（覚醒中）」）は左、
## SP は右に揃えた別の文字（SkillSpLabel）、左に属性の色の小さな印（パーティ編成の属性の色と同じ。属性の無い技は灰色）。
## 属性は下の説明の表にも文字で出る（色だけに頼らない）。右の余白は rbm_fullscreen_battle_ui.gd が SP の幅だけ空ける。
const SKILL_SP_LABEL := "SkillSpLabel"
## SP が足りない技のボタンに付ける、注意書き「（SP不足）」を除いた名前（meta）。ドット絵の窓は、注意書きを右の SP の前に出す
## （rbm_fullscreen_battle_ui.gd の _sp_note）。
const SKILL_PLAIN_NAME := "skill_plain_name"
const _SKILL_MARK_SIZE := 10
static var _skill_marks: Dictionary = {}

static func skill_row_name_text(skill: Dictionary, unit: RBMUnit) -> String:
	var display_name := TranslationServer.translate(str(skill.get("display_name", skill.get("id", ""))))
	if _awakening_blocked(skill, unit):
		return display_name + TranslationServer.translate("（覚醒中）")
	if skill_is_disabled(skill, unit):
		return display_name + TranslationServer.translate("（SP不足）")
	return display_name

static func decorate_skill_button(button: Button, skill: Dictionary, unit: RBMUnit) -> void:
	button.text = skill_row_name_text(skill, unit)
	if skill_is_disabled(skill, unit) and not _awakening_blocked(skill, unit):
		button.set_meta(SKILL_PLAIN_NAME, TranslationServer.translate(str(skill.get("display_name", skill.get("id", "")))))
	var sp := button.get_node_or_null(SKILL_SP_LABEL) as Label
	if sp == null:
		sp = Label.new()
		sp.name = SKILL_SP_LABEL
		sp.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.set_anchors_preset(Control.PRESET_FULL_RECT)
		sp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sp.offset_right = -14
		button.add_child(sp)
	sp.text = "SP %d" % int(skill.get("sp_cost", 0))
	HudStyle.label(sp, 14, Color(HudStyle.MUTED, 0.5) if skill_is_disabled(skill, unit) else Color(HudStyle.CYAN, 0.85))
	button.icon = skill_attribute_mark(str(skill.get("attribute", "")))

## 属性の小さな四角（同じ色は使い回す）。
static func skill_attribute_mark(attribute: String) -> Texture2D:
	var color: Color = RBMPartyRosterKit.attribute_color(attribute) if not attribute.is_empty() else Color(HudStyle.MUTED, 0.8)
	var key := color.to_html()
	if not _skill_marks.has(key):
		var img := Image.create(_SKILL_MARK_SIZE, _SKILL_MARK_SIZE, false, Image.FORMAT_RGBA8)
		img.fill(color)
		_skill_marks[key] = ImageTexture.create_from_image(img)
	return _skill_marks[key]

# =============================================================================
# 再利用可能なControl生成ヘルパー (§21: 「可能な範囲で共通Battle UI
# コンポーネントへ整理」)
# =============================================================================
#
# 各Viewは以下の関数を呼んでControlを構築するが、シグナルの配線・
# セッション駆動（session.resolve_ally_action()等）・REWIND/確認ダイアログ
# 等のモード固有ロジックはすべて各View自身が引き続き所有する——このセクション
# はあくまで「同じ構造のControl木を毎回同じ規則で組み立てる」役割のみを
# 共通化したもので、状態を持つ共有コンポーネント（シグナルを自前で発火する
# ウィジェットクラス等）は新設していない（§21「戦闘ロジックの全面リファクタ
# リング指示ではない」を踏まえたスコープ判断）。

## Phase 3.5 UI統一§18/§19: 「名前／標準ProgressBar／HP文字／標準
## ProgressBar／SP文字」という開発UI的な縦積みを、小型RPGステータス領域
## （顔アイコン枠＋名前を横に並べた見出し行、その下にHP/SPを数値付きの
## 細いバーとして重ねて表示）へ再構成する。既存の名前付きLabel/ProgressBar
## （PartyRow_%d/PartyRowName_%d/PartyRowHP_%d/PartyRowHPBar_%d/
## PartyRowSP_%d/PartyRowSPBar_%d）はv0.1〜Phase 3.5 Step 3以前からの複数の
## 既存テストがこの正確な名前・.textの内容に依存しているため無改修のまま
## 維持する——変わるのは木構造上の親子関係と見た目（StyleBox/配置）のみ。
## on_click: Callable — 引数(unit_id:int)を受け取り、味方詳細ウィンドウを
## 開く（各Viewが自分のopen_ally_detail()等を.bind()して渡す）。
static func build_party_card(unit: RBMUnit, on_click: Callable) -> Control:
	var card := PanelContainer.new()
	card.name = "PartyRow_%d" % unit.id
	card.set_meta("character_id", unit.character_id)
	card.custom_minimum_size = Vector2(168, 0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# バグ修正: 共有Panel StyleBoxの既定16px余白（詳細ウィンドウ等の大きな
	# パネル向け）をそのまま継承すると、パーティ人数分だけ縦に嵩んで戦闘
	# 画面下部を圧迫する（§33）。コンパクトなステータス領域向けの軽量な
	# 余白へ差し替える——形（角丸・枠線色）自体は共有Panelと同じまま。
	card.add_theme_stylebox_override("panel", _compact_panel_box())
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on_click.call(unit.id)
	)
	if unit.is_downed():
		card.modulate = Color(1.0, 1.0, 1.0, 0.55)

	var body := VBoxContainer.new()
	body.name = "PartyRowBody_%d" % unit.id
	card.add_child(body)

	var header := HBoxContainer.new()
	header.name = "PartyRowHeader_%d" % unit.id
	body.add_child(header)

	# §18: 「将来の顔アイコン領域」——正式ドット絵が無い間は暗い額縁のみ。
	header.add_child(build_portrait(unit.character_id, 32.0, "PartyRowPortrait_%d" % unit.id))

	var name_label := Label.new()
	name_label.name = "PartyRowName_%d" % unit.id
	name_label.text = party_card_name(unit.character_id, unit.display_name, unit.is_downed())
	name_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(name_label)

	var hp_row := HBoxContainer.new()
	body.add_child(hp_row)
	var hp_label := Label.new()
	hp_label.name = "PartyRowHP_%d" % unit.id
	hp_label.text = "HP %d / %d" % [unit.hp, unit.max_hp]
	hp_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	hp_row.add_child(hp_label)

	var hp_bar := ProgressBar.new()
	hp_bar.name = "PartyRowHPBar_%d" % unit.id
	hp_bar.theme_type_variation = RBMUiTheme.VARIATION_HP_BAR
	hp_bar.custom_minimum_size = Vector2(0, 10)
	hp_bar.max_value = maxf(1.0, float(unit.max_hp))
	hp_bar.value = float(unit.hp)
	hp_bar.show_percentage = false
	body.add_child(hp_bar)

	if unit.has_sp_resource():
		var sp_row := HBoxContainer.new()
		body.add_child(sp_row)
		var sp_label := Label.new()
		sp_label.name = "PartyRowSP_%d" % unit.id
		sp_label.text = "SP %d / %d" % [unit.sp, unit.max_sp]
		sp_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
		sp_row.add_child(sp_label)

		var sp_bar := ProgressBar.new()
		sp_bar.name = "PartyRowSPBar_%d" % unit.id
		sp_bar.theme_type_variation = RBMUiTheme.VARIATION_SP_BAR
		sp_bar.custom_minimum_size = Vector2(0, 10)
		sp_bar.max_value = maxf(1.0, float(unit.max_sp))
		sp_bar.value = float(unit.sp)
		sp_bar.show_percentage = false
		body.add_child(sp_bar)
	else:
		# §19の既存契約（"SP -"というテキストを持つPartyRowSP_%dラベルが
		# 常に存在する）を維持する——SP資源を持たないユニットでもバーを
		## 持たないだけでラベル自体は変わらず表示する。
		var sp_label := Label.new()
		sp_label.name = "PartyRowSP_%d" % unit.id
		sp_label.text = "SP -"
		sp_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
		body.add_child(sp_label)

	return card

## 味方のカードの名前（短い名前＋戦闘不能）。作る時（上）と値だけの更新（RBMBattlePresenter.apply_status_snapshot）で同じ物を使う。
static func party_card_name(character_id: String, display_name: String, downed: bool) -> String:
	return "%s%s" % [RBMPartyRosterKit.card_name(character_id, display_name), TranslationServer.translate("（戦闘不能）") if downed else ""]

## パーティカード・戦場のプレースホルダー枠等、コンパクトな要素向けの軽量
## Panel StyleBox——形（角丸・枠線色）は共有Panelと同じまま、余白だけ
## 詳細ウィンドウ向けの16pxから6pxへ縮める。
static func _compact_panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = RBMUiTheme.COLOR_PANEL
	box.set_corner_radius_all(RBMUiTheme.CORNER_RADIUS)
	box.set_content_margin_all(6.0)
	box.border_width_left = RBMUiTheme.BORDER_WIDTH
	box.border_width_right = RBMUiTheme.BORDER_WIDTH
	box.border_width_top = RBMUiTheme.BORDER_WIDTH
	box.border_width_bottom = RBMUiTheme.BORDER_WIDTH
	box.border_color = RBMUiTheme.COLOR_PANEL_BORDER
	box.shadow_size = 0
	box.anti_aliasing = false
	return box

## 味方のカード（rows の中）を今の戦闘に合わせる。同じ戦闘・同じ顔ぶれのカードが既にあれば、作り直さずに値（名前・
## HP・SP・戦闘不能の薄さ）だけを更新する（apply_status_snapshot と同じ内容。作り直した時と同じ表示になる）。
## 戦闘テンポの改善（2026-10-16）: 行動の演出が終わって操作が戻る瞬間に、カード4枚の作り直し（顔の切り出し・配置・
## 全画面の色の付け替え）で画面が約50ms止まっていたため。新しい戦闘・顔ぶれが変わった時だけ作り直す。
static func sync_party_cards(rows: Control, battle: RBMBattle, on_click: Callable) -> void:
	if party_cards_match(rows, battle):
		RBMBattlePresenter.apply_status_snapshot(rows, battle.presentation_state())
		return
	clear_children_safely(rows)
	for unit in battle.party:
		rows.add_child(build_party_card(unit, on_click))
	rows.set_meta("party_cards_battle", battle.get_instance_id())

## rows のカードが、この戦闘の味方（順番・ID・キャラクター）と同じか。
static func party_cards_match(rows: Control, battle: RBMBattle) -> bool:
	if int(rows.get_meta("party_cards_battle", 0)) != battle.get_instance_id():
		return false
	var cards := rows.get_children()
	if cards.size() != battle.party.size():
		return false
	for i in cards.size():
		var unit: RBMUnit = battle.party[i]
		if str(cards[i].name) != "PartyRow_%d" % unit.id or str(cards[i].get_meta("character_id", "")) != unit.character_id:
			return false
	return true

## 顔の切り出し位置（絵の使われている範囲から求める）。絵ごとに1回だけ求めて使い回す（毎回 GPU から読み出さない）。
static var _portrait_regions: Dictionary = {}

## §16/§17/§18: 戦場・カード双方で使う、将来Sprite/Textureへ差し替え可能な
## プレースホルダー枠。現在は正式アートが存在しないため、Panelの暗い額縁
## （既存の共有Panel StyleBox、新しい配色は増やさない）だけで表現する——
## AI画像は生成しない。中身を持たない空の額縁のまま、将来ここへ
## TextureRectを追加するだけで差し替えられる構造にしてある。
static func build_portrait(asset_id: String, portrait_size: float, node_name: String) -> Control:
	var portrait := TextureRect.new()
	portrait.name = node_name
	portrait.custom_minimum_size = Vector2(portrait_size, portrait_size)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texture := RBMVisualAssets.texture(asset_id)
	if texture != null:
		var key := texture.resource_path if not texture.resource_path.is_empty() else str(texture.get_instance_id())
		if not _portrait_regions.has(key):
			var image := texture.get_image()
			# get_image() can return null for a texture whose import settings make it
			# non-CPU-readable (e.g. VRAM compression) -- fall back to the uncropped
			# texture rather than crashing on a null Image.
			if image == null:
				_portrait_regions[key] = Rect2()
			else:
				var used := image.get_used_rect()
				var side := mini(used.size.x, int(used.size.y * 0.50))
				_portrait_regions[key] = Rect2(used.position.x + (used.size.x - side) * 0.5, used.position.y, side, side)
		var region: Rect2 = _portrait_regions[key]
		if not region.has_area():
			portrait.texture = texture
			return portrait
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = region
		portrait.texture = atlas
	return portrait

## 顔の写真（行動順など）。ボスは RBMVisualAssets.FACE_REGIONS の顔の範囲を切り出し、決めていない絵（味方など）は
## build_portrait() と同じ切り出しにする。
static func build_face_portrait(asset_id: String, portrait_size: float, node_name: String) -> Control:
	var texture := RBMVisualAssets.texture(asset_id)
	var region := RBMVisualAssets.face_region(asset_id, texture.get_size()) if texture != null else Rect2()
	if not region.has_area():
		return build_portrait(asset_id, portrait_size, node_name)
	var portrait := TextureRect.new()
	portrait.name = node_name
	portrait.custom_minimum_size = Vector2(portrait_size, portrait_size)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	portrait.texture = atlas
	return portrait

static func build_portrait_placeholder(size: float, node_name: String, asset_id: String = "") -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = node_name
	frame.custom_minimum_size = Vector2(size, size)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not asset_id.is_empty():
		var sprite := TextureRect.new()
		sprite.texture = RBMVisualAssets.texture(asset_id)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(sprite)
	return frame

# =============================================================================
# 戦場内のキャラクター配置 (§15/§16/§17)
# =============================================================================

## §15/§16: 戦場内へBOSSを上部中央・味方をその下へ横並びで配置する
## （HP/ATK/SPD等はここへ一切常設しない——それらは既存のbuild_party_card
## 側の担当のまま）。boss_labelは呼び出し元が既に構築・クリックハンドラを
## 配線済みのLabel（既存の"BossLabel"、name/クリック契約は無改修）を
## そのままこの新しい階層へ受け取って配置するだけ——ここで新規に作らない。
## 戻り値のstage["ally_row"]へrefresh_battlefield_ally_row()を毎refresh()
## 呼び出す。
static func build_battlefield_stage(parent: Control, boss_label: Label) -> Dictionary:
	var stage := VBoxContainer.new()
	stage.name = "BattlefieldStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 0)
	parent.add_child(stage)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(boss_label)
	var visual_stage := RBMBattleStage.new()
	visual_stage.name = "BattleVisualStage"
	visual_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(visual_stage)
	# Stable compatibility handle used by the three battle views.
	var ally_row := HBoxContainer.new()
	ally_row.name = "BattlefieldAllyRow"
	ally_row.visible = false
	ally_row.set_meta("visual_stage", visual_stage)
	stage.add_child(ally_row)
	return {"stage": stage, "ally_row": ally_row, "visual_stage": visual_stage}

## §16: 戦場内の味方1体分——アイコン枠＋名前のみ（HP/SP等は表示しない、
## build_party_card側の下部ステータス領域が既にその役割を持つ）。クリックで
## 味方詳細を開く（build_party_cardと同じon_click契約）。
static func build_battlefield_ally_presence(unit: RBMUnit, on_click: Callable) -> Control:
	var column := VBoxContainer.new()
	column.name = "BattlefieldAlly_%d" % unit.id
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_STOP
	column.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on_click.call(unit.id)
	)
	if unit.is_downed():
		column.modulate = Color(1.0, 1.0, 1.0, 0.4)

	var portrait_wrap := CenterContainer.new()
	column.add_child(portrait_wrap)
	portrait_wrap.add_child(build_portrait_placeholder(56.0, "BattlefieldAllyPortrait_%d" % unit.id))

	var name_label := Label.new()
	name_label.name = "BattlefieldAllyName_%d" % unit.id
	name_label.text = TranslationServer.translate(unit.display_name)
	name_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	return column

## build_battlefield_stage()が返したally_rowを、毎refresh()の呼び出しで
## 現在のbattle.partyへ合わせて作り直す（人数はCreatorの選択次第で変わる
## ため、build_party_cardと同じ理由でrefreshのたび作り直す設計）。
static func refresh_battlefield_ally_row(ally_row: Control, battle: RBMBattle, on_click: Callable) -> void:
	var visual_stage: Node = ally_row.get_meta("visual_stage", null) as Node
	if is_instance_valid(visual_stage):
		visual_stage.set_state(battle.presentation_state())
		return
	clear_children_safely(ally_row)
	for unit in battle.party:
		ally_row.add_child(build_battlefield_ally_presence(unit, on_click))

## §7/§8: 行動順パネルの外枠だけを1回生成する。中身はrefresh_turn_order_panel()
## が毎refresh()呼び出しで作り直す。
static func build_turn_order_panel() -> VBoxContainer:
	var panel := VBoxContainer.new()
	panel.name = "TurnOrderPanel"
	panel.custom_minimum_size = Vector2(120, 0)
	var title := Label.new()
	title.name = "TurnOrderTitleLabel"
	title.text = TranslationServer.translate("行動順")
	title.theme_type_variation = RBMUiTheme.VARIATION_SECTION_LABEL
	panel.add_child(title)
	# 2026-12-14 ユーザーが採用した 05 の B: 上の中央に横に並べる（前は縦の並び）
	var list := HBoxContainer.new()
	list.name = "TurnOrderList"
	panel.add_child(list)
	return panel

## §7/§20: 「単純な固定SPD一覧ではなく、現在の戦闘状態に対応した実際の
## 行動順」——turn_order_entries()（既に行動した/現在入力待ち/これから行動
## する、をbattle.round_cursor()から正しく判定済み）をそのまま描画するだけ。
## Phase 3.5 UI統一§20: 「ただの白文字一覧」から、行ごとに細い枠を持つ
## コンパクトなRPGターン順表示へ再構成——将来「▶ [顔アイコン]」へ移行できる
## よう、各行はPanelContainer（将来アイコンを追加する余地）＋▶インジケータ
## ＋名前の横並びにする。現在行動中の行だけ、既存の共有Panel StyleBoxとは
## 別の、ごく細い銅アクセント枠を追加する（巨大な発光は使わない、§20明示
## 禁止）。既に行動済み/戦闘不能のユニットは引き続きmodulateで減光する——
## 「○○の番です」のような別テキストは一切出力しない（§8、無改修）。
static func refresh_turn_order_panel(panel: Control, battle: RBMBattle) -> void:
	var list: Control = panel.get_node("TurnOrderList")
	var entries := turn_order_entries(battle)
	# 同じ人が同じ順番で並ぶ時は行を作り直さず、状態（今の番・行動済み・戦闘不能）で変わる所だけを入れ直す（見た目は
	# 作り直した時と同じ）。文字の部品を作り直すと日本語の文字の組み立てが1行あたり約1.5ms走り、行動の演出が終わって
	# 操作が戻るコマが重かった（行動順の作り直しだけで約13ms。2026-12-02）。
	# 並びが変わった時（味方の覚醒で速さが変わった次のラウンド）も、同じ人の行を並べ替えて使う。
	var kept_rows := _matching_turn_order_rows(list, entries)
	if not kept_rows.is_empty():
		for i in range(entries.size()):
			var kept: Control = kept_rows[i]
			if kept.get_index() != i:
				list.move_child(kept, i)
			_update_turn_order_row(kept, entries[i])
			if panel.has_meta("row_decorator"):
				(panel.get_meta("row_decorator") as Callable).call(kept, entries[i])
		return
	clear_children_safely(list)
	for entry in entries:
		var is_current: bool = entry["status"] == TURN_ORDER_STATUS_CURRENT

		var row := PanelContainer.new()
		row.name = "TurnOrderRow_%s" % str(entry["display_name"])
		# バグ修正（実装後の実GPUスクリーンショットで発見）: 共有Panel
		# StyleBoxの既定content_margin（PANEL_CONTENT_MARGIN=16px、詳細
		# ウィンドウ等の大きなパネル向け）を全行が継承すると、3行だけでも
		# 縦に大きく積み上がり、戦闘画面下部のコマンド行が画面外へ押し出
		# されて切れる（§33で明示禁止）。全行（現在行動中かどうかに関わらず）
		# へ明示的に軽量なStyleBoxを適用し、共有Panelの重い余白を継承しない
		# ようにする。
		row.add_theme_stylebox_override("panel", _turn_order_current_box() if is_current else _turn_order_row_box())

		var content := HBoxContainer.new()
		row.add_child(content)

		var indicator := Label.new()
		indicator.text = "▶" if is_current else "　"
		indicator.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
		content.add_child(indicator)

		var name_text: String = entry["display_name"]
		if entry["is_downed"]:
			name_text = TranslationServer.translate("%s（戦闘不能）") % name_text
		var name_label := Label.new()
		name_label.text = name_text
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.tooltip_text = name_text
		name_label.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
		content.add_child(name_label)

		if entry["status"] == TURN_ORDER_STATUS_ACTED or entry["is_downed"]:
			row.modulate = Color(1.0, 1.0, 1.0, 0.5)
		row.set_meta("turn_order_entry", entry)
		list.add_child(row)
		# 戦闘画面の見た目（顔の写真・色）を付ける所（rbm_fullscreen_battle_ui.gd が入れる）。行の中身の文字と ▶ は変えない。
		if panel.has_meta("row_decorator"):
			(panel.get_meta("row_decorator") as Callable).call(row, entry)

## 今ある行を、entries の順に並べた配列（どの人の行も1つずつあり、行の作り（▶ と名前の文字）も今の形の時）。
## 人数が違う・知らない人がいる時は空（作り直す）。
static func _matching_turn_order_rows(list: Control, entries: Array[Dictionary]) -> Array[Control]:
	var rows: Array[Control] = []
	if list.get_child_count() != entries.size():
		return rows
	var free_rows: Array[Control] = []
	for child in list.get_children():
		var row := child as Control
		if row == null or row.is_queued_for_deletion() or not row.has_meta("turn_order_entry") or row.get_child_count() == 0:
			return rows
		var content := row.get_child(0)
		if content.get_child_count() < 2 or not content.get_child(0) is Label or not content.get_child(content.get_child_count() - 1) is Label:
			return rows
		free_rows.append(row)
	for entry in entries:
		var found: Control = null
		for row in free_rows:
			var old: Dictionary = row.get_meta("turn_order_entry")
			if old.get("display_name") == entry.get("display_name") and old.get("is_boss") == entry.get("is_boss") and old.get("character_id") == entry.get("character_id"):
				found = row
				break
		if found == null:
			rows.clear()
			return rows
		free_rows.erase(found)
		rows.append(found)
	return rows

## 作り直さない行へ、状態で変わる所（行の枠・▶・名前（戦闘不能）・薄さ・行の情報）を、上の作る所と同じ値で入れ直す。
## 文字は変わった時だけ入れる（同じ文字を入れ直しても組み立て直しになるため）。
static func _update_turn_order_row(row: Control, entry: Dictionary) -> void:
	var is_current: bool = entry["status"] == TURN_ORDER_STATUS_CURRENT
	row.add_theme_stylebox_override("panel", _turn_order_current_box() if is_current else _turn_order_row_box())
	var content := row.get_child(0)
	var indicator := content.get_child(0) as Label
	var indicator_text := "▶" if is_current else "　"
	if indicator.text != indicator_text:
		indicator.text = indicator_text
	var name_text: String = entry["display_name"]
	if entry["is_downed"]:
		name_text = TranslationServer.translate("%s（戦闘不能）") % name_text
	var name_label := content.get_child(content.get_child_count() - 1) as Label
	if name_label.text != name_text:
		name_label.text = name_text
		name_label.tooltip_text = name_text
	var dimmed: bool = entry["status"] == TURN_ORDER_STATUS_ACTED or entry["is_downed"]
	row.modulate = Color(1.0, 1.0, 1.0, 0.5) if dimmed else Color(1.0, 1.0, 1.0, 1.0)
	row.set_meta("turn_order_entry", entry)

## §20: 現在行動中の行だけに使う、ごく細い銅アクセント枠——共有Panel
## StyleBoxを複製し、塗り色を透明にして枠線色だけアクセントへ差し替える
## （「巨大な発光は禁止」を踏まえ、光彩・グラデーションは一切使わない）。
static func _turn_order_current_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(RBMUiTheme.COLOR_ACCENT, 0.12)
	box.set_corner_radius_all(RBMUiTheme.CORNER_RADIUS)
	box.set_content_margin_all(4.0)
	box.border_width_left = RBMUiTheme.BORDER_WIDTH
	box.border_width_right = RBMUiTheme.BORDER_WIDTH
	box.border_width_top = RBMUiTheme.BORDER_WIDTH
	box.border_width_bottom = RBMUiTheme.BORDER_WIDTH
	box.border_color = RBMUiTheme.COLOR_ACCENT
	box.shadow_size = 0
	box.anti_aliasing = false
	return box

## 通常（現在行動中でない）行の軽量StyleBox——現在行動中の行と全く同じ
## content_margin(4px)を使い、塗り/枠だけ透明にする（形は完全に統一、
## §10「全く別デザインにはしない」の精神をここでも踏襲）。
static func _turn_order_row_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.set_corner_radius_all(RBMUiTheme.CORNER_RADIUS)
	box.set_content_margin_all(4.0)
	box.border_width_left = RBMUiTheme.BORDER_WIDTH
	box.border_width_right = RBMUiTheme.BORDER_WIDTH
	box.border_width_top = RBMUiTheme.BORDER_WIDTH
	box.border_width_bottom = RBMUiTheme.BORDER_WIDTH
	box.border_color = Color(0, 0, 0, 0)
	box.shadow_size = 0
	box.anti_aliasing = false
	return box

## Fixed four skills share the full right column with turn order.
## Keep the helper name for callers, but no scroll viewport clips the fourth skill.
static func wrap_skill_list_scroll(command_area: Control, skill_list_panel: Control) -> void:
	command_area.add_child(skill_list_panel)
	skill_list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func build_battle_message(parent: Control) -> Label:
	var panel := PanelContainer.new()
	panel.name = "LatestInfoPanel"
	panel.custom_minimum_size.y = 112
	panel.add_theme_stylebox_override("panel", _turn_order_row_box())
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.name = "LatestInfoScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var label := Label.new()
	label.name = "LogLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 戦場の床の上に直接乗る文字なので、縁取りを付けて明るい床でも読めるようにする（UI_UX §2。QA-07）
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	scroll.add_child(label)
	return label

## Bound the log body, leaving its close header permanently outside scrolling.
static func fit_log_window(window: Dictionary, scroll: ScrollContainer) -> void:
	var panel: Control = window["panel"]
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 140
	panel.offset_right = -140
	panel.offset_top = 70
	panel.offset_bottom = -70
	(window["close_button"] as Button).text = TranslationServer.translate("閉じる ×")
	(window["close_button"] as Button).custom_minimum_size = Vector2(112, 44)
	(window["content"] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 窓の中で選べる物は「閉じる」だけなので、キーはこのボタンに届く（2027-01-02。前はマウスのホイールでしか読み返せなかった）
	(window["close_button"] as Button).gui_input.connect(_scroll_log_by_key.bind(window["close_button"], scroll))

## 戦闘ログを、矢印の上下（ホイール1目盛り分）・PageUp／PageDown（1枚分。続きが分かるように少し重ねる）・Home／End で動かす。
static func _scroll_log_by_key(event: InputEvent, close_button: Button, scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var to := bar.value
	if event.is_action_pressed("ui_up", true):
		to -= bar.page / 8.0
	elif event.is_action_pressed("ui_down", true):
		to += bar.page / 8.0
	elif event.is_action_pressed("ui_page_up", true):
		to -= bar.page * 0.9
	elif event.is_action_pressed("ui_page_down", true):
		to += bar.page * 0.9
	elif event.is_action_pressed("ui_home"):
		to = bar.min_value
	elif event.is_action_pressed("ui_end"):
		to = bar.max_value
	else:
		return
	bar.value = to
	close_button.accept_event()

## §4/§5/§6: 詳細ウィンドウ（味方/ボス共通の枠組み）を1つ生成する。
## overlay: 全画面を覆う半透明の背景（mouse_filter=STOP、背後の通常攻撃/
## スキル/防御/対象選択等の戦闘操作を一切通さない——戦闘そのものを停止する
## 新しいゲーム仕様は追加せず、UI入力層だけで誤操作を防ぐという§6の要求を
## そのまま満たす）。パネル自身もmouse_filter=STOPのため、パネル内クリックは
## そこで吸収されoverlay自身のgui_inputへは伝播しない——結果、パネル外
## クリックの時だけoverlayのgui_inputが発火し自動的に閉じる（§6「パネル外
## クリック→閉じる」）。「×」ボタンでも同様に閉じる（§6）。
## 戻り値: {overlay, panel, title_label, close_button, content}
static func build_detail_overlay(parent: Control, window_name: String) -> Dictionary:
	var overlay := Control.new()
	overlay.name = "%sOverlay" % window_name
	overlay.z_index = 100
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	parent.add_child(overlay)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.0, 0.0, 0.0, 0.5)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.name = "%sPanel" % window_name
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.set_anchors_preset(Control.PRESET_CENTER)
	# §33/§26バグ修正: Control.grow_horizontal/verticalの既定値は
	# GROW_DIRECTION_END——PRESET_CENTERはanchorを画面中央(0.5,0.5)へ
	# 置くだけで、既定のGROWのままだと中身の実サイズ分だけ右下方向へだけ
	# 伸びてしまい、パネルの左上角が画面中央に来る（＝右下寄りに見える）
	# 結果になっていた（headlessプローブで実測: position(640,360)、真の
	# 中央配置ではなかった）。BOTHへ明示することで、中身のサイズに関わらず
	# 画面中央を軸に対称に広がる——味方/ボス詳細・戦闘ログ、3画面全てが
	# この1関数を共有するため、ここ1箇所の修正で全て直る。
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(360, 0)
	overlay.add_child(panel)

	var body := VBoxContainer.new()
	body.name = "%sBody" % window_name
	panel.add_child(body)

	var header := HBoxContainer.new()
	header.name = "%sHeader" % window_name
	# 長い名前が「×」のボタンの枠にくっつかないように（2026-12-26）
	header.add_theme_constant_override("separation", 14)
	body.add_child(header)
	var title_label := Label.new()
	title_label.name = "%sTitleLabel" % window_name
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.theme_type_variation = RBMUiTheme.VARIATION_SECTION_LABEL
	header.add_child(title_label)
	var close_button := Button.new()
	close_button.name = "%sCloseButton" % window_name
	close_button.text = "×"
	close_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	close_button.pressed.connect(func(): overlay.visible = false)
	header.add_child(close_button)

	var content := VBoxContainer.new()
	content.name = "%sContent" % window_name
	body.add_child(content)

	overlay.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			overlay.visible = false
	)
	# 開いている間は、後ろのボタンをキーボードで押せない（2027-01-02。詳細やログを開いたままスペースキーを押すと、
	# 後ろで攻撃やメニューが動いていた）。閉じたら、前に選んでいたボタンへ戻る。
	RBMDesktop.guard_focus(overlay, parent)

	return {"overlay": overlay, "panel": panel, "title_label": title_label, "close_button": close_button, "content": content}

## §4: 味方詳細ウィンドウの中身を、既存のcontent(VBoxContainer、
## build_detail_overlay()が返したもの)へ作り直す。
static func refresh_ally_detail_content(content: Control, unit: RBMUnit, battle: RBMBattle) -> void:
	clear_children_safely(content)
	_add_detail_line(content, TranslationServer.translate("HP　%d / %d") % [unit.hp, unit.max_hp])
	if unit.has_sp_resource():
		_add_detail_line(content, TranslationServer.translate("SP　%d / %d") % [unit.sp, unit.max_sp])
	_add_detail_line(content, TranslationServer.translate("ATK　%d") % unit.atk)
	_add_detail_line(content, TranslationServer.translate("SPD　%d") % unit.spd)
	var states := unit_state_lines(unit, battle)
	_add_state_section_header(content, not states.is_empty())
	if states.is_empty():
		_add_detail_line(content, TranslationServer.translate("現在の状態：なし"))
	else:
		for line in states:
			_add_detail_line(content, line)

## §5: ボス詳細ウィンドウの中身。visibility(Dictionary、キーは
## RBMCreatorDraft.challenge_info_visibilityと同じ"hp"/"atk"/"spd"/
## "weak_attributes"/"resist_attributes"/"boss_skills")に応じて非公開項目を
## 「？？？」で伏せる——CHALLENGE以外（TEST/Clear Check）は常に全項目trueの
## Dictionaryを渡すことで、作者確認用途の「常に実値」という既存仕様を保つ
## （RBMCreatorDraft.challenge_info_visibilityの既定値と同じ全trueを、
## 呼び出し側のデフォルト引数として明示する）。
const ALL_VISIBLE := {
	"hp": true, "atk": true, "spd": true,
	"weak_attributes": true, "resist_attributes": true, "boss_skills": true,
}

static func refresh_boss_detail_content(content: Control, battle: RBMBattle, visibility: Dictionary = ALL_VISIBLE) -> void:
	clear_children_safely(content)
	var boss := battle.boss
	_add_detail_line(content, TranslationServer.translate("HP　%s") % (("%d / %d" % [boss.hp, boss.max_hp]) if bool(visibility.get("hp", true)) else TranslationServer.translate("？？？")))
	_add_detail_line(content, TranslationServer.translate("ATK　%s") % (str(boss.atk) if bool(visibility.get("atk", true)) else TranslationServer.translate("？？？")))
	_add_detail_line(content, TranslationServer.translate("SPD　%s") % (str(boss.spd) if bool(visibility.get("spd", true)) else TranslationServer.translate("？？？")))
	_add_detail_line(content, TranslationServer.translate("弱点　%s") % (_attribute_list_text(boss.weak_attributes) if bool(visibility.get("weak_attributes", true)) else TranslationServer.translate("？？？")))
	_add_detail_line(content, TranslationServer.translate("耐性　%s") % (_attribute_list_text(boss.resist_attributes) if bool(visibility.get("resist_attributes", true)) else TranslationServer.translate("？？？")))
	var states := boss_state_lines(battle)
	_add_state_section_header(content, not states.is_empty())
	if states.is_empty():
		_add_detail_line(content, TranslationServer.translate("現在の状態：なし"))
	else:
		for line in states:
			_add_detail_line(content, line)

## Phase 3.5 UI統一§26: ASCII罫線「──」による自作の区切りではなく、実際の
## HSeparator Node（RBMUiThemeで統一済みの細い枠線色）＋見出しLabelで区切る
## ——「装飾過多は禁止」を踏まえ、罫線1本＋文字のみに留める。
## 状態が無い時は、下の行「現在の状態：なし」と同じ言葉が2つ並ぶので、罫線だけにする（2026-12-26）。
static func _add_state_section_header(content: Control, with_title: bool) -> void:
	var separator := HSeparator.new()
	content.add_child(separator)
	if not with_title:
		return
	var state_title := Label.new()
	state_title.text = TranslationServer.translate("現在の状態")
	state_title.theme_type_variation = RBMUiTheme.VARIATION_SMALL_LABEL
	content.add_child(state_title)

static func _attribute_list_text(attributes: Array) -> String:
	if attributes.is_empty():
		return TranslationServer.translate("なし")
	var names: Array[String] = []
	for attribute in attributes:
		names.append(TranslationServer.translate(str(ATTRIBUTE_DISPLAY_NAMES.get(RBMConstants.attribute_name(attribute), "？"))))
	return TranslationServer.translate("、").join(names)

static func _add_detail_line(content: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	content.add_child(label)
