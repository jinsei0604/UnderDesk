# BGM（ボス専用の戦闘の曲・メニューの曲）

このフォルダは、ゲームの曲を置く場所です。ボスの曲はボスごとのフォルダ（フォルダ名は boss_id。`RBMVisualAssets.APPEARANCES` の値。戦闘背景の `assets_bossmaker/battle/backgrounds/` と同じ名前）、メニューの曲は `menu/` です。

2026-12-07: ユーザーがデスクトップの `MC_BGM` で決めた曲（全15ボス・メニュー4画面、29曲）に入れ替えました。どの曲も Claude が作った MIDI を GeneralUser GS v2.0.3（FluidSynth）で鳴らして書き出した物です（書き出しの道具は `prototypes/bgm_all_2026-11-23/render_game.mjs`、Git の外）。ユーザーが Waveform で仕上げた版ができたら、同じ名前のファイルに差し替えます（下の「曲を差し替える時」）。

2026-12-07: タイトル画面（宇宙飛行士がパソコンを操作している部屋）の曲を足しました（30曲）。この曲だけは別の作曲者（偏頭痛さん）の曲で、ユーザーが送ってくれた音源（m4a）を Ogg Vorbis（q6）に変換した物です。題「Challengers are asleep.」と作曲者はユーザーの指定。変換の時に、曲の後ろの無音（約0.8秒）を切り、全体を -1dB（音割れの余裕）、元のファイルの付加情報（タグ）は入れていません。曲の終わりで自然に消えて頭へ戻る作りなので、ループの戻り先は音の出だし（0.67秒。その前は無音）です。

