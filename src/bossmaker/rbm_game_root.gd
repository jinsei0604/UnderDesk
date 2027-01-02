class_name RBMGameRoot
extends Control

## Makers & Challengersの起動ルート。project.godotから直接起動する。
##
## CREATE/CHALLENGEを選択する共通画面を持ち、既存の確定済みRBMCreatorEntry
## （Step 6）・RBMChallengeEntry（Step 7）を「1つだけ生成して保持し、
## 表示/非表示を切り替える」という、この2クラス自身が既に内部で使っている
## のと同じ設計パターンでそのまま子として保有する——両クラスの内部ロジック
## （STEP1〜7・TEST BATTLE・Clear Check・保存・一覧・検索・確認画面・戦闘・
## REWIND無し・restart・quit）には一切変更を加えていない。
##
## §4/§5: 各Entryへの出入りは、双方に新設した`exit_requested`シグナルと
## `enter_create()`/`enter_challenge()`という薄い公開メソッド経由のみで
## 行う——このルート自身がEntry内部のprivate状態へ直接触れることは無い。

var _title_screen: Control
var _title_background_fallback: ColorRect
var _title_background: TextureRect
var _title_effects: RBMTitleEffects
var _menu_panel: Control
var _create_button: Button
var _challenge_button: Button
var _locale_button: Button
var _quit_button: Button
var _quit_dialog: RBMDesktopDialog
## 2026-12-21 パソコンとカセットの世界（ユーザー決定のホーム案A）: デスクトップの絵・上の帯・おしらせとつづき
var _desktop_home: RBMDesktopHome
var _home_bar: RBMDesktopParts.Bar
var _home_news: RBMHomeNews
var _home_notice: RBMHomeNotice
var _title_boot_launcher: RBMTitleBootLauncher
var _challenge_monitor: RBMHomeMonitorPanel
var _creator_monitor: RBMHomeMonitorPanel
var _challenge_monitor_sfx: RBMHomeMonitorSfx
var _creator_monitor_sfx: RBMHomeMonitorSfx

var creator_entry: RBMCreatorEntry
var challenge_entry: RBMChallengeEntry

## ウィンドウ終了(右上の×/Alt+F4)。SceneTreeの自動終了は止め、Creator編集中で
## 未保存変更がある時だけ、Creator既存の未保存確認を通してから終了する。
## 空でなければget_tree().quit()の代わりに呼ぶ(テストが実際にプロセスを
## 終了させずに「終了へ進んだこと」を検証するためのフック)。
var quit_action: Callable = Callable()
var _quit_started := false

func _ready() -> void:
	get_tree().auto_accept_quit = false
	## Step 8 最終最小修正 §1: このシーンルート自身にはControlの親が存在
	## しないため、サイズはビューポートに対して手動で同期する必要がある
	## （project.godotのwindow/stretch/mode="canvas_items"設定下で、単純に
	## Control.set_anchors_preset(FULL_RECT)を呼ぶだけでは実際のsizeが(0,0)
	## のままになる現象を確認済み）。
	##
	## 前回の実装はTOP_LEFT→FULL_RECT(PRESET_MODE_KEEP_SIZE)というアンカー
	## 切替を毎回行っており、これがCodex指摘どおり2回目以降の呼び出しで
	## サイズが親サイズ分加算される不具合（1280x720のはずが2560x1440へ
	## 倍化）の原因だった——FULL_RECTアンカーを一度でも適用した後にTOP_LEFT
	## へ戻すと、直前の（既にFULL_RECTとして解決済みの）実座標を「そのまま
	## 維持する」形でoffsetが再計算され、次にFULL_RECT(KEEP_SIZE)へ戻す際に
	## その実座標へさらにビューポート分のoffsetが加算されてしまっていた。
	##
	## 修正: アンカーを一切変更せず、常にTOP_LEFT（既定、非stretch、
	## anchor_left==anchor_right==anchor_top==anchor_bottom==0）のまま
	## position/sizeを直接ビューポートへ同期する——アンカー切替という
	## 可変な中間状態が無いため、何度呼んでも同じ入力(get_viewport_rect())
	## に対して同じ出力になる（加算されない）。TOP_LEFTアンカーへ.sizeを
	## 書き込むこと自体はGodotの警告対象外（警告は「非対称なopposite
	## anchors」＝stretch系アンカーのみが対象）。creator_entry/
	## challenge_entry自身は既存どおりFULL_RECTアンカーでこのルートの
	## rectいっぱいに広がる——このルート自身のposition/sizeが正しくなり
	## さえすれば、その先の連鎖（main/各STEPビュー等）は無改修のまま
	## 正しく機能する。
	## ウィンドウが後からリサイズされた場合（window/size/resizable=true）
	## にも追従できるようWindow.size_changedへ1回だけ接続する（多重接続
	## 防止のため_ready()内の一度きりの接続のみ、毎フレーム同期はしない）。
	_sync_size_to_viewport()
	get_tree().root.size_changed.connect(_on_root_window_size_changed)
	# 音量・全画面の設定を先に読む（このあと作る音の部品が設定の SE バスへ向かうように）
	_game_settings = RBMGameSettings.new()
	add_child(_game_settings)
	_build_ui()
	_se_audio = preload("res://src/bossmaker/rbm_audio.gd").for_owner(self)
	_se_audio.bind_ui(self)
	get_tree().node_added.connect(_se_node_added)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	add_child(preload("res://src/bossmaker/rbm_arrow_keys.gd").new())
	_start_logo_intro()

## キーボードで選んだ物が、縦にスクロールする一覧の外なら、見える所まで動かす（マウスで押した時は動かさない。
## 動かすと、押している間に下の物がずれて、押したことにならない）。
func _on_focus_changed(control: Control) -> void:
	if control == null or not control.has_focus(true) or not is_ancestor_of(control):
		return
	var node := control.get_parent()
	while node != null and node != self:
		if node is ScrollContainer:
			(node as ScrollContainer).ensure_control_visible(control)
		node = node.get_parent()

## 何も選んでいない時（選んでいたボタンが画面ごと消えた後など）、Tab・矢印を押したら、見えている最初のボタンから始める
## （そのままだと、マウスで押すまでキーボードでは何も選べない）。
func _unhandled_key_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null or not FOCUS_KEYS.any(func(action: String) -> bool: return event.is_action_pressed(action)):
		return
	var first := find_next_valid_focus()
	if first != null and first != self:
		get_viewport().set_input_as_handled()
		first.grab_focus()

const FOCUS_KEYS := ["ui_focus_next", "ui_focus_prev", "ui_up", "ui_down", "ui_left", "ui_right"]

## 起動時の HAMAL のロゴ（2026-11-30、RBMLogoIntro）。書き出したゲームだけで流す（エディター・テスト・検証の道具では流さない）。
## 流れている間はタイトルの部屋を止めておき、ロゴが終わって黒が溶け始めたら、部屋の動きを最初から始める。
var _logo_intro: RBMLogoIntro

func _start_logo_intro() -> void:
	if not RBMLogoIntro.should_play():
		return
	_title_boot_launcher.process_mode = Node.PROCESS_MODE_DISABLED
	_logo_intro = RBMLogoIntro.new()
	_logo_intro.name = "LogoIntro"
	_logo_intro.finished.connect(_on_logo_intro_finished)
	add_child(_logo_intro)
	if RBMShaderPrep.needed():
		_logo_intro.wait_for(RBMShaderPrep.new())

func _on_logo_intro_finished() -> void:
	if is_instance_valid(_title_boot_launcher):
		_title_boot_launcher.process_mode = Node.PROCESS_MODE_INHERIT

func _exit_tree() -> void:
	# 裏のスレッドで絵を作っている最中に終わらない（ホームに着いてすぐ終了すると、終わり際に落ちていた。2026-12-23）
	preload("res://src/bossmaker/rbm_result_screen_kit.gd").stop_all()
	if is_inside_tree():
		get_tree().auto_accept_quit = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()

