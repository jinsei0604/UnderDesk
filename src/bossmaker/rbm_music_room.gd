class_name RBMMusicRoom
extends Control

## BGM を聴くページ（2026-12-07、ユーザーの依頼）。ホーム右上の「BGM」で開く。ゲームの全部の曲（RBMBgmCatalog: メニュー4曲・
## ボスの曲）を、題（MC_BGM の説明.txt の題）を付けて並べ、選んだ曲を流す。表示と音だけで、戦闘・保存データには触れない。
## - 開いた時は何も流さない（メニューの BGM も止まる。ユーザー「そのページにとんだらBGMはなしでいい」。RBMGameRoot.menu_bgm_track()）。
## - 曲を押すとその曲を頭から流す（ゲームの中と同じく、最後まで行くと本体の頭へ戻ってくり返す）。流している曲を押すと一時停止・再開。
## - 右の「再生中」に、ボスの絵（覚醒後の曲は覚醒後の絵）・題・ボスの名前か流れる画面・今の位置と長さ・前の曲／一時停止／次の曲。
## - 体験版は体験版のボス（竜・スライム・幽霊・機械武者）の曲とメニューの曲だけ（製品版の曲は並べない）。
## - 見た目は挑戦・アカウントの画面と同じ部品（RBMMenuUi・RBMChallengeListStyle）。Esc か「戻る」で閉じる。
## - 重さ（PERFORMANCE.md §1「画面の作成で止まる時間」）: 曲の長さは RBMBgmCatalog.LENGTHS（開く時に曲を読まない。押した曲だけ読む）。
##   ホームを出している間（warm_when）に、絵の切り出しを裏で作り（RBMResultScreenKit）、行を1フレームに少しずつ作っておく。
##   作った画面は閉じても残し、次に開く時は出すだけ（言語・体験版が変わった時だけ作り直す）。

signal closed

const S := preload("res://src/bossmaker/challenge/rbm_challenge_list_style.gd")
const M := preload("res://src/bossmaker/challenge/rbm_menu_ui.gd")
const LIST_RECT := Rect2(40, 96, 768, 600)
const ROW_SIZE := Vector2(752, 56)
const PANEL_RECT := Rect2(832, 96, 408, 600)
const ART_SIZE := Vector2(360, 210)
## 「再生中」の欄の題の位置（2行まで入る高さ。下にそろえる）。絵の箱（48〜258）の下。
const TITLE_TOP := 262.0
const TITLE_H := 66.0
const THUMB := 44.0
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
var _last_kind := ""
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
var _note: NoteIcon
var _bar_fill: ColorRect
var _time_label: Label
var _length_label: Label
var _prev_button: Button
var _play_button: Button
var _next_button: Button

func _ready() -> void:
	name = "MusicRoom"
	set_meta("world_skip", true)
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
	player.play()
	_refresh_rows()
	_refresh_now_playing()

func toggle_pause() -> void:
	if current < 0:
		if not tracks.is_empty():
			select(0)
		return
	paused = not paused
	player.stream_paused = paused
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
	_refresh_rows()

## 今流している曲の key（一時停止中も含む。何も流していなければ空文字）。
func current_key() -> String:
	return str(tracks[current].get("key", "")) if current >= 0 and current < tracks.size() else ""

func is_playing() -> bool:
	return current >= 0 and not paused and player != null and player.playing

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
		_bar_fill.size.x = (PANEL_RECT.size.x - 48.0) * clampf(at / length, 0.0, 1.0)
		_time_label.text = RBMBgmCatalog.time_text(at)
	for i in range(_rows.size()):
		var bars := _rows[i].get_node_or_null("PlayingBars") as PlayingBars
		if bars != null:
			bars.active = i == current and not paused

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
		for t in RBMBgmCatalog.tracks():
			var asset := str(t.get("asset", ""))
			if not asset.is_empty():
				_warm_assets.append(asset)
				KIT.request_fitted(asset, _thumb_fit())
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
		if not S.has_fitted_sprite(asset, _thumb_fit()):
			return false
	return true

func _thumb_fit() -> Vector2:
	return Vector2(THUMB - 6, THUMB - 6)