| フォルダ | 流す所 | 曲（題） | ♩・小節 | 長さ | 曲の大きさ → 曲ごとの調整（＋全体の調整 -3dB） | ループの戻り先（＝前奏4小節） |
|---|---|---|---|---|---|---|
| `menu/` | タイトル画面（START まで） | `menu_title.ogg`（Challengers are asleep.／作曲 偏頭痛） | （前奏4小節の作りではない） | 1:05 | -19.9 LUFS → -4.1dB（実際は -7.1dB） | 0.670 秒（音の出だし） |
|  | ホーム | `menu_home.ogg`（Everyone is awake now.） | ♩100・1小節＝4分音符4つ | 1:26 | -14.4 LUFS → -9.6dB（実際は -12.6dB） | 9.600 秒 |
|  | ボス作成の画面 | `menu_creator.ogg`（Make it a little meaner.） | ♩112・1小節＝4分音符4つ | 1:17 | -13.1 LUFS → -10.9dB（実際は -13.9dB） | 8.571 秒 |
|  | 挑戦のボス選び | `menu_challenge.ogg`（Pick one you can't beat.） | ♩116・1小節＝4分音符4つ | 1:22 | -15.4 LUFS → -8.6dB（実際は -11.6dB） | 8.276 秒 |
|  | アカウント | `menu_account.ogg`（Every win is written down.） | ♩72・1小節＝4分音符4つ | 1:59 | -17.9 LUFS → -6.1dB（実際は -9.1dB） | 13.333 秒 |
| `slime/` | スライム（覚醒なし） | `slime_normal.ogg`（It's only a slime.） | ♩132・1小節＝4分音符4つ | 1:16 | -16.1 LUFS → -7.9dB（実際は -10.9dB） | 7.273 秒 |
| `wolf/` | 狼（覚醒なし） | `wolf_normal.ogg`（蒼牙／英語 Azure Fang） | ♩140・1小節＝4分音符4つ | 1:11 | -15.5 LUFS → -8.5dB（実際は -11.5dB） | 6.857 秒 |
| `knight/` | 騎士（覚醒なし） | `knight_normal.ogg`（鉄律／英語 Iron Creed） | ♩132・1小節＝4分音符4つ | 1:16 | -16.7 LUFS → -7.3dB（実際は -10.3dB） | 7.273 秒 |
| `dragon/` | 竜（覚醒前） | `dragon_normal.ogg`（The sky belongs to it.） | ♩150・1小節＝4分音符3つ | 1:00 | -15.2 LUFS → -8.8dB（実際は -11.8dB） | 4.800 秒 |
| | 竜（覚醒後） | `dragon_awakened.ogg`（Now the sky is falling.） | ♩168・1小節＝4分音符4つ | 1:00 | -14.4 LUFS → -9.6dB（実際は -12.6dB） | 5.714 秒 |
| `ghost/` | 幽霊（覚醒なし） | `ghost_normal.ogg`（Nobody is there.） | ♩136・1小節＝4分音符4つ | 1:14 | -13.9 LUFS → -10.1dB（実際は -13.1dB） | 7.059 秒 |
| `golem/` | ゴーレム（覚醒なし） | `golem_normal.ogg`（The stone remembers.） | ♩132・1小節＝4分音符3つ | 1:08 | -15.7 LUFS → -8.3dB（実際は -11.3dB） | 5.455 秒 |
| `musha/` | 朽ちた機械武者（覚醒前） | `musha_normal.ogg`（錆鞘／英語 Sheathed in Rust） | ♩140・1小節＝4分音符4つ | 1:11 | -17.4 LUFS → -6.6dB（実際は -9.6dB） | 6.857 秒 |
| | 朽ちた機械武者（覚醒後） | `musha_awakened.ogg`（墨刃／英語 Drawn in Ink） | ♩156・1小節＝4分音符4つ | 1:04 | -14.9 LUFS → -9.1dB（実際は -12.1dB） | 6.154 秒 |
| `astronaut/` | 宇宙飛行士（覚醒前） | `astronaut_normal.ogg`（The radio is still on.） | ♩120・1小節＝4分音符4つ | 1:24 | -14.6 LUFS → -9.4dB（実際は -12.4dB） | 8.000 秒 |
| | 宇宙飛行士（覚醒後） | `astronaut_awakened.ogg`（Gravity let go.） | ♩138・1小節＝4分音符4つ | 1:13 | -15.0 LUFS → -9.0dB（実際は -12.0dB） | 6.957 秒 |
| `gentleman/` | 異形紳士（覚醒前） | `gentleman_normal.ogg`（A gentleman never hurries.） | ♩124・1小節＝4分音符4つ | 1:56 | -15.5 LUFS → -8.5dB（実際は -11.5dB） | 7.742 秒 |
| | 異形紳士（覚醒後） | `gentleman_awakened.ogg`（His eyes are red now.） | ♩140・1小節＝4分音符4つ | 1:42 | -15.1 LUFS → -8.9dB（実際は -11.9dB） | 6.857 秒 |
| `plush/` | ぬいぐるみ（覚醒前） | `plush_normal.ogg`（Someone loved it once.） | ♩152・1小節＝4分音符3つ | 1:34 | -17.2 LUFS → -6.8dB（実際は -9.8dB） | 4.737 秒 |
| | ぬいぐるみ（覚醒後） | `plush_awakened.ogg`（It still wants a hug.） | ♩168・1小節＝4分音符3つ | 1:25 | -14.7 LUFS → -9.3dB（実際は -12.3dB） | 4.286 秒 |
| `hero_boss/` | ヒーロー（覚醒前） | `hero_boss_normal.ogg`（The city calls for a hero.） | ♩124・1小節＝4分音符4つ | 1:21 | -17.7 LUFS → -6.3dB（実際は -9.3dB） | 7.742 秒 |
| | ヒーロー（覚醒後） | `hero_boss_awakened.ogg`（No one is coming to save you.） | ♩128・1小節＝4分音符4つ | 1:18 | -14.8 LUFS → -9.2dB（実際は -12.2dB） | 7.500 秒 |
| `lion/` | 金環の聖獣（覚醒前） | `lion_normal.ogg`（Kneel, and it may spare you.） | ♩140・1小節＝4分音符4つ | 1:11 | -15.5 LUFS → -8.5dB（実際は -11.5dB） | 6.857 秒 |
| | 金環の聖獣（覚醒後） | `lion_awakened.ogg`（It spares no one now.） | ♩156・1小節＝4分音符4つ | 1:04 | -16.3 LUFS → -7.7dB（実際は -10.7dB） | 6.154 秒 |
| `flower/` | 白磁のカラー（覚醒前） | `flower_normal.ogg`（A white flower for the chapel.） | ♩112・1小節＝4分音符4つ | 1:29 | -13.8 LUFS → -10.2dB（実際は -13.2dB） | 8.571 秒 |
| | 白磁のカラー（覚醒後） | `flower_awakened.ogg`（It blooms where you fall.） | ♩128・1小節＝4分音符4つ | 1:18 | -14.8 LUFS → -9.2dB（実際は -12.2dB） | 7.500 秒 |
| `lava/` | 熔鉱炉の番人（覚醒前） | `lava_normal.ogg`（The furnace never sleeps.） | ♩138・1小節＝4分音符4つ | 1:13 | -16.4 LUFS → -7.6dB（実際は -10.6dB） | 6.957 秒 |
| | 熔鉱炉の番人（覚醒後） | `lava_awakened.ogg`（Everything melts eventually.） | ♩152・1小節＝4分音符4つ | 1:06 | -15.4 LUFS → -8.6dB（実際は -11.6dB） | 6.316 秒 |
| `clock/` | 振り子の給仕長（覚醒前） | `clock_normal.ogg`（Dinner is served on time.） | ♩138・1小節＝4分音符3つ | 1:44 | -15.9 LUFS → -8.1dB（実際は -11.1dB） | 5.217 秒 |
| | 振り子の給仕長（覚醒後） | `clock_awakened.ogg`（This is the last course.） | ♩152・1小節＝4分音符3つ | 1:34 | -15.4 LUFS → -8.6dB（実際は -11.6dB） | 4.737 秒 |