## 右上の×/Alt+F4によるウィンドウ終了要求の入口。Creator編集画面が表示中で
## 未保存変更があれば、Creator既存の確認パネルを開いて終了を止める(確認中の
## 連打でも新しいパネルは増えず、終了もすり抜けない)。それ以外(タイトル/
## ホーム/Challenge/Creatorでも未保存変更なし)は確認せずそのまま終了する。
func request_quit() -> void:
	if _quit_started:
		return
	if _is_creator_editing() and creator_entry.main.request_window_close():
		return
	_quit_game()

func _is_creator_editing() -> bool:
	return is_instance_valid(creator_entry) and creator_entry.visible and creator_entry.main != null and creator_entry.main.visible

## 実際の終了。一度始めたら再入しない(確認済みの終了が再び確認を呼ぶ
## ループにならないよう、get_tree().quit()自体は終了要求を再送しない)。
func _quit_game() -> void:
	if _quit_started:
		return
	_quit_started = true
	if quit_action.is_valid():
		quit_action.call()
	else:
		get_tree().quit()

func _on_root_window_size_changed() -> void:
	_sync_size_to_viewport()

func _sync_size_to_viewport() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

## 実機プレイ改善①§12: 主要UIが画面左上へ寄りすぎていた（各画面の内容
## VBoxContainerがbareなControlの子として既定のTOP_LEFTアンカー・自然サイズ
## のまま、offset無しでx=0,y=0に直接置かれていたため）。個々の内容の並び・
## ロジック・値は一切変更せず、各画面の最上位VBoxContainer自身の水平方向
## だけをストレッチアンカー化し左右に同じ余白を持たせる（＝水平方向のみ
## 中央寄せ）＋上端にも小さな余白を追加する——縦方向は既存どおり内容量に
## 応じた自然な高さのまま（STEP3のスキル一覧等、内容が動的に増減する画面を
## 無理に垂直中央寄せすると表示のたびに大きく上下へ跳ねるため、意図的に
## 縦方向は変更しない）。「全部のControlを完全な画面中央一点へ寄せる」の
## ではなく、左右の余白によって視線が中央付近へ来る程度の調整に留める。
const CONTENT_SIDE_MARGIN_PX := 80.0
## 「挑戦する」の後の入り（閉じる層）が出ているかを見る（メニューの BGM を止めるため）
const ScreenClose := preload("res://src/bossmaker/visuals/encounter/rbm_screen_close.gd")

## ホーム画面3モニター背景反映(承認済み独立プレビューの本実装): 採用された
## 完成画像(Makers & Challengers、上中央/左下/右下の3モニター枠を含む
## 1枚絵)。背景画像自体の再加工/再生成/トリミングは禁止されているため、
## ここでは配置のみを行う。旧・完成画像(title_screen_makers_and_challengers.png、
## 挑戦/作成ボタンが画像へ直接焼き込まれた旧デザイン)は完全に置き換えた。
const TITLE_IMAGE_PATH := "res://assets_bossmaker/art/title_screen_home_monitors.png"

## 完成画像自身のピクセル解像度。RBMTitleEffectsが引き続きapply_image_
## fraction_rect()を共有するため保持する(画像サイズ自体は旧背景と同一)。
const TITLE_IMAGE_SIZE := Vector2(1672.0, 941.0)

## 「挑戦」「ボス作成」カードのRect(1280x720基準)。通常表示/ホバー/クリック判定/BOOT演出/拡大遷移の
## 開始位置は全てこの2つのRectだけを共通の基準にする(RBMHomeMonitorPanel参照)。
## 2026-10-28 ユーザー承認: 上の戦闘のループ動画をやめ、絵の入った2枚のカード(RBMHomeCardArt)を画面の中央に置く。
## 2026-12-21: パソコンの世界のホームの「挑戦」「ボス作成」の窓（RBMDesktopHome.CHALLENGE_WINDOW・CREATE_WINDOW の2倍）。
const HOME_MONITOR_CHALLENGE_RECT := Rect2(28.0, 60.0, 544.0, 516.0)
const HOME_MONITOR_CREATE_RECT := Rect2(596.0, 60.0, 544.0, 516.0)
## 床の光の帯（完成画像の下端だけを使う。画像のピクセル座標）。
const HOME_FLOOR_REGION := Rect2(0.0, 835.0, 1672.0, 106.0)

## pixel_rect（TITLE_IMAGE_SIZE基準のピクセル座標）をTITLE_IMAGE_SIZEに対する
## 比率へ変換し、controlのアンカーとして設定する（offsetは全て0——アンカー
## 自体が最終位置を表す）。controlの親（またはその祖先の連鎖）が_title_screen
## と同じFULL_RECT矩形である前提——static化してRBMTitleEffectsからも共有
## する（タイトル画面ループ演出追加、発光点の座標変換に同じロジックが必要
## なため、重複実装せずこちらを再利用する）。
static func apply_image_fraction_rect(control: Control, pixel_rect: Rect2) -> void:
	control.anchor_left = pixel_rect.position.x / TITLE_IMAGE_SIZE.x
	control.anchor_right = (pixel_rect.position.x + pixel_rect.size.x) / TITLE_IMAGE_SIZE.x
	control.anchor_top = pixel_rect.position.y / TITLE_IMAGE_SIZE.y
	control.anchor_bottom = (pixel_rect.position.y + pixel_rect.size.y) / TITLE_IMAGE_SIZE.y
	control.offset_left = 0.0
	control.offset_right = 0.0
	control.offset_top = 0.0
	control.offset_bottom = 0.0

