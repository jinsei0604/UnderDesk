class_name RBMCreatorStep7Summary
extends Control

## Creator UI改修（STEP4統合+最終確認再設計、2026-09-05）§18〜§27: 新STEP5
## 「最終確認」——STEP1〜4共通フレーム（左STEPナビ＋右BOSS PROFILE）を使わない
## 明示的な例外。全画面専用レイアウトで4セクションのみを持つ:
## ①「作成内容」（STEP1〜4それぞれ名前＋[編集]のみ、要約情報は一切表示
## しない——STEP1〜4自身と右BOSS PROFILEパネルが既にその役割を担うため）
## ②「挑戦設定」（作者メッセージ＋情報公開設定、既存のまま）
## ③「動作確認」（任意のTEST BATTLE）
## ④「CLEAR CHECK」（未達成/達成済みの状態表示＋専用の開始ボタン、保存/
## 公開のボタン列とは独立したセクション）。
## 下部バーは「← 戻る」（左）／「保存」「オンライン公開」（右）のみ——RBMCreatorMain
## の共有_nav_row（戻る/最終確認へ戻る/次へ）はこのSTEPでは非表示にする
## （RBMCreatorMain._refresh()参照）ため、戻るはこの画面自身が持つ。
##
## §23で明示的に削除したもの: 作成モード（SIMPLE/HARDCORE）切替UI、
## 攻略パーティへの予想ダメージUI——いずれも「この画面から削除する」だけの
## 指示であり、機能自体をゲームから削除するかどうかは決定していない
## （切替ロジック自体はRBMCreatorDraft.set_creator_mode()等に無改修のまま
## 残置、予想ダメージもRBMCreatorDraft.party_damage_preview()等に無改修の
## まま残置——このファイルからの呼び出しを削除しただけ）。
##
## §24〜§27（公開機能、ユーザー確定仕様）: 保存は常に無条件で可能。
##
## 公開UI整理（ユーザー指示、2026-09-10）: ローカル公開（旧「公開」/
## 「公開を取り下げる」ボタン、RBMCreatorMain.press_publish()/
## press_unpublish()）はユーザー向けUIから廃止した——このSTEPからはもう
## 呼ばれない。ただし関数自体・draft.publish()/unpublish()/is_published()・
## ローカルCHALLENGE一覧側の可視化条件は一切削除・変更していない（既存の
## ローカル保存機能そのものは残す、という指示どおり）。UIには単一の
## オンライン公開ボタンだけが残り、未公開なら「オンライン公開」、
## オンライン公開中なら「公開を取り下げる」に表示・処理を切り替える
## （_refresh_publish_online_button()参照）。

const TIMING_LABELS := RBMCreatorStep4Actions.TIMING_LABELS
const TYPE_LABELS := RBMActionEditorForm.TYPE_LABELS

## Phase 1 Step 7 §14（公開設定の最終修正で7→6項目へ確定）、実機プレイ改善③
## item1（6→8項目、2026-10-29 に「特殊条件」を外して7項目）: CHALLENGE確認画面での表示/非表示設定ラベル。
## 値は表示用文字列——キー(hp/atk/...)は公開設定の内部フィールド名の
## ため翻訳対象ではない。呼び出し側で.get()の結果へtr()を適用する。
const VISIBILITY_LABELS := {
	"hp": "HP",
	"atk": "ATK",
	"spd": "SPD",
	"weak_attributes": "弱点",
	"resist_attributes": "耐性",
	"boss_skills": "技のくわしい中身",
	"win_condition": "勝利条件",
}

## レイアウト監査（2026-09-11）: この左右マージンはscroll（確認内容）と
## bottom_bar（戻る/保存/公開ボタン列）の両方に等しくかかる（両者とも同じ
## outer VBoxContainerの子）——root_column自身が既に持つ24px分の左右
## マージン（rbm_world_ui.gd creator_layout()参照）に、ここで さらに重ねて
## かかるため、実際の合計左右マージンは24+CONTENT_SIDE_MARGIN_PXになる。
## 元の80.0はbottom_bar側の必要幅を考慮せず「確認内容」の2カラム読みやすさ
## だけを基準に決められていたため、日本語ロケールでオンライン公開ボタン
## だけが2行目へ折り返される原因になっていた。さらにEnglishロケールでは
## 「戦闘背景/Day/Night」「オンライン未公開」相当の文言がいずれも日本語
## より長くなるぶん、日本語だけ収まる程度の縮小では足りない（実測で必要
## 幅が約1193pxに対し、80.0のままだと実効幅1072px、40.0でも1152pxで
## まだ足りなかった）——16.0まで縮小して初めて日本語・英語の両方が1行に
## 収まることを実測・実GPU確認した。「確認内容」2カラム自体は左カラムの
## 固定幅360px＋右カラムの可変幅で構成されており、マージンを詰めても
## 内容が窮屈になったり折り返したりしない（単に外側の余白が減るだけ）。
const CONTENT_SIDE_MARGIN_PX := 16.0

var draft: RBMCreatorDraft
var main: Node

var _content: VBoxContainer
var _test_battle_button: Button
var _clear_check_button: Button
var _clear_check_status_label: Label
var _save_button: Button

## 公開UI整理: 公開系ボタンはこの1つだけ——未公開なら「オンライン公開」、
## オンライン公開中なら「公開を取り下げる」に文言・処理を切り替える。
## Clear Check判定はこのUI自身では持たず、draft.is_clear_check_currently_
## valid()を都度参照する(RBMOnlineBossPayload.build_for_publish()が公開
## 実行時に同じ判定を再度行う——ここは表示専用の重複)。
var _publish_online_button: Button
var _online_status_label: Label
var _online_unavailable_label: Label
var _boss_publisher: RBMBossPublisher

## オンライン公開状態そのもの（真偽値/online_boss_id）はdraft側
## （RBMCreatorDraft.is_online_published()/online_boss_id()、to_saved_dict()/
## restore_from_saved_dict()で保存/復元される）に持たせている——Creatorを
## 閉じて再度開いても「公開を取り下げる」/「オンライン公開」の出し分けが
## 復元される。完全にオンライン管理用メタデータとして扱い、
## battle_content_snapshot()/Clear Check判定には一切含めない
## （rbm_creator_draft.gd参照）。このビュー自身は状態を持たず、
## publish()/unpublish()成功のたびにdraft側を更新→即座に上書き保存する
## だけ（_persist_online_state()参照）。

