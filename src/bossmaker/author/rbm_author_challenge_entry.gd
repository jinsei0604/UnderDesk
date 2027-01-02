class_name RBMAuthorChallengeEntry
extends Control
## HAMALからの挑戦状（2026-12-24 ユーザーの依頼「オフライン機能として、作者が作ったとてつもなく難しいボスに挑戦できる画面」）の進み方。
## ホームの「挑戦状」から開く: 封筒が届いて手紙が開く（RBMLetterOpenFx）→ 選ぶ画面（RBMAuthorChallengeView）→ カセットがテレビに入り、
## 挑戦状が燃えて戦場があらわれる（rbm_author_tv.gd）→ 戦闘（挑戦と同じ RBMChallengeBattleView・同じ終わりの演出）→ 選ぶ画面へ戻る。
## 初めて倒した時は、手紙が燃えて物語の続きがあらわれ（RBMLetterBurnFx）、称号をもらう（RBMTitleAwardFx）。
## 箱の15個を全部倒すと、最後の手紙と特別な称号が届く。
## - ネットは使わない（ボスはゲームの中のファイル、記録は手元のファイル RBMAuthorRecord）。Steam の実績は RBMAuthorAchievements。
## - オンラインの討伐記録・挑戦と勝利の回数には数えない（あちらは、みんなのボスへの挑戦の数なので）。
## - 演出を出さない環境（自動テスト）でも、進み方と結果は同じ。

signal exit_requested
## 裏の箱の鍵を開ける演出が始まった（終わるまで曲を止めておくため。RBMGameRoot）
signal unlocking(started: RBMDeskFx)

const View := preload("res://src/bossmaker/author/rbm_author_challenge_view.gd")
const TvEntry := preload("res://src/bossmaker/visuals/encounter/rbm_tv_entry.gd")
const AuthorTv := preload("res://src/bossmaker/author/fx/rbm_author_tv.gd")
const Escape := preload("res://src/bossmaker/rbm_escape.gd")
## カセットを選んでから、その戦闘の素材を裏で読み始めるまでの秒数（矢印で通り過ぎただけのボスは読まない）
const PREPARE_DELAY := 0.35

## 今のアカウント（RBMGameRoot が渡す。無ければ LOCAL_ACCOUNT）と、Steam にログインしているか
var account_source: Callable
var steam_online: Callable
## 名簿と人数の窓口（RBMSocialClient）を返す関数（RBMGameRoot が渡す。無ければ名簿は「読めませんでした」）
var social_source: Callable
## 称号をつけた後に開くアカウントのページを作る関数（RBMGameRoot が渡す。無ければ、称号だけのページを作る）
var account_page_source: Callable

var _view: RBMAuthorChallengeView
var _battle_view: RBMChallengeBattleView
var _record: RBMAuthorRecord
var _prepare_timer: Timer
var _playing := ""
## 初めて倒して、まだ知らせていない挑戦状
var _won := ""
var _fx: RBMDeskFx
var _page: RBMAccountPage

func _ready() -> void:
	theme = RBMUiTheme.build_theme()
	_view = View.new()
	_view.visible = false
	_view.challenge_requested.connect(_on_challenge_requested)
	_view.title_requested.connect(_on_title_requested)
	_view.close_requested.connect(leave)
	_view.selection_changed.connect(func(_id: String): _prepare_soon())
	_view.unlock_requested.connect(_unlock_box)
	_view.ledger_source = func(ids: Array) -> Dictionary: return _social().letter_board(ids) if _social() != null else {"state": "failed"}
	_view.total_source = func(id: String) -> int: return _social().letter_total(id) if _social() != null else -1
	add_child(_view)
	_prepare_timer = Timer.new()
	_prepare_timer.one_shot = true
	_prepare_timer.wait_time = PREPARE_DELAY
	_prepare_timer.timeout.connect(_prepare_battle)
	add_child(_prepare_timer)

## 名簿の窓口（無ければ null）。
func _social() -> Node:
	return social_source.call() if social_source.is_valid() else null

## 倒した挑戦状をサーバーの名簿へ届け、人数を読む（待たない。つながらない時は、次に開いた時にもう一度）。
func _sync_ledger() -> void:
	var social := _social()
	if social == null:
		return
	if not social.letters_changed.is_connected(_view.refresh_ledger):
		social.letters_changed.connect(_view.refresh_ledger)
	social.sync_letters(record().data["cleared"])

## 今のアカウントの記録（読んである物）。
func record() -> RBMAuthorRecord:
	var account := str(account_source.call()) if account_source.is_valid() else RBMDefeatRecord.LOCAL_ACCOUNT
	if _record == null or _record.account_id != RBMDefeatRecord.sanitize_account(account):
		_record = RBMAuthorRecord.new(account)
	return _record.load_record()

func view() -> RBMAuthorChallengeView:
	return _view

func battle_view() -> RBMChallengeBattleView:
	return _battle_view