- 曲の題は `MC_BGM` の説明.txt の題（ゲームの中の題は `src/bossmaker/rbm_bgm_catalog.gd`、英語は `localization/ui_strings.csv`）。
- 題は 2026-12-07 にユーザーと付け直しました（元の案の題は MC_BGM の説明.txt）。どの曲も「Challengers are asleep.」と同じ形の英語の短い文で、どの言語でもその文のまま出します。覚醒後の題は覚醒前の題の続き（覚醒前と覚醒後で同じ題にしない）。狼・騎士・朽ちた機械武者だけは漢字2文字（機械武者は覚醒前と覚醒後で対）で、英語の画面ではボスに合わせた英語の題（翻訳表 `localization/ui_strings.csv`）。題は `RBMBgmCatalog.MENU`・`BOSS_TITLES`。

## 曲の形（書き出しの決まり）

- どの曲も（タイトル画面の曲を除く）「前奏4小節 → 本体」。ゲームの中では、最後まで行くと **本体の頭（5小節目の頭）** へ戻ってくり返します（前奏は最初の1回だけ）。`loop_offset` ＝ 前奏の長さ（4 × 1小節の4分音符の数 × 60 ÷ ♩）。
- ファイルは「前奏 ＋ 本体」の長さちょうど。本体の終わりの余韻は、2周目の本体の頭に重ねて書き出してあるので、ループの継ぎ目で音が途切れたりプチッと鳴ったりしません（継ぎ目の段差は、書き出した後に Ogg を読み戻して確かめた: どの曲も隣の標本どうしの差の 99.9% 点より小さい）。
- 一番大きい所は -1dBFS 前後（音割れしない）。44.1kHz・Ogg Vorbis（q5）。タイトル画面の曲を足して30曲で約43MB。

## ファイルの決まり

| 置く場所 | 使う時 |
|---|---|
| `<boss_id>/<boss_id>_normal.ogg` | 戦闘の始まりから（覚醒の無いボスは、この1曲だけ） |
| `<boss_id>/<boss_id>_awakened.ogg` | 覚醒した後、戦闘の終わりまで |

- 形式は Ogg Vorbis（`.ogg`）。曲の長さ・サンプリング周波数は自由（44.1kHz・48kHz のどちらでもよい）。
- 曲のファイルは編集しない。音量とループの戻り先は、鳴らす側の設定で決める（下の手順）。
- 覚醒後の曲が無いボスは、覚醒した後も覚醒前の曲（その音量）を続けます。どちらも無いボスは BGM なしで、エラーにはなりません（2026-12-07 から全15体に曲があります）。
- メニューの曲は `menu/menu_<画面>.ogg`（`title`・`home`・`creator`・`challenge`・`account`）。どの画面でどの曲かは `RBMBgmCatalog.MENU`。

## 曲を差し替える時（例: Waveform で仕上げた版）