## サーバー同期（ユーザー確定仕様、2026-09-11）: online_publishedは
## ローカルキャッシュに過ぎず、最終的な正はSupabase側。online_boss_idが
## 存在する保存済みstageをこの画面で初めて表示した時（＝Creatorで保存済み
## stageを開いた時）に一度だけget-boss経由でサーバー側の実際の公開状態を
## 確認し、キャッシュ/UIを同期する（_sync_online_state_from_server()参照）。
## 確認できなかった場合（通信失敗等）はローカル値を一切書き換えない——
## trueのままfalseにも、falseのままtrueにも絶対にしない。
var _online_state_synced := false
## サーバーへの確認の番号。確認している間に公開・取り下げをした、または別のボスを開いた時は番号が進み、古い返事を捨てる。
var _online_sync_generation := 0

var _author_notes_edit: TextEdit
var _author_notes_count_label: Label
var _visibility_checkboxes: Dictionary = {}  # key(String) -> CheckBox

func setup(p_draft: RBMCreatorDraft, p_main: Node) -> void:
	draft = p_draft
	main = p_main
	_build_ui()

## RBMCreatorMain._build_ui()はSTEP1〜5すべてのビューへ即座にsetup()を呼ぶ
## が、refresh()自身は「現在表示中のSTEPのビュー」にしか呼ばれない
## （current_step初期値1のため、最終確認画面へ一度も遷移していない起動
## 直後はこのビューのrefresh()がまだ一度も呼ばれていない状態がありうる、
## test_rbm_clear_check.gd:test_step7_has_test_battle_and_clear_check_buttons
## 参照）。TestBattleButton/ClearCheckButton/ClearCheckStatusLabelは
## setup()直後から実在している必要があるため、_content配下の他セクション
## （refresh()のたび作り直す）とは別に、この3つだけをここで一度だけ生成し
## 永続させる——refresh()側は_move_into()で該当セクションへ配置し直す
## だけで、ノード自体の生成・シグナル接続はやり直さない。
func _build_persistent_controls() -> void:
	_test_battle_button = Button.new()
	_test_battle_button.name = "TestBattleButton"
	_test_battle_button.text = tr("テストバトル")
	_test_battle_button.icon = RBMDesktop.icon_texture("play", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(_test_battle_button)
	_test_battle_button.custom_minimum_size = Vector2(0, 44)
	RBMDesktop.style_button(_test_battle_button, "sub")
	_test_battle_button.set_meta("desktop_styles", true)
	_test_battle_button.pressed.connect(func(): main.press_test_battle())

	_clear_check_status_label = Label.new()
	_clear_check_status_label.name = "ClearCheckStatusLabel"
	_clear_check_status_label.set_meta("desktop_styles", true)

	_clear_check_button = Button.new()
	_clear_check_button.name = "ClearCheckButton"
	_clear_check_button.text = tr("クリアチェックを始める")
	_clear_check_button.custom_minimum_size = Vector2(0, 44)
	RBMDesktop.style_button(_clear_check_button, "main")
	_clear_check_button.set_meta("desktop_styles", true)
	_clear_check_button.pressed.connect(func(): main.press_clear_check())

	## setup()直後、まだ一度もrefresh()が呼ばれていない間もfind_child()経由で
	## 発見できるよう、いったんこのControl自身へ直接の子として加えておく
	## （まだどのセクションにも属していない一時的な置き場所）——最初の
	## refresh()が_move_into()で本来の「動作確認」/「CLEAR CHECK」セクション
	## へ確実に移す。
	add_child(_test_battle_button)
	add_child(_clear_check_status_label)
	add_child(_clear_check_button)

## queue_free()予定の旧セクションから、まだ生きている永続コントロールだけを
## 救出して新しいセクションへ移す——remove_child()直後のqueue_free()と
## 同じ既存規約（名前衝突防止）に加え、reparent()自身は「現在の親から
## 出す→新しい親へ入れる」を1回で行うため、旧親が既にツリーから
## remove_child()済みの状態（次のqueue_free()待ち）でも安全に機能する。
func _move_into(control: Control, new_parent: Control) -> void:
	if control.get_parent() != null:
		control.reparent(new_parent)
	else:
		new_parent.add_child(control)

## 2026-12-21（パソコンとカセットの世界、試作の 16）: 真ん中に「作った内容」（外見・能力・行動・仲間 と「直す」）と
## 「ためす」（テストバトル・クリアチェック）、右に青い見出しの「せつめいしょ」（作者メッセージ・公開する情報・保存する・
## オンラインに公開する）。下の段は 戻る（左）／ホームへ戻る・クリエイター一覧へ（右）。左のカセットと札は出したまま。
const COLUMN_GAP := 16.0
const SUMMARY_COLOR := Color("79569a")

var _middle: VBoxContainer
var _made_paper: VBoxContainer
var _try_paper: VBoxContainer
var _manual_column: VBoxContainer
var _publish_hint_label: Label
var _home_button: Button
## 「作者クリア」のはんこの跡（クリアチェックが済んでいる間、せつめいしょの余白に出す。押す動きは RBMClearStampFx）
var _clear_stamp: TextureRect

func _build_ui() -> void:
	var columns := HBoxContainer.new()
	columns.name = "SummaryOuter"
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.offset_right = -6
	columns.offset_bottom = -76
	columns.add_theme_constant_override("separation", int(COLUMN_GAP))
	add_child(columns)

	_middle = VBoxContainer.new()
	_middle.name = "SummaryMiddle"
	_middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_middle.size_flags_stretch_ratio = 1.0
	_middle.add_theme_constant_override("separation", 16)
	columns.add_child(_middle)
	_made_paper = _paper_column(_middle, "CreationContentPaper", tr("作った内容"), SUMMARY_COLOR, false)
	_try_paper = _paper_column(_middle, "TryPaper", tr("ためす"), SUMMARY_COLOR, true)
	_content = _made_paper  # 既存の呼び出し（_content の子を作り直す）と同じ扱い

	var manual := PanelContainer.new()
	manual.name = "ManualPaper"
	manual.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual.size_flags_stretch_ratio = 1.02
	manual.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	manual.set_meta("desktop_styles", true)
	columns.add_child(manual)
	var manual_outer := VBoxContainer.new()
	manual_outer.add_theme_constant_override("separation", 0)
	manual.add_child(manual_outer)
	var band := PanelContainer.new()
	band.name = "ManualBand"
	var band_box := StyleBoxFlat.new()
	band_box.bg_color = Color("3b7ba6")
	band_box.border_color = Color("5d9cc6")
	band_box.border_width_top = 2
	band_box.content_margin_left = 20
	band_box.content_margin_right = 16
	band_box.content_margin_top = 4
	band_box.content_margin_bottom = 4
	band.add_theme_stylebox_override("panel", band_box)
	band.set_meta("desktop_styles", true)
	manual_outer.add_child(band)
	var band_row := HBoxContainer.new()
	band_row.add_theme_constant_override("separation", 24)
	band.add_child(band_row)
	var band_title := Label.new()
	band_title.text = tr("せつめいしょ")
	RBMDesktop.style_label(band_title, Color.WHITE, true)
	band_title.set_meta("desktop_styles", true)
	band_row.add_child(band_title)
	var band_sub := Label.new()
	band_sub.text = tr("挑戦する人が読みます")
	band_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band_sub.clip_text = true
	band_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	RBMDesktop.style_label(band_sub, Color("e8f2fa"), false, true)
	band_sub.set_meta("desktop_styles", true)
	band_row.add_child(band_sub)
	var manual_margin := MarginContainer.new()
	manual_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		manual_margin.add_theme_constant_override("margin_" + side, 16)
	manual_margin.add_theme_constant_override("margin_top", 8)
	manual_margin.add_theme_constant_override("margin_bottom", 10)
	manual_outer.add_child(manual_margin)
	_manual_column = VBoxContainer.new()
	_manual_column.name = "ChallengeSettingsSection"
	_manual_column.add_theme_constant_override("separation", 6)
	manual_margin.add_child(_manual_column)
	_build_manual_fixed_parts()

	# 下の段（画面の左端から。左のカセットの列の下まで伸ばす）
	var bottom_bar := HBoxContainer.new()
	bottom_bar.name = "SummaryBottomBar"
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.offset_left = -(RBMCreatorUiKit.BossProfilePanel.WIDTH_PX + 32.0)
	bottom_bar.offset_right = -6
	bottom_bar.offset_top = -64
	bottom_bar.offset_bottom = -8
	bottom_bar.add_theme_constant_override("separation", 16)
	add_child(bottom_bar)

	var back_button := Button.new()
	back_button.name = "BackButton"
	back_button.text = tr("戻る")
	back_button.icon = RBMDesktop.icon_texture("L", RBMDesktop.INK)
	RBMDesktop.icon_beside_text(back_button)
	back_button.custom_minimum_size = Vector2(148, 48)
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	RBMDesktop.style_button(back_button, "sub")
	back_button.set_meta("desktop_styles", true)
	back_button.pressed.connect(func(): main.press_back())
	bottom_bar.add_child(back_button)
	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_bar.add_child(bottom_spacer)
	_home_button = Button.new()
	_home_button.name = "BackToHomeButton"
	_home_button.text = tr("ホームへ戻る")
	_home_button.custom_minimum_size = Vector2(224, 48)
	_home_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	RBMDesktop.style_button(_home_button, "sub")
	_home_button.set_meta("desktop_styles", true)
	_home_button.pressed.connect(func(): main.press_exit_to_home())
	bottom_bar.add_child(_home_button)
	var back_to_list_button := Button.new()
	back_to_list_button.name = "BackToCreatorListButton"
	back_to_list_button.text = tr("クリエイター一覧へ")
	back_to_list_button.custom_minimum_size = Vector2(296, 48)
	back_to_list_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_to_list_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	RBMDesktop.style_button(back_to_list_button, "sub")
	back_to_list_button.set_meta("desktop_styles", true)
	back_to_list_button.pressed.connect(func(): main.press_exit_creator())
	bottom_bar.add_child(back_to_list_button)

	_build_persistent_controls()

## 紙の欄（左に色の短い帯・太字の見出し）。返り値は中身を入れる縦の箱。
func _paper_column(parent: Control, node_name: String, title: String, bar: Color, expand: bool) -> VBoxContainer:
	var paper := PanelContainer.new()
	paper.name = node_name
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_BEGIN
	paper.add_theme_stylebox_override("panel", RBMDesktop.paper_box(0.0))
	paper.set_meta("desktop_styles", true)
	parent.add_child(paper)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	paper.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)
	RBMCreatorStep1Basic.paper_heading(column, title, "", bar)
	var body := VBoxContainer.new()
	body.name = node_name + "Body"
	body.add_theme_constant_override("separation", 4)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 8)
	column.add_child(pad)
	pad.add_child(body)
	return body

