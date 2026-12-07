-- 2026-12-07 発売前の不適切なボス対策: 管理者が止めたボスとアカウント。
--
-- ゲームには通報の機能が無く、作者本人以外はボスを非公開にできなかった。管理者（開発者）が
-- supabase/tools/moderate_bosses.mjs で次の2つを入れる:
--   kind = 'boss'  , target = ボスの id（uuid の文字列）… そのボスを作者が公開し直せない
--   kind = 'owner' , target = 公開した人の SteamID64      … その人は新しいボスも公開できない
-- 非公開にする（bosses.is_published = false）のは道具が同じ transaction で行う。この表は「公開し直させない」ためだけ。
-- publish-boss が Steam で確かめた本人・ボスの id でこの表を読み、当たれば 403（boss_blocked / owner_blocked）を返す。
--
-- 権限（supabase/functions/README.md の決まり）: ゲームの鍵（anon）・authenticated・PUBLIC は読めない・書けない。
-- Edge Functions（service_role）は読むだけ。書くのは管理者の道具（supabase db query --linked）だけ。
-- 変えないもの: bosses・挑戦の記録・チケット・難関の認定の表と関数。
-- 適用の順序: この migration → publish-boss のデプロイ（逆にすると、無い表を読んで公開が失敗する）。
-- 戻し方: 先に publish-boss を前の版へ戻してから supabase/rollback/20261207000000_drop_moderation_blocks.sql

create table if not exists public.moderation_blocks (
    id bigint generated always as identity primary key,
    kind text not null,
    target text not null,
    reason text not null default '',
    created_at timestamptz not null default now(),
    constraint moderation_blocks_kind_check check (kind in ('boss', 'owner')),
    constraint moderation_blocks_target_not_empty check (length(target) > 0),
    constraint moderation_blocks_kind_target_unique unique (kind, target)
);

comment on table public.moderation_blocks is
    '管理者が止めたボス(kind=boss, target=boss id)・アカウント(kind=owner, target=SteamID64)。publish-boss が読む。書くのは supabase/tools/moderate_bosses.mjs だけ。';

create index if not exists moderation_blocks_target_idx
    on public.moderation_blocks (target);

alter table public.moderation_blocks enable row level security;
revoke all on table public.moderation_blocks from anon, authenticated, public;
grant select on table public.moderation_blocks to service_role;
