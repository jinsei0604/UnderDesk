class_name RBMBgmCatalog
extends RefCounted

## ゲームの全部の曲の一覧（2026-12-07。音の専用）: メニューの5曲（タイトル画面を含む）と、ボス15体の曲（覚醒のあるボスは覚醒前・覚醒後の2曲）。
## メニューの BGM（RBMMenuBgm）と、ホームの「BGM」で開く曲を聴くページ（RBMMusicRoom）が読む。戦闘・保存データには触れない。
## 曲はユーザーがデスクトップの MC_BGM で決めた MIDI を GeneralUser GS で鳴らして書き出した物（prototypes/bgm_all_2026-11-23/
## render_game.mjs）。どの曲も「前奏 → 本体」で、最後まで行くと loop_offset（本体の頭＝5小節目）へ戻る（前奏は最初の1回だけ）。
## ただしタイトル画面の曲（2026-12-07 追加）は、ユーザーが送ってくれた別の作曲者の曲（題・作曲者はユーザーの指定。曲の終わりで
## 自然に消えて頭へ戻る作りなので、loop_offset は音の出だし＝0.67秒。前奏4小節の決まりには当てはまらない）。
## 題（2026-12-07 にユーザーと付け直した。元の案は MC_BGM の説明.txt）: どの曲も「Challengers are asleep.」と同じ形の英語の短い文
## （どの言語でもその文のまま。覚醒後の題は覚醒前の題の続き・ひっくり返し）。ただし狼・騎士・朽ちた機械武者は漢字2文字（機械武者は
## 覚醒前と覚醒後で対）で、英語の画面では翻訳表（localization/ui_strings.csv）のボスに合わせた英語の題。
## ボスの曲のファイルと音量は RBMBossBgm の決まりのまま。

const MENU_ROOT := "res://assets_bossmaker/audio/bgm/menu/"
## メニューの曲: [id, ファイル, 題, 流れる画面, 曲全体の大きさ(LUFS。ffmpeg ebur128 の I), 作曲者（書く曲だけ。BGM を聴くページに出す）]
const MENU := [
	["title", "menu_title.ogg", "Challengers are asleep.", "タイトル画面", -19.9, "偏頭痛"],
	["home", "menu_home.ogg", "Everyone is awake now.", "ホーム", -14.4],
	["creator", "menu_creator.ogg", "Make it a little meaner.", "ボス作成の画面", -13.1],
	["challenge", "menu_challenge.ogg", "Pick one you can't beat.", "挑戦のボス選び", -15.4],
	["account", "menu_account.ogg", "Every win is written down.", "アカウント", -17.9],
]
## ボスの曲の題: 外見のID → [覚醒前（覚醒の無いボスはこの1曲）, 覚醒後]。並びは BGM を聴くページの並び（RBMCreatorAppearanceCatalog と同じ）。
const BOSS_TITLES := {
	"appearance_slime": ["It's only a slime."],
	"appearance_wolf": ["蒼牙"],
	"appearance_knight": ["鉄律"],
	"appearance_dragon": ["The sky belongs to it.", "Now the sky is falling."],
	"appearance_ghost": ["Nobody is there."],
	"appearance_golem": ["The stone remembers."],
	"appearance_musha": ["錆鞘", "墨刃"],
	"appearance_astronaut": ["The radio is still on.", "Gravity let go."],
	"appearance_gentleman": ["A gentleman never hurries.", "His eyes are red now."],
	"appearance_plush": ["Someone loved it once.", "It still wants a hug."],
	"appearance_hero_boss": ["The city calls for a hero.", "No one is coming to save you."],
	"appearance_lion": ["Kneel, and it may spare you.", "It spares no one now."],
	"appearance_flower": ["A white flower for the chapel.", "It blooms where you fall."],
	"appearance_lava": ["The furnace never sleeps.", "Everything melts eventually."],
	"appearance_clock": ["Dinner is served on time.", "This is the last course."],
}