## GUT専用: 実Steam/実Supabaseへ触れないfakeへ差し替える。
func set_boss_publisher_for_testing(publisher: RBMBossPublisher) -> void:
	_boss_publisher = publisher

## 別のボスの編集を始める時（RBMCreatorMain.start_new()・start_loaded()）: 前のボスの公開の状態の文と、返事を待っている確認を捨てる。
## この画面は1つを使い回すので、残すと次のボスに前のボスの「オンライン公開中」が出て、サーバーへの確認も最初の1体しか行われない。
func begin_session() -> void:
	_online_sync_generation += 1
	_online_state_synced = false
	_online_status_label.text = ""

func _ensure_boss_publisher() -> void:
	if _boss_publisher == null:
		_boss_publisher = RBMBossPublisher.new()
		add_child(_boss_publisher)

## ボタン1つで未公開/公開済みの両方を扱う——現在の状態(draft.is_online_
## published())を見て実際の処理を振り分けるだけの薄いディスパッチャ。
func _on_publish_online_button_pressed() -> void:
	if draft.is_online_published():
		_on_unpublish_online_pressed()
	else:
		_on_publish_online_pressed()

func _on_publish_online_pressed() -> void:
	await publish_online(main, _save_button)

## オンラインに公開する（最終確認の「オンラインに公開する」と、保存した後の画面の同じボタン）。
## fx_host の上に公開の演出（RBMPublishTransferFx、2026-12-21 ユーザー承認の 17c）を重ね、送っている間に公開する。
## 公開の処理・保存・文言は今までどおり。演出は結果を表示するだけ（終わるのを待ってから返す）。
## focus_after: 公開できた後にキーの操作を渡す部品（押したボタンは「公開を取り下げる」などに変わるので、そこには戻さない）。
func publish_online(fx_host: Node, focus_after: Control = null) -> bool:
	_ensure_boss_publisher()
	if _boss_publisher.current_state() == RBMBossPublisher.PublishState.REQUESTING_TICKET or \
			_boss_publisher.current_state() == RBMBossPublisher.PublishState.UPLOADING:
		return false
	_online_sync_generation += 1  # 開いた時の確認の返事が後から届いても、この公開の結果を書き換えない
	_online_status_label.text = tr("公開中...")
	var fx: RBMPublishTransferFx = null
	if fx_host != null and fx_host.is_inside_tree():
		fx = RBMPublishTransferFx.new()
		fx_host.add_child(fx)
		fx.start(RBMVisualAssets.boss_asset(draft.appearance_id), draft.boss_name,
			"HARDCORE" if draft.creator_mode == RBMCreatorDraft.CREATOR_MODE_ADVANCED else "SIMPLE")
	var ok: bool = await _boss_publisher.publish(draft, draft.online_boss_id())
	var message := ""
	if ok:
		draft.set_online_boss_id(_boss_publisher.last_boss_id())
		draft.set_online_published(true)
		_persist_online_state()
		_online_status_label.text = tr("オンライン公開に成功しました。")
	else:
		message = _online_publish_failure_message(_boss_publisher.last_error_kind(), _boss_publisher.last_error_message())
		_online_status_label.text = message
	_refresh_publish_online_button()
	if is_instance_valid(fx):
		fx.finish(ok, RBMPublicBossId.from_boss_id(draft.online_boss_id()) if ok else "", message)
		# 失敗の時は窓が理由と「閉じる」を出して待つ（ここでは待たない）
		if ok:
			fx.return_focus = focus_after
			await fx.finished
	return ok