func _build_ui() -> void:
	# §8: このThemeはタイトル画面コンテナ自身にだけ設定する（RBMGameRoot自体
	# には設定しない）——Godotの継承カスケードでCreator/Challengeの各STEP
	# 画面（今回意図的に再デザインしない）へ副作用が及ぶのを避けるための
	# 意図的なスコープ限定（詳細はRBMUiTheme冒頭コメント参照）。
	_title_screen = Control.new()
	_title_screen.name = "TitleScreen"
	_title_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.theme = RBMUiTheme.build_theme()
	add_child(_title_screen)

	# タイトル画面完成アート反映§4/§5: 背景は完成画像そのもの。
	# ①COLOR_BACKGROUNDの単色ベース（常時表示、STRETCH_KEEP_ASPECT_CENTERED
	# が縦横比を保ったまま画像を収めた際にごく僅かに生じ得るレターボックス
	# 隙間の色として使う——画像自体は1672:941≒16:9でproject.godot側の
	# 基準解像度（1280x720、window/stretch/aspect="keep"によりget_viewport_
	# rect()は常にこの16:9比を保つ）とほぼ一致するため、実際の隙間は
	# 1280x720基準でごく僅少）②完成画像本体（STRETCH_KEEP_ASPECT_CENTERED
	# ＝縦横比を保ったまま画面全体へ収める、引き伸ばし・トリミングなし）。
	_title_background_fallback = ColorRect.new()
	_title_background_fallback.name = "TitleBackgroundFallback"
	_title_background_fallback.color = RBMUiTheme.COLOR_BACKGROUND
	_title_background_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_background_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(_title_background_fallback)

	_title_background = TextureRect.new()
	_title_background.name = "TitleBackground"
	_title_background.texture = load(TITLE_IMAGE_PATH)
	_title_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(_title_background)
	# 2026-10-28: 3つのモニターの枠が描かれた完成画像は、カードを中央に置くと空の枠と重なるため表示しない
	# （ノード・テクスチャは既存テスト互換のため残す）。代わりにメニュー画面と同じ地（RBMMenuUi）を敷き、
	# 完成画像の床の光の帯だけを下端に残す（ユーザーの選択）。
	_title_background.visible = false
	var backdrop := RBMMenuUi.add_backdrop(_title_screen, "HomeBackdrop")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var floor_texture := AtlasTexture.new()
	floor_texture.atlas = _title_background.texture
	floor_texture.region = HOME_FLOOR_REGION
	var home_floor := TextureRect.new()
	home_floor.name = "HomeFloor"
	home_floor.texture = floor_texture
	home_floor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_floor.stretch_mode = TextureRect.STRETCH_SCALE
	home_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(home_floor)
	home_floor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	home_floor.offset_top = -HOME_FLOOR_REGION.size.y * 1280.0 / HOME_FLOOR_REGION.size.x
	# 2026-12-21 パソコンの世界: 地はデスクトップ（青緑の模様）。今までの地と床の光は出さない（ノードはテスト互換のため残す）。
	backdrop.visible = false
	home_floor.visible = false
	_title_screen.add_child(RBMDesktopParts.Ground.new())

	# タイトル画面 ループ演出追加 §9: 完成静止画(_title_background)と操作
	# ボタン(ChallengeModeButton/CreateModeButton)の間に挟む、独立した演出
	# レイヤー。ホーム画面3モニター背景反映により、炎/魔力装置/ボスの目の
	# 発光点は旧・完成画像の特定ピクセル位置に実測値で紐付いたものであり、
	# 新背景にはそれらの要素自体が存在しない(位置が無意味になる)ため、
	# ノード自体は既存テスト互換のためそのまま生成しつつ非表示にする——
	# RBMTitleEffects自身のロジック・構造には一切手を加えない。
	_title_effects = RBMTitleEffects.new()
	_title_effects.name = "TitleEffects"
	_title_effects.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_effects.visible = false
	_title_screen.add_child(_title_effects)

	# §3/§6: 既存の"_menu_panel"という名前・左右CONTENT_SIDE_MARGIN_PXの
	# 余白は既存テストが直接参照するため維持する——ただし完成画像がタイトル
	# ロゴ・ボタン絵まで全て担うため、このPanel自身には今回何も追加しない
	# （空のプレースホルダーとして残すだけ、後方互換のためのみ存在）。
	_menu_panel = Control.new()
	_menu_panel.name = "GameRootMenuPanel"
	_menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_panel.offset_left = CONTENT_SIDE_MARGIN_PX
	_menu_panel.offset_right = -CONTENT_SIDE_MARGIN_PX
	_menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_screen.add_child(_menu_panel)

	# 2026-12-21 パソコンの世界のホーム: 窓・おしらせ・つづきの絵（RBMDesktopHome）と上の帯（ソフトの名前・ガイド・時計）。
	_desktop_home = RBMDesktopHome.new()
	_title_screen.add_child(_desktop_home)
	_desktop_home.continue_pressed.connect(_on_home_continue_pressed)
	_home_bar = RBMDesktopParts.Bar.new()
	_home_bar.name = "HomeDesktopBar"
	_home_bar.title = "MAKERS & CHALLENGERS"
	_home_bar.home_style = true  # 試作の hbar
	_title_screen.add_child(_home_bar)
	_home_news = RBMHomeNews.new()
	_home_news.name = "HomeNews"
	add_child(_home_news)
	# おしらせに手紙や知らせが届く所（2026-12-30。通知音と「NEW」・HAMALからの手紙）
	_home_notice = RBMHomeNotice.new()
	_home_notice.home = _desktop_home
	_title_screen.add_child(_home_notice)
	_home_news.news_changed.connect(_home_notice.set_news)
	_home_news.arrived.connect(_home_notice.notify_news)

	# §3: 旧・文字ベースの仮タイトル「RPG BOSS MAKER」は削除——完成画像自身
	# がロゴを含むため二重表示になる。

	# ホーム画面3モニター背景反映: 旧・完成画像に焼き込まれた「挑戦」「作成」
	# ボタン絵は新背景には存在しない。ChallengeModeButton/CreateModeButton
	# 自体はノード名・text値・シグナル配線(_on_challenge_pressed/
	# _on_create_pressed)を無改修のまま維持する——既存テスト
	# (test_rbm_e2e_full_journey.gd等、GUTの_btn()ヘルパーがノード名で検索し
	# .pressed.emit()する)との互換のためだけに存在する非表示の論理ボタンで
	# あり、実際のクリック判定は担わない(非表示・入力無視)。実際にユーザーが
	# クリックする表示/ホバー/BOOT/拡大遷移は、下で生成するRBMHomeMonitorPanel
	# (承認済み独立プレビューの本実装)が担い、その`activated`シグナルが
	# これらのボタンの`.pressed`を発火させることで、既存の遷移ロジックへ
	# そのまま接続する。
	_challenge_button = Button.new()
	_challenge_button.name = "ChallengeModeButton"
	_challenge_button.text = tr("挑戦")
	_challenge_button.visible = false
	_challenge_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_challenge_button.focus_mode = Control.FOCUS_NONE
	_challenge_button.pressed.connect(_on_challenge_pressed)
	_title_screen.add_child(_challenge_button)

	_create_button = Button.new()
	_create_button.name = "CreateModeButton"
	_create_button.text = tr("作成")
	_create_button.visible = false
	_create_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_create_button.focus_mode = Control.FOCUS_NONE
	_create_button.pressed.connect(_on_create_pressed)
	_title_screen.add_child(_create_button)

	# 承認済み独立プレビューの本実装: 左下「挑戦」／右下「ボス作成」モニター。
	# 通常表示/ホバー/クリック判定/BOOT演出/拡大遷移の開始位置は全て
	# HOME_MONITOR_CHALLENGE_RECT/HOME_MONITOR_CREATE_RECTだけを基準にする
	# (RBMHomeMonitorPanel冒頭コメント参照)。
	_challenge_monitor = RBMHomeMonitorPanel.new()
	_challenge_monitor.name = "ChallengeHomeMonitor"
	_challenge_monitor.home_rect = HOME_MONITOR_CHALLENGE_RECT
	_challenge_monitor.label_key = "挑戦"
	_challenge_monitor.desktop_style = true
	_title_screen.add_child(_challenge_monitor)
	_home_notice.next_focus = _challenge_monitor  # 手紙を閉じると、挑戦の窓が光る

	_creator_monitor = RBMHomeMonitorPanel.new()
	_creator_monitor.name = "CreatorHomeMonitor"
	_creator_monitor.home_rect = HOME_MONITOR_CREATE_RECT
	_creator_monitor.label_key = "ボス作成"
	_creator_monitor.desktop_style = true
	_title_screen.add_child(_creator_monitor)

	_challenge_monitor.other_panel = _creator_monitor
	_creator_monitor.other_panel = _challenge_monitor
	# 2026-12-21: 窓の絵は RBMDesktopHome が描く（2026-10-28 のカードの絵 RBMHomeCardArt は使わない）。
	# 乗せた窓が手前（見出しが赤茶）になり、その窓のボタンが明るくなる。押すと押した音。
	for pair in [[_challenge_monitor, "challenge"], [_creator_monitor, "create"]]:
		var monitor: RBMHomeMonitorPanel = pair[0]
		var which: String = pair[1]
		monitor.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		monitor.mouse_entered.connect(func():
			if monitor._state != RBMHomeMonitorPanel._State.IDLE:
				return
			_desktop_home.hover = which
			_desktop_home.active = which
			if is_instance_valid(_se_audio):
				_se_audio.play_sound("ui_cursor"))
		monitor.mouse_exited.connect(func():
			if _desktop_home.hover == which:
				_desktop_home.hover = "")
		# キーボードで選んだ時も、マウスを乗せた時と同じ見え方と音
		monitor.focus_entered.connect(func():
			if monitor.has_focus(true):
				monitor.mouse_entered.emit())
		monitor.focus_exited.connect(func(): monitor.mouse_exited.emit())
		monitor.boot_started.connect(func():
			_desktop_home.active = which
			_desktop_home.pressed_window = which
			if RBMDeskFx.enabled():
				_menu_bgm.hold(0.25 if which == "challenge" else 0.20)
			if is_instance_valid(_se_audio):
				_se_audio.play_sound("ui_confirm"))

	# 承認済みSFX同期(right_creator_sfx_v2)の本実装: RBMHomeMonitorPanel自身
	# には一切触れず、外部からその実際の視覚状態を監視して同期させる
	# アダプタ(詳細はRBMHomeMonitorSfx冒頭コメント参照)。
	_challenge_monitor_sfx = RBMHomeMonitorSfx.new()
	_challenge_monitor_sfx.name = "ChallengeHomeMonitorSfx"
	_challenge_monitor_sfx.panel = _challenge_monitor
	_challenge_monitor_sfx.side = "left"
	_title_screen.add_child(_challenge_monitor_sfx)

	_creator_monitor_sfx = RBMHomeMonitorSfx.new()
	_creator_monitor_sfx.name = "CreatorHomeMonitorSfx"
	_creator_monitor_sfx.panel = _creator_monitor
	_creator_monitor_sfx.side = "right"
	_title_screen.add_child(_creator_monitor_sfx)

	_challenge_monitor.mouse_entered.connect(func(): _challenge_monitor_sfx.play_hover())
	_creator_monitor.mouse_entered.connect(func(): _creator_monitor_sfx.play_hover())

	_challenge_monitor.activated.connect(func():
		_challenge_monitor_sfx.stop_all()
		_open_from_home(_challenge_button))
	_creator_monitor.activated.connect(func():
		_creator_monitor_sfx.stop_all()
		_open_from_home(_create_button))

	_build_quit_ui()

	# 起動導線: 起動ごとに選ばれたボスの部屋のタイトル→START→短いフェード
	# →既存の挑戦/作成選択、という流れを、画面全体を覆う独立レイヤーとして
	# 追加する(詳細はtitle_rooms/rbm_boss_room_title.gd冒頭コメント参照)。
	# ChallengeModeButton/CreateModeButton自身やそのシグナル配線には一切
	# 触れない——STARTのフェードが終わると自身を隠すだけで、既存のボタンが
	# そのまま露出する。
	_title_boot_launcher = RBMTitleBootLauncher.new()
	_title_boot_launcher.name = "TitleBootLauncher"
	_title_boot_launcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_screen.add_child(_title_boot_launcher)

	# 言語切替ボタン——ホーム画面右上、モニター群(上中央/左下/右下)とは重ならない
	# 領域(いずれも画面下寄りにあるため右上は空いている)。右上の4つは RBMHomeCornerButton
	# （アイコンと文字のタイル。2026-12-07 ユーザーが案B を選んだ）。表示文字列自体
	# （「日本語」「English」）は各言語の自称であり、どちらのUI言語でも
	# 変わらない——tr()は使わない。
	_locale_button = RBMHomeCornerButton.create("LocaleToggleButton", "globe", 0)
	_locale_button.pressed.connect(_on_locale_button_pressed)
	_title_screen.add_child(_locale_button)
	RBMLocale.locale_changed.connect(_on_locale_changed)
	_update_locale_button_text()
	_build_settings_ui()

	_build_edition_ui()

	# 2026-12-21: 右の列（アカウント・BGM・設定・言語・終了）をパソコンのアイコンにする（試作の dic）。
	for pair in [[_account_button, "account"], [_book_button, "book"], [_music_room_button, "bgm"], [_settings_button, "gear"], [_locale_button, "lang"], [_quit_button, "power"]]:
		RBMDesktopHome.style_icon_button(pair[0], pair[1])

	_build_creator_entry()
	_build_challenge_entry()
	_build_author_ui()

	_show_menu()

