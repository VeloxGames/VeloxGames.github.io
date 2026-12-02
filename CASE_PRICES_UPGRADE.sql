-- Velox Gambling: Upgrade Case Battle Prices for the 10M FC Economy (25k -> 50M FC)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

DROP FUNCTION IF EXISTS public.cb_case_meta(text);
CREATE OR REPLACE FUNCTION public.cb_case_meta(p_id text)
RETURNS TABLE (cost numeric, max_m numeric)
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT v.cost::numeric, v.max_m::numeric
  FROM (VALUES
    ('starter',    25000,    16),
    ('bronze',     50000,    16),
    ('neon',       100000,   16),
    ('ruby',       250000,   16),
    ('highroller', 500000,   16),
    ('emerald',    1000000,  16),
    ('diamond',    2500000,  16),
    ('god',        5000000,  22),
    ('galaxy',     10000000, 26),
    ('titan',      25000000, 30),
    ('omega',      50000000, 35)
  ) AS v(id, cost, max_m)
  WHERE v.id = p_id;
$$;

COMMIT;
