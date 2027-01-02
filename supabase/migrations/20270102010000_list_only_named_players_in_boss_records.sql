-- 2027-01-02 「倒した人の記録」に並べるのは、名前・のせる／のせないを届けた人（＝この機能のある版で倒した人）だけにする。
--
-- なぜ: player_profiles の行が無い人（この機能より前の版で倒した人・挑戦者の数を入れるために作った行）は、名前もターンも分からない。
-- そのまま並べると「無名・--ターン」が1〜50位を埋め、新しい版で最初に倒した人が一覧に出ない。
-- 変えたこと: 行が無い人は「のせない」と同じに扱う（人数 total には数える）。自分だけは、行が無くても自分の行を見られる。
-- 新しい版で一度でも倒せば名前が届き、前の版で倒した分も、その時の日付で並ぶ。
-- 権限は変わらない（create or replace は今の権限を残す）。戻し方: supabase/rollback/20270102010000_list_everyone_in_boss_records.sql
create or replace function public.boss_record_board(p_boss_id uuid, p_steam_id text, p_limit integer default 50)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select public.record_board_json(coalesce(jsonb_agg(jsonb_build_object(
        'sid', r.challenger_steam_id, 'at', r.first_cleared_at, 'turns', r.best_clear_turns,
        'name', coalesce(p.display_name, ''), 'avatar', coalesce(p.avatar, ''),
        'show', coalesce(p.show_records, r.challenger_steam_id = p_steam_id))), '[]'::jsonb),
        p_steam_id, least(greatest(p_limit, 1), 100))
    from public.boss_challenge_records r
    join public.bosses b on b.id = r.boss_id and b.is_published
    left join public.player_profiles p on p.steam_id = r.challenger_steam_id
    where r.boss_id = p_boss_id and not r.by_owner and r.result_clear_count > 0;
$$;