## 今動いている演出（無ければ null）と、称号をつけた後に開いているアカウントのページ（無ければ null）。
func fx() -> RBMDeskFx:
	return _fx if is_instance_valid(_fx) and _fx.is_playing() else null

func account_page() -> RBMAccountPage:
	return _page if is_instance_valid(_page) else null

## ホームにいる間に、封筒と手紙の絵を裏で読んでおく（押した時に止まらないように）。
static func warm() -> void:
	RBMLetterOpenFx.warm()

## ホームから開く。shot = 押した時のホームの写し（演出を出さない時は null）。
func enter(shot: RBMScreenShot = null) -> void:
	_won = ""
	_playing = ""
	_sync_achievements()
	_show_view()
	_sync_ledger()
	if shot == null:
		_warm_up()
		_opened()
		return
	var letter := RBMLetterOpenFx.play(self, _view, shot)
	letter.opened.connect(_warm_up)
	_run(letter, func():
		shot.queue_free()
		_opened())

## この後に使う物（戦闘の画面・テレビ・演出の絵とシェーダー）の用意。押した瞬間に重ならないよう、手紙が開いて止まってからする。
func _warm_up() -> void:
	_ensure_battle_view()
	TvEntry.warm(self)
	RBMDeskFx.warm_shaders(self, AuthorTv.shaders() + RBMLetterBurnFx.shaders() + RBMTitleAwardFx.shaders() + [View.BoxUnlock.SHADER])
	RBMTitleAwardFx.warm()
	_warm_unlock()
	_prepare_soon()

func _opened() -> void:
	_view.focus_selected()
	_next_news()

func leave() -> void:
	_prepare_timer.stop()
	if _battle_view != null:
		_battle_view.release_presentations()
	exit_requested.emit()

## 称号をつける（空＝はずす）・称号の言語を選ぶ。
func wear_title(id: String) -> void:
	record().wear_title(id)
	_refresh_view()

func set_title_language(language: String) -> void:
	record().set_title_language(language)
	_refresh_view()

func _refresh_view() -> void:
	var r := record()
	_view.show_state(r.entries(), r.cleared_ids(), r.worn_title(), r.unlock_waiting())

func _show_view() -> void:
	if _battle_view != null:
		_battle_view.visible = false
	_refresh_view()
	_view.visible = true
	_prepare_soon()

## 演出を始め、終わったら then を呼ぶ。
func _run(started: RBMDeskFx, then: Callable) -> void:
	_fx = started
	if started.is_playing():
		started.finished.connect(then, CONNECT_ONE_SHOT)
	else:
		then.call()

## まだ見せていない知らせを1つずつ: 全部倒した時の最後の手紙と特別な称号 → 裏ボス。
## 次の箱（裏）の錠前は、ここでは開けない（その箱のボタンを押した時に _unlock_box）。
func _next_news() -> void:
	var box := record().box_waiting()
	if not box.is_empty():
		_show_last_letter(box)
	else:
		_reveal_secret()

## 前の箱を全部倒した後で、次の箱（裏）のボタンを初めて押した時（1回だけ）: 鍵が来て、錠前が開く（rbm_box_unlock_fx.gd）。その間は曲を流さない。
func _unlock_box(box: String) -> void:
	if fx() != null or not _playing.is_empty() or record().unlock_waiting() != box:
		return
	_record.mark_box_opened(box)
	_refresh_view()
	var started := _view.unlock_box(box)
	if started == null:
		_view.focus_selected()
		return
	_prepare_timer.stop() # 次のボスの素材は、演出が終わってから読む
	unlocking.emit(started)
	_run(started, func():
		_view.focus_selected()
		_prepare_soon())

## 鍵が届いている時だけ、錠前を開ける演出の絵を裏で読んでおく（裏の箱のボタンを押した時に、すぐ始まるように）。
func _warm_unlock() -> void:
	if RBMDeskFx.enabled() and not record().unlock_waiting().is_empty():
		View.BoxUnlock.warm()

## 裏ボスが初めてあらわれる時に、1回だけ（最後の手紙の後。後から裏ボスが入った時は、次に画面を開いた時）。
## 今は、そのカセットを選んで見せるだけ。専用の演出を作ったら、ここから始める。
func _reveal_secret() -> void:
	if not record().secret_waiting():
		return
	_record.mark_secret_seen()
	_view.select(RBMAuthorChallenges.SECRET)
	_view.focus_selected.call_deferred() # 箱の15本は隠れるので、フォーカスもここへ

## Steam の実績と手元の記録をそろえる（Steam にだけある物は記録へ戻し、記録にだけある物は解除する）。
func _sync_achievements() -> void:
	if not steam_online.is_valid():
		return
	var online := bool(steam_online.call())
	var r := record()
	for id in RBMAuthorAchievements.achieved_elsewhere(r.cleared_ids(), online):
		r.restore_cleared(id)
	RBMAuthorAchievements.sync(r.cleared_ids(), online)

# ---------------------------------------------------------------------------
# 戦闘