## 英語の文の題の日本語の訳（2026-12-07 ユーザーが案B を選んだ: 日本語の画面では、BGM を聴くページの「再生中」の欄で
## 英語の題の下に小さく添える。一覧の題は英語のまま。英語の画面では出さない）。漢字の題（狼・騎士・機械武者）には無い。
const TITLE_MEANINGS := {
	"Challengers are asleep.": "挑戦者たちは眠っている。",
	"Everyone is awake now.": "みんな、目を覚ました。",
	"Make it a little meaner.": "もう少し、意地悪に。",
	"Pick one you can't beat.": "勝てない相手を選べ。",
	"Every win is written down.": "勝利は、すべて記される。",
	"It's only a slime.": "ただのスライムだよ。",
	"The sky belongs to it.": "空は、あれのもの。",
	"Now the sky is falling.": "いま、空が落ちてくる。",
	"Nobody is there.": "そこには、誰もいない。",
	"The stone remembers.": "石は覚えている。",
	"The radio is still on.": "無線は、まだ生きている。",
	"Gravity let go.": "重力が、手を放した。",
	"A gentleman never hurries.": "紳士は、急がない。",
	"His eyes are red now.": "その眼は、もう紅い。",
	"Someone loved it once.": "かつて、誰かに愛されていた。",
	"It still wants a hug.": "まだ、抱きしめてほしい。",
	"The city calls for a hero.": "街が、ヒーローを呼んでいる。",
	"No one is coming to save you.": "助けは来ない。",
	"Kneel, and it may spare you.": "ひざまずけば、見逃されるかもしれない。",
	"It spares no one now.": "もう、誰も見逃さない。",
	"A white flower for the chapel.": "聖堂に、白い花を。",
	"It blooms where you fall.": "倒れた場所に、咲く。",
	"The furnace never sleeps.": "炉は眠らない。",
	"Everything melts eventually.": "いずれ、すべて溶ける。",
	"Dinner is served on time.": "晩餐は、定刻どおりに。",
	"This is the last course.": "最後の一皿でございます。",
}

## 曲の長さ（秒。bgm/ からのパス → 長さ）。BGM を聴くページは開く時にこの値で長さを出す（30曲のファイルを開くたびに読むと
## 約0.17秒止まるため。曲は押した時に1曲だけ読む）。曲を差し替えたら書き直す（test_rbm_menu_bgm がファイルの長さと比べる）。
const LENGTHS := {
	"menu/menu_title.ogg": 65.75, "menu/menu_home.ogg": 86.4, "menu/menu_creator.ogg": 77.142834, "menu/menu_challenge.ogg": 82.758571, "menu/menu_account.ogg": 119.999955,
	"slime/slime_normal.ogg": 76.36356, "wolf/wolf_normal.ogg": 71.999932, "knight/knight_normal.ogg": 76.36356,
	"dragon/dragon_normal.ogg": 60.0, "dragon/dragon_awakened.ogg": 60.000023, "ghost/ghost_normal.ogg": 74.117574,
	"golem/golem_normal.ogg": 68.181746, "musha/musha_normal.ogg": 71.999932, "musha/musha_awakened.ogg": 64.615306,
	"astronaut/astronaut_normal.ogg": 84.0, "astronaut/astronaut_awakened.ogg": 73.04356,
	"gentleman/gentleman_normal.ogg": 116.129025, "gentleman/gentleman_awakened.ogg": 102.857052,
	"plush/plush_normal.ogg": 94.736893, "plush/plush_awakened.ogg": 85.714308,
	"hero_boss/hero_boss_normal.ogg": 81.29034, "hero_boss/hero_boss_awakened.ogg": 78.75,
	"lion/lion_normal.ogg": 71.999932, "lion/lion_awakened.ogg": 64.615306,
	"flower/flower_normal.ogg": 89.999955, "flower/flower_awakened.ogg": 78.75,
	"lava/lava_normal.ogg": 73.04356, "lava/lava_awakened.ogg": 66.315828,
	"clock/clock_normal.ogg": 104.347914, "clock/clock_awakened.ogg": 94.736893,
}

## path（res:// の曲）の長さ（秒）。表に無い曲だけファイルを読んで測る。
static func length_of(path: String) -> float:
	var key := path.trim_prefix(RBMBossBgm.ROOT)
	if LENGTHS.has(key):
		return float(LENGTHS[key])
	var stream := RBMBossBgm.load_stream(path)
	return stream.get_length() if stream != null else 0.0

static func menu_ids() -> Array[String]:
	var out: Array[String] = []
	for row in MENU:
		out.append(str(row[0]))
	return out

