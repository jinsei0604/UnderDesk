-- 20270102000000_social_features の確かめ（2027-01-02）。空実行では「begin; <migration>; <このファイル>; rollback;」にして流す
-- （変更は残らない）。適用の後は、このファイルを begin; と rollback; で挟んで流しても同じことを確かめられる。
-- 試験のボス・記録は塊の最後の例外で必ず取り消す。SteamID は試験用の架空の値だけ。合わなければ CHECK_FAIL で止まる。
do $$
declare
  owner_id text := '76561190000004000';
  a text := '76561190000004001';
  b text := '76561190000004002';
  c text := '76561190000004003';
  v_boss uuid;
  v_hidden uuid;
  v record;
  j jsonb;
  tk uuid;
  i integer;
  fn text;
begin
  -- 権限: 新しい表は service_role も直接触れない。関数は service_role だけ（名簿の形を作る部品は誰も呼べない）
  foreach fn in array array['boss_likes', 'boss_reports', 'player_profiles', 'letter_clears'] loop
    if has_table_privilege('anon', 'public.' || fn, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE') or has_table_privilege('authenticated', 'public.' || fn, 'SELECT,INSERT,UPDATE,DELETE')
       or has_table_privilege('service_role', 'public.' || fn, 'SELECT,INSERT,UPDATE,DELETE') or not (select relrowsecurity from pg_class where oid = ('public.' || fn)::regclass) then
      raise exception 'CHECK_FAIL table privileges %', fn;
    end if;
  end loop;
  foreach fn in array array['set_boss_like(uuid, text, boolean)', 'report_boss(uuid, text, text)', 'save_player_profile(text, text, text, boolean)', 'record_clear_turns(uuid, text, integer)',
      'boss_record_board(uuid, text, integer)', 'submit_letter_clears(text, jsonb)', 'letter_totals()', 'letter_record_board(text[], text, integer)', 'my_boss_likes(text)'] loop
    if has_function_privilege('anon', 'public.' || fn, 'EXECUTE') or has_function_privilege('authenticated', 'public.' || fn, 'EXECUTE') or not has_function_privilege('service_role', 'public.' || fn, 'EXECUTE') then
      raise exception 'CHECK_FAIL function privileges %', fn;
    end if;
  end loop;
  if has_function_privilege('service_role', 'public.record_board_json(jsonb, text, integer)', 'EXECUTE') then raise exception 'CHECK_FAIL record_board_json is callable'; end if;

  begin
    insert into public.bosses (owner_steam_id, boss_name, schema_version, payload, battle_hash, idempotency_key, is_published, published_at)
      values (owner_id, 'mc-social-check', 1, '{}'::jsonb, repeat('a', 64), 'mc-social-' || gen_random_uuid()::text, true, now()) returning id into v_boss;
    insert into public.bosses (owner_steam_id, boss_name, schema_version, payload, battle_hash, idempotency_key, is_published, published_at)
      values (owner_id, 'mc-social-hidden', 1, '{}'::jsonb, repeat('b', 64), 'mc-social-h-' || gen_random_uuid()::text, false, now()) returning id into v_hidden;

    -- いいね: 付ける・二重・外す・自分のボス・非公開・無いボス
    select * into v from public.set_boss_like(v_boss, a, true); if v.status <> 'ok' or v.likes <> 1 then raise exception 'CHECK_FAIL like %', v; end if;
    select * into v from public.set_boss_like(v_boss, a, true); if v.status <> 'same' or v.likes <> 1 then raise exception 'CHECK_FAIL like twice %', v; end if;
    select * into v from public.set_boss_like(v_boss, b, true); if v.status <> 'ok' or v.likes <> 2 then raise exception 'CHECK_FAIL second like %', v; end if;
    select * into v from public.set_boss_like(v_boss, a, false); if v.status <> 'ok' or v.likes <> 1 then raise exception 'CHECK_FAIL unlike %', v; end if;
    select * into v from public.set_boss_like(v_boss, a, false); if v.status <> 'same' or v.likes <> 1 then raise exception 'CHECK_FAIL unlike twice %', v; end if;
    select * into v from public.set_boss_like(v_boss, owner_id, true); if v.status <> 'own' or v.likes <> 1 then raise exception 'CHECK_FAIL own like %', v; end if;
    select * into v from public.set_boss_like(v_hidden, a, true); if v.status <> 'not_found' then raise exception 'CHECK_FAIL hidden like %', v; end if;
    select * into v from public.set_boss_like(gen_random_uuid(), a, true); if v.status <> 'not_found' then raise exception 'CHECK_FAIL missing like %', v; end if;
    if (select like_count from public.bosses where id = v_boss) <> (select count(*) from public.boss_likes where boss_id = v_boss) then raise exception 'CHECK_FAIL like_count'; end if;
    if public.my_boss_likes(owner_id) <> jsonb_build_object(v_boss, 1) or public.my_boss_likes(a) <> '{}'::jsonb then raise exception 'CHECK_FAIL my likes'; end if;

    -- 通報: 1人1回・自分のボス・非公開・理由の値
    if (select status from public.report_boss(v_boss, a, 'words')) <> 'received' or (select status from public.report_boss(v_boss, a, 'other')) <> 'already'
       or (select status from public.report_boss(v_boss, owner_id, 'words')) <> 'own' or (select status from public.report_boss(v_hidden, a, 'words')) <> 'not_found' then raise exception 'CHECK_FAIL report'; end if;
    begin
      perform public.report_boss(v_boss, b, 'nonsense'); raise exception 'CHECK_FAIL bad reason accepted';
    exception when check_violation then null; end;
    insert into public.boss_reports (boss_id, reporter_steam_id, reason, boss_revision) select x.id, c, 'other', 1 from (
      select id from public.bosses where id in (v_boss, v_hidden)) x;

    -- 記録: 勝ちのターン（短い時だけ）・のせない人・自分の行・作者本人は入らない
    for i in 1..3 loop
      select ticket_id into tk from public.issue_boss_battle_ticket(v_boss, a);
      if public.record_clear_turns(tk, a, 5) then raise exception 'CHECK_FAIL turns before the clear'; end if;
      perform public.submit_boss_battle_result(tk, v_boss, a, gen_random_uuid(), 'clear');
      if not public.record_clear_turns(tk, a, (array[9, 7, 8])[i]) then raise exception 'CHECK_FAIL turns'; end if;
      if public.record_clear_turns(tk, b, 3) or public.record_clear_turns(tk, a, 0) then raise exception 'CHECK_FAIL wrong turns accepted'; end if;
    end loop;
    select ticket_id into tk from public.issue_boss_battle_ticket(v_boss, b);
    perform public.submit_boss_battle_result(tk, v_boss, b, gen_random_uuid(), 'clear'); perform public.record_clear_turns(tk, b, 12);
    select ticket_id into tk from public.issue_boss_battle_ticket(v_boss, c);
    perform public.submit_boss_battle_result(tk, v_boss, c, gen_random_uuid(), 'loss');
    if public.record_clear_turns(tk, c, 4) then raise exception 'CHECK_FAIL turns of a loss'; end if;
    select ticket_id into tk from public.issue_boss_battle_ticket(v_boss, owner_id);
    perform public.submit_boss_battle_result(tk, v_boss, owner_id, gen_random_uuid(), 'clear'); perform public.record_clear_turns(tk, owner_id, 2);
    update public.boss_challenge_records set first_cleared_at = now() - interval '1 day' where boss_id = v_boss and challenger_steam_id = b;
    perform public.save_player_profile(a, 'エー', 'musha', true);
    perform public.save_player_profile(a, null, 'dragon', null);
    -- 名前を届けていない b（この機能より前の版で倒した人と同じ）: 人数だけ数えて並べない。b 自身には自分の行が見える
    j := public.boss_record_board(v_boss, a, 50);
    if (j ->> 'total')::int <> 2 or jsonb_array_length(j -> 'first') <> 1 or jsonb_array_length(j -> 'fast') <> 1 or (j #>> '{mine,rank}')::int <> 1 then raise exception 'CHECK_FAIL unnamed player is listed %', j; end if;
    j := public.boss_record_board(v_boss, b, 50);
    if jsonb_array_length(j -> 'first') <> 2 or (j #>> '{mine,rank}')::int <> 1 or (j -> 'mine') ? 'hidden' then raise exception 'CHECK_FAIL unnamed mine %', j; end if;
    perform public.save_player_profile(b, 'ビー', '', true);
    j := public.boss_record_board(v_boss, a, 50);
    if (j ->> 'total')::int <> 2 or jsonb_array_length(j -> 'first') <> 2 or j #>> '{first,1,name}' <> 'エー' or j #>> '{first,1,avatar}' <> 'dragon' or (j #>> '{first,1,turns}')::int <> 7
       or (j #>> '{first,0,me}')::boolean or not (j #>> '{first,1,me}')::boolean or (j #>> '{fast,0,turns}')::int <> 7 or (j #>> '{mine,rank}')::int <> 2 or (j #>> '{mine,rank_turns}')::int <> 1 then
      raise exception 'CHECK_FAIL board %', j;
    end if;
    if j::text ~ '7656119' then raise exception 'CHECK_FAIL a SteamID leaked'; end if;
    perform public.save_player_profile(b, 'ビー', '', false);
    j := public.boss_record_board(v_boss, a, 50);
    if (j ->> 'total')::int <> 2 or jsonb_array_length(j -> 'first') <> 1 or (j #>> '{mine,rank}')::int <> 1 then raise exception 'CHECK_FAIL hidden %', j; end if;
    j := public.boss_record_board(v_boss, b, 50);
    if not (j #>> '{mine,hidden}')::boolean or (j -> 'mine') ? 'rank' then raise exception 'CHECK_FAIL hidden mine %', j; end if;
    j := public.boss_record_board(v_boss, '', 50); if j ->> 'mine' is not null then raise exception 'CHECK_FAIL mine without a ticket %', j; end if;
    if jsonb_array_length(public.boss_record_board(v_boss, a, 1) -> 'first') <> 1 then raise exception 'CHECK_FAIL limit'; end if;
    update public.bosses set is_published = false where id = v_boss;
    if (public.boss_record_board(v_boss, a, 50) ->> 'total')::int <> 0 then raise exception 'CHECK_FAIL board of an unpublished boss'; end if;

    -- 挑戦状: まとめて残す・短い時だけ・形の違う値は入れない・箱の全部
    if public.submit_letter_clears(a, '[{"id": "zz_one", "turns": 9}, {"id": "zz_two", "turns": 11}, {"id": "BAD!", "turns": 3}, {"id": "zz_three", "turns": 0}]') <> array['zz_one', 'zz_two'] then raise exception 'CHECK_FAIL letters'; end if;
    perform public.submit_letter_clears(a, '[{"id": "zz_one", "turns": 8}, {"id": "zz_two", "turns": 20}]');
    perform public.submit_letter_clears(c, '[{"id": "zz_one", "turns": 30}]');
    if (public.letter_totals() ->> 'zz_one')::int <> 2 or (public.letter_totals() ->> 'zz_two')::int <> 1 then raise exception 'CHECK_FAIL totals'; end if;
    j := public.letter_record_board(array['zz_one'], c, 50);
    if (j ->> 'total')::int <> 2 or (j #>> '{fast,0,turns}')::int <> 8 or (j #>> '{mine,rank_turns}')::int <> 2 then raise exception 'CHECK_FAIL letter board %', j; end if;
    j := public.letter_record_board(array['zz_one', 'zz_two', 'zz_two'], a, 50);
    if (j ->> 'total')::int <> 1 or (j #>> '{mine,turns}')::int <> 19 then raise exception 'CHECK_FAIL box board %', j; end if;
    if (public.letter_record_board(array['zz_one', 'zz_none'], a, 50) ->> 'total')::int <> 0 then raise exception 'CHECK_FAIL box with an unbeaten letter'; end if;

    -- 上限: いいね 1日300・通報 1日30
    insert into public.boss_likes (boss_id, steam_id) select k.id, c from (select v_hidden as id) k;
    insert into public.bosses (owner_steam_id, boss_name, schema_version, payload, battle_hash, idempotency_key, is_published, published_at)
      select owner_id, 'mc-social-many', 1, '{}'::jsonb, repeat('c', 64), 'mc-social-m-' || n || gen_random_uuid()::text, true, now() from generate_series(1, 301) n;
    insert into public.boss_likes (boss_id, steam_id) select k.id, c from public.bosses k where k.boss_name = 'mc-social-many' limit 299;
    if (select status from public.set_boss_like((select k.id from public.bosses k where k.boss_name = 'mc-social-many' and not exists (select 1 from public.boss_likes l where l.boss_id = k.id) limit 1), c, true)) <> 'limit' then raise exception 'CHECK_FAIL like limit'; end if;
    insert into public.boss_reports (boss_id, reporter_steam_id, reason, boss_revision) select k.id, b, 'other', 1 from public.bosses k where k.boss_name = 'mc-social-many' limit 30;
    if (select status from public.report_boss((select k.id from public.bosses k where k.boss_name = 'mc-social-many' and not exists (select 1 from public.boss_reports r where r.boss_id = k.id) limit 1), b, 'other')) <> 'limit' then raise exception 'CHECK_FAIL report limit'; end if;

    -- ボスを消すと、いいね・通報も消える
    delete from public.bosses where id = v_boss;
    if exists (select 1 from public.boss_likes where boss_id = v_boss) or exists (select 1 from public.boss_reports where boss_id = v_boss) then raise exception 'CHECK_FAIL cascade'; end if;
    raise exception 'MC_SOCIAL_CHECK_OK';
  exception when raise_exception then
    if sqlerrm <> 'MC_SOCIAL_CHECK_OK' then raise; end if;
  end;
end $$;
select 'social checks ok' as result;
