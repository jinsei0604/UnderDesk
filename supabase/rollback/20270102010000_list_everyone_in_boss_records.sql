-- 20270102010000_list_only_named_players_in_boss_records を取り消す（名前を届けていない人も「無名」で並ぶ形へ戻す）。
-- 続けて: supabase migration repair --status reverted 20270102010000
create or replace function public.boss_record_board(p_boss_id uuid, p_steam_id text, p_limit integer default 50)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select public.record_board_json(coalesce(jsonb_agg(jsonb_build_object(
        'sid', r.challenger_steam_id, 'at', r.first_cleared_at, 'turns', r.best_clear_turns,
        'name', coalesce(p.display_name, ''), 'avatar', coalesce(p.avatar, ''), 'show', coalesce(p.show_records, true))), '[]'::jsonb),
        p_steam_id, least(greatest(p_limit, 1), 100))
    from public.boss_challenge_records r
    join public.bosses b on b.id = r.boss_id and b.is_published
    left join public.player_profiles p on p.steam_id = r.challenger_steam_id
    where r.boss_id = p_boss_id and not r.by_owner and r.result_clear_count > 0;
$$;
