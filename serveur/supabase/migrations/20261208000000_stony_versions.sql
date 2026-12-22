-- STONY AI — mises à jour signées, déploiement progressif, réglages à distance, annonces, fiches d'aide (phase 6, version 1.8.0)
--
-- Règles :
--   * Une version ou un pack de fiches n'est accepté que s'il est signé avec la clé de publication de l'éditeur
--     (gardée sur son PC, jamais sur le serveur). Le serveur vérifie la signature, et l'appli la vérifie encore :
--     même un serveur piraté ne peut pas faire installer autre chose.
--   * On garde le texte exact qui a été signé (en base64) : rien n'est « reformaté » entre la signature et l'appli.
--   * Les réglages à distance ne peuvent que COUPER une réparation ou une opération de dépannage, jamais ajouter du code.
--   * RLS partout, aucune règle d'ouverture, rien pour anon / authenticated (comme les migrations précédentes).

create table if not exists public.releases (
    version       text primary key check (version ~ '^\d{1,3}\.\d{1,4}\.\d{1,4}$'),
    channel       text not null check (channel in ('stable', 'beta')),
    manifest_b64  text not null check (length(manifest_b64) <= 12000),
    signature     text not null check (length(signature) between 40 and 200),
    rollout_pct   integer not null default 0 check (rollout_pct between 0 and 100),
    paused        boolean not null default false,
    paused_reason text check (paused_reason is null or length(paused_reason) <= 200),
    created_at    timestamptz not null default now(),
    updated_at    timestamptz not null default now()
);

create table if not exists public.remote_config (
    key         text primary key check (key in ('repairs_off', 'fixes_off')),
    value       jsonb not null default '[]'::jsonb check (jsonb_typeof(value) = 'array' and octet_length(value::text) <= 4000),
    updated_at  timestamptz not null default now()
);

create table if not exists public.announcements (
    id          bigint generated always as identity primary key,
    lang        text check (lang is null or lang in ('fr', 'en', 'es', 'ar', 'sw')),
    title       text not null check (length(title) between 3 and 80),
    body        text not null check (length(body) between 3 and 600),
    min_version text check (min_version is null or min_version ~ '^\d{1,3}\.\d{1,4}\.\d{1,4}$'),
    max_version text check (max_version is null or max_version ~ '^\d{1,3}\.\d{1,4}\.\d{1,4}$'),
    active      boolean not null default true,
    created_at  timestamptz not null default now(),
    expires_at  timestamptz
);

create table if not exists public.kb_packs (
    version     integer primary key check (version between 1 and 1000000),
    pack_b64    text not null check (length(pack_b64) <= 700000),
    signature   text not null check (length(signature) between 40 and 200),
    created_at  timestamptz not null default now()
);

alter table public.releases      enable row level security;
alter table public.remote_config enable row level security;
alter table public.announcements enable row level security;
alter table public.kb_packs      enable row level security;

revoke all on public.releases, public.remote_config, public.announcements, public.kb_packs from public;
do $$ begin
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on public.releases, public.remote_config, public.announcements, public.kb_packs from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on public.releases, public.remote_config, public.announcements, public.kb_packs from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant select, insert, update, delete on public.releases, public.remote_config, public.announcements, public.kb_packs to service_role';
    end if;
end $$;