1. 同じ名前のファイルに上書きし、Godot で取り込みます（`Godot --headless --path . --editor --import --quit`）。
2. `.ogg.import` の `loop=true` と `loop_offset`（前奏の長さ）がそのままか確かめます（前奏の長さが変わったら直す）。
3. 曲の大きさ（LUFS）を測り直し、ボスの曲は `rbm_boss_bgm.gd` の `BOSS_BGM`、メニューの曲は `rbm_bgm_catalog.gd` の `MENU` の値を書き直します。
4. 長さが変わったら `rbm_bgm_catalog.gd` の `LENGTHS`（BGM を聴くページが出す長さ）を書き直します。
5. `tests/bossmaker/test_rbm_menu_bgm.gd` の `TRACKS`（戻り先・長さ・LUFS・一番大きい所）を書き直して流します。表とファイルが違えばテストが落ちます。
6. ゲームの中で3周以上続けて鳴らし、継ぎ目を聞きます。

## 新しいボスの曲を足す手順（例: 竜の覚醒前・覚醒後。値は例）

1. `dragon/` フォルダを作り、`dragon_normal.ogg`・`dragon_awakened.ogg` を置きます。
2. Godot で取り込みます（エディタを一度開く、または `Godot --headless --path . --editor --import --quit`）。`.ogg.import` ができます。
3. **ループ:** 2つの `.ogg.import` の `[params]` の `loop=false` を `loop=true` にします（エディタなら「インポート」タブで「ループ」）。
4. **ループの戻り先**（`loop_offset`、秒）を決めます。決め方（2026-10-17、ユーザーの基準「違和感がなく、曲をできるだけ削らず、途中で切れたように聞こえない」）:
   - 曲の終わり → 頭のつながりを聞く。終わりが盛り上がったまま静かな前奏へ戻るなど、途中で切れたように聞こえるなら、曲の終わりの小節と同じ形の「つなぎ」が曲の中にある所（例: 前奏の最後の盛り上げ → 本編の頭）を探し、その次の小節の頭へ戻す。前奏は戦闘の最初の1回だけになる。
   - 戻り先は、小節の頭のすぐ後（数ミリ秒以内）の、曲の終わりの値とつながる段差の小さい点にする（小節の線ちょうどは波の途中のことがあり、プチッと鳴る）。
   - 頭へ戻っても自然な曲は `loop_offset=0` のまま（曲を削らない）。
5. もう一度取り込みます。
6. **音量:** 曲の大きさ（LUFS）を測り、`src/bossmaker/rbm_boss_bgm.gd` の `BOSS_BGM` に `"normal_db"`・`"awakened_db"` を書きます（値 = `REFERENCE_LUFS`（-24）− その曲の LUFS）。測り方: `ffmpeg -i dragon_normal.ogg -af ebur128 -f null -` の最後の「I:」。
   ```gdscript
   const BOSS_BGM := {
   	"musha": {"normal_db": 10.3, "awakened_db": 13.9},
   	"dragon": {"normal_db": 8.0, "awakened_db": 7.5},
   }
   ```
7. BGM を聴くページに出すため、`rbm_bgm_catalog.gd` の `BOSS_TITLES`（題）と `LENGTHS`（長さ）に足し、題の英語を `localization/ui_strings.csv` に足します。
8. 確かめる: `tests/bossmaker/test_rbm_boss_bgm.gd`（命名規則・`loop=true`・戻り先が曲の中）・`tests/bossmaker/test_rbm_menu_bgm.gd`（`TRACKS` に足す）→ `tools/verify_boss_bgm_gpu.gd --boss=dragon`（本物の戦闘、音入りの動画）→ 3周以上続けて鳴らして継ぎ目を聞く。

戦闘のコードは触りません。TEST BATTLE・クリアチェック・挑戦のすべてで、そのボスの戦闘に自動で使われます。

## メニューの曲の鳴り方（`src/bossmaker/rbm_menu_bgm.gd`、2026-12-07）

