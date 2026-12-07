-- 復旧用（問題が出た時だけ手で流す。migration ではない）: 20261208000000_add_author_avatar_to_bosses.sql の直前に戻す。
-- 先に、author_avatar を読み書きする関数（publish-boss・set-author-avatar・一覧の関数・get-boss）を前の版へ戻す
-- （列を消してから戻すと、その間の一覧・公開が失敗する）。
-- 流し方（リポジトリの直下）: supabase db query --linked -f supabase/rollback/20261208000000_drop_author_avatar_from_bosses.sql
-- 続けて: supabase migration repair --status reverted 20261208000000
-- ボスの行・公開状態は消えない（author_avatar の列だけを消す。作者の画像は初期の画像に戻る）。
begin;
alter table public.bosses drop constraint if exists bosses_author_avatar_format;
alter table public.bosses drop column if exists author_avatar;
commit;
