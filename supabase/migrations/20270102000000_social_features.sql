-- 2027-01-02 いいね・通報・倒した人の記録（名前とターン）・HAMALからの挑戦状の名簿（ユーザー決定 2027-01-01〜02）。
--
-- 足すもの（今ある表の行・関数・数え方は変えない）:
--   bosses.like_count                         いいねの数（一覧・詳細で出す。数えるのは set_boss_like() だけ）
--   boss_challenge_records.best_clear_turns   その人の一番短いターン（戦闘チケットで数えた勝ちの分だけ。この migration より前の勝ちは null）
--   boss_likes        だれがどのボスにいいねを付けたか（1人×1ボスで1つ）
--   boss_reports      通報（1人×1ボスで1つ。作者には見えない。見るのは管理者の道具 supabase/tools/moderate_bosses.mjs）
--   player_profiles   記録に出す名前・画像と、のせる／のせない（ゲームのアカウントページの値。Steam の名前は入れない）
--   letter_clears     HAMALからの挑戦状を倒した記録（倒した日時はサーバーに届いた時刻）
--
-- 権限（supabase/functions/README.md の決まり）: 4つの表は誰にも直接の権限を出さない（service_role も）。読み書きは下の
-- SECURITY DEFINER の関数だけで、実行できるのは service_role（Edge Functions の social・submit-battle-result・set-author-avatar）だけ。
-- SteamID は関数の外へ返さない（自分の行だけ me = true を付ける）。
-- 限界: 挑戦状はオフラインの戦闘なので、勝ったこと・ターン数は確かめられない（ゲームの申告のまま。おかしな行は管理者が消す）。
-- 適用の順序: この migration → 関数のデプロイ（逆にすると、無い列を読んで一覧が失敗する）→ ゲームの更新。
-- 戻し方: 先に関数を前の版へ戻してから supabase/rollback/20270102000000_drop_social_features.sql

alter table public.bosses add column if not exists like_count integer not null default 0;
alter table public.bosses drop constraint if exists bosses_like_count_valid;
alter table public.bosses add constraint bosses_like_count_valid check (like_count >= 0);
create index if not exists bosses_published_likes_idx on public.bosses (like_count desc, published_at desc, id) where is_published;

alter table public.boss_challenge_records add column if not exists best_clear_turns integer;
alter table public.boss_challenge_records drop constraint if exists boss_challenge_records_best_turns_valid;
alter table public.boss_challenge_records add constraint boss_challenge_records_best_turns_valid
    check (best_clear_turns is null or best_clear_turns between 1 and 9999);

create table if not exists public.boss_likes (
    boss_id uuid not null references public.bosses(id) on delete cascade,
    steam_id text not null check (steam_id ~ '^[0-9]+$'),
    created_at timestamptz not null default now(),
    primary key (boss_id, steam_id)
);
create index if not exists boss_likes_steam_idx on public.boss_likes (steam_id, created_at);

create table if not exists public.boss_reports (
    id bigint generated always as identity primary key,
    boss_id uuid not null references public.bosses(id) on delete cascade,
    reporter_steam_id text not null check (reporter_steam_id ~ '^[0-9]+$'),
    reason text not null check (reason in ('words', 'personal', 'copied', 'other')),
    boss_revision integer not null,
    created_at timestamptz not null default now(),
    handled_at timestamptz,
    constraint boss_reports_once unique (boss_id, reporter_steam_id)
);
create index if not exists boss_reports_reporter_idx on public.boss_reports (reporter_steam_id, created_at);

create table if not exists public.player_profiles (
    steam_id text primary key check (steam_id ~ '^[0-9]+$'),
    display_name text not null default '' check (char_length(display_name) <= 20),
    avatar text not null default '' check (avatar ~ '^[a-z0-9_]{0,40}$'),
    show_records boolean not null default true,
    updated_at timestamptz not null default now()
);