## ソフト取り下げ——RBMBossApiAdapter.unpublish()（DB上のデータは削除せず
## is_published=falseへ戻す既存のサーバ側実装）へ接続する。boss_idは
## 直前に成功したpublish()から得たものをそのまま使う——再度publish()を
## 呼べば同じboss_idを渡すため、サーバ側は既存レコードを復活させる形に
## なる（新規重複投稿にはならない）。
func _on_unpublish_online_pressed() -> void:
	_ensure_boss_publisher()
	if _boss_publisher.current_state() == RBMBossPublisher.PublishState.REQUESTING_TICKET or \
			_boss_publisher.current_state() == RBMBossPublisher.PublishState.UPLOADING:
		return
	_online_sync_generation += 1
	_online_status_label.text = tr("取り下げ中...")
	var ok: bool = await _boss_publisher.unpublish(draft.online_boss_id())
	if ok:
		# online_boss_idはそのまま保持する（ユーザー確定仕様）——falseに
		# するのは公開状態だけ、同じidで再度publish()できるようにする。
		draft.set_online_published(false)
		_persist_online_state()
		_online_status_label.text = tr("オンライン公開を取り下げました。")
	else:
		_online_status_label.text = _online_publish_failure_message(_boss_publisher.last_error_kind(), _boss_publisher.last_error_message())
	_refresh_publish_online_button()

## publish()/unpublish()成功直後、online_boss_id/online_publishedを即座に
## ディスクへ書き残す——ローカル公開のpress_publish()と同じ「未保存のまま
## でも実効を持つ操作は自動的に保存する」既存方針を踏襲する（保存自体は
## 通常のRBMLocalStageRepository.overwrite()/save_new()、save形式・
## Clear Check・battle_hashには一切触れない、著作フィールドの1つが増えた
## だけ）。
func _persist_online_state() -> void:
	if main.current_stage_id.is_empty():
		main.press_save_as_new()
	else:
		main.press_overwrite_save()

## サーバー同期（ユーザー確定仕様、2026-09-11）: RBMBossPublisher.
## check_online_published()（get-boss、Steamチケット不要）でサーバー側の
## 実際の公開状態を確認し、ローカルキャッシュ(draft.is_online_published())
## と食い違っていれば更新して保存する。確認できなかった場合
## ("unknown" — 通信失敗/タイムアウト/5xx/その他の4xx等）はローカル値・
## online_boss_idとも一切書き換えず、確認できなかった旨だけ表示する
## （「非公開と確認できた」と「サーバーへ接続できなかった」を混同しない、
## 最重要のユーザー確定仕様）。
func _sync_online_state_from_server() -> void:
	_ensure_boss_publisher()
	_online_sync_generation += 1
	var generation := _online_sync_generation
	_online_status_label.text = tr("オンライン状態を確認中...")
	var result := await _boss_publisher.check_online_published(draft.online_boss_id())
	if generation != _online_sync_generation:
		return
	match str(result.get("state", "unknown")):
		"published":
			if not draft.is_online_published():
				draft.set_online_published(true)
				_persist_online_state()
			_online_status_label.text = tr("オンライン公開中")
		"not_published":
			if draft.is_online_published():
				draft.set_online_published(false)
				_persist_online_state()
			_online_status_label.text = tr("オンライン未公開")
		_:
			_online_status_label.text = tr("オンライン状態を確認できません")
	_refresh_publish_online_button()

## ボタンの文言/disabled、利用不可メッセージの表示切替をまとめる。
## Steam利用不可時はクリックして失敗させるのではなくdisabledにする
## （ユーザー指示）。公開済み状態からの取り下げは、内容編集でClear Check
## が無効化されていても押せるようにする（取り下げ自体をブロックしない）。
func _refresh_publish_online_button() -> void:
	_ensure_boss_publisher()
	var steam_ok := _boss_publisher.is_steam_available()
	_online_unavailable_label.visible = not steam_ok
	if draft.is_online_published():
		_publish_online_button.text = tr("公開を取り下げる")
		_publish_online_button.disabled = not steam_ok
	else:
		_publish_online_button.text = tr("オンラインに公開する")
		_publish_online_button.disabled = not steam_ok or not draft.is_clear_check_currently_valid()
	_publish_online_button.icon = RBMDesktop.icon_texture("lock", RBMDesktop.INK) if _publish_online_button.disabled else null
	RBMDesktop.icon_beside_text(_publish_online_button)
	if _publish_hint_label != null:
		_publish_hint_label.visible = steam_ok and not draft.is_online_published() and not draft.is_clear_check_currently_valid()
		_online_status_label.visible = steam_ok and not _publish_hint_label.visible

