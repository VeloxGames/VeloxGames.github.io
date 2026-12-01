-- Velox Gambling: Admin Tools to Inspect & Remove Player Shares, Vault Balances, and Bank Credits
-- Run in Supabase Dashboard -> SQL Editor

BEGIN;

-- 1. List all player stock holdings (auto-detects table name: player_stocks / stock_holdings / user_stocks)
DROP FUNCTION IF EXISTS public.admin_list_all_shares();
CREATE OR REPLACE FUNCTION public.admin_list_all_shares()
RETURNS TABLE (
  holder_id uuid,
  holder_name text,
  target_id uuid,
  target_name text,
  qty numeric
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_tbl text;
  v_hcol text;
  v_tcol text;
  v_qcol text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT table_name INTO v_tbl
  FROM information_schema.tables
  WHERE table_schema = 'public'
    AND table_name IN ('player_stocks', 'stock_holdings', 'user_stocks', 'stocks_holdings', 'stocks')
  LIMIT 1;

  IF v_tbl IS NULL THEN
    RETURN;
  END IF;

  SELECT column_name INTO v_hcol FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = v_tbl AND column_name IN ('holder_id', 'buyer_id', 'owner_id', 'user_id') LIMIT 1;

  SELECT column_name INTO v_tcol FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = v_tbl AND column_name IN ('target_id', 'stock_user_id', 'player_id', 'subject_id') LIMIT 1;

  SELECT column_name INTO v_qcol FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = v_tbl AND column_name IN ('qty', 'shares', 'amount', 'quantity') LIMIT 1;

  IF v_hcol IS NULL OR v_tcol IS NULL OR v_qcol IS NULL THEN
    RETURN;
  END IF;

  RETURN QUERY EXECUTE format(
    'SELECT s.%I::uuid, COALESCE(h.username, s.%I::text), s.%I::uuid, COALESCE(t.username, s.%I::text), s.%I::numeric
     FROM public.%I s
     LEFT JOIN public.profiles h ON h.id = s.%I
     LEFT JOIN public.profiles t ON t.id = s.%I
     WHERE s.%I > 0
     ORDER BY s.%I DESC LIMIT 300',
    v_hcol, v_hcol, v_tcol, v_tcol, v_qcol,
    v_tbl, v_hcol, v_tcol, v_qcol, v_qcol
  );
END;
$$;

-- 2. Remove a specific share holding (or ALL holdings if p_holder IS NULL)
DROP FUNCTION IF EXISTS public.admin_remove_share(uuid, uuid);
CREATE OR REPLACE FUNCTION public.admin_remove_share(p_holder uuid DEFAULT NULL, p_target uuid DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_tbl text;
  v_hcol text;
  v_tcol text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT table_name INTO v_tbl
  FROM information_schema.tables
  WHERE table_schema = 'public'
    AND table_name IN ('player_stocks', 'stock_holdings', 'user_stocks', 'stocks_holdings', 'stocks')
  LIMIT 1;

  IF v_tbl IS NULL THEN RETURN; END IF;

  SELECT column_name INTO v_hcol FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = v_tbl AND column_name IN ('holder_id', 'buyer_id', 'owner_id', 'user_id') LIMIT 1;

  SELECT column_name INTO v_tcol FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = v_tbl AND column_name IN ('target_id', 'stock_user_id', 'player_id', 'subject_id') LIMIT 1;

  IF p_holder IS NULL THEN
    EXECUTE format('DELETE FROM public.%I', v_tbl);
  ELSIF p_target IS NULL THEN
    EXECUTE format('DELETE FROM public.%I WHERE %I = $1', v_tbl, v_hcol) USING p_holder;
  ELSE
    EXECUTE format('DELETE FROM public.%I WHERE %I = $1 AND %I = $2', v_tbl, v_hcol, v_tcol) USING p_holder, p_target;
  END IF;
END;
$$;

-- 3. List all players with Vault coins > 0 (auto-detects vault / vault_balance column on profiles)
DROP FUNCTION IF EXISTS public.admin_list_vaults();
CREATE OR REPLACE FUNCTION public.admin_list_vaults()
RETURNS TABLE (
  user_id uuid,
  username text,
  vault_amount numeric
)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_col text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;

  IF v_col IS NULL THEN RETURN; END IF;

  RETURN QUERY EXECUTE format(
    'SELECT id, username, COALESCE(%I, 0)::numeric FROM public.profiles WHERE COALESCE(%I, 0) > 0 ORDER BY %I DESC LIMIT 200',
    v_col, v_col, v_col
  );
END;
$$;

-- 4. Clear a player's Vault (or ALL vaults if p_uid IS NULL)
DROP FUNCTION IF EXISTS public.admin_clear_vault(uuid);
CREATE OR REPLACE FUNCTION public.admin_clear_vault(p_uid uuid DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_col text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT column_name INTO v_col FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name IN ('vault', 'vault_balance', 'tresor') LIMIT 1;

  IF v_col IS NULL THEN RETURN; END IF;

  IF p_uid IS NULL THEN
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE COALESCE(%I, 0) > 0', v_col, v_col);
  ELSE
    EXECUTE format('UPDATE public.profiles SET %I = 0 WHERE id = $1', v_col) USING p_uid;
  END IF;
END;
$$;

-- 5. Delete a Bank Loan / Credit row (or all if p_loan_id IS NULL)
DROP FUNCTION IF EXISTS public.admin_delete_bank_loan(bigint);
CREATE OR REPLACE FUNCTION public.admin_delete_bank_loan(p_loan_id bigint DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  IF to_regclass('public.bank_loans') IS NOT NULL THEN
    IF p_loan_id IS NULL THEN
      DELETE FROM public.bank_loans;
    ELSE
      DELETE FROM public.bank_loans WHERE id = p_loan_id;
    END IF;
  END IF;
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_list_all_shares() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_remove_share(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_vaults() TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_clear_vault(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_delete_bank_loan(bigint) TO authenticated;

COMMIT;
