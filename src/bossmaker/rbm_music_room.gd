class_name RBMMusicRoom
extends Control

## BGM を聴くページ（2026-12-07、ユーザーの依頼）。ホーム右上の「BGM」で開く。ゲームの全部の曲（RBMBgmCatalog: メニュー4曲・
## ボスの曲）を、題（MC_BGM の説明.txt の題）を付けて並べ、選んだ曲を流す。表示と音だけで、戦闘・保存データには触れない。
## - 開いた時は何も流さない（メニューの BGM も止まる。ユーザー「そのページにとんだらBGMはなしでいい」。RBMGameRoot.menu_bgm_track()）。
## - 曲を押すとその曲を頭から流す（ゲームの中と同じく、最後まで行くと本体の頭へ戻ってくり返す）。流している曲を押すと一時停止・再開。
## - 右の「再生中」に、ボスの絵（覚醒後の曲は覚醒後の絵）・題・ボスの名前か流れる画面・今の位置と長さ・前の曲／一時停止／次の曲。
## - 体験版は体験版のボス（竜・スライム・幽霊・機械武者）の曲とメニューの曲だけ（製品版の曲は並べない）。
## - 2026-12-21 パソコンとカセットの世界（ユーザー決定の BGM 案A、MC_決定版\06_パソコンとカセットの世界\5_ホーム・アカウント・BGM\04_BGM.png）:
##   上の帯「BGM｜とじる」、左の窓「ミュージックプレイヤー」（ボスの戦闘の背景と絵・液晶に題と訳と音の棒・進みの棒・3つのボタン）、
##   右の窓「曲のならび」（顔・題・ボスの名前の行）。寸法は試作（640×360 のドット）の2倍。Esc か「とじる」で閉じる。
## - 重さ（PERFORMANCE.md §1「画面の作成で止まる時間」）: 曲の長さは RBMBgmCatalog.LENGTHS（開く時に曲を読まない。押した曲だけ読む）。
##   ホームを出している間（warm_when）に、絵の切り出しを裏で作り（RBMResultScreenKit）、行を1フレームに少しずつ作っておく。
##   作った画面は閉じても残し、次に開く時は出すだけ（言語・体験版が変わった時だけ作り直す）。
## - 2026-12-24 ユーザーが動画で承認した演出の 9: 曲を選ぶと絵の欄に木の台が出て、レコードが置かれ、針が下りてから曲が始まる
##   （RBMRecordView。約0.8秒）。画面の無い実行（自動テスト）では、今までどおりすぐ鳴らす。

signal closed

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const K := RBMDesktop.K
## 左の窓（試作 pwin(16,28,300,318)）と右の窓（pwin(326,28,300,318)）
const PLAYER_RECT := Rect2(32, 56, 600, 636)
const LIST_RECT := Rect2(652, 56, 600, 636)
## 右の窓の白い欄（窓の中）と1行の大きさ
const LIST_FIELD := Rect2(16, 40, 568, 580)
const ROW_SIZE := Vector2(538, 56)
const THUMB := 44.0
## 左の窓の中: 絵の欄・絵の中のボスの絵の箱・液晶・題の位置（1行。長ければ2行）・進みの棒・ボタン
const ART_RECT := Rect2(24, 44, 552, 268)
const ART_SPRITE := Rect2(96, 52, 360, 200)
const LCD_RECT := Rect2(20, 328, 560, 164)
const TITLE_TOP := 340.0
const TITLE_H := 28.0
const BAR_RECT := Rect2(24, 508, 552, 16)
const BUTTON_TOP := 562.0
const BUTTON_SIZE := Vector2(88, 60)
## 色（試作）
const INK := RBMDesktop.PX
const MUTED := Color("6b6355")
const STRIPE := Color("f3ecdb")
const LIT_TEXT := Color("fff1dc")
const LIT_SUB := Color("f3c9a8")
const LCD := Color("1d2823")
const LCD_TEXT := Color("c6f0a4")
const LCD_SUB := Color("86b97a")
const KIT := preload("res://src/bossmaker/rbm_result_screen_kit.gd")
## ホームを出してから作り始めるまでのフレーム（ホームが出る瞬間の動きと重ねない）。
const WARM_DELAY_FRAMES := 30
## 前もって作る時に、1フレームで行を作る時間の上限（ミリ秒。最低1行）。
const WARM_ROW_BUDGET_MS := 4.0