create table if not exists public.letter_clears (
    letter_id text not null check (letter_id ~ '^[a-z0-9_]{1,40}$'),
    steam_id text not null check (steam_id ~ '^[0-9]+$'),
    turns integer not null check (turns between 1 and 9999),
    cleared_at timestamptz not null default now(),
    primary key (letter_id, steam_id)
);
create index if not exists letter_clears_steam_idx on public.letter_clears (steam_id);

comment on table public.boss_likes is 'いいね（2027-01-02）。読み書きは set_boss_like() だけ。';
comment on table public.boss_reports is '通報（2027-01-02）。書くのは report_boss() だけ。読むのは管理者の道具だけ。';
comment on table public.player_profiles is '記録に出す名前・画像と、のせる／のせない（2027-01-02）。読み書きは save_player_profile()・boss_record_board()・letter_record_board() だけ。';
comment on table public.letter_clears is 'HAMALからの挑戦状を倒した記録（2027-01-02）。読み書きは submit_letter_clears()・letter_totals()・letter_record_board() だけ。';

alter table public.boss_likes enable row level security;
alter table public.boss_reports enable row level security;
alter table public.player_profiles enable row level security;
alter table public.letter_clears enable row level security;
revoke all on table public.boss_likes, public.boss_reports, public.player_profiles, public.letter_clears from anon, authenticated, public, service_role;
revoke all on sequence public.boss_reports_id_seq from anon, authenticated, public, service_role;

-- いいねを付ける・外す。status: ok（変わった）・same（もうその状態）・own（自分のボス）・not_found（公開中でない）・limit（1日300個まで）
create or replace function public.set_boss_like(p_boss_id uuid, p_steam_id text, p_liked boolean)
returns table (status text, likes integer)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
    b record;
    changed integer := 0;
    recent integer;
begin
    select k.owner_steam_id, k.is_published, k.like_count into b from public.bosses k where k.id = p_boss_id;
    if not found or (p_liked and not b.is_published) then
        return query select 'not_found'::text, 0;
        return;
    end if;
    if b.owner_steam_id = p_steam_id then
        return query select 'own'::text, b.like_count;
        return;
    end if;
    if p_liked then
        select count(*) into recent from public.boss_likes l where l.steam_id = p_steam_id and l.created_at > now() - interval '24 hours';
        if recent >= 300 then
            return query select 'limit'::text, b.like_count;
            return;
        end if;
        insert into public.boss_likes (boss_id, steam_id) values (p_boss_id, p_steam_id) on conflict do nothing;
        get diagnostics changed = row_count;
    else
        delete from public.boss_likes l where l.boss_id = p_boss_id and l.steam_id = p_steam_id;
        get diagnostics changed = row_count;
        changed := -changed;
    end if;
    -- 数は足し引きで変える（同時に付けても、行のロックで1つずつ正しく数える）
    update public.bosses k set like_count = greatest(0, k.like_count + changed) where k.id = p_boss_id and changed <> 0;
    return query select case when changed = 0 then 'same' else 'ok' end, k.like_count from public.bosses k where k.id = p_boss_id;
end;
$$;

-- 通報。status: received・already（この人はもう知らせた）・own・not_found・limit（1日30件まで）
create or replace function public.report_boss(p_boss_id uuid, p_steam_id text, p_reason text)
returns table (status text)
language plpgsql
security definer
set search_path = ''
as $$
declare
    b record;
    added integer := 0;
    recent integer;
begin
    select k.owner_steam_id, k.revision into b from public.bosses k where k.id = p_boss_id and k.is_published;
    if not found then
        return query select 'not_found'::text;
        return;
    end if;
    if b.owner_steam_id = p_steam_id then
        return query select 'own'::text;
        return;
    end if;
    select count(*) into recent from public.boss_reports r where r.reporter_steam_id = p_steam_id and r.created_at > now() - interval '24 hours';
    if recent >= 30 then
        return query select 'limit'::text;
        return;
    end if;
    insert into public.boss_reports (boss_id, reporter_steam_id, reason, boss_revision) values (p_boss_id, p_steam_id, p_reason, b.revision)
        on conflict on constraint boss_reports_once do nothing;
    get diagnostics added = row_count;
    return query select case when added = 0 then 'already' else 'received' end;
