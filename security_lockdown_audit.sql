-- Velox Gambling: Security Audit & Lockdown (Run in Supabase Dashboard -> SQL Editor)
-- Checks why everyone got 9 billion and locks down Admin & RLS permissions

-- 1. CHECK ALL ADMINS (make sure nobody gave themselves 'admin')
SELECT id, username, role, balance, wagered, created_at
FROM public.profiles
WHERE role <> 'user'
ORDER BY created_at ASC;

-- 2. CHECK RLS STATUS ON ALL PUBLIC TABLES
SELECT tablename, rowsecurity
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY tablename;

-- 3. CHECK ALL FUNCTIONS WITH 'admin' IN NAME (verify they check role = 'admin')
SELECT proname, prosecdef AS is_security_definer
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND proname LIKE 'admin%'
ORDER BY proname;

-- 4. HARDEN: Ensure RLS is ON for profiles & app_settings and nobody can UPDATE their own role/balance directly
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;

-- Drop any overly permissive UPDATE policies on profiles if they exist
DO $$
DECLARE pol record;
BEGIN
  FOR pol IN
    SELECT policyname FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'profiles' AND cmd IN ('UPDATE', 'ALL')
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON public.profiles', pol.policyname);
  END LOOP;
END $$;

-- 5. RESET ALL NON-ADMIN BALANCES & JACKPOTS BACK TO CLEAN STATE (uncomment to run)
-- UPDATE public.profiles SET balance = 10000 WHERE lower(username) <> 'alo22122';
-- UPDATE public.profiles SET balance = 100000, role = 'admin' WHERE lower(username) = 'alo22122';
-- UPDATE public.app_settings SET value = '100000' WHERE key IN ('global_jackpot', 'slot_pot_globalpot');