- 画面ごとの曲: タイトル画面（宇宙飛行士の部屋。START を押すまで）＝`menu_title`、ホーム（設定・ガイドを開いていても）＝`menu_home`、ボス作成の画面＝`menu_creator`、挑戦のボス選び（一覧・確認）＝`menu_challenge`、アカウント＝`menu_account`。どの画面かは `RBMGameRoot.menu_bgm_track()`（毎フレーム読む）。
- 流さない所: 起動の HAMAL のロゴ・BGM を聴くページ・戦闘の画面（TEST BATTLE・クリアチェック・挑戦の戦闘と結果。そこではボスの曲だけ。`RBMBattleBgm.battle_screen_shown()`）。
- 画面が変わったら今の曲を 0.6 秒で消してから、次の曲を 0.8 秒で上げます（2曲を重ねない）。止めた位置は曲ごとに覚えていて、戻ってきたら続きから流します。
- `Music` バス（設定の「BGMの音量」）で鳴らします。音量の基準はボスの曲と同じ（`REFERENCE_LUFS` にそろえ、`ALL_DB` を足す）。
- ホームで曲が流れている間は、設定の「BGMの音量」を動かしても試聴の曲を重ねません（流れている曲の大きさが変わる）。

## BGM を聴くページ（`src/bossmaker/rbm_music_room.gd`、2026-12-07）

- ホーム右上の「BGM」（設定の左隣）で開きます。メニューの5曲（タイトル画面が先頭）→ ボスの曲（覚醒前・覚醒後）を、題・流れる画面かボスの名前・ボスの絵・長さを付けて並べます。タイトル画面の曲には「作曲：偏頭痛」（英語は Music by 偏頭痛）を添えます（一覧の行と、流している曲の欄）。日本語の画面では、右の「再生中」の欄で英語の題の下に日本語の訳を小さく添えます（`RBMBgmCatalog.TITLE_MEANINGS`。一覧の題は英語のまま。漢字の題と英語の画面では出しません）。開いた時は何も流さず（メニューの曲も止まる）、押した曲を流します。流している曲を押すと一時停止・再開、右に前の曲／一時停止／次の曲。閉じると止まり、ホームの曲が続きから戻ります。
- 体験版は体験版のボス（竜・スライム・幽霊・機械武者）の曲とメニューの曲だけ（11曲）。「製品版では、すべてのボスの曲を聴けます。」を添えます。
- 開く瞬間に止まらないように: 長さは `RBMBgmCatalog.LENGTHS` で出し（曲は押した1曲だけ読む）、ホームを出している間に絵の切り出し（裏のスレッド）と行を少しずつ作っておき、閉じても残します（言語・版が変わった時だけ作り直す）。

## 鳴り方（`src/bossmaker/rbm_battle_bgm.gd`）

- 戦闘が始まったら覚醒前の曲を頭から流し、ループします。登場演出があるボスは、登場が終わってから流します。
- 覚醒の演出が始まったら曲を消し（0.6秒）、演出が終わって覚醒が表示されたら覚醒後の曲を頭から流します。
- とどめ・全滅の命中で曲を消します（1.2秒）。勝利・敗北の演出と結果の間は鳴らしません。
- やり直しは頭から流し直します。REWIND は、戻った先の状態（覚醒前／覚醒後）の曲にします。
- 戦闘の画面を出たら（画面が隠れたら）すぐ止めます。ホーム画面のモニター（戦闘の音を消したプレビュー）では鳴らしません。
- 曲は `Music` バス（Master へ送る）で鳴らします。音量の設定を作る時は、このバスの音量を変えます。
- 再生器は1つだけなので、2曲が同時に鳴ることはありません。

## 音量の考え方

- 曲ごとの大きさを `REFERENCE_LUFS`（-24 LUFS）にそろえて鳴らします（曲ごとの仕上がりの差をなくす）。
- 全部のボスの BGM をまとめて上げ下げしたい時は、`RBMBossBgm.ALL_DB`（dB）を変えます。今は **-3dB**（2026-10-17、攻撃の効果音と合わせるため、ほんの少し下げた）。実際に鳴る大きさは -27 LUFS 相当です。
- 効果音は今の大きさのままです。BGM を上げすぎると攻撃の効果音が埋もれ、音割れ（マスターが 0dB を超える）の危険も増えるので、変えたら戦闘の動画で聞いて、マスターの最大を測ります（`docs/quality/AUDIO.md` §6・§8）。

## 特別なパスを使いたいとき（任意）

ファイル名を変えたい、別のフォルダの曲を使いたい場合だけ、`BOSS_BGM` に `"normal"`・`"awakened"` でパスを書きます（`ROOT` からの相対パスか `res://` から始まるパス）。書いたものが命名規則より優先されます。
