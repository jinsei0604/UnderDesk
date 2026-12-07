-- 2026-12-07 アカウントの画像（作者名の横に出す画像。ユーザー決定「ゲームの絵から選ぶ」）。
--
-- author_avatar: 作者が選んだゲームの絵の id（味方・ボスの顔など、例 'musha'）。空は「選んでいない」で、ゲームは初期の画像を出す。
-- 画像そのものはサーバーに置かない（ゲームが id から絵を出す。保存・転送の費用が増えない・不適切な画像が出ない）。
-- 書くのは publish-boss（公開・更新の時、ゲームが送った id）と set-author-avatar（画像を変えた時、その人のボスすべて）。
-- 一覧・検索・ランダム・人気・高難度・未挑戦・詳細（get-boss）が返す。SteamID は今までどおり返さない。
-- 今ある行は '' （初期の画像）。
--
-- 変えないもの: 表の権限・RLS（bosses は Edge Functions（service_role）だけが読み書き。列の権限は表の権限に従う）。
-- 適用の順序: この migration → 関数のデプロイ（逆にすると、無い列を読んで一覧が失敗する）。
-- 戻し方: 先に関数を前の版へ戻してから supabase/rollback/20261208000000_drop_author_avatar_from_bosses.sql

alter table public.bosses
    add column if not exists author_avatar text not null default '';

alter table public.bosses
    drop constraint if exists bosses_author_avatar_format;
alter table public.bosses
    add constraint bosses_author_avatar_format check (author_avatar ~ '^[a-z0-9_]{0,40}$');