## ホーム右上の言語ボタンの左の「設定」と、音量・全画面の設定の画面（2026-11-08。RBMSettingsPanel）。
func _build_settings_ui() -> void:
	_settings_button = RBMHomeCornerButton.create("SettingsButton", "gear", 1)
	_settings_button.text = tr("設定")
	_title_screen.add_child(_settings_button)
	_settings_panel = RBMSettingsPanel.new()
	_settings_panel.setup(_game_settings)
	_title_screen.add_child(_settings_panel)
	_settings_button.pressed.connect(_settings_panel.open_settings)
	_settings_button.pressed.connect(func(): _play_window_open("gear", _settings_panel))
	# 閉じて戻った時、ボタンへフォーカスは戻すが枠は出さない（マウスで戻ると赤い枠が残って見えた。2026-12-07）。
	# キーボード・パッドで動かせば、次のボタンには枠が出る。
	_settings_panel.closed.connect(func(): _settings_button.grab_focus(true))
	_build_account_ui()
	# 右上のボタンは、ホームの上に重ねて開く画面（設定・アカウント・BGM）より下に置く（2026-12-07）。
	# 後から足した「アカウント」「BGM」は設定の画面より後に入っていて、設定・アカウントの画面の上に出ていた。
	for corner_button in [_account_button, _book_button, _music_room_button]:
		_title_screen.move_child(corner_button, _settings_panel.get_index())

## ホームの右の列の「挑戦状」と、HAMALからの挑戦状の画面（2026-12-24 ユーザーの依頼。RBMAuthorChallengeEntry）。体験版には出さない。
var author_entry: RBMAuthorChallengeEntry
var _author_button: Button

func _build_author_ui() -> void:
	if not RBMAuthorChallenges.is_available():
		return
	_author_button = RBMHomeCornerButton.create("AuthorChallengeOpenButton", "person", 4)
	_author_button.text = tr("挑戦状")
	_title_screen.add_child(_author_button)
	_title_screen.move_child(_author_button, _account_button.get_index() + 1)
	RBMDesktopHome.style_icon_button(_author_button, "letter")
	_author_button.pressed.connect(_on_author_pressed)
	_build_author_entry()

func _build_author_entry() -> void:
	author_entry = RBMAuthorChallengeEntry.new()
	author_entry.name = "AuthorChallengeEntry"
	author_entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	author_entry.visible = false
	author_entry.account_source = func() -> String: return challenge_entry.account_stats().account_id if is_instance_valid(challenge_entry) else ""
	author_entry.steam_online = func() -> bool: return is_instance_valid(challenge_entry) and challenge_entry.steam_logged_on()
	author_entry.account_page_source = _new_account_page
	author_entry.social_source = func() -> Node: return challenge_entry.social() if is_instance_valid(challenge_entry) else null
	# 裏の箱の鍵を開ける演出の間は、曲を流さない（2027-01-02 ユーザーの決定）。箱が開いた時の音楽が鳴り終わったら続きから流す
	author_entry.unlocking.connect(func(started: RBMAuthorChallengeEntry.View.BoxUnlock):
		_menu_bgm.hold(0.25)
		started.finished.connect(func(): _menu_bgm.release_after(started.ringing())))
	author_entry.exit_requested.connect(func():
		_show_menu()
		_author_button.grab_focus(true))
	add_child(author_entry)

## 封筒が届く演出（RBMLetterOpenFx）は、押した時のホームの写しを使う。
func _on_author_pressed() -> void:
	var shot := RBMScreenShot.take(self) if RBMDeskFx.enabled() and is_visible_in_tree() else null
	_show_only(author_entry)
	author_entry.enter(shot)

## ホーム右上の「BGM」の左の「アカウント」と、アカウントページ（2026-12-03、案C。RBMAccountPage）。
## 2026-12-07: 「設定」の横に「BGM」を入れたので、1つ左へずらした（右から 言語・設定・BGM・アカウント）。
func _build_account_ui() -> void:
	_account_button = RBMHomeCornerButton.create("AccountButton", "person", 3)
	_account_button.text = tr("アカウント")
	_title_screen.add_child(_account_button)
	_account_page = _new_account_page()
	_title_screen.add_child(_account_page)
	_account_button.pressed.connect(_account_page.open)
	_account_button.pressed.connect(func(): _play_window_open("account", _account_page))
	# 前にサーバーへ伝えられなかったアカウントの画像があれば、開いた時に送り直す（2026-12-07）
	_account_button.pressed.connect(sync_account_avatar)
	# 公開中のボスに付いたいいねの数（2027-01-02）。届いたら、開いているページに出す（_build_challenge_entry）
	_account_button.pressed.connect(func(): challenge_entry.social().read_my_likes())
	_account_page.closed.connect(func(): _account_button.grab_focus(true))
	_build_book_ui()
	_build_music_room_ui()

## ホームの右の列の「図鑑」と、ボス図鑑（2026-12-30 ユーザー決定の案A「シール帳」。RBMBossBook）。
func _build_book_ui() -> void:
	_book_button = RBMHomeCornerButton.create("BossBookButton", "note", 5)
	_book_button.text = tr("図鑑")
	_title_screen.add_child(_book_button)
	_boss_book = RBMBossBook.new()
	_title_screen.add_child(_boss_book)
	_book_button.pressed.connect(_boss_book.open)
	_boss_book.closed.connect(func():
		_home_notice.set_news(_home_news.current_text())  # 「シールが増えました」は、図鑑を見たら消える
		_book_button.grab_focus(true))