## 流すための再生器（Music バス＝設定の「BGMの音量」）。
var player: AudioStreamPlayer
var tracks: Array[Dictionary] = []
## 流している（一時停止中も含む）曲の番号（tracks の中）。何も選んでいなければ -1。
var current := -1
var paused := false
## 開いていない間に前もって作ってよいか（ホームを出している間だけ true。RBMGameRoot が渡す）。無ければ開いた時に作る。
var warm_when: Callable
var _streams := {}
var _rows: Array[Button] = []
var _content: Control
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
## 作ってある画面の言語と版（_signature()）。違えば作り直す。
var _built_for := ""
## まだ並べていない行（前もって少しずつ作っている途中）。
var _rows_left: Array[int] = []
var _warm_frames := 0
var _warm_requested := false
## 前もって切り出す絵（一覧の絵の ID）。
var _warm_assets: Array[String] = []
var _now_caption: Label
var _now_title: Label
var _now_sub: Label
## 英語の題の日本語の訳（日本語の画面だけ。RBMBgmCatalog.TITLE_MEANINGS）。
var _now_meaning: Label
var _art: TextureRect
var _art_view: _ArtView
var _lcd_time: Label
var _eq: EqBars
var _grip: _Grip
var _note: NoteIcon
## レコードの絵（曲を選んだ時）と、針が下りるのを待っている間か
var _record: RBMRecordView
var _needle_wait := false
var _bar_fill: ColorRect
var _time_label: Label
var _length_label: Label
var _prev_button: PlayerButton
var _play_button: PlayerButton
var _next_button: PlayerButton

func _ready() -> void:
	name = "MusicRoom"
	set_meta("world_skip", true)
	set_meta("desktop_skip", true)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	player = AudioStreamPlayer.new()
	player.name = "MusicRoomPlayer"
	player.bus = RBMBattleBgm.ensure_bus()
	add_child(player)

func open() -> void:
	_prepare(true)
	current = -1
	paused = false
	_clear_record()
	_refresh_rows()
	_refresh_now_playing()
	_scroll.scroll_vertical = 0
	visible = true
	if not _rows.is_empty():
		_rows[0].grab_focus()

func close() -> void:
	if not visible:
		return
	stop()
	visible = false
	closed.emit()

## 言語を切り替えた時（開いていれば作り直す。流している曲はそのまま。閉じていれば次に作る時に作り直す）。
func refresh_locale() -> void:
	_built_for = ""
	if visible:
		_prepare(true)
		_refresh_rows()
		_refresh_now_playing()
		if current >= 0 and _uses_record():
			_record.resume(_record_boss(current), paused)
			_on_needle_down()

## i 番目の曲を流す。流している曲なら一時停止・再開を切り替える。
func select(i: int) -> void:
	if i < 0 or i >= tracks.size():
		return
	if i == current:
		toggle_pause()
		return
	var stream := _stream(i)
	if stream == null:
		return
	current = i
	paused = false
	player.stream = stream
	player.volume_db = float(tracks[i].get("volume_db", 0.0))
	player.stream_paused = false
	if _uses_record():
		# 前の曲はここで止まる。次の曲は、レコードに針が下りてから（_on_needle_down）
		player.stop()
		_needle_wait = true
		_record.play(_record_boss(i))
	else:
		player.play()
	_refresh_rows()
	_refresh_now_playing()

## 曲を選んだ時にレコードの絵を出すか（演出を出さない環境では、今までのボスの絵）。
func _uses_record() -> bool:
	return RBMDeskFx.enabled() and is_instance_valid(_record)

## レコードの絵に使うボス（メニューの曲は空）。
func _record_boss(i: int) -> String:
	return str(tracks[i].get("asset", "")) if i >= 0 and i < tracks.size() else ""

## 針が下りて、曲が始まる時。その間に一時停止を押していたら、頭で止めておく。
func _on_needle_down() -> void:
	if not _needle_wait:
		return
	_needle_wait = false
	if current >= 0:
		player.play()
		player.stream_paused = paused

func _clear_record() -> void:
	_needle_wait = false
	if is_instance_valid(_record):
		_record.clear()

func toggle_pause() -> void:
	if current < 0:
		if not tracks.is_empty():
			select(0)
		return
	paused = not paused
	player.stream_paused = paused
	if is_instance_valid(_record):
		_record.paused = paused
	_refresh_rows()
	_refresh_now_playing()

func next_track(step: int) -> void:
	if tracks.is_empty():
		return
	var i := 0 if current < 0 else posmod(current + step, tracks.size())
	select(i)
	if i < _rows.size():
		_rows[i].grab_focus()

func stop() -> void:
	if player != null:
		player.stop()
		player.stream_paused = false
	current = -1
	paused = false
	_clear_record()
	_refresh_rows()

## 今流している曲の key（一時停止中も含む。何も流していなければ空文字）。
func current_key() -> String:
	return str(tracks[current].get("key", "")) if current >= 0 and current < tracks.size() else ""

func is_playing() -> bool:
	return current >= 0 and not paused and player != null and (player.playing or _needle_wait)

## 押した曲だけ読む（持っておくのは今の曲だけ。全部の曲を持つと約40MB）。
func _stream(i: int) -> AudioStream:
	var path := str(tracks[i].get("path", ""))
	if not _streams.has(path):
		_streams = {path: RBMBossBgm.load_stream(path)}
	return _streams[path]

