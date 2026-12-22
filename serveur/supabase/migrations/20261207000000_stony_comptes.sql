-- STONY AI — comptes facultatifs, PC liés, équipe (phase 4 du plan d'action, version 1.7.0)
--
-- Règles :
--   * La connexion elle-même (codes envoyés par e-mail, sessions) est gérée par Supabase Auth (schéma « auth »).
--     Ici on garde seulement : l'adresse e-mail, le rôle, et la liste des PC liés.
--   * Les rôles sont décidés par le serveur : « user » ou « support ». Le rôle « admin » n'est jamais lu dans la base :
--     il est réservé à l'adresse STONY_OWNER_EMAIL (secret de la fonction), qui doit en plus donner le jeton admin.
--   * Comme pour la première migration : RLS partout, aucune règle d'ouverture, rien pour anon / authenticated.
--   * Supprimer un compte efface ses liens avec les PC et ses messages (« on delete cascade »).

create table if not exists public.accounts (
    user_id     uuid primary key,
    email       text not null unique check (length(email) <= 254 and email = lower(email) and email ~ '^[^@\s]+@[^@\s]+\.[a-z]{2,24}$'),
    role        text not null default 'user' check (role in ('user', 'support', 'admin')),
    disabled    boolean not null default false,
    created_at  timestamptz not null default now(),
    last_login  timestamptz not null default now()
);

create table if not exists public.account_installs (
    install_id  uuid primary key references public.installs(id) on delete cascade,
    user_id     uuid not null references public.accounts(user_id) on delete cascade,
    pc_name     text not null default 'PC' check (length(pc_name) between 1 and 40),
    linked_at   timestamptz not null default now()
);
create index if not exists account_installs_user_idx on public.account_installs (user_id);

alter table public.tickets add column if not exists user_id uuid references public.accounts(user_id) on delete cascade;
create index if not exists tickets_user_idx on public.tickets (user_id);
alter table public.admin_audit add column if not exists actor text check (actor is null or length(actor) <= 254);

alter table public.accounts         enable row level security;
alter table public.account_installs enable row level security;

revoke all on public.accounts, public.account_installs from public;
do $$ begin
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on public.accounts, public.account_installs from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on public.accounts, public.account_installs from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant select, insert, update, delete on public.accounts, public.account_installs to service_role';
    end if;
end $$;

-- Lier un PC à un compte (ou le déplacer vers ce compte) ; ses anciens messages suivent.
create or replace function public.stony_link(p_install uuid, p_user uuid, p_name text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
    insert into public.account_installs (install_id, user_id, pc_name) values (p_install, p_user, p_name)
    on conflict (install_id) do update set user_id = excluded.user_id, pc_name = excluded.pc_name, linked_at = now();
    update public.tickets set user_id = p_user where install_id = p_install and user_id is null;
end;
$$;

-- Supprimer un compte : renvoie ce qui a été effacé.
create or replace function public.stony_delete_account(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_pcs integer; v_tickets integer;
begin
    select count(*) into v_pcs     from public.account_installs where user_id = p_user;
    select count(*) into v_tickets from public.tickets          where user_id = p_user;
    delete from public.accounts where user_id = p_user;
    return jsonb_build_object('pcs', v_pcs, 'tickets', v_tickets);
end;
$$;

-- Chiffres du tableau de bord, avec les comptes (remplace la version 1.6.0).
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
    revoke all on function public.stony_link(uuid, uuid, text) from public;
    revoke all on function public.stony_delete_account(uuid) from public;
    revoke all on function public.stony_stats() from public;
    if exists (select 1 from pg_roles where rolname = 'anon') then
        execute 'revoke all on function public.stony_link(uuid, uuid, text), public.stony_delete_account(uuid), public.stony_stats() from anon';
    end if;
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
        execute 'revoke all on function public.stony_link(uuid, uuid, text), public.stony_delete_account(uuid), public.stony_stats() from authenticated';
    end if;
    if exists (select 1 from pg_roles where rolname = 'service_role') then
        execute 'grant execute on function public.stony_link(uuid, uuid, text), public.stony_delete_account(uuid), public.stony_stats() to service_role';
    end if;
end $$;
