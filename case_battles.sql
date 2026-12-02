-- Velox Gambling: Case Battles (1v1 / 3er / 4er FFA + Crazy Mode + Bot Fill)
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

CREATE TABLE IF NOT EXISTS public.case_battles (
  id bigserial PRIMARY KEY,
  creator_id uuid NOT NULL,
  creator_name text NOT NULL,
  max_players int NOT NULL DEFAULT 2 CHECK (max_players IN (2, 3, 4)),
  crazy_mode boolean NOT NULL DEFAULT false,
  cases jsonb NOT NULL,
  entry_cost numeric NOT NULL,
  status text NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'finished', 'cancelled')),
  players jsonb NOT NULL DEFAULT '[]'::jsonb,
  winner_id uuid,
  winner_name text,
  total_pot numeric NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  finished_at timestamptz
);

ALTER TABLE public.case_battles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "cb_select_auth" ON public.case_battles;
CREATE POLICY "cb_select_auth" ON public.case_battles
  FOR SELECT TO authenticated USING (true);

CREATE INDEX IF NOT EXISTS idx_case_battles_status_created ON public.case_battles (status, created_at DESC);

-- Helper: Case catalog (matches CASE_LIST in index.html)
DROP FUNCTION IF EXISTS public.cb_case_meta(text);
CREATE OR REPLACE FUNCTION public.cb_case_meta(p_id text)
RETURNS TABLE (cost numeric, max_m numeric)
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT v.cost::numeric, v.max_m::numeric
  FROM (VALUES
    ('starter',    500,     16),
    ('bronze',     1000,    16),
    ('neon',       2500,    16),
    ('ruby',       5000,    16),
    ('highroller', 10000,   16),
    ('emerald',    25000,   16),
    ('diamond',    50000,   16),
    ('god',        100000,  22),
    ('galaxy',     250000,  26),
    ('titan',      500000,  30),
    ('omega',      1000000, 35)
  ) AS v(id, cost, max_m)
  WHERE v.id = p_id;
$$;

-- Helper: Roll one case drop on the server
DROP FUNCTION IF EXISTS public.cb_roll_drop(text);
CREATE OR REPLACE FUNCTION public.cb_roll_drop(p_case_id text)
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
AS $$
DECLARE
  v_cost numeric;
  v_max_m numeric;
  r numeric := random();
  v_mult numeric;
  v_tier text;
  v_val numeric;
BEGIN
  SELECT cost, max_m INTO v_cost, v_max_m FROM public.cb_case_meta(p_case_id);
  IF v_cost IS NULL THEN
    RAISE EXCEPTION 'Unbekannte Kiste: %', p_case_id;
  END IF;

  IF r < 0.22 THEN
    v_tier := 'gray'; v_mult := 0.20;
  ELSIF r < 0.55 THEN
    v_tier := 'blue'; v_mult := 0.55;
  ELSIF r < 0.85 THEN
    v_tier := 'purple'; v_mult := 1.25;
  ELSIF r < 0.965 THEN
    v_tier := 'pink'; v_mult := 2.40;
  ELSIF r < 0.995 THEN
    v_tier := 'red'; v_mult := 5.50;
  ELSE
    v_tier := 'gold'; v_mult := round((10.0 + random() * (v_max_m - 10.0))::numeric, 2);
  END IF;

  v_val := round(v_cost * v_mult);
  RETURN jsonb_build_object('case_id', p_case_id, 'tier', v_tier, 'mult', v_mult, 'value', v_val);
END;
$$;

