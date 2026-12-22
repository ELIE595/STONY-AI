-- STONY AI — base de données du serveur (phase 2 du plan d'action, 06/12/2026)
--
-- Règles :
--   * Aucune table n'est lisible ni modifiable par le public (rôles anon et authenticated) : la sécurité au niveau
--     des lignes (RLS) est activée partout, sans aucune règle d'ouverture. Seule la fonction serveur (rôle service_role)
--     lit et écrit, après avoir vérifié la demande.
--   * Aucune adresse IP, aucun nom, aucun fichier de l'utilisateur n'est stocké. Une installation = un identifiant tiré
--     au hasard + l'empreinte (SHA-256) de sa clé secrète.
--   * Tout ce qui appartient à une installation est effacé avec elle (« Effacer mes données envoyées »).
--   * Durées de conservation : événements 13 mois, plantages 6 mois, tickets fermés 12 mois (fonction stony_purge).

create table if not exists public.installs (
    id          uuid primary key,
    key_hash    text not null check (length(key_hash) = 64),
    consent     text not null check (consent in ('support', 'stats', 'stats_crash')),
    version     text check (length(version) <= 20),
    lang        text check (length(lang) <= 5),
    country     text check (country ~ '^[A-Z]{2}$'),
    edition     text check (edition in ('zip', 'store', 'portable')),
    created_at  timestamptz not null default now(),
    last_seen   timestamptz not null default now()
);

create table if not exists public.events (
    id          bigint generated always as identity primary key,
    install_id  uuid not null references public.installs(id) on delete cascade,
    name        text not null check (length(name) <= 40),
    at          timestamptz not null,
    received_at timestamptz not null default now(),
    props       jsonb not null default '{}'::jsonb check (octet_length(props::text) <= 1000)
);
create index if not exists events_install_idx on public.events (install_id);
create index if not exists events_name_at_idx on public.events (name, at);

create table if not exists public.crashes (
    id          bigint generated always as identity primary key,
    install_id  uuid not null references public.installs(id) on delete cascade,
    version     text check (length(version) <= 20),
    kind        text not null check (length(kind) <= 40),
    place       text check (length(place) <= 120),
    message     text check (length(message) <= 1000),
    count       integer not null default 1 check (count between 1 and 100000),
    at          timestamptz not null default now()
);
create index if not exists crashes_at_idx on public.crashes (at);

create table if not exists public.tickets (
    id            text primary key check (id ~ '^STY-[A-Z0-9]{6}$'),
    install_id    uuid not null references public.installs(id) on delete cascade,
    subject       text not null check (length(subject) between 3 and 120),
    message       text not null check (length(message) between 3 and 4000),
    report        text check (length(report) <= 20000),
    contact_email text check (contact_email is null or (length(contact_email) <= 200 and contact_email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')),
    lang          text check (length(lang) <= 5),
    status        text not null default 'ouvert' check (status in ('ouvert', 'en_cours', 'resolu', 'ferme')),
    reply         text check (length(reply) <= 4000),
    created_at    timestamptz not null default now(),
    updated_at    timestamptz not null default now()
);
create index if not exists tickets_install_idx on public.tickets (install_id);
create index if not exists tickets_status_idx on public.tickets (status, created_at);

-- Compteurs de limites d'essais (une ligne par « seau » : installation, empreinte d'IP du jour, ou global).
create table if not exists public.rate_limits (
    bucket       text primary key check (length(bucket) <= 120),
    window_start timestamptz not null,
    hits         integer not null
);

-- Journal des actions d'administration (qui a répondu à quel ticket, qui a consulté les chiffres).
create table if not exists public.admin_audit (
    id      bigint generated always as identity primary key,
    at      timestamptz not null default now(),
    action  text not null check (length(action) <= 60),
    detail  jsonb not null default '{}'::jsonb check (octet_length(detail::text) <= 2000)
);

-- Sécurité au niveau des lignes : activée partout, aucune règle d'ouverture.
alter table public.installs    enable row level security;
alter table public.events      enable row level security;
alter table public.crashes     enable row level security;
alter table public.tickets     enable row level security;
alter table public.rate_limits enable row level security;
alter table public.admin_audit enable row level security;

revoke all on public.installs, public.events, public.crashes, public.tickets, public.rate_limits, public.admin_audit from public;
do $$ begin
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on public.installs, public.events, public.crashes, public.tickets, public.rate_limits, public.admin_audit from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on public.installs, public.events, public.crashes, public.tickets, public.rate_limits, public.admin_audit from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant select, insert, update, delete on public.installs, public.events, public.crashes, public.tickets, public.rate_limits, public.admin_audit to service_role';
    end if;
end $$;

-- Limite d'essais atomique : renvoie vrai si la demande est acceptée.
create or replace function public.stony_rate_hit(p_bucket text, p_window_s integer, p_max integer)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
    v_hits integer;
begin
    if p_bucket is null or length(p_bucket) > 120 or p_window_s < 1 or p_max < 1 then
        return false;
    end if;
    insert into public.rate_limits as r (bucket, window_start, hits)
    values (p_bucket, now(), 1)
    on conflict (bucket) do update
        set hits = case when r.window_start < now() - make_interval(secs => p_window_s) then 1 else r.hits + 1 end,
            window_start = case when r.window_start < now() - make_interval(secs => p_window_s) then now() else r.window_start end
    returning hits into v_hits;
    return v_hits <= p_max;
end;
$$;

-- Effacement complet d'une installation (tout le reste suit par « on delete cascade »).
create or replace function public.stony_forget(p_install uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_events integer; v_crashes integer; v_tickets integer;
begin
    select count(*) into v_events  from public.events  where install_id = p_install;
    select count(*) into v_crashes from public.crashes where install_id = p_install;
    select count(*) into v_tickets from public.tickets where install_id = p_install;
    delete from public.installs where id = p_install;
    return jsonb_build_object('events', v_events, 'crashes', v_crashes, 'tickets', v_tickets);
end;
$$;

-- Purge des anciennes données (à lancer chaque jour, voir stony_cron.sql).
create or replace function public.stony_purge()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_e integer; v_c integer; v_t integer; v_r integer; v_i integer;
begin
    delete from public.events  where at < now() - interval '13 months'; get diagnostics v_e = row_count;
    delete from public.crashes where at < now() - interval '6 months';  get diagnostics v_c = row_count;
    delete from public.tickets where status in ('resolu', 'ferme') and updated_at < now() - interval '12 months'; get diagnostics v_t = row_count;
    delete from public.rate_limits where window_start < now() - interval '2 days'; get diagnostics v_r = row_count;
    -- Installation silencieuse depuis 13 mois et sans ticket ouvert : effacée.
    delete from public.installs i where i.last_seen < now() - interval '13 months'
        and not exists (select 1 from public.tickets t where t.install_id = i.id and t.status in ('ouvert', 'en_cours'));
    get diagnostics v_i = row_count;
    return jsonb_build_object('events', v_e, 'crashes', v_c, 'tickets', v_t, 'rate_limits', v_r, 'installs', v_i);
end;
$$;

-- Chiffres du tableau de bord (aucune donnée personnelle : seulement des comptes).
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
    revoke all on function public.stony_rate_hit(text, integer, integer) from public;
    revoke all on function public.stony_forget(uuid) from public;
    revoke all on function public.stony_purge() from public;
    revoke all on function public.stony_stats() from public;
    -- Supabase donne par défaut le droit d'exécuter les nouvelles fonctions aux rôles anon et authenticated : on le retire.
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on function public.stony_rate_hit(text, integer, integer), public.stony_forget(uuid), public.stony_purge(), public.stony_stats() from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on function public.stony_rate_hit(text, integer, integer), public.stony_forget(uuid), public.stony_purge(), public.stony_stats() from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant execute on function public.stony_rate_hit(text, integer, integer), public.stony_forget(uuid), public.stony_purge(), public.stony_stats() to service_role';
    end if;
end $$;
