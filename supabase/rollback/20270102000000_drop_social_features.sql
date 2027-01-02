-- 復旧用（問題が出た時だけ手で流す。migration ではない）: 20270102000000_social_features.sql の直前に戻す。
-- 先に、social・list-liked-bosses を消し、submit-battle-result・set-author-avatar・一覧の関数を前の版へ戻す
-- （列を消してから戻すと、その間の一覧が失敗する）。
-- 流し方（リポジトリの直下）: supabase db query --linked -f supabase/rollback/20270102000000_drop_social_features.sql
-- 続けて: supabase migration repair --status reverted 20270102000000
-- 消えるもの: いいね・通報・記録に出す名前・挑戦状の名簿・最短ターン。ボス・挑戦者数・クリア率・難関の認定は消えない。
begin;
drop function if exists public.set_boss_like(uuid, text, boolean), public.report_boss(uuid, text, text), public.save_player_profile(text, text, text, boolean),
    public.record_clear_turns(uuid, text, integer), public.boss_record_board(uuid, text, integer), public.submit_letter_clears(text, jsonb),
    public.letter_totals(), public.letter_record_board(text[], text, integer), public.my_boss_likes(text), public.record_board_json(jsonb, text, integer);
drop table if exists public.boss_likes, public.boss_reports, public.player_profiles, public.letter_clears;
drop index if exists public.bosses_published_likes_idx;
alter table public.bosses drop constraint if exists bosses_like_count_valid, drop column if exists like_count;
alter table public.boss_challenge_records drop constraint if exists boss_challenge_records_best_turns_valid, drop column if exists best_clear_turns;
commit;