func _process(_delta: float) -> void:
	if not visible:
		_warm()
		return
	if current >= 0 and is_instance_valid(_bar_fill):
		var length := maxf(0.001, _length_of(current))
		var at := _position()
		_set_progress(clampf(at / length, 0.0, 1.0))
		_time_label.text = RBMBgmCatalog.time_text(at)
		_lcd_time.text = _time_label.text
	_eq.active = _sounding()
	for i in range(_rows.size()):
		var bars := _rows[i].get_node_or_null("PlayingBars") as PlayingBars
		if bars != null:
			bars.active = i == current and _sounding()

## 音の棒を動かすか（曲を流している間。レコードの絵では、針が下りてから）。
func _sounding() -> bool:
	return current >= 0 and not paused and (not _uses_record() or _record.needle_down())

## 今の曲の位置（秒）。一時停止中は止めた位置（一時停止中の再生器は playing が false になるので、それで 0 にしない）。
func _position() -> float:
	return player.get_playback_position() if current >= 0 and (player.playing or paused) else 0.0

func _length_of(i: int) -> float:
	return float(tracks[i].get("length", 0.0)) if i >= 0 and i < tracks.size() else 0.0

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		preload("res://src/bossmaker/rbm_audio.gd").cue(self, "ui_cancel")
		close()

# --- 画面 ---------------------------------------------------------------------
## 画面の言語と版。作ってある画面と違えば作り直す。
func _signature() -> String:
	return "%s|%s" % [TranslationServer.get_locale(), "demo" if RBMEdition.is_demo() else "full"]

## 画面を作る。finish なら残りの行も今すぐ全部作る（開く時）。そうでなければ時間の上限まで（前もって作る時）。
func _prepare(finish: bool) -> void:
	if _built_for != _signature() or not is_instance_valid(_content):
		_start_build()
		if not finish:
			return
	if not is_instance_valid(_now_title) or not _now_title.is_inside_tree():
		_build_now_playing()
		if not finish:
			return
	var started := Time.get_ticks_usec()
	while not _rows_left.is_empty():
		_add_row(_rows_left.pop_front())
		if not finish and (Time.get_ticks_usec() - started) / 1000.0 >= WARM_ROW_BUDGET_MS:
			break
	if _rows_left.is_empty():
		_refresh_rows()

## 前もって作る（閉じている時に毎フレーム）。ホームを出している間だけ、少し待ってから: 絵の切り出し（1フレームに1枚）→ 行。
func _warm() -> void:
	if _built_for == _signature() and _rows_left.is_empty() and not _warm_requested:
		return
	if not warm_when.is_valid() or not bool(warm_when.call()):
		_warm_frames = 0
		return
	_warm_frames += 1
	if _warm_frames < WARM_DELAY_FRAMES:
		return
	if not _warm_requested:
		_warm_requested = true
		_warm_assets.clear()
		# 一覧の顔（アカウントの画像の絵）は裏で読む
		RBMAvatar.preload_choices()
		for t in RBMBgmCatalog.tracks():
			var asset := str(t.get("asset", ""))
			# レコードの絵の時は、大きなボスの絵は使わない
			if not asset.is_empty() and not RBMDeskFx.enabled():
				_warm_assets.append(asset)
				KIT.request_fitted(asset, _art_fit())
	var busy := KIT.advance_fitted()
	if not _thumbs_ready():
		return
	if _built_for != _signature() or not _rows_left.is_empty():
		_prepare(false)
		return
	if not busy:
		_warm_requested = false

func _thumbs_ready() -> bool:
	for asset in _warm_assets:
		if not S.has_fitted_sprite(asset, _art_fit()):
			return false
	return true

func _art_fit() -> Vector2:
	return ART_SPRITE.size

func _start_build() -> void:
	tracks = RBMBgmCatalog.tracks()
	_built_for = _signature()
	for c in get_children():
		if c != player:
			remove_child(c)
			c.queue_free()
	_rows.clear()
	_rows_left.clear()
	_content = Control.new()
	_content.name = "Content"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.add_child(RBMDesktopParts.Ground.new())
	var bar := RBMDesktopParts.Bar.new()
	bar.name = "MusicRoomBar"
	bar.title = tr("BGM")
	bar.home_style = true  # 試作の hbar
	_content.add_child(bar)
	var back := Button.new()
	back.name = "MusicRoomBackButton"
	back.text = tr("とじる")
	back.pressed.connect(close)
	bar.add_menu(back)
	# 右の窓: 曲のならび（試作では奥の窓なので見出しは灰色）
	var list_win := RBMDesktopParts.PcWindow.new()
	list_win.name = "MusicRoomListWindow"
	list_win.title = "%s　%s" % [tr("曲のならび"), tr("%d 曲") % tracks.size()]
	list_win.on = false
	list_win.position = LIST_RECT.position
	list_win.size = LIST_RECT.size
	_content.add_child(list_win)
	var demo := RBMEdition.is_demo()
	var field_h := LIST_FIELD.size.y - (44.0 if demo else 0.0)
	var field := _Inset.new()
	field.name = "MusicRoomListField"
	field.position = LIST_FIELD.position
	field.size = Vector2(LIST_FIELD.size.x, field_h)
	list_win.add_child(field)
	_scroll = ScrollContainer.new()
	_scroll.name = "MusicRoomList"
	# 欄の内側の暗い線（1ドット）の中に置く（上に重ねると、行とスクロールバーの間だけ線の切れ端が見える）
	_scroll.position = LIST_FIELD.position + Vector2(4, 4)
	_scroll.size = Vector2(LIST_FIELD.size.x - 6, field_h - 6)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_win.add_child(_scroll)
	RBMDesktop.style_scrollbar(_scroll.get_v_scroll_bar())
	_rows_box = VBoxContainer.new()
	_rows_box.name = "MusicRoomRows"
	_rows_box.custom_minimum_size = Vector2(ROW_SIZE.x, 0)
	_rows_box.add_theme_constant_override("separation", 0)
	_scroll.add_child(_rows_box)
	if demo:
		var note := Label.new()
		note.name = "DemoNote"
		note.position = Vector2(LIST_FIELD.position.x, LIST_FIELD.position.y + field_h + 6)
		note.size = Vector2(LIST_FIELD.size.x, 32)
		note.text = tr("製品版では、すべてのボスの曲を聴けます。")
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.clip_text = true
		RBMDesktop.style_label(note, RBMDesktop.PT, true, true)
		list_win.add_child(note)
	_now_title = null
	for i in range(tracks.size()):
		_rows_left.append(i)