## アカウントのページを1つ作る（ホームの「アカウント」と、挑戦状で称号をもらった後）。
func _new_account_page() -> RBMAccountPage:
	var made := RBMAccountPage.new()
	made.data_source = account_values
	made.avatar_chosen.connect(_on_account_avatar_chosen)
	made.name_chosen.connect(_on_account_name_chosen)
	made.show_records_chosen.connect(_on_show_records_chosen)
	made.title_chosen.connect(func(id: String): author_entry.wear_title(id))
	made.title_language_chosen.connect(func(language: String): author_entry.set_title_language(language))
	return made

## ホーム右上の「設定」の横（左）の「BGM」と、ゲームの全部の曲を聴くページ（2026-12-07、ユーザーの依頼。RBMMusicRoom）。
## メニューの BGM（RBMMenuBgm）も、ここで作る。どの画面でどの曲を流すかは menu_bgm_track()。
func _build_music_room_ui() -> void:
	_music_room_button = RBMHomeCornerButton.create("MusicRoomButton", "note", 2)
	_music_room_button.text = tr("BGM")
	_title_screen.add_child(_music_room_button)
	_music_room = RBMMusicRoom.new()
	# ホームを出している間に、ページの絵の切り出しと行を少しずつ作っておく（押した瞬間に止まらない）
	_music_room.warm_when = func() -> bool: return menu_bgm_track() == "home"
	_title_screen.add_child(_music_room)
	_music_room_button.pressed.connect(_music_room.open)
	_music_room_button.pressed.connect(func(): _play_window_open("bgm", _music_room))
	_music_room.closed.connect(func(): _music_room_button.grab_focus(true))
	_menu_bgm = RBMMenuBgm.new()
	_menu_bgm.track_source = menu_bgm_track
	add_child(_menu_bgm)
	# ホームで BGM が流れている時は、設定の「BGMの音量」を動かしても試聴の曲を重ねない（流れている曲の大きさが変わる）。
	_settings_panel.bgm_audible = _menu_bgm.is_audible

## 右の列のアイコンから四角い枠が広がって、ページの窓が開く（2026-12-24 ユーザーが動画で承認した演出の 9。RBMWindowOpenFx）。
## ページは先に開いてあり、その上に動きを重ねるだけ。
func _play_window_open(kind: String, page: Control) -> void:
	var r := RBMDesktopHome.icon_rect(kind)
	RBMWindowOpenFx.play(self, page, Rect2(r.position + Vector2(18, 4) * RBMDesktop.K, Vector2(26, 26) * RBMDesktop.K))

## 今の画面で流すメニューの曲（RBMBgmCatalog.MENU の id。流さないなら空文字）。RBMMenuBgm が毎フレーム読む。
## - タイトル（宇宙飛行士の部屋。START まで）: "title"（2026-12-07 追加）。起動の HAMAL のロゴの間・BGM を聴くページ: 流さない
## - ホーム（設定・ガイド・歓迎の画面を開いていても）: "home"、アカウントページ: "account"
## - ボス作成: "creator"、挑戦（一覧・確認）: "challenge"。ただし戦闘の画面（TEST BATTLE・クリアチェック・挑戦の戦闘と結果）が
##   出ている間は流さない（ボスの曲＝RBMBattleBgm か無音）。「挑戦する」を押した後は、戦闘が出る前から流さない
func menu_bgm_track() -> String:
	if _powering_off:
		return ""
	if is_instance_valid(_logo_intro) and _logo_intro.is_inside_tree():
		return ""
	if is_instance_valid(_title_boot_launcher) and _title_boot_launcher.is_visible_in_tree():
		return "title"
	if _title_screen.visible:
		if is_instance_valid(_music_room) and _music_room.visible:
			return ""
		if is_instance_valid(_account_page) and _account_page.visible:
			return "account"
		return "home"
	if is_instance_valid(creator_entry) and creator_entry.visible:
		return "" if RBMBattleBgm.battle_screen_shown(creator_entry) else "creator"
	if is_instance_valid(challenge_entry) and challenge_entry.visible:
		# 「挑戦する」を押したら、戦闘の画面が出る前（閉じてからテレビと題の画面の間）も流さない（2026-12-16 ユーザーの決定）
		return "" if RBMBattleBgm.battle_screen_shown(challenge_entry) or ScreenClose.active_count(get_tree()) > 0 else "challenge"
	if is_instance_valid(author_entry) and author_entry.visible:
		return "" if RBMBattleBgm.battle_screen_shown(author_entry) or ScreenClose.active_count(get_tree()) > 0 else "challenge"
	return ""

## アカウントページに出す値（開くたびに読み直す）。討伐記録・挑戦と勝利の回数・アカウントの画像は挑戦の画面と同じアカウントの物。
func account_values() -> Dictionary:
	var out := {"name": "", "since_unix": 0, "counts": {}, "challenges": 0, "wins": 0, "avatar": RBMAvatar.DEFAULT, "defeated": [], "made": RBMLocalStageRepository.list()}
	if is_instance_valid(challenge_entry):
		var book: RBMDefeatRecord = challenge_entry.defeat_book()
		out["counts"] = book.counts()
		var bosses: Dictionary = book.data.get("bosses", {})
		for boss_id in bosses:
			var e: Dictionary = bosses[boss_id]
			(out["defeated"] as Array).append({"boss_id": boss_id, "name": str(e.get("name", "")), "appearance": str(e.get("appearance", "")),
				"author": str(e.get("author", "")), "author_avatar": str(e.get("author_avatar", "")), "mode": str(e.get("mode", "")),
				"hard": bool(e.get("hard", false)), "at": int(e.get("at", 0))})
		var stats: RBMAccountStats = challenge_entry.account_stats()
		stats.load_stats()
		out["since_unix"] = stats.since_unix()
		out["challenges"] = stats.challenges()
		out["wins"] = stats.wins()
		out["avatar"] = stats.avatar()
		# 名前は自分で決めた物だけ（2026-12-07。前は Steam の名前を出していて、個人情報がもれるので止めた）。空＝無名。
		out["name"] = stats.player_name()
		out["show_records"] = stats.show_records()
		var likes: Dictionary = challenge_entry.social().my_likes()
		for made: Dictionary in out["made"]:
			made["likes"] = int(likes.get(str(made.get("online_boss_id", "")), 0))
	if is_instance_valid(author_entry):
		var author_record := author_entry.record()
		out["title"] = author_record.worn_title()
		out["titles"] = author_record.owned_titles()
		out["title_language"] = author_record.title_language()
	return out

## アカウントの名前を決め直した時（2026-12-07）: 手元に保存して、公開したボスの作者名もサーバーで書き換える（2026-12-08
## ユーザー「アカウント名は作者名にも使おう」。これから公開するボスは RBMBossPublisher が今の名前を作者名にする）。
func _on_account_name_chosen(player_name: String) -> void:
	if not is_instance_valid(challenge_entry):
		return
	challenge_entry.account_stats().set_player_name(player_name)
	sync_account_avatar()

## 倒した人の記録・挑戦状の名簿に名前と画像をのせるかを変えた時（2027-01-02）: 手元に保存して、サーバーにも伝える。
func _on_show_records_chosen(on: bool) -> void:
	if not is_instance_valid(challenge_entry):
		return
	challenge_entry.account_stats().set_show_records(on)
	sync_account_avatar()

## アカウントの画像を選び直した時（2026-12-07）: 手元に保存して、公開したボスの作者の画像もサーバーで書き換える。
func _on_account_avatar_chosen(id: String) -> void:
	if not is_instance_valid(challenge_entry):
		return
	challenge_entry.account_stats().set_avatar(id)
	sync_account_avatar()

var _avatar_publisher: RBMBossPublisher
var _avatar_sync_busy := false

func set_avatar_publisher_for_testing(publisher: RBMBossPublisher) -> void:
	_avatar_publisher = publisher