-- Garde du déploiement progressif : si une version en cours de déploiement fait planter nettement plus de PC
-- que la version stable précédente, elle est mise en pause toute seule (et c'est noté dans le journal).
-- Mesure sur 24 heures : PC qui ont envoyé au moins un rapport de plantage / PC qui ont démarré cette version.
create or replace function public.stony_rollout_guard()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    r record; v_run integer; v_bad integer; v_ratio numeric; v_ref numeric; v_ref_ver text; v_paused jsonb := '[]'::jsonb;
begin
    for r in select version from public.releases where not paused and rollout_pct > 0 loop
        select count(distinct install_id) into v_run from public.events where name = 'app_start' and props->>'version' = r.version and at > now() - interval '24 hours';
        select count(distinct install_id) into v_bad from public.crashes where version = r.version and at > now() - interval '24 hours';
        if v_run < 5 or v_bad < 3 then continue; end if;
        v_ratio := v_bad::numeric / v_run;
        select version into v_ref_ver from public.releases
            where channel = 'stable' and version <> r.version and rollout_pct = 100 and not paused
            order by string_to_array(version, '.')::int[] desc limit 1;
        v_ref := 0;
        if v_ref_ver is not null then
            select coalesce((select count(distinct install_id) from public.crashes where version = v_ref_ver and at > now() - interval '24 hours')::numeric
                   / nullif((select count(distinct install_id) from public.events where name = 'app_start' and props->>'version' = v_ref_ver and at > now() - interval '24 hours'), 0), 0)
              into v_ref;
        end if;
        if v_ratio > 2 * v_ref + 0.05 then
            update public.releases set paused = true, updated_at = now(),
                paused_reason = format('Pause automatique : %s PC sur %s ont planté en 24 h (référence %s : %s %%).', v_bad, v_run, coalesce(v_ref_ver, 'aucune'), round(v_ref * 100, 1))
                where version = r.version;
            insert into public.admin_audit (action, detail, actor) values ('pause_automatique', jsonb_build_object('version', r.version, 'pc_plantes', v_bad, 'pc_total', v_run), 'garde automatique');
            v_paused := v_paused || to_jsonb(r.version);
        end if;
    end loop;
    return jsonb_build_object('paused', v_paused);
end;
$$;

-- Chiffres du tableau de bord (remplace la version 1.7.0 : ajoute les avis sur les réponses et les versions en cours).
create or replace function public.stony_stats()
returns jsonb
language sql
security definer
set search_path = public
as $$
    select jsonb_build_object(
        'installs_total', (select count(*) from public.installs),
        'actifs_1j',  (select count(*) from public.installs where last_seen > now() - interval '1 day'),
        'actifs_7j',  (select count(*) from public.installs where last_seen > now() - interval '7 days'),
        'actifs_30j', (select count(*) from public.installs where last_seen > now() - interval '30 days'),
        'comptes_total', (select count(*) from public.accounts),
        'comptes_7j', (select count(*) from public.accounts where last_login > now() - interval '7 days'),
        'pc_lies', (select count(*) from public.account_installs),
        'avis_utiles_30j', (select count(*) from public.events where name = 'answer_feedback' and (props->>'useful')::boolean and at > now() - interval '30 days'),
        'avis_inutiles_30j', (select count(*) from public.events where name = 'answer_feedback' and not (props->>'useful')::boolean and at > now() - interval '30 days'),
        'par_pays', coalesce((select jsonb_object_agg(country, n) from (select coalesce(country, '??') as country, count(*) as n from public.installs group by 1 order by 2 desc limit 30) s), '{}'::jsonb),
        'par_version', coalesce((select jsonb_object_agg(version, n) from (select coalesce(version, '?') as version, count(*) as n from public.installs group by 1 order by 2 desc limit 20) s), '{}'::jsonb),
        'par_langue', coalesce((select jsonb_object_agg(lang, n) from (select coalesce(lang, '?') as lang, count(*) as n from public.installs group by 1) s), '{}'::jsonb),
        'pages_30j', coalesce((select jsonb_object_agg(page, n) from (select props->>'page' as page, count(*) as n from public.events where name = 'page_view' and at > now() - interval '30 days' group by 1 order by 2 desc limit 30) s), '{}'::jsonb),
        'reparations_30j', coalesce((select jsonb_agg(r) from (select props->>'id' as id, count(*) filter (where (props->>'ok')::boolean) as reussies, count(*) filter (where not (props->>'ok')::boolean) as echouees from public.events where name = 'repair_result' and at > now() - interval '30 days' group by 1 order by 3 desc, 2 desc limit 30) r), '[]'::jsonb),
        'plantages_7j', coalesce((select jsonb_agg(c) from (select kind, place, sum(count) as total, count(distinct install_id) as pc from public.crashes where at > now() - interval '7 days' group by 1, 2 order by 3 desc limit 20) c), '[]'::jsonb),
        'tickets_ouverts', (select count(*) from public.tickets where status in ('ouvert', 'en_cours'))
    );
$$;

do $$ begin
    revoke all on function public.stony_rollout_guard() from public;
    revoke all on function public.stony_stats() from public;
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on function public.stony_rollout_guard(), public.stony_stats() from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on function public.stony_rollout_guard(), public.stony_stats() from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant execute on function public.stony_rollout_guard(), public.stony_stats() to service_role';
    end if;
end $$;