## i 番目の行を並べる。文字の組み立て（日本語は1つ0.3〜1.2ms）もここで済ませ、出した瞬間に重ねない。
func _add_row(i: int) -> void:
	var row := _row(i, tracks[i])
	_rows_box.add_child(row)
	_rows.append(row)
	for l in row.find_children("*", "Label", true, false):
		(l as Label).get_minimum_size()

## 1行（試作: 左に顔、題、その下にボスの名前・「覚醒後」の札・作曲者、右に長さ。1行おきに薄い色）。
func _row(i: int, t: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Track_" + str(t.get("key", i))
	b.custom_minimum_size = ROW_SIZE
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("stripe", i % 2 == 1)
	_row_styles(b, false)
	b.set_meta("lit", false)
	b.pressed.connect(select.bind(i))
	var thumb := _Face.new()
	thumb.name = "Thumb"
	thumb.position = Vector2(4, 4)
	thumb.size = Vector2(THUMB, ROW_SIZE.y - 8)
	thumb.face = _face_texture(t)
	b.add_child(thumb)
	var title := _label(b, "TitleLabel", tr(str(t.get("title", ""))), Rect2(60, 2, ROW_SIZE.x - 60 - 84, 30), INK)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# ボスの名前（流れる画面）と「覚醒後」の札は1行に並べる（札は名前の後ろに同じ間隔で。並べるのは HBox に任せる）
	var line := HBoxContainer.new()
	line.name = "CaptionLine"
	line.position = Vector2(60, 31)
	line.size = Vector2(ROW_SIZE.x - 60 - 84, 22)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	b.add_child(line)
	var caption := _label(line, "CaptionLabel", tr(str(t.get("caption", ""))), Rect2(0, 0, 0, 22), MUTED, false, true)
	if bool(t.get("awakened", false)):
		var tag := Label.new()
		tag.name = "AwakenedTag"
		tag.text = tr("覚醒後")
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		RBMDesktop.style_label(tag, Color.WHITE, false, true)
		var box := StyleBoxFlat.new()
		box.bg_color = (RBMDesktop.MODE_COLORS["HARDCORE"] as Array)[0]
		box.set_corner_radius_all(K)
		box.content_margin_left = 8
		box.content_margin_right = 8
		tag.add_theme_stylebox_override("normal", box)
		line.add_child(tag)
	# 作曲者を書く曲（タイトル画面の曲）は、流れる画面の後ろに「作曲：名前」
	var credit_text := _credit(t)
	if not credit_text.is_empty():
		_label(line, "ComposerLabel", credit_text, Rect2(0, 0, 0, 22), MUTED, false, true)
	var bars := PlayingBars.new()
	bars.name = "PlayingBars"
	bars.position = Vector2(ROW_SIZE.x - 84, (ROW_SIZE.y - 18) * 0.5)
	bars.size = Vector2(22, 18)
	b.add_child(bars)
	var length := _label(b, "LengthLabel", RBMBgmCatalog.time_text(_length_of(i)), Rect2(ROW_SIZE.x - 60, 0, 52, ROW_SIZE.y), INK)
	length.add_theme_font_override("font", RBMDesktop.dot_font())
	length.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	length.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	M.accessible_name(b, ("%s %s %s" % [title.text, caption.text, credit_text]).strip_edges())
	return b

## 行の顔（ボスの曲はアカウントの画像のボスの絵、覚醒後の曲は覚醒後の絵。メニューの曲は音符）。
static func _face_texture(t: Dictionary) -> Texture2D:
	var asset := str(t.get("asset", ""))
	if asset.is_empty():
		return null
	if RBMAvatar.is_known(asset):
		return RBMAvatar.texture(asset)
	var base := asset.trim_suffix(RBMAvatar.AWAKENED_SUFFIX)
	return RBMAvatar.texture(base) if RBMAvatar.is_known(base) else null

func _row_styles(b: Button, lit: bool) -> void:
	var fill := RBMDesktop.PT if lit else (STRIPE if bool(b.get_meta("stripe", false)) else RBMDesktop.FIELD)
	var hover := RBMDesktop.PT.lightened(0.08) if lit else Color("ebe1c8")
	for state in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _flat(fill))
	b.add_theme_stylebox_override("hover", _flat(hover))
	b.add_theme_stylebox_override("hover_pressed", _flat(hover))
	b.add_theme_stylebox_override("focus", RBMDesktop.focus_box_inside(RBMDesktop.YELLOW if lit else RBMDesktop.BLUE))