func _ensure_battle_view() -> void:
	if _battle_view != null:
		return
	_battle_view = RBMChallengeBattleView.new()
	_battle_view.name = "AuthorBattleView"
	_battle_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_battle_view.visible = false
	_battle_view.returned_to_list.connect(_on_battle_left)
	_battle_view.challenge_won.connect(_on_won)
	add_child(_battle_view)
	_battle_view.set_return_text(tr("挑戦状へもどる"))

## 選んでいるボスの戦闘の素材を、押す前に裏で読んでおく（「はこのうら」を開いた時と同じ）。
func _prepare_soon() -> void:
	if _prepare_timer.is_inside_tree():
		_prepare_timer.start()

func _prepare_battle() -> void:
	var draft := RBMAuthorChallenges.draft(_view.selected)
	if draft != null and _battle_view != null and _view.is_visible_in_tree():
		_battle_view.prepare_presentations(draft.to_definition(), draft.appearance_id, draft.battle_background)

func _on_challenge_requested(id: String) -> void:
	var draft := RBMAuthorChallenges.draft(id)
	if draft == null or not _playing.is_empty() or fx() != null:
		return
	var definition := draft.to_definition()
	if not bool(RBMDefinitionLoader.resolve(definition).get("ok", false)):
		return
	_ensure_battle_view()
	_prepare_timer.stop()
	_playing = id
	var info := {"boss_name": draft.boss_name, "author": draft.author_name}
	if _battle_view.presentation_enabled and is_visible_in_tree():
		var cart := _view.cassette()
		AuthorTv.open(self, _start_battle.bind(draft, definition, info), {"boss": cart.boss_id, "name": cart.boss_name, "mode": cart.mode, "node": cart})
	else:
		_start_battle(draft, definition, {})

func _start_battle(draft: RBMCreatorDraft, definition: Dictionary, encounter: Dictionary) -> void:
	record().begin_try(_playing)
	_battle_view.battle_background = draft.battle_background
	_battle_view.result_mode = draft.creator_mode
	_battle_view.result_author = draft.author_name
	if not encounter.is_empty():
		_battle_view.request_encounter(encounter)
	_battle_view.start_battle(definition, draft.challenge_info_visibility, draft.appearance_id)
	_view.visible = false
	_battle_view.visible = true

func _on_won() -> void:
	var turns := _battle_view.session.battle.current_turn if _battle_view.session != null else 0
	if record().mark_cleared(_playing, turns):
		_won = _playing
		_warm_unlock()
	_sync_achievements()
	_sync_ledger()

func _on_battle_left() -> void:
	_playing = ""
	_show_view()
	_view.focus_selected()
	if _won.is_empty():
		_next_news()
		return
	var id := _won
	_won = ""
	if not RBMDeskFx.enabled() or not is_visible_in_tree():
		_view.celebrate(id)
		_give_title(id)
		return
	# 倒す前の手紙を出してから、判子 → 燃える → 続き
	var r := record()
	var before := r.cleared_ids()
	before.erase(id)
	_view.show_state(r.entries(), before, r.worn_title())
	_view.select(id)
	_run(RBMLetterBurnFx.play(self, _view, id, _refresh_view), _give_title.bind(id))

# ---------------------------------------------------------------------------
# 称号をもらう

func _give_title(id: String, dark := false) -> void:
	if not is_visible_in_tree():
		return
	var award := RBMTitleAwardFx.play(self, _view, id, record().title_language(), _make_page, wear_title, dark)
	_run(award, func():
		if award.page != null:
			_page = award.page
			_page.closed.connect(_on_page_closed)
		else:
			_view.focus_selected()
			_next_news())

## 箱の15個を全部倒した時: 最後の手紙が届いて、特別な称号がもらえる。
func _show_last_letter(box: String) -> void:
	_record.mark_box_seen(box)
	if not RBMDeskFx.enabled() or not is_visible_in_tree():
		_give_title(box)
		return
	_run(RBMLetterOpenFx.play_last(self, RBMAuthorChallenges.text(RBMAuthorChallenges.box(box).letter)), _give_title.bind(box, true))

## 「この称号をつける」（手紙のボタン）: 会員証はアカウントのページで見られる。
func _on_title_requested(id: String) -> void:
	wear_title(id)

func _make_page() -> RBMAccountPage:
	if account_page_source.is_valid():
		return account_page_source.call()
	var made := RBMAccountPage.new()
	made.data_source = func() -> Dictionary:
		var r := record()
		return {"title": r.worn_title(), "titles": r.owned_titles(), "title_language": r.title_language()}
	made.title_chosen.connect(wear_title)
	made.title_language_chosen.connect(set_title_language)
	return made

func _on_page_closed() -> void:
	_page.queue_free()
	_page = null
	_show_view()
	_view.focus_selected()
	_next_news()

func _unhandled_input(event: InputEvent) -> void:
	if not _view.visible or not _playing.is_empty() or fx() != null or not Escape.pressed(self, event):
		return
	Escape.consume(self)
	leave()
