-- STONY AI — purge automatique chaque nuit (à coller une fois dans l'éditeur SQL de Supabase, après la migration).
-- Il faut d'abord activer l'extension « pg_cron » (Supabase : Database > Extensions > pg_cron).
select cron.schedule('stony-purge-nocturne', '17 2 * * *', $$ select public.stony_purge(); $$);
-- 1.8.0 : garde du déploiement progressif, toutes les heures (met en pause une version qui fait planter trop de PC).
select cron.schedule('stony-garde-deploiement', '23 * * * *', $$ select public.stony_rollout_guard(); $$);
