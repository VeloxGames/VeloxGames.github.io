-- Velox Gambling: Keep Supabase Free Tier Light (Table Sizes + Prune Old Logs)
-- Run in Supabase Dashboard -> SQL Editor

-- 1. Check which tables use the most space right now
SELECT
  relname AS table_name,
  pg_size_pretty(pg_total_relation_size(relid)) AS total_size,
  n_live_tup AS approx_rows
FROM pg_stat_user_tables
ORDER BY pg_total_relation_size(relid) DESC
LIMIT 20;

-- 2. Prune old logs (keeps last 7 days or max 2,000 rows so DB stays tiny)
BEGIN;

DO $$
BEGIN
  IF to_regclass('public.activity_logs') IS NOT NULL THEN
    DELETE FROM public.activity_logs
    WHERE created_at < now() - interval '7 days'
       OR id NOT IN (SELECT id FROM public.activity_logs ORDER BY created_at DESC LIMIT 2000);
  END IF;

  IF to_regclass('public.balance_audit_log') IS NOT NULL THEN
    DELETE FROM public.balance_audit_log
    WHERE created_at < now() - interval '14 days'
       OR id NOT IN (SELECT id FROM public.balance_audit_log ORDER BY created_at DESC LIMIT 3000);
  END IF;

  IF to_regclass('public.wins_feed') IS NOT NULL THEN
    DELETE FROM public.wins_feed
    WHERE created_at < now() - interval '7 days'
       OR id NOT IN (SELECT id FROM public.wins_feed ORDER BY created_at DESC LIMIT 2500);
  END IF;

  IF to_regclass('public.case_battles') IS NOT NULL THEN
    DELETE FROM public.case_battles
    WHERE status IN ('finished', 'cancelled')
      AND created_at < now() - interval '3 days';
  END IF;

  IF to_regclass('public.chat') IS NOT NULL THEN
    DELETE FROM public.chat
    WHERE id NOT IN (SELECT id FROM public.chat ORDER BY created_at DESC LIMIT 500);
  END IF;
END $$;

COMMIT;