## §4C-7: 公開中/公開成功/認証失敗/通信失敗/validation失敗/Steam利用不可/
## 正式Steam認証未設定を、ユーザーへ分かる形で表示する。大規模なUI再設計
## はしない——既存の1行ラベルへ短い日本語文を出すだけ。
func _online_publish_failure_message(error_kind: String, detail: String) -> String:
	match error_kind:
		"clear_check_not_valid":
			return tr("クリアチェックを再確認してください。")
		"steam_unavailable":
			return tr("Steamが利用できません。Steamを起動してログインしてください。")
		"steam_not_logged_on":
			return tr("Steamにログインしていません。")
		"steam_ticket_request_failed", "steam_ticket_failed":
			return tr("Steam認証チケットの取得に失敗しました。")
		"not_configured":
			return tr("オンライン公開はまだ準備中です（正式Steam認証の設定待ち）。")
		"forbidden":
			return tr("この投稿を更新する権限がありません。")
		# 体験版（2026-11-22: サーバーが断った理由も出す。それまでは「送信内容に問題がありました」になっていた）
		"demo_publish_limit":
			return tr("体験版で公開できるボスは%d体までです。公開中のボスを非公開にすると入れ替えられます。") % RBMEdition.DEMO_MAX_ONLINE_PUBLISHED
		"demo_not_allowed":
			return tr("このボスは体験版では公開できません。製品版で公開できます。")
		# 不適切なボス対策（2026-12-07）: サーバーの禁止語・管理者が止めたボスとアカウント
		"inappropriate_text":
			if detail.is_empty():
				return tr("公開できない言葉が含まれています。名前やメッセージを直してください。")
			return tr("公開できない言葉（「%s」）が含まれています。名前やメッセージを直してください。") % detail
		"boss_blocked":
			return tr("このボスは管理者によって公開が止められています。")
		"owner_blocked":
			return tr("このアカウントは管理者によって公開が止められています。")
		"not_found":
			return tr("投稿先が見つかりませんでした。")
		"network_error", "http_5xx":
			return tr("通信に失敗しました。しばらくしてからもう一度お試しください。")
		"http_4xx", "invalid_payload", "payload_too_large":
			return tr("送信内容に問題がありました。")
		_:
			return tr("オンライン公開に失敗しました（%s）。") % (error_kind if detail.is_empty() else detail)

# ---------------------------------------------------------------------------
# 「作成内容」— §20/§21: STEP1〜4それぞれ、名前＋[編集]のみ。
# ---------------------------------------------------------------------------

func _build_creation_content_section() -> void:
	var section := VBoxContainer.new()
	section.name = "CreationContentSection"
	section.add_theme_constant_override("separation", 4)
	_content.add_child(section)
	var names: Array = main.step_names() if is_instance_valid(main) and main.has_method("step_names") else RBMCreatorMain.STEP_NAMES
	for i in range(names.size() - 1):
		var row := PanelContainer.new()
		row.name = "CreationStepRow_%d" % (i + 1)
		var row_box := StyleBoxFlat.new()
		row_box.bg_color = Color("ede3cc") if i % 2 == 0 else Color(0, 0, 0, 0)
		row_box.content_margin_left = 8
		row_box.content_margin_right = 4
		row_box.content_margin_top = 2
		row_box.content_margin_bottom = 2
		row.add_theme_stylebox_override("panel", row_box)
		row.set_meta("desktop_styles", true)
		section.add_child(row)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)  # 「99ターン生き残る」が全部入る幅（160px）を中身に残す
		row.add_child(line)
		var tick := TextureRect.new()
		tick.texture = RBMDesktop.icon_texture("ok", RBMDesktop.GREEN)
		tick.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		tick.set_meta("desktop_styles", true)
		line.add_child(tick)
		var name_label := Label.new()
		name_label.name = "CreationStepNameLabel_%d" % (i + 1)
		name_label.text = _made_row_title(str(names[i]))
		RBMDesktop.style_label(name_label, RBMDesktop.INK, true)
		name_label.set_meta("desktop_styles", true)
		line.add_child(name_label)
		var value := Label.new()
		value.name = "CreationStepValueLabel_%d" % (i + 1)
		value.text = _made_row_value(str(names[i]))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.clip_text = true
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		RBMDesktop.style_label(value, RBMDesktop.GRAY, false, true)
		value.set_meta("desktop_styles", true)
		if i == 0:
			value.resized.connect(_fit_name_and_look.bind(value))
		line.add_child(value)
		var edit_button := Button.new()
		edit_button.name = "EditStepButton_%d" % (i + 1)
		edit_button.text = tr("直す")
		edit_button.custom_minimum_size = Vector2(64, 32)
		RBMDesktop.style_button(edit_button, "sub", RBMDesktop.SIZE_SMALL, 8.0)  # 試作の 16: 小さな字の「直す」
		edit_button.set_meta("desktop_styles", true)
		edit_button.pressed.connect(func(): main.edit_step(i + 1))
		line.add_child(edit_button)

## 「作った内容」の行の見出し（STEP の名前を短く。試作の 16）。
func _made_row_title(step_name: String) -> String:
	match step_name:
		"外見と基本情報":
			return tr("外見", "box_back")  # 英語は短い方（Boss）。20文字の名前まで横に入るように
		"攻略パーティ":
			return tr("仲間")
		"勝利条件":
			return tr("勝利条件", "box_back")  # 英語は短い方（Win Rule）。「Survive 99 turns」が横に入るように
	return tr(step_name)

## 「名前（外見）」が入らない時は、名前だけにする（2026-12-26。英語でほとんどのボスが「Nameless (Po…」のように切れていた）。
## 外見は左のカセットの絵でわかる。
func _fit_name_and_look(value: Label) -> void:
	var full := _made_row_value("外見と基本情報")
	var width := value.get_theme_font("font").get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, value.get_theme_font_size("font_size")).x
	value.text = full if width <= value.size.x else _boss_name_text()