static func _flat(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	return s

func _label(p: Control, node_name: String, text: String, r: Rect2, color: Color, bold: bool = false, small: bool = false) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = r.position
	l.size = r.size
	# 字は大きさを決めた後に入れる（先に入れると、既定の字体の文字の幅まで枠が広がったまま固まる）
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	RBMDesktop.style_label(l, color, bold, small)
	p.add_child(l)
	return l

## 英語の題の日本語の訳（日本語の画面だけ出す。英語の画面・漢字の題では空文字）。
func _meaning(t: Dictionary) -> String:
	return str(t.get("meaning", "")) if RBMLocale.current_locale() == "ja" else ""

## 流れる画面（ボスの名前）の行の上端。題の訳を出す時はその下。
func _sub_top(with_meaning: bool) -> float:
	return TITLE_TOP + TITLE_H + (26.0 if with_meaning else 2.0)

## 「作曲：名前」（作曲者を書く曲だけ。書かない曲は空文字）。
func _credit(t: Dictionary) -> String:
	var composer := str(t.get("composer", ""))
	return "" if composer.is_empty() else tr("作曲：%s") % composer

## 行の見た目（流している行だけ赤茶にする）。見た目を変えるのは状態が変わった行だけ（上書きを付け直すと、行の中の文字の
## 組み立てが全部やり直しになり、29行で数十ms止まる）。
func _refresh_rows() -> void:
	for i in range(_rows.size()):
		var b := _rows[i]
		var lit := i == current
		if not b.has_meta("lit") or bool(b.get_meta("lit")) != lit:
			b.set_meta("lit", lit)
			b.begin_bulk_theme_override()
			_row_styles(b, lit)
			b.end_bulk_theme_override()
			var title := b.get_node_or_null("TitleLabel") as Label
			if title != null:
				RBMDesktop.style_label(title, LIT_TEXT if lit else INK, lit)
			for n in ["CaptionLine/CaptionLabel", "CaptionLine/ComposerLabel"]:
				var l := b.get_node_or_null(n) as Label
				if l != null:
					l.add_theme_color_override("font_color", LIT_SUB if lit else MUTED)
			var length := b.get_node_or_null("LengthLabel") as Label
			if length != null:
				length.add_theme_color_override("font_color", LIT_TEXT if lit else INK)
		var bars := b.get_node_or_null("PlayingBars") as PlayingBars
		if bars != null:
			bars.visible = i == current
			bars.active = i == current and _sounding()

## 左の窓: ミュージックプレイヤー（試作 pwin(16,28,300,318)）。上に絵、下に液晶（題・訳・ボスの名前・音の棒）、進みの棒と時間、3つのボタン。
func _build_now_playing() -> void:
	var win := RBMDesktopParts.PcWindow.new()
	win.name = "NowPlayingPanel"
	win.title = tr("ミュージックプレイヤー")
	win.position = PLAYER_RECT.position
	win.size = PLAYER_RECT.size
	_content.add_child(win)
	var art_field := _Inset.new()
	art_field.name = "ArtField"
	art_field.position = ART_RECT.position - Vector2(4, 4)
	art_field.size = ART_RECT.size + Vector2(8, 8)
	win.add_child(art_field)
	_art_view = _ArtView.new()
	_art_view.name = "ArtBox"
	_art_view.position = ART_RECT.position
	_art_view.size = ART_RECT.size
	win.add_child(_art_view)
	_art = TextureRect.new()
	_art.name = "Art"
	_art.position = ART_SPRITE.position
	_art.size = ART_SPRITE.size
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_view.add_child(_art)
	_note = NoteIcon.new()
	_note.name = "ArtNote"
	_note.size = Vector2(96, 96)
	_note.position = (ART_RECT.size - _note.size) * 0.5 + Vector2(0, 14)
	_note.color = Color("fff1dc")
	_art_view.add_child(_note)
	_record = RBMRecordView.new()
	_record.name = "RecordView"
	_record.position = Vector2(0, 36)
	_record.size = Vector2(ART_RECT.size.x, ART_RECT.size.y - 36)
	_record.audio_owner = self
	_record.music_time.connect(_on_needle_down)
	_art_view.add_child(_record)
	# 絵の上の帯（試作: 暗い帯に金色の字）
	var band := ColorRect.new()
	band.name = "ArtBand"
	band.color = Color(18 / 255.0, 16 / 255.0, 30 / 255.0, 0.7)
	band.position = Vector2.ZERO
	band.size = Vector2(ART_RECT.size.x, 36)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_view.add_child(band)
	_now_caption = _label(_art_view, "NowPlayingCaption", "", Rect2(12, 0, ART_RECT.size.x - 24, 36), Color("ffd76a"), true)
	_now_caption.clip_text = true
	# 液晶（試作 pin(26,212,280,62,'#1d2823')）
	var lcd := _Inset.new()
	lcd.name = "Display"
	lcd.fill = LCD
	lcd.position = LCD_RECT.position
	lcd.size = LCD_RECT.size
	win.add_child(lcd)
	var tx := LCD_RECT.position.x + 16
	var tw := LCD_RECT.size.x - 32
	# 題（収まらない時は2行。訳とボスの名前はその下）
	_now_title = _label(win, "NowPlayingTitle", "", Rect2(tx, TITLE_TOP, tw - 84, TITLE_H), LCD_TEXT, true)
	_now_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_now_title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_lcd_time = _label(win, "LcdTimeLabel", "", Rect2(tx + tw - 80, TITLE_TOP, 80, 28), LCD_TEXT)
	_lcd_time.add_theme_font_override("font", RBMDesktop.dot_font())
	_lcd_time.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_lcd_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_now_meaning = _label(win, "NowPlayingMeaning", "", Rect2(tx, TITLE_TOP + TITLE_H + 2, tw, 22), LCD_SUB, false, true)
	_now_meaning.clip_text = true
	_now_meaning.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_now_sub = _label(win, "NowPlayingSub", "", Rect2(tx, _sub_top(false), tw, 22), LCD_SUB, false, true)
	_now_sub.clip_text = true
	_eq = EqBars.new()
	_eq.name = "EqBars"
	_eq.position = Vector2(tx, LCD_RECT.end.y - 56)
	_eq.size = Vector2(tw, 44)
	win.add_child(_eq)
	# 進みの棒（試作: 濃い線の中に灰色、進んだ分は赤茶、つまみ）
	var track := ColorRect.new()
	track.name = "ProgressTrack"
	track.color = RBMDesktop.PX
	track.position = BAR_RECT.position
	track.size = BAR_RECT.size
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(track)
	var inner := ColorRect.new()
	inner.name = "ProgressInner"
	inner.color = RBMDesktop.PD
	inner.position = BAR_RECT.position + Vector2(K, K)
	inner.size = BAR_RECT.size - Vector2(2 * K, 2 * K)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(inner)
	_bar_fill = ColorRect.new()
	_bar_fill.name = "ProgressFill"
	_bar_fill.color = RBMDesktop.PT
	_bar_fill.position = inner.position
	_bar_fill.size = Vector2(0, inner.size.y)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_bar_fill)
	_grip = _Grip.new()
	_grip.name = "ProgressGrip"
	_grip.size = Vector2(28, 36)
	_grip.position = Vector2(inner.position.x - 14, BAR_RECT.position.y - 10)
	win.add_child(_grip)
	_time_label = _label(win, "TimeLabel", "", Rect2(BAR_RECT.position.x, BAR_RECT.end.y + 8, 140, 24), INK)
	_time_label.add_theme_font_override("font", RBMDesktop.dot_font())
	_time_label.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_length_label = _label(win, "LengthLabel", "", Rect2(BAR_RECT.end.x - 140, BAR_RECT.end.y + 8, 140, 24), INK)
	_length_label.add_theme_font_override("font", RBMDesktop.dot_font())
	_length_label.add_theme_font_size_override("font_size", RBMDesktop.DOT_SIZE)
	_length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# 前の曲・再生（一時停止）・次の曲（試作: 出っ張った四角、まん中は赤）
	var bx := (PLAYER_RECT.size.x - (BUTTON_SIZE.x * 3 + 12 * 2)) * 0.5
	_prev_button = _control_button(win, Rect2(Vector2(bx, BUTTON_TOP), BUTTON_SIZE), "PreviousTrackButton", "L", false, func(): next_track(-1))
	_play_button = _control_button(win, Rect2(Vector2(bx + BUTTON_SIZE.x + 12, BUTTON_TOP), BUTTON_SIZE), "PlayPauseButton", "play", true, toggle_pause)
	_next_button = _control_button(win, Rect2(Vector2(bx + (BUTTON_SIZE.x + 12) * 2, BUTTON_TOP), BUTTON_SIZE), "NextTrackButton", "R", false, func(): next_track(1))
	_play_button.tooltip_text = tr("どの曲も、ゲームの中と同じところでくり返します。")
	_refresh_now_playing()