## まだサーバーへ伝えていないアカウントの画像と名前（2026-12-08）を送る（set-author-avatar）。届かなければ次に開いた時にもう一度。
## 送っている間にまた選び直していたら、続けてそれも送る。窓の無い実行（自動テスト）は、テスト用の送り手が無ければ送らない。
## 名前: 名前に対応する前のサーバー（author_name_saved を返さない）なら、名前は伝えていない扱いのまま（次に開いた時にもう一度）。
## 断る言葉が入った名前は、同じ名前を何度も送らないように伝えた扱いにする（公開する時は、その言葉を出して断られる）。
func sync_account_avatar() -> void:
	if _avatar_sync_busy or not is_instance_valid(challenge_entry):
		return
	if _avatar_publisher == null and DisplayServer.get_name() == "headless":
		return
	var stats: RBMAccountStats = challenge_entry.account_stats()
	stats.load_stats()
	if not stats.avatar_needs_sync() and not stats.name_needs_sync() and not stats.show_records_needs_sync():
		return
	if _avatar_publisher == null:
		_avatar_publisher = RBMBossPublisher.new()
		_avatar_publisher.name = "AccountAvatarPublisher"
		add_child(_avatar_publisher)
	_avatar_sync_busy = true
	var id := stats.avatar()
	var sent_name: Variant = stats.player_name() if stats.name_needs_sync() else null
	var sent_show: Variant = stats.show_records() if stats.show_records_needs_sync() else null
	var result: Dictionary = await _avatar_publisher.sync_author_profile(id, sent_name, sent_show)
	_avatar_sync_busy = false
	if bool(result.get("records_saved", false)):
		stats.mark_show_records_synced(bool(sent_show))
	if sent_name != null and (bool(result.get("name_saved", false)) or not str(result.get("blocked_word", "")).is_empty()):
		stats.mark_name_synced(str(sent_name))
	if not bool(result.get("ok", false)):
		# 名前だけが断られた時は、画像だけをもう一度送る（名前はもう送らない）
		if not str(result.get("blocked_word", "")).is_empty() and stats.avatar_needs_sync():
			sync_account_avatar()
		return
	stats.mark_avatar_synced(id)
	# 送っている間に選び直した物だけを続けて送る（名前に対応する前のサーバーへ同じ名前を送り続けない）
	if stats.avatar_needs_sync() or (sent_name != null and stats.player_name() != str(sent_name)) or (sent_name == null and stats.name_needs_sync()) \
			or (sent_show != null and stats.show_records() != bool(sent_show)) or (sent_show == null and stats.show_records_needs_sync()):
		sync_account_avatar()

## 製品版／体験版（RBMEdition、2026-10-28）。どちらも上の帯に「ガイド」（RBMDemoGuide）。
## 製品版: 同じ保存フォルダに体験版のデータ（RBMDemoCarryOver）があれば、上の帯に「体験版から引き継ぐ」も出す。
## 2026-12-30 ユーザー決定: 初めての起動でも、歓迎の画面・ガイド・引き継ぎの確認は自分からは開かない。おしらせに手紙が届くだけ（RBMHomeNotice）。
var _game_settings: RBMGameSettings
var _settings_button: Button
var _settings_panel: RBMSettingsPanel
var _account_button: Button
var _account_page: RBMAccountPage
var _book_button: Button
var _boss_book: RBMBossBook
var _music_room_button: Button
var _music_room: RBMMusicRoom
var _menu_bgm: RBMMenuBgm
var _demo_guide: RBMDemoGuide
var _demo_guide_button: Button
var _carry_over_dialog: RBMDesktopDialog
var _carry_over_button: Button

func _build_edition_ui() -> void:
	var style = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
	# 左上の「ガイド」（2026-12-08 から製品版にも置く。製品版のガイドは SIMPLE と HARDCORE の作り方も）。
	_demo_guide = RBMDemoGuide.new()
	var guide_button := Button.new()
	guide_button.name = "DemoGuideButton"
	guide_button.text = tr("ガイド")
	_demo_guide_button = guide_button
	style.button(guide_button, 16)
	guide_button.position = Vector2(16, 16)
	guide_button.size = Vector2(160, 44)
	guide_button.pressed.connect(func(): _demo_guide.open_guide())
	_title_screen.add_child(guide_button)
	_title_screen.add_child(_demo_guide)
	# 2026-12-21: 「ガイド」は上の帯の押せる字（ソフトの名前の右）
	_home_bar.add_menu(guide_button)
	if not RBMEdition.is_demo():
		# 製品版: ホームの上の帯の「体験版から引き継ぐ」（引き継げる物がある時だけ出す）と、押した時の確認。
		# 2026-12-23: 「ゲームを終了しますか？」と同じ、パソコンの世界の窓
		_carry_over_dialog = _carry_over_window("DemoCarryOverConfirmation")
		_carry_over_dialog.ok_button_text = tr("引き継ぐ")
		_carry_over_dialog.cancel_button_text = tr("あとで")
		_carry_over_dialog.confirmed.connect(_on_carry_over_confirmed)
		_carry_over_button = Button.new()
		_carry_over_button.name = "DemoCarryOverButton"
		_carry_over_button.text = tr("体験版から引き継ぐ")
		style.button(_carry_over_button, 16)
		_carry_over_button.position = Vector2(184, 16)  # 「ガイド」の右
		_carry_over_button.size = Vector2(240, 44)
		_carry_over_button.pressed.connect(_open_carry_over_dialog)
		_title_screen.add_child(_carry_over_button)
		_home_bar.add_menu(_carry_over_button)
		_refresh_carry_over_button()
	# 左上の「ガイド」「体験版から引き継ぐ」は、ホームの上に重ねて開く画面（設定・アカウント・BGM）より下に置く。
	# 上に置くと、開いた画面の「戻る」（同じ左上）に重なって見え、押すとガイド・引き継ぎが開いてしまう（2026-12-07）。
	for corner_button in [_demo_guide_button, _carry_over_button]:
		if is_instance_valid(corner_button) and corner_button.get_parent() == _title_screen:
			_title_screen.move_child(corner_button, _settings_panel.get_index())
	if _title_boot_launcher.has_signal("boot_completed"):
		_title_boot_launcher.connect("boot_completed", _on_boot_completed_for_edition)
	# タイトル（ボスの部屋）が一番上のまま（ガイドのボタンもタイトルの下）。
	_title_screen.move_child(_title_boot_launcher, _title_screen.get_child_count() - 1)
	# ホームの上に重ねて開く画面が出ている間は、後ろのホームのボタンをキーボードで選べないようにする
	for page in [_settings_panel, _account_page, _boss_book, _music_room, _demo_guide, _quit_dialog]:
		if is_instance_valid(page):
			RBMDesktop.guard_focus(page, _title_screen)

## タイトルが終わってホームが出た時（起動して1回）。まだ読んでいない手紙があれば、おしらせに届く。
func _on_boot_completed_for_edition() -> void:
	_home_notice.start()

func _open_carry_over_dialog() -> void:
	_show_carry_over_question(RBMDemoCarryOver.pending())

func _show_carry_over_question(p: Dictionary) -> void:
	_set_carry_over_question(p)
	_carry_over_dialog.popup_centered()

## 1つ目の文の後で行を変え、「上書き・削除しません」は下の小さな字にする。
func _set_carry_over_question(p: Dictionary) -> void:
	var parts := _carry_over_text(p).split("\n")
	_carry_over_dialog.dialog_text = parts[0].replace("。", "。\n").replace(". ", ".\n").strip_edges()
	_carry_over_dialog.sub_text = parts[1] if parts.size() > 1 else ""

func _carry_over_window(node_name: String) -> RBMDesktopDialog:
	var dialog := RBMDesktopDialog.new()
	dialog.name = node_name
	dialog.window_size.x = 412
	dialog.fit_height = true
	dialog.title = tr("体験版から引き継ぐ")
	_title_screen.add_child(dialog)
	RBMDesktop.guard_focus(dialog, _title_screen)
	return dialog

