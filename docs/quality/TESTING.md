# テストの選び方（Test Selection）

**テストの実行範囲の決まりは、この文書が唯一の正本。** [PRO_QUALITY_BIBLE.md](PRO_QUALITY_BIBLE.md) §5・[REVIEW_CHECKLIST.md](REVIEW_CHECKLIST.md)・[PERFORMANCE.md](PERFORMANCE.md) §5・[QUALITY_EVALS.md](QUALITY_EVALS.md)・Agent Skills・`CLAUDE.md` は、ここを参照する（同じ決まりを書き写さない）。

---

## 1. 目的と原則
- 目的は、変更で壊れる可能性がある範囲を、**必要十分な**テストで確かめること。関係のないテストの繰り返し・不要な全GUTに使っていた時間を、実機の確認・動画・Visual Review・実GPU・変更箇所の深いテストに回す。
- **テストを減らすこと自体を良いとしない。** 評価するのは「必要なリスクを覆えたか」。1ファイルの変更でも全GUTが要ることがあり、10ファイルの変更でも関連テストで足りることがある。
- 範囲は「変更したファイルの数」ではなく、**「変更で壊れる可能性がある範囲」**で決める。1ファイルでも全戦闘が通る共有の部分なら範囲は広い。10ファイルでも1体のボスの専用の演出・素材・テストだけなら範囲は狭い。
- 見た目・音の作業は、GUTが全部通っても完了にしない（§6）。**全GUTを省いた分、実機・映像の確認を省かない。**
- テストを削る・弱める、テストのために本番を変えてPASSさせることはしない（PRO_QUALITY_BIBLE §6）。**失敗を未解決のまま「合格」として扱わない**（§4）。
- この文書の件数・所要時間は参考値。テストの合否や、実行の要否の判定には使わない（合否は、そのときの実行結果で決める）。

---

## 2. 手順

```
変更を確かめる（自分の変更と、ほかの作業者の変更を分ける）
↓
影響範囲を特定する（呼び出し元・依存先・共有している状態）
↓
テストのレベルを決め、§5 の対応表から最低限のテストを選び、変更に合わせて足す
↓
実行して結果を確かめる
↓
想定外の結果は §4 の順に調べ、必要なら範囲を広げる
↓
§7 の形で報告する
```

1. **変更を確かめる。** 必要に応じて次を見る。`git diff` だけでは、stage 済みの変更と新しい未追跡のファイルを見落とす。
   - `git status --short`（変更・stage・未追跡（`??`）の一覧）
   - `git diff`（未 stage の変更）
   - `git diff --cached`（stage 済みの変更）
   - 未追跡の新しいファイル（`git status --short` の `??`。中身も読む）
   - Claude Code と Codex の未コミットの変更が同じ作業ツリーに混ざっている。**ほかの作業者の変更を、自分の変更と混同しない。**
   - 誰の変更か区別できない変更は **「未確認の変更」** として扱う。誰の変更か分からなくても、今の作業ツリーの動きやテストの結果に影響しうるので、自分の変更と同じように呼び出し元・依存先を調べ、影響の可能性を確かめる。テストの失敗が未確認の変更によるものかもしれない時は、§4.1 で切り分ける。
   - 未確認の変更を、自分の変更として編集・stage しない。切り分けられない時は、その旨を報告する。
   - ほかの作業者の変更を reset・checkout・stash・clean しない。
2. **影響範囲を調べる。** 変えた関数・クラス・定数・シグナル・データの形ごとに、呼び出し元と依存先、共有している状態（static・cache・singleton・autoload・シグナル・シーンの生成と破棄）を `grep` などで確かめる。
   - ファイル名だけで決めない。例: 「`rbm_battle_stage.gd` を触ったから全GUT」も「1行だけだから関連テストだけ」もしない。変えた処理が実際にどこから使われるかで決める。
   - 安全な境界が分からない時は Level 4（§3 B）。「たぶんここだけ」で決めない。
3. **レベルを決めてテストを選ぶ**（§3・§5）。
4. **実行して確かめる。** 想定外の失敗は §4 の順に扱う。
5. **報告する**（§7）。

作業を始める時に、次を決めておく（軽い作業では報告に書かなくてよい）。

```
変更内容：
想定影響範囲：
テストのレベル：
予定しているテスト：
全GUTが必要／不要な理由：
```

---

## 3. テストのレベル

### Level 1 局所
- 対象: 1体のボス・1人の味方だけが使う演出（専用の presentation・VFX・素材）、専用のヘルパー、特定の UI 部品・SE、ほかから使われていない処理、1つのテストファイルだけの変更。
- 実行: 直接のテスト ＋ その機能を呼ぶ直近の契約テスト ＋ §6 で必要な実画面・実GPU・音の確認。全GUTは求めない。

### Level 2 関連範囲
- 対象: 複数の演出が使う部品、ボスの演出の共通処理の一部、ボスの一覧・ランキングの一部、Creator の中の共有処理の一部、戦闘UIの一部、共通の音の処理の限られた部分、複数のテストが使うテストの補助。
- 実行: Level 1 ＋ 呼び出し元・使う側のテスト ＋ 同じ部品を使う代表のケース ＋ 必要な統合テスト。
- 「同じフォルダだから全部」ではなく、依存関係から選ぶ。

### Level 3 サブシステムの回帰
- 対象: 戦闘演出の全体、Creator の全体、オンラインの一覧・ランキングの全体、音のサブシステム、ホーム・タイトル、など。
- 実行: そのサブシステムのテスト群（§5）を広めに。独立した別のサブシステムまでは実行しなくてよい。

### Level 4 全GUT
次のどれかに当たる時は、全GUTを実行する。
- **A. 広い共有の土台を変えた。** 例: 戦闘ロジック（`rbm_battle.gd` 等。行動順・乱数・ダメージ・覚醒の条件）、演出の進め方の契約（`rbm_battle_presenter.gd`、`rbm_battle_stage.gd` の `play_entry()`・`_start_dedicated()`・`cancel()`・`is_playing()`、`impact`／`finished` を出す時期）、`rbm_game_root.gd`、`rbm_definition_loader.gd`、共通の素材の読み込みの API・ready の判定の意味（§3.1）、入力の共有処理、保存と読み込み、画面の切り替え、全ボス・全味方が通る処理、多くのサブシステムが使う共通の API・autoload、GUT そのもの（`addons/gut/`）とその起動のしかた。`CLAUDE.md` が変えないと決めている仕様（戦闘性能・乱数・行動順・SIMPLE/HARDCORE・action_sequence・保存／復元）に触れた時もここ。
- **B. 影響範囲を十分に特定できない。** コードを調べても安全な境界が分からない時。
- **C. 想定外の失敗を調べた結果、安全な境界が分からない、または影響が広いと分かった時**（§4 の手順の6）。想定外の失敗が1つ出たことだけでは、ここに当たらない。
- **D. 大きな節目。** 大きな機能の完了、複数の QA 修正の統合、マージ、リリース候補、Steam への提出の前、大規模なリファクタの後。**commit の前というだけでは当たらない。**
- **E. 個別の規約が全GUTを求める変更。**

**「念のため全GUT」はしない。** 全GUTを実行した時は、A〜E のどれに当たったかを具体的に書く（B なら、何が分からなかったか）。

### 3.1 レベルの境界の例: 素材の事前読み込み
ファイル名や「非同期」という言葉だけでレベルを決めず、実際の変更の影響範囲で決める。
- **Level 3**: 事前読み込みの優先順位・内部の cache・保持・解放など、**今の ready の判定（その演出の素材が揃ったと判断する条件）と、戦闘の進め方の契約を変えない内部の最適化**。変更がその中で閉じていることを、呼び出し元と共有の状態を見て確かめたうえで（例: `rbm_presentation_warmup.gd` の読む順だけを変える）。
- **Level 4（A）**: 共通の素材の読み込みの API（多くの画面が使う読み込み・cache の入口）、**ready の判定の意味**、演出を始める時期・行動の進め方、`impact`／`finished` の契約に影響する変更（例: `rbm_battle_stage.gd` の `_start_dedicated()` で、素材を待つ条件や待った後に始める時期を変える。`ensure()` が「揃った」と返す条件を変える）。
- どちらでも、最速の操作の経路・単独起動（§8）・実GPUの確認（§5 の該当の行）は省かない。

---

## 4. 想定外の失敗と、範囲を広げる時