func _control_button(parent: Control, rect: Rect2, node_name: String, icon_name: String, red: bool, on_pressed: Callable) -> PlayerButton:
	var b := PlayerButton.new()
	b.name = node_name
	b.icon_name = icon_name
	b.red = red
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

func _refresh_now_playing() -> void:
	if not is_instance_valid(_now_title):
		return
	_prev_button.text = tr("前の曲")
	_next_button.text = tr("次の曲")
	_prev_button.tooltip_text = _prev_button.text
	_next_button.tooltip_text = _next_button.text
	var playing := not (current < 0 or paused)
	_play_button.text = tr("一時停止") if playing else tr("再生")
	_play_button.icon_name = "pause" if playing else "play"
	_eq.active = _sounding()
	if current < 0:
		_now_caption.text = tr("曲を選んでください")
		_now_title.text = ""
		_now_meaning.text = ""
		_now_meaning.visible = false
		_now_sub.text = ""
		_art.texture = null
		_art_view.background = null
		_note.visible = true
		_set_progress(0.0)
		_time_label.text = ""
		_lcd_time.text = ""
		_length_label.text = ""
		return
	var t: Dictionary = tracks[current]
	_now_caption.text = tr("一時停止中") if paused else tr("再生中")
	_now_title.text = tr(str(t.get("title", "")))
	var meaning := _meaning(t)
	_now_meaning.text = meaning
	_now_meaning.visible = not meaning.is_empty()
	_now_sub.position.y = _sub_top(_now_meaning.visible)
	var sub := tr(str(t.get("caption", "")))
	if str(t.get("kind", "")) == "boss":
		sub += "　" + (tr("覚醒後") if bool(t.get("awakened", false)) else tr("覚醒前"))
	var credit_text := _credit(t)
	if not credit_text.is_empty():
		sub += "　" + credit_text
	_now_sub.text = sub
	var asset := "" if _uses_record() else str(t.get("asset", ""))  # レコードの絵の時は、下は音符のまま
	_art.texture = S.fitted_sprite(asset, _art_fit()) if not asset.is_empty() else null
	_art_view.background = _background(asset)
	_note.visible = asset.is_empty()
	_length_label.text = RBMBgmCatalog.time_text(_length_of(current))
	_time_label.text = RBMBgmCatalog.time_text(_position())
	_lcd_time.text = _time_label.text
	_set_progress(clampf(_position() / maxf(0.001, _length_of(current)), 0.0, 1.0))