func _art_fit() -> Vector2:
	return ART_SIZE - Vector2(24, 20)

func _start_build() -> void:
	tracks = RBMBgmCatalog.tracks()
	_built_for = _signature()
	for c in get_children():
		if c != player:
			remove_child(c)
			c.queue_free()
	_rows.clear()
	_rows_left.clear()
	_last_kind = ""
	_content = Control.new()
	_content.name = "Content"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	M.add_backdrop(_content, "MusicRoomBackdrop")
	var back := Button.new()
	back.name = "MusicRoomBackButton"
	back.pressed.connect(close)
	M.header(_content, back, tr("戻る"), tr("BGM"), tr("%d 曲") % tracks.size(), "MusicRoomTitleLabel", "MusicRoomCountLabel")
	_scroll = ScrollContainer.new()
	_scroll.name = "MusicRoomList"
	_scroll.position = LIST_RECT.position
	_scroll.size = LIST_RECT.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(_scroll)
	S.style_scrollbar(_scroll.get_v_scroll_bar())
	_rows_box = VBoxContainer.new()
	_rows_box.name = "MusicRoomRows"
	_rows_box.custom_minimum_size = Vector2(ROW_SIZE.x, 0)
	_rows_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_rows_box)
	_now_title = null
	for i in range(tracks.size()):
		_rows_left.append(i)

## i 番目の行を並べる（種類が変わる所に見出し）。文字の組み立て（日本語は1つ0.3〜1.2ms）もここで済ませ、出した瞬間に重ねない。
func _add_row(i: int) -> void:
	var t: Dictionary = tracks[i]
	var kind := str(t.get("kind", ""))
	if kind != _last_kind:
		var first := _last_kind.is_empty()
		_last_kind = kind
		var head := Control.new()
		head.name = "Section_" + kind
		head.custom_minimum_size = Vector2(ROW_SIZE.x, 40 if first else 48)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rows_box.add_child(head)
		M.section(head, tr("メニューの曲") if kind == "menu" else tr("ボスの曲"), Vector2(2, 8 if first else 16), "SectionLabel")
	var row := _row(i, t)
	_rows_box.add_child(row)
	_rows.append(row)
	for l in row.find_children("*", "Label", true, false):
		(l as Label).get_minimum_size()