func _boss_name_text() -> String:
	return draft.boss_name if not draft.boss_name.is_empty() else RBMCreatorDraft.default_name()

## 「作った内容」の行の中身（名前と外見・HP と ATK・行動の数・勝利条件・仲間の人数）。
func _made_row_value(step_name: String) -> String:
	match step_name:
		"外見と基本情報":
			var boss_name := _boss_name_text()
			var look := RBMCreatorAppearanceCatalog.display_name(draft.appearance_id)
			return tr("%s（%s）") % [boss_name, look] if look != "" else boss_name
		"能力":
			return "HP%d ATK%d" % [draft.hp, draft.atk]
		"行動":
			return RBMCreatorUiKit.BossProfilePanel.actions_text(draft)
		"勝利条件":
			return RBMCreatorUiKit.BossProfilePanel.victory_text(draft)
		"攻略パーティ":
			return tr("%d人") % draft.party_character_ids.size()
	return ""

# ---------------------------------------------------------------------------
# 「動作確認」— §19: 任意のTEST BATTLE。
# ---------------------------------------------------------------------------

func _build_test_battle_section() -> void:
	for child in _try_paper.get_children():
		if child != _test_battle_button and child != _clear_check_button and child != _clear_check_status_label:
			_try_paper.remove_child(child)
			child.queue_free()
	var section := VBoxContainer.new()
	section.name = "TestBattleSection"
	section.add_theme_constant_override("separation", 4)
	_try_paper.add_child(section)
	_move_into(_test_battle_button, section)
	var note := Label.new()
	note.text = tr("何度でも試せます。記録は残りません。")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(note, RBMDesktop.GRAY, false, true)
	note.set_meta("desktop_styles", true)
	section.add_child(note)
	var rule := ColorRect.new()
	rule.color = RBMDesktop.PAPER_LINE
	rule.custom_minimum_size = Vector2(0, 2)
	rule.set_meta("desktop_styles", true)
	_try_paper.add_child(rule)

# ---------------------------------------------------------------------------
# 「クリアチェック」: 状態（まだです／できました）と開始のボタン。
# ---------------------------------------------------------------------------

func _build_clear_check_section() -> void:
	var section := VBoxContainer.new()
	section.name = "ClearCheckSection"
	section.add_theme_constant_override("separation", 4)
	_try_paper.add_child(section)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	section.add_child(head)
	var done := draft.is_clear_check_currently_valid()
	var lock := TextureRect.new()
	lock.texture = RBMDesktop.icon_texture("ok" if done else "lock", RBMDesktop.GREEN if done else RBMDesktop.RED)
	lock.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	lock.set_meta("desktop_styles", true)
	head.add_child(lock)
	var title := Label.new()
	title.text = tr("クリアチェック")
	RBMDesktop.style_label(title, RBMDesktop.INK, true)
	title.set_meta("desktop_styles", true)
	head.add_child(title)
	_clear_check_status_label.text = tr("できました") if done else tr("まだです")
	RBMDesktop.style_label(_clear_check_status_label, RBMDesktop.GREEN if done else RBMDesktop.RED, false)
	_move_into(_clear_check_status_label, head)
	_move_into(_clear_check_button, section)
	var note := Label.new()
	note.text = tr("作者が勝つと、オンラインに公開できます")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(note, RBMDesktop.GRAY, false, true)
	note.set_meta("desktop_styles", true)
	section.add_child(note)

func refresh() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()

	_build_creation_content_section()
	_build_test_battle_section()
	_build_clear_check_section()
	_refresh_manual()

	if _online_status_label.text.is_empty():
		_online_status_label.text = tr("オンライン公開中") if draft.is_online_published() else tr("オンライン未公開")
	_refresh_publish_online_button()

	if not _online_state_synced and not draft.online_boss_id().is_empty():
		_online_state_synced = true
		_sync_online_state_from_server()

# ---------------------------------------------------------------------------
# 「挑戦設定」— Phase 1 Step 7 §11〜§20/§39〜§42（既存、無改修のまま
# このSTEPへ引き継ぐ）: CHALLENGE向けの作者メッセージ・情報公開設定。
# ---------------------------------------------------------------------------

## 作者メッセージの1行の高さと、見せる行の数（試作の 16 の行の間 15 ドット）。
const NOTES_LINE_HEIGHT := 30
const NOTES_LINES := 3
## 公開する情報のチェックの行の間（試作の 16: 18 ドットごと）。
const VISIBILITY_ROW_GAP := 12
const HIDDEN_INFO_COLOR := Color("9c907a")