## そのボスの戦闘の背景（メニューの曲は無し）。
static func _background(asset: String) -> Texture2D:
	if asset.is_empty():
		return null
	var path := RBMBattleBackgrounds.path_for(asset.trim_suffix(RBMAvatar.AWAKENED_SUFFIX), "day")
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null

## 進みの棒とつまみ（ratio: 0〜1）。
func _set_progress(ratio: float) -> void:
	if not is_instance_valid(_bar_fill):
		return
	var w := BAR_RECT.size.x - 2 * K
	_bar_fill.size.x = roundf(w * ratio)
	_grip.position.x = BAR_RECT.position.x + K + _bar_fill.size.x - _grip.size.x * 0.5

# --- 小さな絵 -------------------------------------------------------------------
## 白い欄（試作 pin）。
class _Inset:
	extends Control
	var fill := RBMDesktop.FIELD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		RBMDesktop.inset(self, 0, 0, size.x / RBMDesktop.K, size.y / RBMDesktop.K, fill)

## 絵の欄: ボスの戦闘の背景（試作と同じく 2 倍で一部を切り出す）と床の影。メニューの曲は夜の青。
class _ArtView:
	extends Control
	var background: Texture2D:
		set(v):
			background = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
	func _draw() -> void:
		if background == null:
			draw_rect(Rect2(Vector2.ZERO, size), Color("3b4a66"))
			return
		var src := Rect2(Vector2(180, 80), size / RBMDesktop.K)
		var ts := background.get_size()
		src.position.x = minf(src.position.x, ts.x - src.size.x)
		src.position.y = minf(src.position.y, ts.y - src.size.y)
		draw_texture_rect_region(background, Rect2(Vector2.ZERO, size), src)
		var c := Vector2(size.x * 0.5, size.y - 18)
		draw_set_transform(c, 0.0, Vector2(1.0, 0.11))
		draw_circle(Vector2.ZERO, size.x * 0.28, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## 行の顔（試作: ボスの絵を枠に合わせて切る。メニューの曲は青い四角に白い音符）。
class _Face:
	extends Control
	var face: Texture2D
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		if face == null:
			draw_rect(Rect2(Vector2.ZERO, size), Color("5b6f8c"))
			var s := RBMDesktop.icon_size("note") * RBMDesktop.K
			RBMDesktop.draw_icon(self, "note", (size.x - s.x) / 2.0 / RBMDesktop.K, (size.y - s.y) / 2.0 / RBMDesktop.K, Color.WHITE)
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("2b2724"))
		RBMAccountPage.draw_face(self, face, Rect2(Vector2.ZERO, size))