### 4.1 想定外の失敗を見つけた時
1. 失敗を見つけたら、その場で止めて記録する（テスト名・メッセージ・その時の実行条件）。
2. 失敗の内容を調べる（メッセージ・スタック・該当のテストと本番のコード）。
3. 次のどれかに切り分ける。
   - **既知の不合格**: [PERFORMANCE.md](PERFORMANCE.md) §5 や [QUALITY_AUDIT.md](QUALITY_AUDIT.md) に記録があり、内容が記録と一致する。変更の前（HEAD など）でも同じに失敗することを確かめる。「既知らしい」では済ませない。
   - **変更による退行**: 自分の変更が原因。直す。
   - **実行環境の問題**: PC のスリープ、ほかのプロセスとの競合、GPU・ウィンドウの状態、テストの実行順への依存（§8）など。原因を取り除いて再実行し、同じ失敗が出ないことを確かめる。
4. 影響範囲を見直す（その失敗が、変更の影響が思ったより広いことを示していないか）。
5. 局所的な原因が確かめられたら、原因に関係するテストを足して確かめる（Level を必要なだけ上げる）。
6. 安全な境界が分からない時、または広い影響が分かった時は、全GUT（Level 4 C）。

- 想定外の失敗を「関係なさそうだから」と無視しない。未解決の失敗を残したまま「合格」として報告しない。解決できない時は、未解決として報告する。
- 「1つ落ちたから無条件に全GUT」もしない（上の 2〜5 を飛ばさない）。

### 4.2 範囲を広げる時
関連テストだけで始めても、次が起きたら範囲を広げる（必要に応じて Level 2 → 3 → 4）。広げたことと理由は報告に書く。
- 想定外のテストの失敗（§4.1 の手順で）
- 別の機能への影響を見つけた
- 共有のコードを変える必要が出た
- 作業の途中で、当初の範囲を超えた
- テストの実行順への依存を見つけた（§8）
- singleton・static・cache・autoload などの共有の状態に影響する
- シーンの生成と破棄（`_ready`・`_exit_tree`・付け替え・free）に影響する
- 素材の読み込み・非同期・スレッドに影響する

---

## 5. 対応表（変更の領域 → 最低限のテスト）
2026-10-09 時点で `tests/bossmaker/` と `tools/` に実在するファイル（テスト名は `.gd` を省く）。新しい領域のテストを足したら、この表にも足す。件数・時間は参考値（参照機の全GUT 95ファイル・1,693件・約10分の記録）。