static func _menu_row(id: String) -> Array:
	for row in MENU:
		if str(row[0]) == id:
			return row
	return []

static func menu_path(id: String) -> String:
	var row := _menu_row(id)
	return MENU_ROOT + str(row[1]) if not row.is_empty() else ""

## メニューの曲を鳴らす音量の調整（dB）。ボスの曲と同じ基準（REFERENCE_LUFS にそろえ、ALL_DB を足す）。
static func menu_volume_db(id: String) -> float:
	var row := _menu_row(id)
	if row.is_empty():
		return RBMBossBgm.ALL_DB
	return RBMBossBgm.REFERENCE_LUFS - float(row[4]) + RBMBossBgm.ALL_DB

## BGM を聴くページに並べる曲（メニューの5曲 → ボスの曲）。体験版は体験版のボス（RBMEdition.allows_appearance）の曲だけ。
## 1曲: {key, kind("menu"|"boss"), title（翻訳前の題）, caption（翻訳前の画面の名前かボスの名前）, path, volume_db,
##       appearance（ボスの外見のID）, asset（一覧に出す絵の ID。覚醒後は覚醒後の絵）, awakened, length（秒。LENGTHS）,
##       composer（作曲者。書かない曲は空文字）, meaning（英語の題の日本語の訳。TITLE_MEANINGS。無ければ空文字）}
static func tracks(demo: bool = RBMEdition.is_demo()) -> Array[Dictionary]:
	# 作るのに 7〜10ms かかる（ボスごとに曲のファイルがあるかを調べる）ので、版ごとに1回だけ作って写しを返す
	if not _tracks_cache.has(demo):
		_tracks_cache[demo] = _make_tracks(demo)
	var copy: Array[Dictionary] = []
	for t in _tracks_cache[demo]:
		copy.append((t as Dictionary).duplicate())
	return copy

static var _tracks_cache := {}

static func _make_tracks(demo: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in MENU:
		var id := str(row[0])
		out.append({"key": "menu_" + id, "kind": "menu", "title": str(row[2]), "caption": str(row[3]), "path": menu_path(id),
			"volume_db": menu_volume_db(id), "appearance": "", "asset": "", "awakened": false, "length": length_of(menu_path(id)),
			"composer": str(row[5]) if row.size() > 5 else "", "meaning": str(TITLE_MEANINGS.get(str(row[2]), ""))})
	for entry in RBMCreatorAppearanceCatalog.all():
		var appearance := str(entry.get("id", ""))
		if demo and not RBMEdition.DEMO_APPEARANCES.has(appearance):
			continue
		var titles: Array = BOSS_TITLES.get(appearance, [])
		var boss_id := RBMVisualAssets.boss_asset(appearance)
		if titles.is_empty() or boss_id.is_empty():
			continue
		var normal_path := RBMBossBgm.path_for(boss_id, false)
		if normal_path.is_empty():
			continue
		out.append(_boss_track(appearance, boss_id, str(titles[0]), str(entry.get("name", "")), normal_path, false))
		var awakened_path := RBMBossBgm.path_for(boss_id, true)
		if titles.size() > 1 and awakened_path != normal_path:
			out.append(_boss_track(appearance, boss_id, str(titles[1]), str(entry.get("name", "")), awakened_path, true))
	return out

static func _boss_track(appearance: String, boss_id: String, title: String, boss_name: String, path: String, awakened: bool) -> Dictionary:
	var asset := boss_id
	if awakened and RBMVisualAssets.known(boss_id + RBMVisualAssets.AWAKENED_SUFFIX):
		asset = boss_id + RBMVisualAssets.AWAKENED_SUFFIX
	return {"key": "%s_%s" % [boss_id, RBMBossBgm.state_name(awakened)], "kind": "boss", "title": title, "caption": boss_name, "path": path,
		"volume_db": RBMBossBgm.volume_db(boss_id, awakened), "appearance": appearance, "asset": asset, "awakened": awakened, "length": length_of(path),
		"composer": "", "meaning": str(TITLE_MEANINGS.get(title, ""))}

## 曲の長さ（秒）を「1:26」の形に。
static func time_text(seconds: float) -> String:
	var s := maxi(0, int(floor(seconds)))
	return "%d:%02d" % [s / 60, s % 60]