## つまみ（試作: 出っ張った四角に縦の線）。
class _Grip:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		RBMDesktop.rect(self, 0, 0, w, h, RBMDesktop.PX)
		RBMDesktop.bevel(self, 1, 1, w - 2, h - 2, RBMDesktop.PF, RBMDesktop.PH, RBMDesktop.PD)
		RBMDesktop.rect(self, floorf(w / 2.0), 4, 1, h - 8, RBMDesktop.PX)

## 前の曲・再生・次の曲のボタン（字は読み上げ用に持つだけで、見た目は印）。
class PlayerButton:
	extends Button
	var icon_name := "play":
		set(v):
			icon_name = v
			queue_redraw()
	var red := false
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var empty := StyleBoxEmpty.new()
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(state, empty)
		add_theme_stylebox_override("focus", RBMDesktop.focus_box())
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			add_theme_color_override(key, Color(0, 0, 0, 0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var w := size.x / RBMDesktop.K
		var h := size.y / RBMDesktop.K
		var mode := get_draw_mode()
		var down := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
		var hover := mode == DRAW_HOVER
		var face := Color("c9473a") if red else RBMDesktop.PF
		var hi := Color("e88474") if red else RBMDesktop.PH
		var lo := Color("80231a") if red else RBMDesktop.PD
		if hover:
			face = face.lightened(0.1)
		RBMDesktop.rect(self, 0, 0, w, h, RBMDesktop.PX)
		RBMDesktop.bevel(self, 1, 1, w - 2, h - 2, face, lo if down else hi, hi if down else lo, 2)
		var ink := Color.WHITE if red else RBMDesktop.PX
		var off := 1.0 if down else 0.0
		if icon_name == "pause":
			RBMDesktop.rect(self, w / 2.0 - 4 + off, h / 2.0 - 4 + off, 3, 8, ink)
			RBMDesktop.rect(self, w / 2.0 + 1 + off, h / 2.0 - 4 + off, 3, 8, ink)
			return
		var s := RBMDesktop.icon_size(icon_name)
		RBMDesktop.draw_icon(self, icon_name, floorf((w - s.x) / 2.0) + off, floorf((h - s.y) / 2.0) + off, ink)

## 音符（メニューの曲の印。2つの8分音符を梁でつないだ形）。
class NoteIcon:
	extends Control
	var color := Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) * 0.5
		var r := s * 0.13
		var heads := [o + Vector2(s * 0.28, s * 0.80), o + Vector2(s * 0.74, s * 0.70)]
		var tops := [o + Vector2(s * 0.28 + r * 0.9, s * 0.16), o + Vector2(s * 0.74 + r * 0.9, s * 0.06)]
		for i in range(2):
			draw_set_transform(heads[i], -0.35, Vector2(1.25, 0.9))
			draw_circle(Vector2.ZERO, r, color)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_line(Vector2(tops[i].x, heads[i].y - r * 0.2), tops[i], color, maxf(2.0, s * 0.05))
		draw_line(tops[0], tops[1], color, maxf(3.0, s * 0.11))

## 流している曲の印（3本の棒が上下する。一時停止中は止まる）。
class PlayingBars:
	extends Control
	## 動いている間だけ毎フレーム描き直す（止まっている行の印は何もしない）。
	var active := false:
		set(value):
			if value != active:
				active = value
				set_process(value)
				queue_redraw()
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(active)

	func _process(delta: float) -> void:
		if active:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var w := size.x / 5.0
		for i in range(3):
			var h := size.y * (0.35 + 0.65 * absf(sin(_t * (5.0 + i * 1.7) + i * 1.3))) if active else size.y * 0.35
			draw_rect(Rect2(i * w * 2.0, size.y - h, w, h), Color("fff1dc"))

## 液晶の音の棒（試作 eq: 細い段を積んだ棒が32本、上の方は橙）。流している間だけ動く（音の大きさは読まない、飾りの動き）。
class EqBars:
	extends Control
	const COLUMNS := 32
	var active := false:
		set(value):
			if value != active:
				active = value
				set_process(value)
				queue_redraw()
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_process(active)

	func _process(delta: float) -> void:
		_t += delta
		# 点の絵なので、1秒に12回だけ描き直す
		if int(_t * 12.0) != int((_t - delta) * 12.0):
			queue_redraw()

	func _draw() -> void:
		var k := RBMDesktop.K
		var bw := floorf(size.x / COLUMNS) - k
		var levels := int(size.y / (4 * k))
		for i in range(COLUMNS):
			var v := absf(sin(i * 0.9 + 5.0 + _t * 3.1) * 0.6 + sin(i * 0.37 + 1.0 + _t * 1.7) * 0.4) if active else 0.0
			var n := maxi(1, roundi(v * levels))
			for j in range(n):
				var c := Color("e88a3c") if j > levels * 0.7 else Color("7fc45f")
				draw_rect(Rect2(i * (bw + k), size.y - (j + 1) * 4 * k + k, bw, 3 * k), c)