end;
$$;

-- 記録に出す名前・画像・のせる／のせない（null の値は今のまま）
create or replace function public.save_player_profile(p_steam_id text, p_name text, p_avatar text, p_show boolean)
returns void
language sql
security definer
set search_path = ''
as $$
    insert into public.player_profiles as p (steam_id, display_name, avatar, show_records)
    values (p_steam_id, coalesce(p_name, ''), coalesce(p_avatar, ''), coalesce(p_show, true))
    on conflict (steam_id) do update
        set display_name = coalesce(p_name, p.display_name), avatar = coalesce(p_avatar, p.avatar),
            show_records = coalesce(p_show, p.show_records), updated_at = now()
        where (p.display_name, p.avatar, p.show_records)
            is distinct from (coalesce(p_name, p.display_name), coalesce(p_avatar, p.avatar), coalesce(p_show, p.show_records));
$$;

-- 数え終わった勝ち（戦闘チケット）のターン数を残す（短い時だけ書き換える）。本人の・勝ちで使ったチケットの時だけ true
create or replace function public.record_clear_turns(p_ticket_id uuid, p_steam_id text, p_turns integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
    t record;
    done integer := 0;
begin
    if p_turns is null or p_turns not between 1 and 9999 then
        return false;
    end if;
    select k.boss_id into t from public.boss_battle_tickets k
        where k.id = p_ticket_id and k.challenger_steam_id = p_steam_id and k.outcome = 'clear';
    if not found then
        return false;
    end if;
    update public.boss_challenge_records r set best_clear_turns = least(coalesce(r.best_clear_turns, p_turns), p_turns)
        where r.boss_id = t.boss_id and r.challenger_steam_id = p_steam_id and r.result_clear_count > 0;
    get diagnostics done = row_count;
    return done > 0;
end;
$$;

-- 名簿の形（ボスの記録・挑戦状の名簿で共通）: {total, first: [倒した順], fast: [ターンが少ない順], mine: 自分の行か null}
-- 行は {rank, name, avatar, turns, at, me}。total は「のせない」人も数える（名前は出さない）。自分が「のせない」の時は、
-- 自分にだけ mine（hidden = true、順位なし）を返す。
create or replace function public.record_board_json(p_rows jsonb, p_steam_id text, p_limit integer)
returns jsonb
language sql
immutable
set search_path = ''
as $$
    with r as (
        select x.sid, x.at, x.turns, x.name, x.avatar, x.show,
               row_number() over (partition by x.show order by x.at, x.sid) as first_rank,
               row_number() over (partition by x.show order by x.turns nulls last, x.at, x.sid) as fast_rank
        from jsonb_to_recordset(p_rows) as x (sid text, at timestamptz, turns integer, name text, avatar text, show boolean)
    ), shaped as (
        select r.*, jsonb_build_object('name', r.name, 'avatar', r.avatar, 'turns', r.turns, 'at', r.at, 'me', r.sid = p_steam_id) as line from r
    )
    select jsonb_build_object(
        'total', (select count(*) from r),
        'first', coalesce((select jsonb_agg(s.line || jsonb_build_object('rank', s.first_rank) order by s.first_rank) from shaped s where s.show and s.first_rank <= p_limit), '[]'::jsonb),
        'fast', coalesce((select jsonb_agg(s.line || jsonb_build_object('rank', s.fast_rank) order by s.fast_rank) from shaped s where s.show and s.turns is not null and s.fast_rank <= p_limit), '[]'::jsonb),
        'mine', (select s.line || case when s.show then jsonb_build_object('rank', s.first_rank, 'rank_turns', s.fast_rank) else jsonb_build_object('hidden', true) end
                 from shaped s where s.sid = p_steam_id));
$$;

-- ボスを倒した人の記録（作者本人を除く、戦闘チケットで数えた勝ち）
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

-- 挑戦状を倒した記録をまとめて残す。p_clears = [{"id": "front_slime", "turns": 8}, ...]（1回に60まで、1人200まで）。
-- 初めて届いた時刻が「倒した順」になる。2回目からはターンが短い時だけ書き換える。戻り値: 残っている挑戦状の id
create or replace function public.submit_letter_clears(p_steam_id text, p_clears jsonb)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
declare
    saved text[];
    room integer;
begin
    select 200 - count(*) into room from public.letter_clears c where c.steam_id = p_steam_id;
    insert into public.letter_clears as c (letter_id, steam_id, turns)
        select x.id, p_steam_id, min(x.turns)
        from jsonb_to_recordset(p_clears) as x (id text, turns integer)
        where x.id ~ '^[a-z0-9_]{1,40}$' and x.turns between 1 and 9999
          and (room >= 60 or exists (select 1 from public.letter_clears o where o.letter_id = x.id and o.steam_id = p_steam_id))
        group by x.id
        limit 60
    on conflict (letter_id, steam_id) do update set turns = excluded.turns where excluded.turns < c.turns;
    select coalesce(array_agg(c.letter_id order by c.letter_id), '{}') into saved from public.letter_clears c where c.steam_id = p_steam_id;
    return saved;
end;
$$;

-- 挑戦状ごとの倒した人の数 {id: 人数}
create or replace function public.letter_totals()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select coalesce(jsonb_object_agg(t.letter_id, t.n), '{}'::jsonb)
    from (select c.letter_id, count(*) as n from public.letter_clears c group by c.letter_id) t;
$$;

-- 挑戦状の名簿。id を1つ渡すとその挑戦状、いくつも渡すとその全部を倒した人（日時は最後の1通、ターンは合計）
create or replace function public.letter_record_board(p_letter_ids text[], p_steam_id text, p_limit integer default 50)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    with wanted as (select distinct unnest(p_letter_ids) as id),
    done as (
        select c.steam_id, max(c.cleared_at) as at, sum(c.turns)::integer as turns
        from public.letter_clears c
        where c.letter_id in (select w.id from wanted w)
        group by c.steam_id
        having count(*) = (select count(*) from wanted)
    )
    select public.record_board_json(coalesce(jsonb_agg(jsonb_build_object(
        'sid', d.steam_id, 'at', d.at, 'turns', d.turns,
        'name', coalesce(p.display_name, ''), 'avatar', coalesce(p.avatar, ''), 'show', coalesce(p.show_records, true))), '[]'::jsonb),
        p_steam_id, least(greatest(p_limit, 1), 100))
    from done d
    left join public.player_profiles p on p.steam_id = d.steam_id;
$$;

-- 自分が公開したボスのいいねの数 {id: 数}（0 は入れない）
create or replace function public.my_boss_likes(p_steam_id text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
    select coalesce(jsonb_object_agg(b.id, b.like_count), '{}'::jsonb) from public.bosses b where b.owner_steam_id = p_steam_id and b.like_count > 0;
$$;

revoke all on function
    public.set_boss_like(uuid, text, boolean), public.report_boss(uuid, text, text), public.save_player_profile(text, text, text, boolean),
    public.record_clear_turns(uuid, text, integer), public.record_board_json(jsonb, text, integer), public.boss_record_board(uuid, text, integer),
    public.submit_letter_clears(text, jsonb), public.letter_totals(), public.letter_record_board(text[], text, integer), public.my_boss_likes(text)
    from public, anon, authenticated, service_role;
grant execute on function
    public.set_boss_like(uuid, text, boolean), public.report_boss(uuid, text, text), public.save_player_profile(text, text, text, boolean),
    public.record_clear_turns(uuid, text, integer), public.boss_record_board(uuid, text, integer),
    public.submit_letter_clears(text, jsonb), public.letter_totals(), public.letter_record_board(text[], text, integer), public.my_boss_likes(text)
    to service_role;