func _carry_over_text(p: Dictionary = {}) -> String:
	if p.is_empty():
		p = RBMDemoCarryOver.pending()
	# 翻訳表（ui_strings.csv）のキーと1文字でも違うと訳が見つからず、英語の画面でも日本語のまま出る（2026-11-24。改行の有無が違っていた）
	return RBMPlural.fix(tr("体験版のデータが見つかりました。保存したボス戦%d体と討伐記録を製品版に引き継ぎますか？\n製品版のデータは上書き・削除しません。") % int(p["stages"]))

func _on_carry_over_confirmed() -> void:
	_show_carry_over_result(RBMDemoCarryOver.import_all())
	_refresh_carry_over_button()

func _show_carry_over_result(result: Dictionary) -> void:
	var done := _carry_over_window("DemoCarryOverResult")
	done.ok_button_text = tr("閉じる")
	done.confirmed.connect(done.queue_free)
	done.canceled.connect(done.queue_free)
	done.dialog_text = RBMPlural.fix(tr("体験版から保存したボス戦%d体を引き継ぎました。") % int(result["stages"])) if bool(result["ok"]) else tr("引き継げなかったデータがあります。もう一度お試しください。")
	done.popup_centered()

## 「体験版から引き継ぐ」は、引き継げる物（まだ引き継いでいない体験版のボス戦・討伐記録）がある時だけ出す。
func _refresh_carry_over_button() -> void:
	if is_instance_valid(_carry_over_button):
		_carry_over_button.visible = RBMDemoCarryOver.has_pending()

## ホーム専用。既存カードの配置や保存・ウィンドウ終了の処理は変更しない。
func _build_quit_ui() -> void:
	var style = preload("res://src/bossmaker/rbm_battle_hud_style.gd")
	_quit_button = Button.new()
	_quit_button.name = "QuitGameButton"
	style.button(_quit_button, 16)
	_title_screen.add_child(_quit_button)
	_quit_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_quit_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quit_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_quit_button.offset_left = -176.0
	_quit_button.offset_right = -16.0
	_quit_button.offset_top = -60.0
	_quit_button.offset_bottom = -16.0
	_quit_button.pressed.connect(func():
		_quit_dialog.popup_centered(Vector2i(480, 180))
		_quit_dialog.get_cancel_button().grab_focus())

	# 2026-12-21 パソコンの世界: 画面を暗くして真ん中に窓（字だけ、真ん中にそろえる。ユーザー決定）。
	_quit_dialog = RBMDesktopDialog.new()
	_quit_dialog.name = "QuitGameConfirmation"
	_title_screen.add_child(_quit_dialog)
	_quit_dialog.confirmed.connect(_on_quit_confirmed)
	_quit_dialog.canceled.connect(func(): _quit_button.grab_focus(true))  # 枠は出さない（設定などから戻った時と同じ）
	_update_quit_text()

## 「終了する」を押した時（2026-12-24 ユーザーが動画で承認した演出の 10）: 昔のテレビの電源を切るように画面が消えてから終わる（0.6秒。
## クリックで飛ばせる）。確認の窓も画面と一緒に縮むように、出したままにする。窓の×・Alt+F4・ボス作成の確認からは、今までどおりすぐ終わる。
var _powering_off := false
func _on_quit_confirmed() -> void:
	if not RBMDeskFx.enabled():
		request_quit()
		return
	if _powering_off:
		return
	_powering_off = true
	if is_instance_valid(_menu_bgm):
		_menu_bgm.powering_off = true
	_quit_dialog.visible = true
	var fx := RBMPowerOffFx.new()
	fx.finished.connect(func():
		request_quit()
		if quit_action.is_valid():  # 本当には終わらない時（検証の道具）は、黒い画面を残さない
			fx.queue_free()
			_quit_dialog.visible = false
			_powering_off = false
			_menu_bgm.powering_off = false)
	fx.start(self)

func _update_quit_text() -> void:
	# 2026-12-21 パソコンの世界のホーム: 右の列の電源の絵の下は「終了」（試作どおり）
	_quit_button.text = tr("終了")
	_quit_dialog.title = tr("ゲーム終了")
	# 2026-12-21 ユーザー:「パソコンの電源を切りますか」だと勘違いする人がいるので「Makers & Challengers を終了しますか？」
	_quit_dialog.dialog_text = tr("Makers & Challengers を終了しますか？")
	_quit_dialog.sub_text = tr("作ったカセットは保存されています。")
	# 戦闘から戻る既存の「Exit」と、アプリを終了する「Quit」を区別する。
	_quit_dialog.ok_button_text = tr("終了する", "quit_game")
	_quit_dialog.cancel_button_text = tr("やめる")

## ローカライズ監査（2026-09-11）で発見: RBMCreatorEntry/RBMCreatorMainは
## ここで一度だけ生成され、以後はvisibleの切替だけで使い回される（§4/§5の
## 既存設計どおり）——STEP1〜5・保存/公開/確認ダイアログ等のボタン文言は
## いずれも「生成時点でのtr()呼び出し結果」がそのまま.textへ書き込まれる
## ため、Godot自身のauto_translate（NOTIFICATION_TRANSLATION_CHANGED）は
## 「生成時点のロケールがja（tr()のソース言語）だった場合」に限り以後も
## 正しく再翻訳される。生成時点のロケールが既にen（前回セッションで
## Englishのまま終了し、次回起動時にその設定を読み込んだ場合）だと、
## .textにはtr()適用後の英語文字列そのものが書き込まれ、それはCSVの
## キー（日本語文字列）と一致しないため、以後どれだけlocale_changedが
## 発生してもCreator/Challenge側の表示は英語のまま更新されない（実GPU
## 検証で確認済みの実際の不具合——チェックリスト#3/#9に該当）。
## 個々のtr()呼び出し箇所すべてを再実行可能にする改修はCreator/Challenge
## 内部の広範囲な変更になるため今回は行わず、既存の「1つだけ生成して使い
## 回す」設計をそのまま活かした形で対処する: ロケール切替ボタン
## （_locale_button）は_title_screenの子であり、CreatorEntry/
## ChallengeEntryが表示されている間は決して押せない（_show_only()により
## 排他表示、かつCreator側は未保存変更があれば既存のpress_exit_creator()
## 確認フローを経てからしかタイトルへ戻れない）——つまりlocale_changedが
## 発生し得るのは常に「CreatorEntry/ChallengeEntryがどちらも非表示かつ
## 内部に保持すべき進行中の状態が無い」瞬間だけ、という既存のナビゲーション
## 制約を利用し、その瞬間にだけ両Entryを安全に作り直す（＝生成時のtr()を
## 新しいロケールで再実行させる）。Creator/Challenge自身の仕様・ロジックは
## 無改修——生成コードそのものを1回多く実行させるだけ。
func _on_locale_changed(_locale: String) -> void:
	# 作り直さない部品の字体を先に替える（このあとの文字の付け直しで、新しい字体の幅に合わせられるように）
	RBMDesktop.refresh_fonts(self)
	_update_quit_text()
	if is_instance_valid(_desktop_home):
		_home_notice.set_news(_home_news.current_text())
		_desktop_home.queue_redraw()
	_update_locale_button_text()
	_challenge_monitor.refresh_locale()
	_creator_monitor.refresh_locale()
	_rebuild_creator_and_challenge_entries_for_current_locale()
	_refresh_demo_ui_locale()
	# 上の帯は、押せる字（ガイドなど）を今の言語に付け直した後で並べ直す（前だと、前の言語の字の幅のまま残る）
	if is_instance_valid(_home_bar):
		_home_bar._layout()