func _row(i: int, t: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Track_" + str(t.get("key", i))
	b.custom_minimum_size = ROW_SIZE
	b.focus_mode = Control.FOCUS_ALL
	M.card_styles(b, false)
	b.set_meta("lit", false)
	b.pressed.connect(select.bind(i))
	var num := S.label(b, "%02d" % (i + 1), Rect2(12, 0, 30, ROW_SIZE.y), 14, S.DIM, "NumberLabel")
	num.add_theme_font_override("font", S.number_font())
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var thumb := Panel.new()
	thumb.name = "Thumb"
	thumb.position = Vector2(46, (ROW_SIZE.y - THUMB) * 0.5)
	thumb.size = Vector2(THUMB, THUMB)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_theme_stylebox_override("panel", S.box(S.INSET, Color(S.CARD_EDGE, 0.8)))
	b.add_child(thumb)
	var asset := str(t.get("asset", ""))
	if not asset.is_empty():
		var tex := TextureRect.new()
		tex.name = "Sprite"
		tex.texture = S.fitted_sprite(asset, _thumb_fit())
		tex.position = Vector2(3, 3)
		tex.size = Vector2(THUMB - 6, THUMB - 6)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.add_child(tex)
	else:
		var note := NoteIcon.new()
		note.name = "Note"
		note.position = Vector2(8, 8)
		note.size = Vector2(THUMB - 16, THUMB - 16)
		note.color = S.ACCENT_SOFT
		thumb.add_child(note)
	var title := S.label(b, tr(str(t.get("title", ""))), Rect2(104, 7, 470, 24), 17, S.TEXT, "TitleLabel")
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# ボスの名前（流れる画面）と「覚醒後」の札は1行に並べる（札は名前の後ろに同じ間隔で。並べるのは HBox に任せる）
	var line := HBoxContainer.new()
	line.name = "CaptionLine"
	line.position = Vector2(104, 30)
	line.size = Vector2(470, 20)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	b.add_child(line)
	var caption := S.label(line, tr(str(t.get("caption", ""))), Rect2(0, 0, 0, 20), 12, S.MUTED, "CaptionLabel")
	if bool(t.get("awakened", false)):
		var tag := M.tag(line, tr("覚醒後"), Vector2.ZERO, S.HARD, S.HARD_EDGE, Color(S.INSET, 0.9), false, "AwakenedTag")
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 作曲者を書く曲（タイトル画面の曲）は、流れる画面の後ろに「作曲：名前」
	var credit_text := _credit(t)
	if not credit_text.is_empty():
		S.label(line, credit_text, Rect2(0, 0, 0, 20), 12, S.SILVER, "ComposerLabel")
	var bars := PlayingBars.new()
	bars.name = "PlayingBars"
	bars.position = Vector2(ROW_SIZE.x - 108, (ROW_SIZE.y - 18) * 0.5)
	bars.size = Vector2(22, 18)
	b.add_child(bars)
	var length := S.label(b, RBMBgmCatalog.time_text(_length_of(i)), Rect2(ROW_SIZE.x - 76, 0, 60, ROW_SIZE.y), 14, S.MUTED, "LengthLabel")
	length.add_theme_font_override("font", S.number_font())
	length.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	length.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	M.accessible_name(b, ("%s %s %s" % [title.text, caption.text, credit_text]).strip_edges())
	return b

## 英語の題の日本語の訳（日本語の画面だけ出す。英語の画面・漢字の題では空文字）。
func _meaning(t: Dictionary) -> String:
	return str(t.get("meaning", "")) if RBMLocale.current_locale() == "ja" else ""

## 流れる画面（ボスの名前）の行の上端。題の訳を出す時はその下。
func _sub_top(with_meaning: bool) -> float:
	return TITLE_TOP + TITLE_H + (28.0 if with_meaning else 4.0)

## 「作曲：名前」（作曲者を書く曲だけ。書かない曲は空文字）。
func _credit(t: Dictionary) -> String:
	var composer := str(t.get("composer", ""))
	return "" if composer.is_empty() else tr("作曲：%s") % composer

## 行の見た目（流している行だけ光らせる）。見た目を変えるのは状態が変わった行だけ（上書きを付け直すと、行の中の文字の
## 組み立てが全部やり直しになり、29行で数十ms止まる）。
func _refresh_rows() -> void:
	for i in range(_rows.size()):
		var b := _rows[i]
		var lit := i == current
		if not b.has_meta("lit") or bool(b.get_meta("lit")) != lit:
			b.set_meta("lit", lit)
			b.begin_bulk_theme_override()
			M.card_styles(b, lit)
			b.end_bulk_theme_override()
			var title := b.get_node_or_null("TitleLabel") as Label
			if title != null:
				title.add_theme_color_override("font_color", S.EMPHASIS if lit else S.TEXT)
		var bars := b.get_node_or_null("PlayingBars") as PlayingBars
		if bars != null:
			bars.visible = i == current
			bars.active = i == current and not paused

func _build_now_playing() -> void:
	var panel := Panel.new()
	panel.name = "NowPlayingPanel"
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", S.box(Color("0d151b", 0.96), Color(S.ACCENT_SOFT, 0.9)))
	_content.add_child(panel)
	S.corner_marks(panel, Rect2(Vector2.ZERO, PANEL_RECT.size), S.ACCENT_SOFT)
	KIT.vgradient(panel, Rect2(0, 0, PANEL_RECT.size.x, 90), Color(S.ACCENT_SOFT, 0.16), Color(S.ACCENT_SOFT, 0.0))
	var w := PANEL_RECT.size.x - 48.0
	_now_caption = S.label(panel, "", Rect2(24, 18, w, 22), 13, S.MUTED, "NowPlayingCaption")
	var art_box := Panel.new()
	art_box.name = "ArtBox"
	art_box.position = Vector2(24, 48)
	art_box.size = ART_SIZE
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_box.add_theme_stylebox_override("panel", S.box(S.INSET, Color(S.CARD_EDGE, 0.8)))
	panel.add_child(art_box)
	KIT.floor_shadow(art_box, Rect2(ART_SIZE.x * 0.2, ART_SIZE.y - 30, ART_SIZE.x * 0.6, 22))
	_art = TextureRect.new()
	_art.name = "Art"
	_art.position = Vector2(12, 10)
	_art.size = ART_SIZE - Vector2(24, 20)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_box.add_child(_art)
	_note = NoteIcon.new()
	_note.name = "ArtNote"
	_note.size = Vector2(96, 96)
	_note.position = (ART_SIZE - _note.size) * 0.5
	_note.color = Color(S.ACCENT_SOFT, 0.9)
	art_box.add_child(_note)
	# 題（2行まで。下にそろえる）→ 日本語の画面なら題の訳 → 流れる画面かボスの名前
	_now_title = S.label(panel, "", Rect2(24, TITLE_TOP, w, TITLE_H), 24, S.TEXT, "NowPlayingTitle")
	_now_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_now_title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_now_meaning = S.label(panel, "", Rect2(24, TITLE_TOP + TITLE_H + 2, w, 20), 14, S.SILVER, "NowPlayingMeaning")
	_now_meaning.clip_text = true
	_now_meaning.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_now_sub = S.label(panel, "", Rect2(24, _sub_top(false), w, 22), 14, S.MUTED, "NowPlayingSub")
	S.rect(panel, Rect2(24, 390, w, 6), S.INSET, "ProgressTrack")
	_bar_fill = S.rect(panel, Rect2(24, 390, 0, 6), S.ACCENT_SOFT, "ProgressFill")
	_time_label = S.label(panel, "", Rect2(24, 402, 120, 22), 14, S.SILVER, "TimeLabel")
	_time_label.add_theme_font_override("font", S.number_font())
	_length_label = S.label(panel, "", Rect2(24 + w - 120, 402, 120, 22), 14, S.MUTED, "LengthLabel")
	_length_label.add_theme_font_override("font", S.number_font())
	_length_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var bw := (w - 16.0) / 3.0
	_prev_button = _control_button(panel, Rect2(24, 444, bw, 46), "PreviousTrackButton", func(): next_track(-1))
	_play_button = _control_button(panel, Rect2(24 + bw + 8, 444, bw, 46), "PlayPauseButton", toggle_pause)
	_next_button = _control_button(panel, Rect2(24 + (bw + 8) * 2, 444, bw, 46), "NextTrackButton", func(): next_track(1))
	S.button_style(_play_button, true)
	var hint := S.label(panel, tr("どの曲も、ゲームの中と同じところでくり返します。"), Rect2(24, 510, w, 40), 13, S.DIM, "LoopHint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if RBMEdition.is_demo():
		var demo := S.label(panel, tr("製品版では、すべてのボスの曲を聴けます。"), Rect2(24, 548, w, 40), 13, S.GOLD, "DemoNote")
		demo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refresh_now_playing()

func _control_button(parent: Control, rect: Rect2, node_name: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 15)
	S.button_style(b)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

func _refresh_now_playing() -> void:
	if not is_instance_valid(_now_title):
		return
	_prev_button.text = tr("前の曲")
	_next_button.text = tr("次の曲")
	_play_button.text = tr("再生") if current < 0 or paused else tr("一時停止")
	if current < 0:
		_now_caption.text = tr("曲を選んでください")
		_now_title.text = ""
		_now_meaning.text = ""
		_now_meaning.visible = false
		_now_sub.text = ""
		_art.texture = null
		_note.visible = true
		_bar_fill.size.x = 0.0
		_time_label.text = ""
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
	var asset := str(t.get("asset", ""))
	_art.texture = S.fitted_sprite(asset, _art_fit()) if not asset.is_empty() else null
	_note.visible = asset.is_empty()
	_length_label.text = RBMBgmCatalog.time_text(_length_of(current))
	_time_label.text = RBMBgmCatalog.time_text(_position())
	_bar_fill.size.x = (PANEL_RECT.size.x - 48.0) * clampf(_position() / maxf(0.001, _length_of(current)), 0.0, 1.0)

# --- 小さな絵 -------------------------------------------------------------------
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
			draw_rect(Rect2(i * w * 2.0, size.y - h, w, h), Color("43efff") if active else Color("5d6f76"))