| 変更の領域 | 最低限のテスト | 実画面・実GPU・音（§6） | 目安のレベル |
|---|---|---|---|
| 1体のボスの専用の演出（`rbm_<ボス>_*.gd`、`assets_bossmaker/battle/<ボス>/`） | そのボスのテスト（`test_astronaut_presentations`・`test_dragon_presentations`・`test_gentleman_presentations`・`test_ghost_presentations`・`test_golem_ground_slam`／`test_golem_single_punch`／`test_golem_support`・`test_knight_presentations`・`test_slime_presentations`・`test_wolf_presentations`・`test_hero_boss_presentations`（ヒーロー）・`test_lion_presentations`（金環の聖獣）・`test_flower_presentations`（白磁のカラー）・`test_lava_presentations`（熔鉱炉の番人）・`test_clock_presentations`（振り子の給仕長）・`test_plush_presentations`（ぬいぐるみ）、武者は `test_musha_presentations`・`test_musha_awakening`・`test_musha_aura`・`test_rbm_musha_ink_integration`・`test_musha_audio_levels`）。覚醒に触れたら `test_rbm_awakening_presentation`・`test_rbm_boss_awakening_support`。`warm_paths()` に触れたら `test_rbm_presentation_warmup` | 実画面か動画。そのボスの `tools/verify_<ボス>_gpu.gd`（爆炎・衝撃波の輪の描き方（`rbm_hero_fx_half_res.gd`・`blast.gdshader`・`ring.gdshader`）に触れたら `verify_blast_half_res_gpu` で直接描いた時との画素の比較（`--1080` も）。`ring.gdshader`・`blast.gdshader` は多くのボス・味方の覚醒・耐久勝利の退場が使う共有の部品なので、既定の値のまま直接描く輪・爆炎が変わっていないことも確かめる（Level 2）、ヒーローは `verify_hero_boss_gpu`、金環の聖獣は `verify_lion_gpu`、白磁のカラーは `verify_flower_gpu`、熔鉱炉の番人は `verify_lava_gpu`、振り子の給仕長は `verify_clock_gpu`、ぬいぐるみは `verify_plush_release_gpu`（`gpu_runner.tscn` から。`--perf`・`--1080`）、武者は `verify_musha_gpu`・`verify_musha_awakening_gpu`・`verify_musha_aura_gpu`、ゴーレムは `verify_golem_single_gpu`・`verify_golem_aoe_gpu`・`verify_golem_support_gpu`） | 1 |
| 勇者の通常攻撃・単体・全体・炎纏い・刀身の持続炎 | `test_hero_flame`・`test_hero_burst`・`test_hero_fire_finish`・`test_hero_actions` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup` | `verify_hero_actions_gpu`・`verify_hero_flame_gpu`、本番HUDの実時間動画 | 1〜2 |
| 老執事の通常攻撃・氷単体・氷全体・SP回復 | `test_butler_actions`・`test_butler_ice_finish` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup` | `verify_butler_actions_gpu`、勇者とのテンポ比較を含む本番HUDの実時間動画 | 1〜2 |
| 少女の通常攻撃・単体HP回復・全体SP回復 | `test_healer_actions`・`test_healer_lightning_finish`・`test_healer_saint_finish` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup` | `verify_healer_actions_gpu`、対象別の本番HUD・音付き実時間動画 | 1〜2 |
| 侍の通常攻撃・風単体/全体・居合・カウンターの構え・持続する風 | `test_samurai_actions`・`test_samurai_wind_finish` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup` | `verify_samurai_actions_gpu`・`verify_samurai_iai_gpu`・`verify_samurai_cold_gpu`・`verify_samurai_memory_gpu`、本番HUD・音付き実時間動画 | 1〜2 |
| ハンマー使いの通常攻撃・強打・かばう・防御強化・鉄壁、渾身の一撃（`rbm_tank_hammer_finish.gd`・`_motion.gd`・`_impact_frame.gd`・`rbm_tank_ground_break.gdshader`） | `test_tank_actions`・`test_tank_hammer_finish` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup` | `verify_tank_hammer_gpu`（画面全体が光っていないこと＝明るさの平均の幅 5% 以内も見る）・`verify_tank_actions_gpu`・`verify_tank_cold_gpu`・`verify_tank_memory_gpu`、本番HUD・音付き実時間動画 | 1〜2 |
| 味方の大技のエフェクト（2026-12-02。`src/bossmaker/visuals/party_fx/`: 勇者の紅蓮薙ぎ・鳳炎爆、老執事の氷嵐・氷獄晶、少女の天雷・聖女の祈り・星霊の泉、侍の旋風乱れ斬り・風神十文字、ハンマー使いの鉄壁。つなぎは各味方の `rbm_<味方>_action.gd`・`rbm_healer_saint_finish.gd`・`rbm_battle_stage.gd` の決め技の層と侍のカウンターの動き） | `test_party_fx` ＋ その味方の行の テスト・`test_rbm_multi_hit_numbers`・`test_battle_presentation`・`test_rbm_presentation_warmup`。`rbm_battle_stage.gd` を触ったら全GUT | `verify_party_fx_gpu`（本番の戦闘画面で各技を2回ずつ・1280×720 と `--1080`。エフェクトが出たか・命中と小さな数字の回数・実時間のフレーム時間と20ms超のコマの位置。`--once` と録画で確認動画）、その味方の `verify_*_gpu` | 2〜4（A） |
| 1人の味方の決め技 | `test_butler_ice_finish`・`test_healer_lightning_finish`・`test_healer_saint_finish`・`test_hero_fire_finish`・`test_samurai_wind_finish`・`test_tank_hammer_finish` の該当 | 実画面か動画。`verify_butler_ice_gpu`・`verify_healer_lightning_gpu`・`verify_healer_saint_gpu`・`verify_hero_fire_gpu`・`verify_tank_hammer_gpu` の該当（侍は `verify_real_skills_gpu` の侍のケース） | 1 |
| 味方の覚醒（2026-10-24。規則は `rbm_battle.gd`・`rbm_unit.gd`・`rbm_data_loader.gd`・`rbm_definition_loader.gd`、演出のつなぎ `rbm_ally_awakening_presentation.gd`、常時オーラ `rbm_ally_awakening_auras.gd`、発動の絵は5人とも第2版 `src/bossmaker/visuals/ally_awakening/rbm_<味方>_awakening_seq/fx`（2026-11-19。各味方に対応するボスの部品を使う）、音は `assets_bossmaker/audio/ally_awakening/<味方>.wav`（作り方 `tools/ally_awakening/audio/build.mjs`）、オーラと共通の素材は Codex の `ally_awakening/`） | 全GUT（戦闘ロジック・定義の読み込みは Level 4 の A）。先に `test_rbm_ally_awakening`・`test_rbm_battle`・`test_rbm_phase3_hardcore_overrides`・`test_rbm_definition_loader`・`test_battle_presentation`・`test_rbm_presentation_warmup` | 5人の発動の本番 HUD の動画（`prototypes/ally_awakening_2026-10-24/tools/record.sh`。HP・SP の文字・覚醒の札・オーラが表示中の状態と毎フレーム同じ）、実時間の計測（1280×720・1920×1080、同じ起動で2回）、`verify_real_skills_gpu`・`verify_battle_ui_gpu`・`verify_encounter_gpu` | 4（A） |
| 振り分けの表に1体分を足す・替える（`BOSS_*_PRESENTATIONS` など） | そのボスの行のテスト ＋ `test_battle_presentation` | その演出の実画面と `verify_*` | 1〜2 |
| 複数の演出が使う部品（属性の色 `rbm_attribute_vfx_palette.gd`、`rbm_boss_support_vfx.gd`、揺れ・残像などの共通部品） | `grep` で使っている演出を探し、そのテスト ＋ `test_battle_presentation` | 使っている代表の演出の実画面と `verify_*`、`verify_battle_visuals_gpu` | 2 |
| 命中の数字（ダメージ・回復、`rbm_damage_numbers.gd`。全員・全部の技の `impact` で出る） | `test_rbm_damage_numbers` ＋ `test_battle_presentation`・`test_rbm_presentation_warmup`・`test_rbm_encounter`（とどめのスロー）・`test_rbm_home_top_monitor_battle`（ホームの見本では出さない） | 本番 HUD の実時間動画（通常・弱点/耐性・全体攻撃・カウンター・回復・連続）、`verify_real_skills_gpu`・`verify_encounter_gpu` | 2 |
| 何回も当たる攻撃の数字（`RBMBattleStage.begin_multi_hit()`・`advance_multi_hit()`・`partial_hits`／presenter の `entry_partial`、使う演出: 竜・武者・紳士の多段の技、味方の鳳炎爆・氷嵐・氷獄晶・旋風乱れ斬り） | 全GUT（ステージと presenter は Level 4 の A）。先に `test_rbm_multi_hit_numbers`・`test_rbm_damage_numbers`・そのボスの演出のテスト（`test_dragon_presentations`・`test_musha_presentations`・`test_musha_awakening`・`test_gentleman_presentations`）・`test_battle_presentation` | 該当の技の本番 HUD の実時間動画（小さな数字の合計＝合計、HP の文字が表示中の状態と毎フレーム同じ）、`verify_real_skills_gpu`・`verify_encounter_gpu` | 4（A） |
| 数字と HUD の HP の同期（侍のカウンターの前の `hits_landed`／`entry_hits_landed`、HP・SP のバーの動き `BAR_EASE_TIME`。`rbm_battle_presenter.gd` と3つの戦闘画面） | 全GUT（`rbm_battle_presenter.gd` は Level 4 の A）。先に `test_rbm_damage_numbers`・`test_battle_presentation`・`test_rbm_battle_tempo` | カウンター・全体攻撃・回復の本番 HUD の実時間動画（数字と HP の文字が同じフレームで変わるか）、`verify_real_skills_gpu`・`verify_encounter_gpu` | 4（A） |
| ボスの HP バー（`rbm_boss_hp_bar.gd` の見た目・動きだけ） | `test_rbm_boss_hp_bar` ＋ `test_battle_presentation`・`test_rbm_phase35_step4_battle_ui` | 挑戦（公開・非公開）・クリアチェックの実画面、覚醒前後、日本語・英語、`verify_battle_ui_gpu` | 2 |
| ボスの HP バーの置き場所・値を入れる所（`rbm_fullscreen_battle_ui.gd`、`RBMBattlePresenter.apply_boss_bar()`） | 全GUT（3つの戦闘画面の配置と presenter） | 上の行 ＋ `verify_world_ui_install_gpu`・`verify_encounter_gpu`・`verify_real_skills_gpu` | 4（A） |
| 戦闘画面の HUD の配置・見た目（案C。`rbm_fullscreen_battle_ui.gd`・`rbm_battle_hud_style.gd`、行動順のボスの顔 `RBMVisualAssets.FACE_REGIONS`） | 全GUT（3つの戦闘画面の配置）。先に `test_rbm_battle_hud_c`・`test_rbm_boss_hp_bar`・`test_rbm_phase35_step4_battle_ui`・`test_rbm_realplay1_ui_polish`・`test_rbm_damage_numbers`。行動順の行（作り直さずに状態だけ入れ直す・並べ替え、`RBMBattleUiKit.refresh_turn_order_panel` と `_decorate_turn_row`）に触れたら `test_rbm_turn_order_reuse`。技の一覧を次のコマで作る仕組み（`RBMBattleUiKit.queue_skill_list`・`ensure_skill_list`、3つの戦闘画面の `_refresh_command_area`・`_open_skill_list`、2026-12-11）に触れたら `test_rbm_skill_list_deferred` | 挑戦・クリアチェック・TEST BATTLE の実画面（日本語・英語、1280×720・1920×1080、覚醒前後、味方3人・4人、技の一覧・対象の選択・確認）、`verify_battle_ui_gpu`・`verify_world_ui_install_gpu`・`verify_encounter_gpu`・`verify_real_skills_gpu` | 4（A） |
| 戦闘背景の小さな動き（2026-12-05 採用。`src/bossmaker/visuals/battle_background/`（`RBMBattleBackgroundAnim`・台本・シェーダー）、素材 `assets_bossmaker/battle/backgrounds/<boss_id>/anim/`、作り直す道具 `tools/make_battle_background_anim.gd`） | `test_rbm_battle_background_anim` ＋ `test_rbm_battle_backgrounds`。1体の台本・素材だけならこの2つ。付ける所（`rbm_fullscreen_battle_ui.gd` の背景を決める所）に触れたら上の HUD の行に従う | `verify_battle_background_anim_gpu`（本物の挑戦の戦闘画面での録画と、`--mode=measure` の実時間の計測を 1280×720 と `--size=1920x1080` で。動きを外した素の背景との差）、録画の目視（コマ送りも） | 1体なら 1、付ける所は 4（A） |
| 事前読み込みの内部の最適化（優先順位・内部の cache・保持・解放。ready の判定と戦闘の進め方の契約を変えない。§3.1） | 戦闘演出のテスト群（上の行のすべて ＋ `test_battle_presentation`・`test_rbm_presentation_warmup`・`test_rbm_awakening_presentation`・`test_rbm_boss_awakening_support`・`test_rbm_home_top_monitor_battle`。参考: 26ファイル・約210件・約40秒）＋ 戦闘の画面（`test_rbm_clear_check`・`test_rbm_challenge_flow`・`test_rbm_creator_flow`・`test_rbm_battle_backgrounds`・`test_rbm_phase35_step4_battle_ui`）＋ 契約テストの単独起動（§8） | 最速の操作の経路（戦闘を始める前の画面からすぐに戦闘・最初の入力）での実時間の計測、関係するボスの `verify_*`、`verify_battle_visuals_gpu` | 3 |
| ready の判定の意味・演出を始める時期・行動の進め方・`impact`／`finished` の契約・共通の素材の読み込みの API（`rbm_battle_presenter.gd`、`rbm_battle_stage.gd` の `play_entry()`・`_start_dedicated()`・`cancel()`・`is_playing()` など。§3.1） | 全GUT ＋ 上の行の単独起動 | 上の行と同じ ＋ `verify_real_skills_gpu` | 4（A） |
| 戦闘ロジック（`rbm_battle.gd` など） | 全GUT。先に速い確認として `test_rbm_battle`・`test_rbm_battle_sequential`・`test_rbm_battle_snapshot`・`test_rbm_battle_rewind_boundary`・`test_rbm_advanced_battle`・`test_rbm_awakening`・`test_rbm_multi_attribute`・`test_rbm_phase3_hardcore_overrides`・`test_rbm_creator_test_session`・`test_rbm_challenge_session`（参考: 10ファイル・約200件・数秒） | 実際の戦闘 | 4（A） |
| 定義の読み込み（`rbm_definition_loader.gd`） | 全GUT（先に `test_rbm_definition_loader`・`test_rbm_advanced_definition_loader`） | — | 4（A） |
| 保存と読み込み（`rbm_local_stage_repository.gd`、下書きの保存の形） | 全GUT（先に `test_rbm_local_stage_repository`・`test_rbm_creator_save_load`・`test_rbm_advanced_creator_save_load`・`test_rbm_creator_save_reopen_lifecycle_regression`・`test_rbm_canonical_json`） | `verify_creator_save_reopen_lifecycle_gpu`、実機で保存→再読み込み | 4（A） |
| Creator の1画面（`src/bossmaker/creator/` の特定の STEP・部品） | その画面のテスト ＋ `test_rbm_creator_flow`（例: 条件の編集なら `test_rbm_condition_editor_immediate`・`test_rbm_condition_list_restrictions`、STEP4 のパーティなら `test_rbm_creator_step4_party_footer`・`test_rbm_step10_card_ui`・`test_rbm_phase3_hardcore_overrides`・`test_rbm_creator_no_horizontal_scroll`・`test_rbm_ally_display_names`（STEP4 に出る名前）、STEP4 の部品 `rbm_party_roster_kit.gd` の役割・説明の文を変えたら翻訳の表も） | 実画面（影響する解像度）。その画面の `verify_*` があれば（例: `verify_step3_action_name_update_gpu`・`verify_step3_vertical_scroll_gpu`・`verify_appearance_picker_awakening_gpu`・`verify_musha_picker_gpu`） | 2 |
| Creator の共有の処理（`rbm_creator_main.gd`・`rbm_creator_draft.gd` など） | Creator のテスト群（`test_rbm_creator_*`・`test_rbm_advanced_creator_*`・`test_rbm_condition_*`・`test_rbm_awakening_creator_ui`・`test_rbm_step3_action_name_update_regression`・`test_rbm_step8_layout_regressions`・`test_rbm_step10_card_ui`・`test_rbm_codex_review2_skill_lifecycle`・`test_rbm_appearance_picker_awakening_preview`・`test_rbm_musha_boss_selection`。参考: 17ファイル・約450件・約4分）。下書きの形・保存に触れたら「保存と読み込み」の行 | 実画面、`verify_world_ui_install_gpu` | 3 |
| 挑戦・オンライン（`src/bossmaker/challenge/`、Supabase の呼び出し） | `test_rbm_challenge_flow`・`test_rbm_challenge_hub_and_discovery`・`test_rbm_challenge_session`・`test_rbm_online_boss_list_view`・`test_rbm_online_boss_payload`・`test_rbm_online_challenge_loader`・`test_rbm_online_challenge_recorder`・`test_rbm_loading_state`・`test_rbm_publish_flow`・`test_rbm_boss_publisher`・`test_rbm_creator_online_publish_ui`・`test_rbm_supabase_client`・`test_rbm_supabase_config`・`test_rbm_supabase_response`（参考: 14ファイル・約300件・約1分）から、変更に関係するもの | 実画面（実際のサーバーで確かめる時はユーザーの了承を得る） | 2〜3 |
| 戦闘開始前の登場演出・勝利演出（`src/bossmaker/visuals/encounter/`、`RBMEncounterDirector`、`rbm_battlefield_camera.gd`、挑戦・クリアチェックの画面のつなぎ、`assets_bossmaker/audio/encounter/`） | `test_rbm_encounter`・`test_rbm_encounter_scenes`（40場面を本当に動かす。補助は `encounter_scene_runner.gd`） ＋ `test_battle_presentation`・`test_rbm_presentation_warmup`・`test_rbm_clear_check`・`test_rbm_challenge_flow`・`test_rbm_challenge_hub_and_discovery`。戦闘画面の流れ（開始・決着の後）に触れたら全GUT | `verify_encounter_gpu`（9体×挑戦・クリアチェック、1280×720 と 1920×1080、実時間のフレーム時間）。1体の専用の登場だけなら `verify_boss_intro_gpu --boss=<見た目のID>`（時刻ごとの画像・`--perf`・`--1080`・`--capture`）。粒の描き方（`rbm_encounter_fx.gd` のまとめ描き `batch_shapes`。煙・火花・岩・光の筋など全部の粒）に触れたら `verify_encounter_fx_batch_gpu`（1つずつ描いた時と画素が同じか、`--1080` も）。録画の動画 | 2〜3（流れは 4（A）） |
| 耐久勝利のボスごとの退場（2026-12-04 覚醒前15体・2026-12-05 覚醒後10体の「力尽きる」を採用。`src/bossmaker/visuals/encounter/survival/`（覚醒後は `rbm_survival_<id>_awakened.gd` と共通部分 `rbm_survival_awakened_base.gd`）、表は `RBMVictoryPlayer.SURVIVAL`、素材の宣言は `EncounterAssets` の `"survival"`、宇宙飛行士のロケットの絵 `assets_bossmaker/battle/astronaut/props/rocket_ride.png`（作り方 `tools/make_survival_rocket.gd`）、覚醒後の吹き出しのせりふは翻訳の表 `localization/ui_strings.csv`（キーは日本語のせりふ））| 1体の退場だけなら `test_rbm_survival_exit` ＋ `test_rbm_encounter`。吹き出しのせりふを変えたら翻訳の表も直す（`test_rbm_survival_exit` が英語の有無を確かめ、翻訳の表の行は `test_rbm_locale_switch` など）。表・素材の宣言・事前読み込み（`rbm_presentation_warmup.gd`）・`RBMEncounterDirector` の勝利の待ち方に触れたら ＋ `test_rbm_presentation_warmup`・`test_battle_presentation`・`test_rbm_clear_check`、全ボスの勝利が通るので全GUT | `verify_survival_exit_gpu`（本物のクリアチェックで耐久成功まで。15体と、覚醒後は `--forms=awakened --bosses=<覚醒後の姿がある10体>`（英語の吹き出しは `--locale=en`）、`--repeat=2`、1280×720 と `--1080`、実時間のフレーム時間とマスターの音の最大、退場が作った物が結果まで残るか）。見た目は試作の撮影の道具（`prototypes/survival_exit_2026-12-03/`）と同じ流れの録画の動画 | 1体なら 1〜2、表・待ち方は 4（A） |
| 戦闘テンポ（演出の時刻の対応表 `rbm_tempo_map.gd`・各ボスの `TEMPO` 表、通しの音の入れ替え `RBMAudio.jump`、味方カードの値だけの更新 `sync_party_cards`） | `test_rbm_battle_tempo` ＋ 表を変えたボスのテスト（上の「1体のボスの専用の演出」の行）・`test_battle_presentation`・`test_rbm_presentation_warmup`。3つの戦闘画面の `refresh()` に触れたら全GUT | `verify_battle_tempo_gpu`（全ボス・全種類の攻撃開始→命中→終わり→操作可能。`--visual=1 --shots=6` で0.1秒ごとの一覧画像）、表を変えたボスの `verify_<ボス>_gpu`、修正前後の録画（音付き） | 2〜3 |
| 挑戦トップの討伐記録（`rbm_defeat_record.gd`・`rbm_steam_cloud.gd`、挑戦の勝利の記録） | `test_rbm_defeat_record` ＋ `test_rbm_challenge_hub_and_discovery`・`test_rbm_steam_auth` | `verify_defeat_record_gpu`・`verify_menu_screens_gpu` | 2 |
| HAMALからの挑戦状（2026-12-24〜25。`src/bossmaker/author/`: 箱と15体のデータの読み込み `rbm_author_challenges.gd`・記録と称号 `rbm_author_record.gd`・Steam の実績 `rbm_author_achievements.gd`・見た目 `rbm_author_challenge_view.gd`・`rbm_author_letter.gd`・流れ `rbm_author_challenge_entry.gd`・演出 `fx/`（封筒と手紙・燃える手紙・称号・テレビの挑戦状）、黒と金の会員証 `account/rbm_black_card.gd`・会員証の箱 `account/rbm_title_box.gd`、データ `data_bossmaker/author_challenge/`、金のカセット `RBMCassette` の `AUTHOR`） | `test_rbm_author_challenge_2026_12_24`（15体が勝てることを手順の記録 `tests/bossmaker/author_challenge_solutions.json` で確かめる。戦闘の数字・味方の技・ボスのデータを変えたら必ず）・`test_rbm_account_page`・`test_rbm_home_corner_button`・`test_rbm_translation_keys`。テレビの差し込み（`rbm_tv_entry.gd`・`rbm_cassette_insert.gd`）に触れたら上の「カセットの世界の画面」の行も | `verify_author_challenge_gpu`（`gpu_runner.tscn` から。`--part=play`（ホーム → 手紙 → 箱 → テレビ → 勝つ → 燃える手紙 → 称号 → アカウントを本物の入力で）・`pages`（15本の手紙の前後）・`cards`（会員証と会員証の箱）・`last`（最後の手紙）・`perf`（1コマの時間）、`--locale=ja|en`・`--size=1920x1080`・`--boss=dragon`） | 2（`rbm_game_root.gd`・`rbm_encounter_director.gd` に触れたら 4 A） |
| 挑戦状の表と裏・名簿（2027-01-02。表の箱＝銀の称号とヒント、裏の箱＝金の称号と物語、表の15通を全部倒した後で「裏の箱」のボタンを押すと、鍵の演出で裏が開く＝勝手には開かない。`src/bossmaker/author/`: 箱の順と鍵 `rbm_author_challenges.gd`・鍵の紙 `rbm_letter_locked.gd`・名簿 `rbm_letter_ledger.gd`・箱がすべる動き `fx/rbm_box_slide_fx.gd`・鍵を開ける演出 `fx/rbm_box_unlock_fx.gd`（立体の場面は1コマずつ描いておいた `assets_bossmaker/ui/author/unlock_key.res`。描き直しは `tools/key_scene/`）、データ `data_bossmaker/author_challenge/front_*.json`） | `test_rbm_letter_sides_2027_01_02`（表の15体が勝てる手順 `tests/bossmaker/author_challenge_front_solutions.json`・技の名前と威力・覚醒後の名前・鍵）・`test_rbm_author_challenge_2026_12_24`（裏の15体の手順）・`test_rbm_account_page`・`test_rbm_translation_keys`、鍵の演出は `test_rbm_menu_bgm`（曲を止める・戻す）・`test_rbm_audio`（長い音）も。戦闘の数字・味方の技を変えたら、表と裏の両方 | `verify_author_challenge_gpu`。日本語・英語・中国語の実画面で、表 → 名簿 → 鍵の箱 → 1通目を倒す → 銀の称号 → 15通 → 表の箱のまま（「裏の箱」に錠前の印）→「裏の箱」を押すと鍵の演出 → 裏が開く、を本物のマウスで通す（銀の称号を「つける」「あとで」の両方・押さないで閉じて開き直した時・途中で飛ばした時・キーボードだけの時も。終わったら裏の箱が出ていること） | 2（ボスのデータだけ）〜4（A） |
| いいね・通報・記録（2027-01-02。`src/bossmaker/social/`（通信 `rbm_social_client.gd`・手元の控え `rbm_social_store.gd`・順位の表 `rbm_record_board.gd`・通報の紙 `rbm_report_card.gd`）、はこのうらの「記録」と「いいね」 `rbm_online_boss_detail_panel.gd`、倒した後の「いいね」 `rbm_tv_ending.gd`、サーバー `supabase/functions/social`（通報の知らせは `_shared/report_notice.ts`）・`list-liked-bosses`・`submit-battle-result`、表 `supabase/migrations/20270102000000_social_features.sql`） | `test_rbm_social_2027_01_02` ＋ `test_rbm_online_boss_list_view`・`test_rbm_challenge_flow`・`test_rbm_tv_ending`・`test_rbm_account_page`。サーバーは `deno test supabase/functions`（全関数）と、手元の PostgreSQL で `verify_social_checks.sql`・`supabase/tools/local_pg/social_end_to_end.ts`（本番の DB には当てない） | `verify_menu_screens_gpu`・`verify_tv_ending_gpu`。偽のサーバーで、いいね → 取り消し → 記録 → 通報 → 上限の断り → 倒した後のいいね、を本物のマウスで通した日本語・英語・中国語の実画面 | 3〜4（A） |
| 見本から作る（2027-01-02。`src/bossmaker/creator/samples/`。製品版6体・体験版4体） | `test_rbm_samples_2027_01_02`（どの見本もそのまま遊べて勝てる・文が置き場所に収まる）＋ `test_rbm_creator_flow`・`test_rbm_translation_keys`。戦闘の数字を変えたら必ず | 見本の一覧と、写した後の STEP1・行動の実画面（日本語・英語・中国語） | 2 |
| 英数字の字体（`assets_bossmaker/fonts/PixelMplus*.ttf`。太字の N・W・m・w は 2027-01-02 に描き直した形。同じ字が写っている絵 `ui/guide_book/`・`ui/author/`・`ui/welcome/`） | `test_rbm_battle_hud_pixel`（太字の形・幅・1ドットの格子）・`test_rbm_license_notices`・`test_rbm_chinese_2027_01_02`（中国語の字体の中の英字） | 変える前と後の画面を撮って比べる（字の幅が変わると全部の画面の並びが動く）。英語の画面を等倍で読む | 3（全部の画面に出る字なので、形や幅を変えたら4） |
| 中国語（簡体字、2027-01-02。`localization/ui_strings.csv` の `zh` の列、字体 `assets_bossmaker/fonts/MCPixel*.ttf` と `RBMDesktop.ZH_FONTS`、文字の入った絵 `*_zh.png`、言語を変えた時の字体の付け替え `RBMDesktop.refresh_fonts`） | `test_rbm_chinese_2027_01_02`（言葉が全部ある・%d などの印・字がある・絵がある・言語を変えた時に字体が残らない）・`test_rbm_translation_keys`・`test_rbm_locale_auto_detect`・`test_rbm_locale_switch`。文字を足したら、日本語・英語・中国語の3つとも。**字が置き場所に収まるかを見るテストは、どれも3つの言語で回す**（`for loc in ["ja", "en", "zh"]`。2027-01-02: 日本語と英語だけで見ていて、中国語だけ戦闘の技の説明が「戻る」を窓の外へ押し出していた） | 3つの言語の実画面（中国語の小さい字は日本語より横に広く、行も高い）。画面が変わったら、ガイドの絵 `ui/guide_book/*_zh.png` も字の途中で切れていないか見る。ゲームの中で言語を切り替えた後の主な画面 | 2〜3 |
| 戦闘のドット絵の窓（`rbm_battle_hud_pixel.gd`、挑戦の戦闘）と、その上まで塗る演出（機械武者の覚醒後の全体攻撃で画面が沈む墨の黒、`rbm_musha_ink_director.gd` の HUD のカバー）。窓の線（テストバトルとクリアチェックの欄では角の印と発光）は欄の外へ出るので、線を描く部品には出る幅の `EDGE_META` の印を付ける（付け忘れると、沈んだ画面に線と「TURN」の札だけが残る。2027-01-02） | `test_rbm_battle_hud_pixel`・`test_rbm_battle_hud_c`・`test_rbm_musha_ink_integration`（窓の線と札まで隠れる） | 機械武者の覚醒後の全体攻撃で画面が黒に沈む場面を、挑戦の戦闘で見る | 2 |
| ボスの自己強化・回復の表示とログ（2027-01-02。窓の下の「攻撃力 2倍 あと3ターン」`rbm_boss_boost_badge.gd`、ボスの周りの上向きの印 `rbm_damage_numbers.gd`、ログの「攻撃力 2倍」「HPが 800 回復」`rbm_battle_log_view.gd`） | `test_rbm_boost_and_heal_2027_01_02` ＋ `test_rbm_battle_hud_pixel`・`test_rbm_battle_hud_c`・`test_battle_presentation` | `verify_battle_ui_gpu`、強化と回復をするボスの実画面とログ | 2〜3 |
| 矢印キーの移動（2027-01-02。`src/bossmaker/rbm_arrow_keys.gd`。同じ段・同じ列の隣を選ぶ。`RBMGameRoot` が1つだけ持つ） | `test_rbm_arrow_keys_2027_01_02`（段・列・一覧の隠れた行・作成の入口と見本の Esc・通報の紙の後ろへ行かない）＋ `test_rbm_cassette_audit_2026_12_23`・`test_rbm_boss_book_2026_12_30`・`test_rbm_tv_ending`・`test_rbm_quality_pass_2026_10_18` | `verify_menu_screens_gpu`・`verify_result_screens_gpu`・`verify_appearance_picker_awakening_gpu`。画面を足した時は、上下左右を実画面で押して見た目の並びと合うか |
| アカウントページ（2026-12-03、案C。`src/bossmaker/account/`: `rbm_account_page.gd`・`rbm_account_stats.gd`（挑戦・勝利の回数）、ホームの「アカウント」は `rbm_game_root.gd`、討伐記録に残す名前は `rbm_defeat_record.gd`、数える所は `rbm_challenge_entry.gd`） | `test_rbm_account_page` ＋ `test_rbm_defeat_record`・`test_rbm_challenge_hub_and_discovery`・`test_rbm_translation_keys`。`rbm_challenge_entry.gd`・`rbm_game_root.gd` を触ったら全GUT | `verify_account_page_gpu`（ホームから本物のクリックでカード・倒したボス・作ったボス、日本語・英語、数と文字のはみ出し） | 2〜4（A） |
| 戦闘の速さ（1倍／2倍、2026-12-03。`rbm_battle_speed.gd`、ボタンは `rbm_fullscreen_battle_ui.gd`、保存は `rbm_game_settings.gd`。2026-12-07 から覚醒（ボス・味方）も登場・勝利と同じく常に1倍） | `test_rbm_battle_speed` ＋ `test_rbm_battle_hud_c`・`test_rbm_phase35_step4_battle_ui`・`test_rbm_encounter`・`test_rbm_game_settings`・`test_battle_presentation`。`rbm_fullscreen_battle_ui.gd` を触ったら全GUT | `verify_battle_speed_gpu`（`gpu_runner.tscn` 経由。2倍を選んだ本番の挑戦の画面で、登場・ボスの覚醒・味方の覚醒・撃破が1コマも2倍にならず、攻撃は2倍）、`verify_battle_ui_gpu`、2倍の実画面の音付き動画（命中と音がずれない・登場と覚醒と勝利は1倍。撮り方 `prototypes/battle_speed_2026-12-07/tools/speed_exempt_demo.gd`、左上に今の速さを出す） | 2〜4（A） |
| プレイ体験監査の修正（2026-10-17: 確認と結果パネルの重なり・SIMPLE の行動の画面と使用率・回復量の上限 99,999・保存したボス戦の公開状態・オンライン一覧の通信の待ち時間と並行・最新の行動の欄・通信の失敗の文・翻訳の書式・挑戦の記録の Steam の準備・挑戦トップの検索とランダム（オンライン公開ボス、公開ID）） | `test_rbm_play_audit_fixes` ＋ 触れた領域の行（Creator の共有の処理・挑戦・オンライン・戦闘画面のUI・翻訳）。SIMPLE の行動の画面なら `test_rbm_creator_flow`・`test_rbm_codex_review2_skill_lifecycle`・`test_rbm_realplay1_ui_polish`・`test_rbm_creator_localization_audit_fixes`。検索・ランダムなら `test_rbm_challenge_hub_and_discovery`・`test_rbm_online_boss_list_view`。Edge Function（`supabase/functions`、`search-bosses`・`random-boss` と `_shared`）を変えたら、そのフォルダで `deno test`（全関数） | `verify_step3_action_name_update_gpu`・`verify_step3_vertical_scroll_gpu`・`audit_creator_horizontal_scroll_gpu`・`verify_creator_save_reopen_lifecycle_gpu`・`verify_battle_ui_gpu`・`verify_menu_screens_gpu`、両モードの行動の作成・編集・保存・再読み込みの実機の録画 | 3（保存の形に触れたら 4（A）） |
| 戦闘画面のUI（戦闘の画面・HUD） | `test_rbm_phase35_step3_battle_input_validity`・`test_rbm_phase35_step4_battle_ui`・`test_rbm_realplay1_ui_polish`・`test_rbm_world_ui`・`test_rbm_clear_check`・`test_rbm_challenge_flow`・`test_rbm_battle_backgrounds` から関係するもの。`rbm_battle_ui_kit.gd` の共有の関数なら、`grep` で呼び出し元（presenter・3つの戦闘の画面・演出）を確かめて範囲を決める | 実画面（影響する解像度）、`verify_battle_ui_gpu` | 2〜3 |
| 戦闘の結果・クリアチェックの開始・保存の画面（`rbm_battle_result_panel.gd`・`rbm_result_screen_kit.gd`、3つの戦闘画面の結果の欄、`rbm_creator_clear_check_view.gd` の開始の画面、`rbm_creator_save_view.gd`。2026-10-18 採用: 結果は案C、クリアチェックと保存は案A。挑戦の結果は 2026-12-17 から次の行の「テレビのエンディング」） | `test_rbm_result_screens`（ボタンが現れるまでキーでもマウスでも押せない。2027-01-02: 見えないボタンが選ばれていて、Enter の連打で結果を見ないまま進んだ。クリアチェックの開始の画面も、見えない「開始する」をマウスで押せた） ＋ `test_rbm_clear_check`・`test_rbm_challenge_flow`・`test_rbm_creator_save_load`・`test_rbm_creator_save_reopen_lifecycle_regression`・`test_rbm_e2e_full_journey`・`test_rbm_advanced_e2e_full_pipeline`・`test_rbm_realplay1_ui_polish`・`test_rbm_realplay2_ui_polish`・`test_rbm_realplay3_ui_japanese_and_flow`・`test_rbm_play_audit_fixes`・`test_rbm_encounter`。3つの戦闘画面の `refresh()`・`start_battle()` に触れたら全GUT | `verify_result_screens_gpu`（本物のクリックで挑戦の勝ち負け・クリアチェックの成功→保存・失敗・TEST BATTLE。日本語・英語、1280×720 と 1920×1080、`--shots=1` で写真、`--video=1` と `--write-movie` で動画。実時間では結果の画面を出すフレームと、戦闘画面を開いてからの3秒のフレーム時間も測る）・`verify_world_ui_install_gpu`・`verify_encounter_gpu`（クリアチェック）・`verify_creator_save_reopen_lifecycle_gpu` | 2〜3（戦闘画面の流れは 4（A）） |
| 挑戦の戦闘の終わり「テレビのエンディング」（2026-12-17 採用。`src/bossmaker/visuals/encounter/rbm_tv_ending.gd`・`rbm_ending_letters.gd`（飾り字）・`rbm_fallen_allies.gd`（決着で倒れる味方）、`rbm_battle_result_panel.gd` の `STYLE_TV`、`rbm_victory_player.gd`・`rbm_victory_banner.gd` の `tv`、素材 `assets_bossmaker/ui/ending_tv/`・`audio/encounter/end_*.wav`。ボスを足したら `boss_<見た目のID>.png` も要る。木のテレビと部屋のコマ画像 `assets_bossmaker/ui/entry_cassette/plates_end_*.res` は、引き方 `pull_scale()` か終わりの絵を変えたら焼き直す） | `test_rbm_tv_ending` ＋ `test_rbm_encounter`・`test_rbm_result_screens`・`test_rbm_challenge_flow`・`test_rbm_battle_hud_pixel`・`test_rbm_survival_exit`。`refresh()`・`start_battle()`・`RBMEncounterDirector` の流れに触れたら全GUT | `verify_tv_ending_gpu`（`--cases=win:dragon:hero+tank,lose:musha,survive:golem`、`--time=night`／`day`、`--locale=en`、`--name=`、`--marks=` で時刻ごとの写真。付けなければ実時間のフレーム時間）・`verify_encounter_gpu`・`verify_result_screens_gpu`。録画の動画 | 2〜3（戦闘画面の流れは 4（A）） |
| カセットの世界の画面（2026-12-23。パソコンの画面の部品 `src/bossmaker/desktop/`（`RBMDesktop`・`RBMDesktopDialog`・`RBMDesktopControls`、公開の演出 `rbm_publish_transfer_fx.gd`、ホーム `rbm_desktop_home.gd`）、英語の数 `rbm_plural.gd`、カセットの棚 `rbm_challenge_hub_view.gd`、テレビへの差し込み `rbm_tv_entry.gd` と音 `assets_bossmaker/audio/encounter/cassette_insert.wav`） | `test_rbm_cassette_audit_2026_12_23`・`test_rbm_cassette_audit_text_2026_12_23`・`test_rbm_cassette_label_2027_01_02`（カセットの絵の置き方 `RBMCassette._place`: 窓に入る体は切れない・頭はいつも窓の中）・`test_rbm_creator_sheet_mouse_2026_12_23` ＋ 変えた画面のテスト（Creator・挑戦・アカウント・BGM の行）。差し込みは `test_rbm_tv_entry_2026_12_16`・`test_rbm_encounter`・`test_rbm_audio` | `verify_world_ui_install_gpu`・`verify_window_close_gpu`・`verify_menu_screens_gpu`、差し込みは `verify_encounter_gpu`。日本語・英語の実画面（文字の切れ・重なり）と、本物のマウス・キーでの操作 | 2。`src/bossmaker/desktop/` の共有の部品を変えたら 3 |
| 押した時の短い演出（2026-12-24、12か所: ホームの「挑戦」「ボス作成」・手に取る・SIMPLE⇔HARDCORE・おまかせ・モード選び・外見のシール・行動の追加・作者クリアのはんこ・保存・右の列の窓とレコード・終了。土台 `src/bossmaker/desktop/fx/rbm_desk_fx.gd`（`RBMDeskFx`）と1か所ずつの `rbm_*_fx.gd`、`rbm_record_view.gd`、保存した後の棚 `rbm_saved_shelf.gd`、音 `assets_bossmaker/audio/desk/`、絵 `assets_bossmaker/ui/desk/`）。画面の切り替え・保存などは押した時に済ませ、その上に重ねるだけ。画面の無い実行（GUT）では出ない（`RBMDeskFx.mode = "on"` で出せる） | `test_rbm_desk_fx_2026_12_24` ＋ 重ねる画面のテスト（保存・作成・棚・BGM・ホームの行）。`rbm_game_root.gd`・`rbm_audio.gd`・`rbm_menu_bgm.gd` に触れたら全GUT | `verify_desk_fx_gpu`（12か所を本物のクリックで2周。演出が出て自分で終わる・終わった後に部品が残らない・実時間のコマの重さ。最後に、一覧がなかなか届かない時の待っている画面と曲。`--size=1920x1080`・`--locale=en`・`--mc-demo`・途中の絵は `--shots=1`）。動き・音を変えたら、承認された動画とくらべる録画。通信を待つ演出は、偽物の一覧がすぐ届くと待っている間を通らないので、遅い場合も必ず見る | 2〜4（A） |
| 重ねて出す窓の順番（2026-12-24。ガイド・窓の×の確認・ボス作成の設定の紙・戦闘のメニュー／確認／ログ／結果。描く順の値は `rbm_desktop.gd` の `Z_SHEET_DIM`・`Z_SHEET`・`Z_GUIDE` と `rbm_fullscreen_battle_ui.gd` の `Z_HUD`・`Z_WINDOW`、窓の×の確認は `rbm_desktop_creator.gd` の `_install_exit_dialog`、上の STEP の札は `rbm_desktop_parts.gd` の `StepTabs`） | `test_rbm_overlay_order_2026_12_24`（上の STEP の札は3つの言語で見る。調べる部品は `tests/bossmaker/overlay_order.gd`。新しく重ねる窓を作ったら、その窓もここで確かめる）＋ `test_rbm_battle_hud_pixel`（戦闘の窓が開いている間、後ろのボタンをキーボードで選べない。窓を足したら `RBMDesktop.guard_focus` を付ける。戦闘ログは矢印・PageUp／PageDown・Home／End で読み返せる。2027-01-02: 戦闘の詳細・ログ・メニュー・確認だけ付いていなくて、詳細を開いたままスペースキーを押すと後ろで攻撃が動いた）＋ `test_rbm_creator_guide_2026_12_09`・`test_rbm_window_close_unsaved_confirm`・`test_rbm_cassette_audit_2026_12_23` | `verify_window_close_gpu`・`verify_menu_screens_gpu`。ボス作成の全 STEP でガイドと窓の×、戦闘で攻撃した直後にメニューと「やめる」を、本物のクリックで開いた実画面 | 2〜3 |
| ホーム・タイトル（`rbm_game_root.gd` 以外。「挑戦」「ボス作成」のカードの絵 `home_monitor/rbm_home_card_art.gd`） | `test_rbm_home_monitor_transition`・`test_rbm_phase35_title_screen`・`test_rbm_title_effects`・`test_rbm_boss_room_title` | 実画面か動画、`verify_home_monitor_gpu` | 2〜3 |
| おしらせに届く手紙と、本の形のガイド（2026-12-30。初めての起動でも歓迎の画面・ガイド・引き継ぎの確認は自分からは開かず、ホームのおしらせに手紙が届くだけ。`src/bossmaker/desktop/rbm_home_notice.gd`・`fx/rbm_welcome_letter_fx.gd`、ガイド `rbm_demo_guide.gd`・`rbm_guide_pages.gd`・`desktop/rbm_guide_book.gd`・`fx/rbm_guide_book_fx.gd`、絵 `assets_bossmaker/ui/welcome/`・`ui/guide_book/`、音 `desk_news`） | `test_rbm_welcome_letter_2026_12_30`・`test_rbm_demo_trial_2026_10_29`・`test_rbm_edition`・`test_rbm_creator_guide_2026_12_09`・`test_rbm_overlay_order_2026_12_24`・`test_rbm_menu_bgm`・`test_rbm_translation_keys`。ページや文を足したら、もくじの行と英語の訳も | `verify_welcome_guide_gpu`（本物のクリックと実時間のコマの重さ。`--size=1920x1080`・`--locale=en`・`--mc-demo`・全ページの絵は `--shots=1`）。動きを変えたら、開く・めくる・閉じるの始めの数コマを1コマずつ見る（写しの描き上がりを待つ間のちらつき） | 2〜3 |
| 製品版／体験版（`rbm_edition.gd` の RBMEdition、体験版の保存先・制限・ガイド `rbm_demo_guide.gd`・製品版への引き継ぎ `rbm_demo_carry_over.gd`、通信の入口 `rbm_boss_api_adapter.gd`、サーバー `supabase/functions/_shared/edition.ts`） | 全GUT（保存・通信の土台と `rbm_game_root.gd`）。先に `test_rbm_edition`・`test_rbm_creator_save_load`・`test_rbm_boss_publisher`・`test_rbm_online_boss_list_view`・`test_rbm_steam_config`。サーバーは `deno test supabase/functions` | 体験版を `--mc-demo` で起動した実画面（HARDCORE の製品版限定・ボス4体）、製品版（引数なし）が変わらないこと | 4（A） |
| 起動の HAMAL のロゴ（`src/bossmaker/logo_intro/`、絵と音は `tools/hamal_logo/`）と、ANGLE で描く PC の最初の起動だけの準備（2026-12-25。`rbm_shader_prep.gd`: 全部のシェーダーをロゴの前に1回ずつ描く） | `test_rbm_logo_intro`・`test_rbm_shader_prep` ＋ `test_rbm_home_monitor_transition` | `verify_logo_intro_gpu`、書き出した版の最初の起動と2回目の起動 | 2 |
| 図形のまとめ描き（2026-12-25。`src/bossmaker/visuals/rbm_shape_batch.gd`・`rbm_musha_ink_dots.gd`。使っているのは宇宙飛行士・機械武者・スライムの演出、黒竜の覚醒、登場・退場の粒 `rbm_encounter_fx.gd`、紳士・ぬいぐるみ（覚醒後）・宇宙飛行士（覚醒後）の耐久勝利の退場、技名の帯 `rbm_battle_skill_banner.gd`、足元の影 `rbm_fullscreen_battle_ui.gd` の `GroundShadows`） | `test_rbm_shape_batch` ＋ 使っている所のテスト（`test_astronaut_presentations`・`test_slime_presentations`・機械武者のテスト・`test_rbm_battle_ui_2026_12_14`・`test_rbm_encounter`・`test_rbm_survival_exit`） | まとめる前と後の絵を実GPUで画素まで比べる（標準の OpenGL と ANGLE の両方） | 2 |
| `rbm_game_root.gd`・画面の切り替え | 全GUT | `verify_world_ui_install_gpu`・`verify_window_close_gpu`、実機 | 4（A） |
| 音（`rbm_audio.gd`・`rbm_audio_catalog.gd`・音源・バスの設定 `default_bus_layout.tres`） | `test_rbm_audio`・`test_musha_audio_levels`・`test_rbm_audio_bus_layout`（全体 +3dB・上限 -1dB）・その音を鳴らす演出・画面のテスト | 実際のゲームの音量での再生と音量のバランス（[AUDIO.md](AUDIO.md)）、`verify_se_playback` | 音源だけは 1、再生の仕組みは 3（全画面が使う API を変えたら 4） |
| ボス専用BGM（選曲 `rbm_boss_bgm.gd`・再生 `rbm_battle_bgm.gd`・曲 `assets_bossmaker/audio/bgm/<boss_id>/`） | `test_rbm_boss_bgm`（置いた曲の命名規則と取り込みの loop も確かめる）＋ `test_rbm_menu_bgm`（全30曲の戻り先・長さ・大きさ・題の英語）。鳴らし方を変えたら ＋ `test_battle_presentation`・`test_rbm_encounter`・`test_rbm_battle_backgrounds`。presenter の `entry_started` を変えたら上の「演出の進め方の契約」の行 | `verify_boss_bgm_gpu --boss=<boss_id>`（本物の戦闘で、登場の後に鳴る・覚醒で切り替わる・決着で消える・ホーム画面で鳴らない・メニューの曲と重ならない。覚醒後の曲は演出の終わりから2コマ以内）を音入りで録って聞く。曲を足したら3周以上続けて鳴らし、継ぎ目（無音・プチッという音・頭へ戻る時の音楽のつながり）を聞いて確かめる | 曲だけを足すなら 1、鳴らし方は 3 |
| メニューの曲と BGM を聴くページ（2026-12-07。曲の一覧 `rbm_bgm_catalog.gd`・メニューの曲 `rbm_menu_bgm.gd`・ページ `rbm_music_room.gd`・画面ごとの選曲とホームの「BGM」は `rbm_game_root.gd`・試聴を重ねない所は `rbm_settings_panel.gd`・曲 `assets_bossmaker/audio/bgm/menu/`） | `test_rbm_menu_bgm` ＋ `test_rbm_boss_bgm`・`test_rbm_game_settings`・`test_rbm_translation_keys`・`test_rbm_account_page`。`rbm_game_root.gd` を触ったら全GUT。曲を差し替えたら `test_rbm_menu_bgm` の `TRACKS` と `RBMBgmCatalog.LENGTHS` を直してから流す | `verify_music_room_gpu`（`gpu_runner.tscn` 経由、`--size=1920x1080` も。`--edition=product|demo`・`--locale=ja|en` で分けると同時に回せる。製品版・体験版×日本語・英語で、タイトル画面の曲が Music バスで聞こえる・タイトルのコマの重さ・「再生中」の欄の題の訳（日本語の画面だけ）と重なり・ホームの「BGM」の位置・画面ごとの曲が Music バスで聞こえる・ページでメニューの曲が止まる・押した曲の再生／一時停止／次の曲・閉じるとホームの曲が続きから・文字のはみ出し・ページを開くコマの重さとホームで前もって作る間のコマ）、`verify_boss_bgm_gpu`、`verify_account_page_gpu`。ゲームの音量で聞いて、継ぎ目と画面の切り替えの消え方を確かめる | 2〜4（A） |
| 翻訳・文字（`localization/ui_strings.csv`） | `test_rbm_locale_switch`・`test_rbm_creator_localization_audit_fixes`・`test_rbm_realplay3_ui_japanese_and_flow`・`test_rbm_ally_display_names` | 日本語・英語の実画面 | 2 |
| Steam | `test_rbm_steam_auth`・`test_rbm_steam_config` | — | 2 |
| ライセンスの表示（`licenses/`・作る道具 `tools/license_notices.gd`・`tools/make_license_notices.gd`）、同梱の部品・文字・他者の素材の入れ替え、Godot の版上げ、書き出し・Steam のアップロード準備の道具（`tools/build_release_windows.sh`・`tools/prepare_steam_*.ps1`・`tools/verify_steam_upload.ps1`） | `test_rbm_license_notices`（文書が最新・全部の部品と文字・exe の情報欄・新しい由来の記録の見落とし） | 道具を変えたら実際に書き出して、exe の横に `LICENSES.txt`・`GODOT_COPYRIGHT.txt` があり、アップロード準備の `content/` に入って確認が通ることを見る | 1 |
| 1つのテストファイルだけの変更 | 変えたテスト ＋ そのテストと関係するテスト（同じ機能の契約テスト・同じ補助を使うテスト）＋ 必要に応じて単独起動（§8）。全GUTは Level 4 に当たる時だけ | — | 1 |
| 検証ツール（`tools/verify_*`）だけの変更 | 変えたツールを実際に流す。共有のツール（`verify_battle_visuals_gpu.gd` を継承するツール、`tools/gpu_runner.tscn`）なら、それを使うツールも流す | 変えたツールそのもの | 1〜2 |
| テストの共有の土台（`tests/bossmaker/presentation_assets_ready.gd` など、複数のテストが使う補助） | それを使うテストすべて（`grep` で探す）＋ 単独起動（§8） | — | 2 |
| GUT そのもの（`addons/gut/`）・GUT の起動のしかた | 全GUT | — | 4（A） |
| 品質文書（Markdown）だけ | GUT は不要。リンクの切れ・ファイル名を確かめる | — | — |

- 表は最低限の目安。§2 で調べた呼び出し元・共有の状態に応じて足す。
- 迷った時は上のレベルを選んでよいが、何が分からなかったかを書く（§3 B）。

---

## 6. 実画面・映像・音の確認（GUT だけで完了にしない）
次の区分で、必要な確認を選ぶ。**「GUTが通ったから実画面・動画の確認は不要」とは判断しない。**

| 変更の種類 | 必要な確認 |
|---|---|
| 見た目の変更（タイトル画面・ドット絵のアニメーション・VFX・戦闘演出・背景の見た目） | 実画面か動画での目視を原則必須（PRO_QUALITY_BIBLE §5 の Video。動きはコマ送りも）。その対象の `tools/verify_*` があれば、それも流す（`CLAUDE.md`） |
| UI の配置の変更 | 実画面と、影響する解像度（1280×720 と、その変更で崩れうるもの。例: 1920×1080・縮小・4:3寄り）。その画面の `tools/verify_*` があれば、それも流す（`CLAUDE.md`） |
| GPU の描画の変更（シェーダー・SubViewport・描画の順・合成） | 関連する実GPU検証（`tools/verify_*`）と、実時間のフレーム時間（[PERFORMANCE.md](PERFORMANCE.md) §3） |
| 音の変更 | 実際のゲームの音量での再生と、音量のバランス（[AUDIO.md](AUDIO.md)） |
| ロジックだけの変更 | 影響範囲に応じて選ぶ。画面に出る結果が変わりうるなら、実機で1回確かめる |

- すべての変更で、全部の GPU 検証ツール・全部の解像度を機械的に確かめる必要はない。変更に関係するものを選ぶ。
- 確認を省く時は、その理由を報告に書く（例: 「表示が変わらないことを画素の比較で確かめた」「変更は内部の名前だけで、画面に届く値は変わらない」）。理由を書けない時は省かない。
- 全GUTを省いた分、Visual Review を省くことはしない。見た目・動きの良し悪しは、映像をユーザーが見て決める（PRO_QUALITY_BIBLE §3）。

---

## 7. 報告
作業の完了の報告には、少なくとも次を書く。

```
実行したテスト：
結果：
全GUTを実行したか：
その理由：
```

例（全GUTを実行した時）:
```
全GUTを実行した理由：
rbm_battle_stage.gd の行動の進め方を変え、全ボス・全味方・通常の戦闘・クリアチェックが通るため（Level 4 A）。
```

例（関連テストだけの時）:
```
実行したテスト：武者の演出の関連 5ファイル・78件、verify_musha_gpu、単体の動画
全GUTを省いた理由：
変更は武者の専用の presentation の中に閉じていて、共有の戦闘の状態・UI・素材の読み込みは変えていないため（Level 1）。
```

- 想定外の失敗があった時は、§4.1 のどれに切り分けたか（既知・退行・実行環境）と、その根拠を書く。未解決の失敗は未解決と書く。
- §6 の確認を省いた時は、その理由を書く。

---

## 8. テストの実行順への依存
- テストの実行順のおかげでたまたま通る状態を作らない・残さない（QA-06 で、全GUTでは通るのに1ファイルだけ起動すると落ちる演出のテストが見つかった）。
- 大事な契約テストは、必要に応じて単独起動（1ファイルを1回の起動で）・きれいな状態でも通ることを確かめる。
- 毎回すべてを別々に起動する必要はない。重点を置く時: 実行順への依存が疑われる時、共有の cache・事前読み込み・static・autoload・テストの共有の補助を変えた時。
- 起動のしかた（リポジトリのルートで）:
  - 1ファイル: `Godot_v4.7.2-stable_win64_console.exe --headless --path . -s res://addons/gut/gut_cmdln.gd -gtest=res://tests/bossmaker/<ファイル>.gd -gexit`
  - 複数のファイル（1回の起動で）: `-gtest=` を並べる
  - 全GUT: [README.md](../../README.md) の「全テスト」

---

## 9. 全GUTの役割
- 毎回の変更では実行しなくても、全GUTはなくさない。大きな節目・統合の後・リリースの前・広い変更・影響範囲が分からない時の、最後の回帰の安全網。
- [PRO_QUALITY_BIBLE.md](PRO_QUALITY_BIBLE.md) §1.1 の Release Gate の「全GUT」は、リリース候補・大きな統合の時（§3 Level 4 D）の確認。個々の作業では、その作業のレベルのテストで、Release Gate に関わる部分（クラッシュ・ゲームロジックの退行など）を確かめる。
- 全GUTの規模（参考値。2026-10-08、作業ツリー全体）: 95ファイル／1,693件／40,872 assert、失敗0・エラー0。参照機で約10分。PC がスリープすると GUT の表示時間が大きく伸びるので、時間を比べる時はスリープの有無を確かめる。