## 「すべて公開」「すべて隠す」の下線（試作の 16）。
func _draw_link_line(link: Button) -> void:
	var tw := RBMDesktop.font_small().get_string_size(link.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x
	link.draw_rect(Rect2(4, roundf(link.size.y / 2.0) + 10, tw, 2), RBMDesktop.BLUE if link.is_hovered() else Color("2f5d8a"))

## せつめいしょ（作者メッセージ・公開する情報・保存・公開）。部品は1回だけ作り、refresh() では中身だけ合わせる。
func _build_manual_fixed_parts() -> void:
	var section := _manual_column
	var notes_head := HBoxContainer.new()
	section.add_child(notes_head)
	var notes_label := Label.new()
	notes_label.text = tr("作者メッセージ")
	notes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RBMDesktop.style_label(notes_label, RBMDesktop.INK, true)
	notes_label.set_meta("desktop_styles", true)
	notes_head.add_child(notes_label)
	_author_notes_count_label = Label.new()
	_author_notes_count_label.name = "AuthorNotesCountLabel"
	_author_notes_count_label.add_theme_font_override("font", RBMDesktop.dot_font())
	_author_notes_count_label.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_author_notes_count_label.add_theme_color_override("font_color", RBMDesktop.GRAY)
	_author_notes_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_author_notes_count_label.set_meta("desktop_styles", true)
	notes_head.add_child(_author_notes_count_label)

	# 白い欄は外の箱が描き、中の入力欄はちょうど3行の高さにする（入力欄に枠を付けると、4行目が半分だけ見え、
	# スクロールバーが枠の外へ重なる）
	var notes_field := PanelContainer.new()
	notes_field.name = "AuthorNotesField"
	notes_field.custom_minimum_size = Vector2(0, 112)
	notes_field.add_theme_stylebox_override("panel", RBMDesktop.inset_box(RBMDesktop.FIELD, 10.0, 8.0))
	notes_field.set_meta("desktop_styles", true)
	notes_field.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_author_notes_edit.grab_focus())
	section.add_child(notes_field)
	_author_notes_edit = TextEdit.new()
	_author_notes_edit.name = "AuthorNotesEdit"
	_author_notes_edit.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_author_notes_edit.add_theme_constant_override("line_spacing", NOTES_LINE_HEIGHT - int(RBMDesktop.font_regular().get_height(RBMDesktop.SIZE)))
	_author_notes_edit.custom_minimum_size = Vector2(0, NOTES_LINE_HEIGHT * NOTES_LINES)
	_author_notes_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_author_notes_edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_author_notes_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_author_notes_edit.add_theme_font_override("font", RBMDesktop.font_regular())
	_author_notes_edit.add_theme_font_size_override("font_size", RBMDesktop.SIZE)
	_author_notes_edit.add_theme_color_override("font_color", RBMDesktop.INK)
	_author_notes_edit.set_meta("desktop_styles", true)
	_author_notes_edit.text_changed.connect(_on_author_notes_text_changed)
	_author_notes_edit.gui_input.connect(_on_author_notes_gui_input)
	notes_field.add_child(_author_notes_edit)

	var notes_gap := Control.new()
	notes_gap.custom_minimum_size = Vector2(0, 8)
	section.add_child(notes_gap)
	var visibility_head := HBoxContainer.new()
	visibility_head.add_theme_constant_override("separation", 12)
	section.add_child(visibility_head)
	var visibility_header := Label.new()
	visibility_header.text = tr("公開する情報")
	visibility_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	RBMDesktop.style_label(visibility_header, RBMDesktop.INK, true)
	visibility_header.set_meta("desktop_styles", true)
	visibility_head.add_child(visibility_header)
	for pair in [["ShowAllVisibilityButton", tr("すべて公開"), _on_show_all_visibility_pressed], ["HideAllVisibilityButton", tr("すべて隠す"), _on_hide_all_visibility_pressed]]:
		var link := Button.new()
		link.name = str(pair[0])
		link.text = str(pair[1])
		link.flat = true
		link.add_theme_font_override("font", RBMDesktop.font_small())
		link.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var pad := StyleBoxEmpty.new()
			pad.content_margin_left = 4
			pad.content_margin_right = 4
			link.add_theme_stylebox_override(state, pad)
		for key in ["font_color", "font_pressed_color", "font_focus_color"]:
			link.add_theme_color_override(key, Color("2f5d8a"))
		link.add_theme_color_override("font_hover_color", RBMDesktop.BLUE)
		link.add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		link.set_meta("desktop_styles", true)
		link.pressed.connect(pair[2])
		link.draw.connect(_draw_link_line.bind(link))
		visibility_head.add_child(link)
	var grid := GridContainer.new()
	grid.name = "VisibilityGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", VISIBILITY_ROW_GAP)
	var checks := VBoxContainer.new()
	checks.name = "VisibilityChecks"
	checks.add_theme_constant_override("separation", VISIBILITY_ROW_GAP)
	section.add_child(checks)
	checks.add_child(grid)
	_visibility_checkboxes.clear()
	for key in RBMCreatorDraft.CHALLENGE_INFO_VISIBILITY_KEYS:
		var checkbox := CheckBox.new()
		checkbox.name = "VisibilityCheckBox_%s" % key
		# 英語の長い名前（Weak Attributes など）は枠に入らないので、箱の裏と同じ短い言い方にする。長い名前は乗せると出る
		var label := str(VISIBILITY_LABELS.get(key, key))
		checkbox.text = tr(label, "box_back") if key in ["weak_attributes", "resist_attributes", "win_condition"] else tr(label)
		checkbox.tooltip_text = tr(label)
		checkbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		checkbox.clip_text = true
		checkbox.add_theme_font_override("font", RBMDesktop.font_small())
		checkbox.add_theme_font_size_override("font_size", RBMDesktop.SIZE_SMALL)
		if key == "win_condition":  # 中国語は小さい字も12ドットなので、3等分の幅だと最後の字が切れる
			checkbox.custom_minimum_size.x = RBMDesktop.font_small().get_string_size(checkbox.text, HORIZONTAL_ALIGNMENT_LEFT, -1, RBMDesktop.SIZE_SMALL).x + 44.0
		# 隠す情報（チェックなし）の字は薄くする（試作の 16）
		for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			checkbox.add_theme_color_override(color_key, HIDDEN_INFO_COLOR if color_key in ["font_color", "font_focus_color"] else RBMDesktop.INK)
		checkbox.toggled.connect(_on_visibility_toggled.bind(key))
		checkbox.set_meta("desktop_styles", true)
		_visibility_checkboxes[key] = checkbox
	# 並び: HP ATK SPD / 弱点 耐性 勝利条件 / 技のくわしい中身（試作の 16）
	for key in ["hp", "atk", "spd", "weak_attributes", "resist_attributes", "win_condition"]:
		if _visibility_checkboxes.has(key):
			grid.add_child(_visibility_checkboxes[key])
	for key in _visibility_checkboxes:
		if (_visibility_checkboxes[key] as Control).get_parent() == null:
			(_visibility_checkboxes[key] as CheckBox).size_flags_horizontal = Control.SIZE_FILL
			checks.add_child(_visibility_checkboxes[key])

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	section.add_child(spacer)
	_clear_stamp = _build_clear_stamp()
	spacer.add_child(_clear_stamp)
	spacer.item_rect_changed.connect(func(): _place_clear_stamp.call_deferred())
	var rule := ColorRect.new()
	rule.color = RBMDesktop.PAPER_LINE
	rule.custom_minimum_size = Vector2(0, 2)
	rule.set_meta("desktop_styles", true)
	section.add_child(rule)

	_save_button = Button.new()
	_save_button.name = "SaveButton"
	_save_button.text = tr("保存する")
	_save_button.icon = RBMDesktop.icon_texture("save", RBMDesktop.INK, Color("3b7ba6"), Color("fffaf0"))
	RBMDesktop.icon_beside_text(_save_button)
	_save_button.custom_minimum_size = Vector2(0, 44)
	RBMDesktop.style_button(_save_button, "sub")
	_save_button.set_meta("desktop_styles", true)
	_save_button.pressed.connect(func(): main.press_save())
	section.add_child(_save_button)
	_publish_online_button = Button.new()
	_publish_online_button.name = "PublishOnlineButton"
	_publish_online_button.text = tr("オンラインに公開する")
	_publish_online_button.custom_minimum_size = Vector2(0, 44)
	_publish_online_button.theme_type_variation = RBMUiTheme.VARIATION_SECONDARY_BUTTON
	RBMDesktop.style_button(_publish_online_button, "blue")
	_publish_online_button.set_meta("desktop_styles", true)
	_publish_online_button.pressed.connect(_on_publish_online_button_pressed)
	section.add_child(_publish_online_button)
	var notes_row := VBoxContainer.new()
	notes_row.add_theme_constant_override("separation", 0)
	section.add_child(notes_row)
	_publish_hint_label = Label.new()
	_publish_hint_label.name = "PublishHintLabel"
	_publish_hint_label.text = tr("クリアチェックが終わると押せます")
	RBMDesktop.style_label(_publish_hint_label, RBMDesktop.GRAY, false, true)
	_publish_hint_label.set_meta("desktop_styles", true)
	notes_row.add_child(_publish_hint_label)
	_online_status_label = Label.new()
	_online_status_label.name = "OnlinePublishStatusLabel"
	_online_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_online_status_label, RBMDesktop.GRAY, false, true)
	_online_status_label.set_meta("desktop_styles", true)
	notes_row.add_child(_online_status_label)
	_online_unavailable_label = Label.new()
	_online_unavailable_label.name = "OnlineUnavailableLabel"
	_online_unavailable_label.text = tr("オンライン公開は現在利用できません")
	_online_unavailable_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	RBMDesktop.style_label(_online_unavailable_label, RBMDesktop.GRAY, false, true)
	_online_unavailable_label.set_meta("desktop_styles", true)
	notes_row.add_child(_online_unavailable_label)