## 体験版のホームの「ガイド」・ガイド・歓迎画面と、製品版の「体験版から引き継ぐ」・その確認は、作り直さずに文字だけを
## 今の言語で付け直す（2026-11-05。作った時の言語のまま残り、日本語⇔英語を切り替えても変わらなかった）。
func _refresh_demo_ui_locale() -> void:
	_settings_button.text = tr("設定")
	_settings_panel.refresh_locale()
	if is_instance_valid(_account_button):
		_account_button.text = tr("アカウント")
	if is_instance_valid(_account_page):
		_account_page.refresh_locale()
	if is_instance_valid(_author_button):
		_author_button.text = tr("挑戦状")
	if is_instance_valid(_book_button):
		_book_button.text = tr("図鑑")
	if is_instance_valid(_boss_book):
		_boss_book.refresh_locale()
	if is_instance_valid(_music_room_button):
		_music_room_button.text = tr("BGM")
	if is_instance_valid(_music_room):
		_music_room.refresh_locale()
	if is_instance_valid(_demo_guide_button):
		_demo_guide_button.text = tr("ガイド")
	if is_instance_valid(_demo_guide):
		_demo_guide.refresh_locale()
	if is_instance_valid(_carry_over_button):
		_carry_over_button.text = tr("体験版から引き継ぐ")
	if is_instance_valid(_carry_over_dialog):
		_carry_over_dialog.title = tr("体験版から引き継ぐ")
		_carry_over_dialog.ok_button_text = tr("引き継ぐ")
		_carry_over_dialog.cancel_button_text = tr("あとで")
		if _carry_over_dialog.visible:
			_set_carry_over_question(RBMDemoCarryOver.pending())

func _rebuild_creator_and_challenge_entries_for_current_locale() -> void:
	if is_instance_valid(creator_entry):
		creator_entry.queue_free()
	if is_instance_valid(challenge_entry):
		challenge_entry.queue_free()
	_build_creator_entry()
	_build_challenge_entry()
	creator_entry.visible = false
	challenge_entry.visible = false
	if is_instance_valid(author_entry):
		author_entry.queue_free()
		_build_author_entry()

func _build_creator_entry() -> void:
	creator_entry = RBMCreatorEntry.new()
	creator_entry.name = "CreatorEntry"
	creator_entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	creator_entry.visible = false
	creator_entry.exit_requested.connect(_on_creator_exit_requested)
	add_child(creator_entry)
	## ウィンドウ終了要求から開いたCreator既存の未保存確認で「保存せず終了」が
	## 確定された時の終了(mainはEntryの_ready()でadd_child時に構築済み)。
	creator_entry.main.quit_confirmed.connect(_quit_game)

func _build_challenge_entry() -> void:
	challenge_entry = RBMChallengeEntry.new()
	challenge_entry.name = "ChallengeEntry"
	challenge_entry.set_anchors_preset(Control.PRESET_FULL_RECT)
	challenge_entry.visible = false
	challenge_entry.exit_requested.connect(_on_challenge_exit_requested)
	# 挑戦トップの下のページが空の時の「ボス戦を作成」（2026-12-15）: ホームの「作成」と同じ入り方
	challenge_entry.create_requested.connect(_on_create_pressed)
	add_child(challenge_entry)
	challenge_entry.social().my_likes_changed.connect(func():
		if is_instance_valid(_account_page):
			_account_page.refresh_values())

func _on_create_pressed() -> void:
	creator_entry.enter_create()
	_show_only(creator_entry)

func _on_challenge_pressed() -> void:
	challenge_entry.enter_challenge()
	_show_only(challenge_entry)

## ホームの2つの窓を押した時（2026-12-24 ユーザーが動画で決めた演出）: 画面は今までどおりすぐ切り替え、その上に
## 「挑戦」= 世界中からカセットが届く（RBMWorldArrivalFx）、「ボス作成」= シールがはがれて作業の札になる（RBMWorkbenchFx）を重ねる。
## ホームの曲は押した時に消し、次の画面の曲は、演出が落ち着いてから始める。
func _open_from_home(button: Button) -> void:
	var shot := RBMScreenShot.take(self) if RBMDeskFx.enabled() and is_visible_in_tree() else null
	button.pressed.emit()
	if shot == null:
		_menu_bgm.release()
		return
	var fx: RBMDeskFx = null
	if button == _challenge_button and challenge_entry.visible:
		fx = challenge_entry.play_arrival(shot)
	elif button == _create_button and creator_entry.visible:
		fx = creator_entry.play_workbench(shot)
	if fx == null:
		shot.queue_free()
		_menu_bgm.release()
		return
	fx.connect("music_ready", _menu_bgm.release.bind(0.45))
	fx.finished.connect(func():
		_menu_bgm.release()
		shot.queue_free())

## 押すたびに日本語⇔Englishを切り替える。切替そのものはRBMLocale側の
## 責務（TranslationServer.set_locale()＋user://への永続化）——ここでは
## 呼び出しとボタン自身のラベル更新のみ行う。バトルロジック・セーブ・
## Clear Check・battle_hashには一切触れない（表示設定のみ）。
func _on_locale_button_pressed() -> void:
	RBMLocale.toggle_locale()

func _update_locale_button_text() -> void:
	# 2026-12-21 パソコンの世界のホーム: 地球の絵の下に今の言語（試作の「日本語」）。押すと切り替わる。
	_locale_button.text = str({"ja": "日本語", "zh": "简体中文"}.get(RBMLocale.current_locale(), "English"))

func _on_creator_exit_requested() -> void:
	_show_menu()

func _on_challenge_exit_requested() -> void:
	_show_menu()

## _title_screen（背景2層＋_menu_panelを内包する共通の親）を切り替える——
## _menu_panelだけを切り替えると、そのsiblingである背景レイヤー
## （_title_background_fallback/_title_background）だけがCreator/Challenge
## 画面の裏に残ったまま表示され続けてしまう（_menu_panelを追加した際に
## 発見・修正した実バグ）。_menu_panel.visible自体も既存テストが直接参照
## するため引き続き同期して更新する。
func _show_menu() -> void:
	_title_screen.visible = true
	_refresh_carry_over_button()
	_menu_panel.visible = true
	creator_entry.visible = false
	challenge_entry.visible = false
	if is_instance_valid(author_entry):
		author_entry.visible = false
	# Challenge/Creatorから戻った時(またはBOOT演出の途中で二重に呼ばれた
	# 場合でも)、モニターがBOOT/拡大の途中状態のまま残らないよう、必ず
	# 通常表示(home_rect・演出無し)へ戻す。
	_challenge_monitor.reset_to_idle()
	_creator_monitor.reset_to_idle()
	if is_instance_valid(_menu_bgm):
		_menu_bgm.release()
	# 2つの窓を押した時の演出の絵とシェーダーを、裏で用意しておく（押した時に止まらないように）
	RBMWorkbenchFx.warm()
	RBMDeskFx.warm_shaders(self, RBMWorldArrivalFx.shaders() + RBMWorkbenchFx.shaders())
	if RBMAuthorChallenges.is_available() and DisplayServer.get_name() != "headless":
		RBMAuthorChallengeEntry.warm()
	_challenge_monitor_sfx.stop_all()
	_creator_monitor_sfx.stop_all()
	if is_instance_valid(_desktop_home):
		_desktop_home.pressed_window = ""
		_desktop_home.hover = ""
		_desktop_home.active = "challenge"
		_desktop_home.continue_entry = RBMHomeNews.continue_entry()
		_home_news.refresh()

## つづき（2026-12-21）: 最後に直した保存したボス戦を、ボス作成でそのまま開く。
func _on_home_continue_pressed(stage_id: String) -> void:
	if stage_id.is_empty():
		return
	# 挑戦・ボス作成の窓が開いている途中は受けない（開き終わった時に、開いたばかりのボス作成が隠れてしまう）
	for monitor in [_challenge_monitor, _creator_monitor]:
		if monitor._state != RBMHomeMonitorPanel._State.IDLE:
			return
	creator_entry.enter_create()
	_show_only(creator_entry)
	creator_entry.open_saved_stage(stage_id)

func _show_only(node: Control) -> void:
	_title_screen.visible = false
	_menu_panel.visible = false
	creator_entry.visible = (node == creator_entry)
	challenge_entry.visible = (node == challenge_entry)
	if is_instance_valid(author_entry):
		author_entry.visible = (node == author_entry)

var _se_audio: Node
func _se_node_added(node: Node) -> void:
	if is_ancestor_of(node) and node is BaseButton:
		_se_bind_deferred.call_deferred(weakref(node))

func _se_bind_deferred(reference: WeakRef) -> void:
	var node = reference.get_ref()
	if is_instance_valid(node) and is_instance_valid(_se_audio) and node.is_inside_tree():
		_se_audio.bind_ui(node)