-- Internal resolver when battle is full
DROP FUNCTION IF EXISTS public.cb_resolve_battle(bigint);
CREATE OR REPLACE FUNCTION public.cb_resolve_battle(p_battle_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_b public.case_battles%ROWTYPE;
  v_players jsonb := '[]'::jsonb;
  v_p jsonb;
  v_drops jsonb;
  v_c text;
  v_drop jsonb;
  v_total numeric;
  v_pot numeric := 0;
  v_best_score numeric;
  v_win_idx int := 0;
  v_idx int := 0;
  v_win_obj jsonb;
  v_win_id uuid;
  v_win_name text;
  v_is_bot boolean;
BEGIN
  SELECT * INTO v_b FROM public.case_battles WHERE id = p_battle_id FOR UPDATE;
  IF NOT FOUND OR v_b.status <> 'waiting' THEN
    RETURN to_jsonb(v_b);
  END IF;

  FOR v_p IN SELECT * FROM jsonb_array_elements(v_b.players)
  LOOP
    v_drops := '[]'::jsonb;
    v_total := 0;
    FOR v_c IN SELECT jsonb_array_elements_text(v_b.cases)
    LOOP
      v_drop := public.cb_roll_drop(v_c);
      v_drops := v_drops || jsonb_build_array(v_drop);
      v_total := v_total + (v_drop->>'value')::numeric;
    END LOOP;

    v_pot := v_pot + v_total;
    v_p := v_p || jsonb_build_object('drops', v_drops, 'total', v_total);
    v_players := v_players || jsonb_build_array(v_p);

    IF v_idx = 0 THEN
      v_best_score := v_total;
      v_win_idx := 0;
    ELSE
      IF v_b.crazy_mode THEN
        IF v_total < v_best_score THEN
          v_best_score := v_total;
          v_win_idx := v_idx;
        END IF;
      ELSE
        IF v_total > v_best_score THEN
          v_best_score := v_total;
          v_win_idx := v_idx;
        END IF;
      END IF;
    END IF;
    v_idx := v_idx + 1;
  END LOOP;

  v_win_obj := v_players->v_win_idx;
  v_win_name := v_win_obj->>'username';
  v_is_bot := COALESCE((v_win_obj->>'is_bot')::boolean, false);
  v_win_id := CASE WHEN v_is_bot THEN NULL ELSE (v_win_obj->>'id')::uuid END;

  IF NOT v_is_bot AND v_win_id IS NOT NULL AND v_pot > 0 THEN
    UPDATE public.profiles SET balance = balance + v_pot WHERE id = v_win_id;
  END IF;

  UPDATE public.case_battles
  SET status = 'finished',
      players = v_players,
      winner_id = v_win_id,
      winner_name = v_win_name,
      total_pot = v_pot,
      finished_at = now()
  WHERE id = p_battle_id
  RETURNING * INTO v_b;

  RETURN to_jsonb(v_b);
END;
$$;

-- 1. List waiting + recent finished battles
DROP FUNCTION IF EXISTS public.cb_list();
CREATE OR REPLACE FUNCTION public.cb_list()
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
AS $$
  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
  FROM (
    (SELECT * FROM public.case_battles WHERE status = 'waiting' ORDER BY created_at DESC LIMIT 20)
    UNION ALL
    (SELECT * FROM public.case_battles WHERE status = 'finished' ORDER BY finished_at DESC LIMIT 12)
  ) t;
$$;

-- 2. Create a new Case Battle
DROP FUNCTION IF EXISTS public.cb_create(jsonb, int, boolean);
CREATE OR REPLACE FUNCTION public.cb_create(p_cases jsonb, p_max_players int DEFAULT 2, p_crazy boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_prof public.profiles%ROWTYPE;
  v_cnt int;
  v_c text;
  v_cost numeric;
  v_entry numeric := 0;
  v_b public.case_battles%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  IF p_max_players NOT IN (2, 3, 4) THEN RAISE EXCEPTION 'Ungültige Spieleranzahl'; END IF;
  IF jsonb_typeof(p_cases) <> 'array' THEN RAISE EXCEPTION 'Ungültige Kisten'; END IF;
  v_cnt := jsonb_array_length(p_cases);
  IF v_cnt < 1 OR v_cnt > 5 THEN RAISE EXCEPTION 'Wähle 1 bis 5 Kisten!'; END IF;

  FOR v_c IN SELECT jsonb_array_elements_text(p_cases)
  LOOP
    SELECT cost INTO v_cost FROM public.cb_case_meta(v_c);
    IF v_cost IS NULL THEN RAISE EXCEPTION 'Unbekannte Kiste: %', v_c; END IF;
    v_entry := v_entry + v_cost;
  END LOOP;

  SELECT * INTO v_prof FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_prof.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;
  IF v_prof.balance < v_entry THEN RAISE EXCEPTION 'Nicht genug Coins! Benötigt: % FC', v_entry; END IF;

  UPDATE public.profiles
  SET balance = balance - v_entry,
      wagered = COALESCE(wagered, 0) + v_entry
  WHERE id = v_uid;

  INSERT INTO public.case_battles (
    creator_id, creator_name, max_players, crazy_mode, cases, entry_cost, players
  ) VALUES (
    v_uid, v_prof.username, p_max_players, COALESCE(p_crazy, false), p_cases, v_entry,
    jsonb_build_array(jsonb_build_object('id', v_uid::text, 'username', v_prof.username, 'is_bot', false))
  ) RETURNING * INTO v_b;

  RETURN jsonb_build_object('battle', to_jsonb(v_b), 'balance', v_prof.balance - v_entry);
END;
$$;

-- 3. Join an existing Case Battle
DROP FUNCTION IF EXISTS public.cb_join(bigint);
CREATE OR REPLACE FUNCTION public.cb_join(p_battle_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_prof public.profiles%ROWTYPE;
  v_b public.case_battles%ROWTYPE;
  v_p jsonb;
  v_new_bal numeric;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_b FROM public.case_battles WHERE id = p_battle_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Battle nicht gefunden'; END IF;
  IF v_b.status <> 'waiting' THEN RAISE EXCEPTION 'Battle läuft bereits oder ist beendet!'; END IF;
  IF jsonb_array_length(v_b.players) >= v_b.max_players THEN RAISE EXCEPTION 'Battle ist bereits voll!'; END IF;

  FOR v_p IN SELECT * FROM jsonb_array_elements(v_b.players)
  LOOP
    IF (v_p->>'id') = v_uid::text THEN
      RAISE EXCEPTION 'Du bist bereits in diesem Battle!';
    END IF;
  END LOOP;

  SELECT * INTO v_prof FROM public.profiles WHERE id = v_uid FOR UPDATE;
  IF v_prof.banned THEN RAISE EXCEPTION 'Account gesperrt'; END IF;
  IF v_prof.balance < v_b.entry_cost THEN RAISE EXCEPTION 'Nicht genug Coins! Benötigt: % FC', v_b.entry_cost; END IF;

  UPDATE public.profiles
  SET balance = balance - v_b.entry_cost,
      wagered = COALESCE(wagered, 0) + v_b.entry_cost
  WHERE id = v_uid
  RETURNING balance INTO v_new_bal;

  UPDATE public.case_battles
  SET players = players || jsonb_build_array(jsonb_build_object('id', v_uid::text, 'username', v_prof.username, 'is_bot', false))
  WHERE id = p_battle_id
  RETURNING * INTO v_b;

  IF jsonb_array_length(v_b.players) >= v_b.max_players THEN
    v_b := jsonb_populate_record(NULL::public.case_battles, public.cb_resolve_battle(p_battle_id));
    SELECT balance INTO v_new_bal FROM public.profiles WHERE id = v_uid;
  END IF;

  RETURN jsonb_build_object('battle', to_jsonb(v_b), 'balance', v_new_bal);
END;
$$;

-- 4. Fill remaining slots with Bot(s) (creator only)
DROP FUNCTION IF EXISTS public.cb_add_bot(bigint);
CREATE OR REPLACE FUNCTION public.cb_add_bot(p_battle_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_b public.case_battles%ROWTYPE;
  v_cur int;
  v_res jsonb;
  v_bal numeric;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_b FROM public.case_battles WHERE id = p_battle_id FOR UPDATE;
  IF NOT FOUND OR v_b.status <> 'waiting' THEN RAISE EXCEPTION 'Battle nicht verfügbar'; END IF;
  IF v_b.creator_id <> v_uid THEN RAISE EXCEPTION 'Nur der Ersteller kann Bots hinzufügen'; END IF;

  v_cur := jsonb_array_length(v_b.players);
  WHILE v_cur < v_b.max_players LOOP
    v_cur := v_cur + 1;
    UPDATE public.case_battles
    SET players = players || jsonb_build_array(jsonb_build_object('id', 'bot_' || v_cur, 'username', '🤖 Velox-Bot #' || v_cur, 'is_bot', true))
    WHERE id = p_battle_id;
  END LOOP;

  v_res := public.cb_resolve_battle(p_battle_id);
  SELECT balance INTO v_bal FROM public.profiles WHERE id = v_uid;
  RETURN jsonb_build_object('battle', v_res, 'balance', v_bal);
END;
$$;

-- 5. Cancel waiting battle and refund all real players
DROP FUNCTION IF EXISTS public.cb_cancel(bigint);
CREATE OR REPLACE FUNCTION public.cb_cancel(p_battle_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_b public.case_battles%ROWTYPE;
  v_p jsonb;
  v_bal numeric;
BEGIN
  IF v_uid IS NULL THEN RAISE EXCEPTION 'Nicht eingeloggt'; END IF;
  SELECT * INTO v_b FROM public.case_battles WHERE id = p_battle_id FOR UPDATE;
  IF NOT FOUND OR v_b.status <> 'waiting' THEN RAISE EXCEPTION 'Battle kann nicht mehr abgebrochen werden'; END IF;
  IF v_b.creator_id <> v_uid THEN RAISE EXCEPTION 'Nur der Ersteller kann abbrechen'; END IF;

  FOR v_p IN SELECT * FROM jsonb_array_elements(v_b.players)
  LOOP
    IF NOT COALESCE((v_p->>'is_bot')::boolean, false) THEN
      UPDATE public.profiles SET balance = balance + v_b.entry_cost WHERE id = (v_p->>'id')::uuid;
    END IF;
  END LOOP;

  UPDATE public.case_battles SET status = 'cancelled' WHERE id = p_battle_id;
  SELECT balance INTO v_bal FROM public.profiles WHERE id = v_uid;
  RETURN jsonb_build_object('ok', true, 'balance', v_bal);
END;
$$;

GRANT EXECUTE ON FUNCTION public.cb_list() TO authenticated;
GRANT EXECUTE ON FUNCTION public.cb_create(jsonb, int, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cb_join(bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cb_add_bot(bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cb_cancel(bigint) TO authenticated;

COMMIT;