## はんこの跡（絵は日本語・英語・中国語の3枚）。余白の下の端・右よりに置く。
const CLEAR_STAMP_PATH := "res://assets_bossmaker/ui/desk/stamp_ink_%s.png"
const CLEAR_STAMP_AT := Vector2(0.61, -16.0)  # 真ん中の場所: 横 = 余白の幅に対する割合、縦 = 下の端からのドット
const CLEAR_STAMP_TOP := 12.0  # 余白が狭い時も、上のチェックの字にかからないよう、上の端からこれより上へは行かない（下は保存のボタンの後ろに入る）

func _build_clear_stamp() -> TextureRect:
	var mark := TextureRect.new()
	mark.name = "ClearStampMark"
	mark.texture = load(CLEAR_STAMP_PATH % str({"ja": "ja", "zh": "zh"}.get(TranslationServer.get_locale().left(2), "en")))
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_SCALE
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.set_meta("desktop_styles", true)
	mark.visible = false
	return mark

func _place_clear_stamp() -> void:
	var area := (_clear_stamp.get_parent() as Control).get_global_rect()
	area = Rect2(area.position / RBMDesktop.K, area.size / RBMDesktop.K)
	var dots := _clear_stamp.texture.get_size()
	var at := Vector2(area.size.x * CLEAR_STAMP_AT.x, maxf(area.size.y + CLEAR_STAMP_AT.y, CLEAR_STAMP_TOP))
	# 画面のドットの升目に合わせる（余白の高さは、文の行数で半端になることがある）
	_clear_stamp.position = ((area.position + at - dots / 2.0).round() - area.position) * RBMDesktop.K
	_clear_stamp.size = dots * RBMDesktop.K

## せつめいしょの中身を draft に合わせる（作者メッセージ・文字数・チェック・はんこの跡）。
func _refresh_manual() -> void:
	if _author_notes_edit.text != draft.author_notes:
		_author_notes_edit.text = draft.author_notes
	_update_author_notes_count_label()
	_clear_stamp.visible = draft.is_clear_check_currently_valid()
	_sync_visibility_checkboxes()

## Tab は、メッセージに見えない字（タブ）を入れずに次の部品へ移る（Shift+Tab は前へ）。
func _on_author_notes_gui_input(event: InputEvent) -> void:
	var forward := event.is_action_pressed("ui_focus_next", true, true)
	if not forward and not event.is_action_pressed("ui_focus_prev", true, true):
		return
	_author_notes_edit.accept_event()
	var next := _author_notes_edit.find_next_valid_focus() if forward else _author_notes_edit.find_prev_valid_focus()
	if next != null:
		next.grab_focus()

func _on_author_notes_text_changed() -> void:
	if _author_notes_edit.text.length() > RBMCreatorDraft.MAX_AUTHOR_NOTES_LENGTH:
		_author_notes_edit.text = _author_notes_edit.text.left(RBMCreatorDraft.MAX_AUTHOR_NOTES_LENGTH)
		var last_line := _author_notes_edit.get_line_count() - 1
		_author_notes_edit.set_caret_line(last_line)
		_author_notes_edit.set_caret_column(_author_notes_edit.get_line(last_line).length())
	draft.set_author_notes(_author_notes_edit.text)
	_update_author_notes_count_label()

func _update_author_notes_count_label() -> void:
	_author_notes_count_label.text = "%d/%d" % [draft.author_notes.length(), RBMCreatorDraft.MAX_AUTHOR_NOTES_LENGTH]

func _on_visibility_toggled(pressed: bool, key: String) -> void:
	draft.set_challenge_info_visible(key, pressed)

func _on_show_all_visibility_pressed() -> void:
	draft.set_all_challenge_info_visible(true)
	_sync_visibility_checkboxes()

func _on_hide_all_visibility_pressed() -> void:
	draft.set_all_challenge_info_visible(false)
	_sync_visibility_checkboxes()

func _sync_visibility_checkboxes() -> void:
	for key in _visibility_checkboxes.keys():
		var checkbox: CheckBox = _visibility_checkboxes[key]
		checkbox.button_pressed = draft.is_challenge_info_visible(key)

## 画面の上の「ガイド」で開くページ（RBMDemoGuide の image の名前、2026-12-09）。
func guide_page_id() -> String:
	return "make_step5"

func is_step_valid() -> bool:
	return true

func validation_message() -> String:
	return ""
