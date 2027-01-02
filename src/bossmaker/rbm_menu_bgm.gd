class_name RBMMenuBgm
extends Node

## メニューの BGM（2026-12-07。音の専用）。RBMGameRoot の子として1つ置き、今見えている画面に合わせて曲を替える。
## 戦闘の状態・乱数・行動順・保存データには触れない（どの画面が見えているかを読むだけ）。
## - 曲（RBMBgmCatalog.MENU）: タイトル画面「Challengers are asleep.」（作曲 偏頭痛）・ホーム「Everyone is awake now.」・
##   ボス作成「Make it a little meaner.」・挑戦のボス選び「Pick one you can't beat.」・アカウント「Every win is written down.」。
##   どの画面の曲かは track_source（RBMGameRoot.menu_bgm_track()）が決める。
## - 鳴らさない時（空文字）: 起動のロゴ・BGM を聴くページ・戦闘の画面（TEST BATTLE・クリアチェック・挑戦の戦闘と結果。
##   そこではボスの曲＝RBMBattleBgm が鳴る）。
## - 替える時は、今の曲を FADE_OUT 秒で消してから次の曲を FADE_IN 秒で大きくする（2曲を重ねない。調も速さも違うため）。
## - 曲ごとに止めた位置を覚えておき、同じ画面に戻ったら続きから流す（ホーム⇔アカウントを行き来しても頭からにならない）。
## - Music バス（設定の「BGMの音量」）で鳴らす。曲ごとの大きさは RBMBgmCatalog.menu_volume_db()（ボスの曲と同じ基準）。

const NODE_NAME := "MenuBgm"
const FADE_OUT := 0.6
const FADE_IN := 0.8
## 「挑戦する」を押した時に消す長さ（今の画面が閉じる 0.30秒で消えきる。2026-12-16 ユーザー「挑戦ボタン押したらBGMはなし」）。
const FADE_OUT_ENTRY := 0.30
## ゲームを終了する時（テレビの電源が切れる動き。RBMPowerOffFx）に消す長さ
const FADE_OUT_POWER := 0.12
const ScreenClose := preload("res://src/bossmaker/visuals/encounter/rbm_screen_close.gd")
## 小さくし始める・大きくし始める所の音量（0 にすると -inf dB になるので、聞こえない程度の小さな値）。
const SILENT := 0.0001

## 鳴らす曲の id（RBMBgmCatalog.MENU の id。鳴らさないなら空文字）を返す Callable。
var track_source: Callable
var player: AudioStreamPlayer
## 電源が切れる動きの間（RBMGameRoot._on_quit_confirmed）
var powering_off := false
## 鳴らしている曲（消している途中も含む）。鳴らしていなければ空文字。
var _track := ""
## 画面が替わる演出の間（hold）: 今の曲を _hold_fade 秒で消し、release() まで次の曲を始めない。
var _held := false
var _hold_fade := 0.0
var _fade_in := FADE_IN
## release_after で待っている残りの秒（0 以下 = 待っていない）と、待ち始めた時の画面の曲
var _release_in := 0.0
var _release_track := ""
## 0〜1。曲の音量の倍率（消す・大きくするのに使う）。
var _gain := 0.0
var _base_db := 0.0
var _positions := {}
var _streams := {}

func _ready() -> void:
	name = NODE_NAME
	player = AudioStreamPlayer.new()
	player.name = "MenuBgmPlayer"
	player.bus = RBMBattleBgm.ensure_bus()
	add_child(player)

## 今の画面で鳴らす曲の id（鳴らさないなら空文字）。
func wanted_track() -> String:
	if not track_source.is_valid():
		return ""
	var id := str(track_source.call())
	return id if RBMBgmCatalog.menu_ids().has(id) else ""

## 鳴らしている曲の id（消している途中も含む。鳴らしていなければ空文字）。
func current_track() -> String:
	return _track if player != null and player.playing else ""

## 曲が聞こえているか（消し終わる前も含む）。設定の画面が、BGM の音量を変えた時に試聴の曲を流すかを決めるのに使う。
func is_audible() -> bool:
	return not current_track().is_empty()

## 画面が替わる演出の始まり（RBMGameRoot の「挑戦」「ボス作成」）: 今の曲を fade_seconds 秒で消し、release() まで何も始めない。
func hold(fade_seconds: float) -> void:
	_held = true
	_hold_fade = fade_seconds
	_release_in = 0.0

## 次の曲を fade_in 秒で大きくしながら始めてよい。
func release(fade_in: float = FADE_IN) -> void:
	_release_in = 0.0
	if _held:
		_held = false
		_fade_in = fade_in

## seconds 秒たったら release() する（鳴っている音楽が終わるのを待つ）。その前に別の曲の画面へ移ったら、すぐ release() する。
func release_after(seconds: float) -> void:
	_release_in = seconds
	_release_track = wanted_track()
	if seconds <= 0.0:
		release()

func is_held() -> bool:
	return _held

## その曲の、次に流し始める位置（秒）。
func resume_position(id: String) -> float:
	return float(_positions.get(id, 0.0))

func _process(delta: float) -> void:
	if player == null:
		return
	if _release_in > 0.0:
		_release_in -= delta
		if _release_in <= 0.0 or wanted_track() != _release_track:
			release()
	var wanted := "" if _held else wanted_track()
	if player.playing:
		if wanted != _track:
			_gain -= delta / (_hold_fade if _hold_fade > 0.0 else FADE_OUT_POWER if powering_off else (FADE_OUT_ENTRY if ScreenClose.active_count(get_tree()) > 0 else FADE_OUT))
			if _gain > 0.0:
				_apply_gain()
				return
			_stop_current()
		else:
			_hold_fade = 0.0
			if _gain < 1.0:
				_gain = minf(1.0, _gain + delta / _fade_in)
				_apply_gain()
				if _gain >= 1.0:
					_fade_in = FADE_IN  # 次からの曲の替わりは、いつもの長さ
			return
	if wanted.is_empty():
		_track = ""
		return
	_start(wanted)

func _start(id: String) -> void:
	var stream := _stream(id)
	if stream == null:
		_track = ""
		return
	_track = id
	_base_db = RBMBgmCatalog.menu_volume_db(id)
	_gain = SILENT
	player.stream = stream
	_apply_gain()
	var at := resume_position(id)
	player.play(at if at < stream.get_length() - 0.05 else 0.0)

func _stop_current() -> void:
	if not _track.is_empty():
		_positions[_track] = player.get_playback_position()
	player.stop()
	_track = ""
	_gain = 0.0
	_hold_fade = 0.0

func _apply_gain() -> void:
	player.volume_db = _base_db + linear_to_db(maxf(_gain, SILENT))

func _stream(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = RBMBossBgm.load_stream(RBMBgmCatalog.menu_path(id))
	return _streams[id]

func _exit_tree() -> void:
	if player != null:
		player.stop()
