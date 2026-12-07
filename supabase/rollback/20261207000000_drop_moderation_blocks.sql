-- 復旧用（問題が出た時だけ手で流す。migration ではない）: 20261207000000_moderation_blocks.sql の直前に戻す。
-- 先に、moderation_blocks を読む publish-boss を前の版へ戻す（表を消してから戻すと、その間の公開が失敗する）。
-- 流し方（リポジトリの直下）: supabase db query --linked -f supabase/rollback/20261207000000_drop_moderation_blocks.sql
-- 続けて: supabase migration repair --status reverted 20261207000000
-- 管理者が止めた記録は消える（止めたボスは is_published = false のまま残る。作者は公開し直せるようになる）。
begin;
drop table if exists public.moderation_blocks;
commit;
