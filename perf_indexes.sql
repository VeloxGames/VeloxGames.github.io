-- Velox Gambling: Database Performance Indexes
-- Run in Supabase Dashboard -> SQL Editor to eliminate slow table scans

BEGIN;

CREATE INDEX IF NOT EXISTS idx_profiles_balance_desc ON public.profiles (balance DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_wagered_desc ON public.profiles (wagered DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_username_lower ON public.profiles (lower(username));
CREATE INDEX IF NOT EXISTS idx_support_tickets_status_created ON public.support_tickets (status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_support_messages_ticket_created ON public.support_messages (ticket_id, created_at ASC);
CREATE INDEX IF NOT EXISTS idx_device_regs_dev_id ON public.device_registrations (device_id);

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'bets') THEN
    EXECUTE 'CREATE INDEX IF NOT EXISTS idx_bets_created_desc ON public.bets (created_at DESC)';
    EXECUTE 'CREATE INDEX IF NOT EXISTS idx_bets_user_created ON public.bets (user_id, created_at DESC)';
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'chat_messages') THEN
    EXECUTE 'CREATE INDEX IF NOT EXISTS idx_chat_created_desc ON public.chat_messages (created_at DESC)';
  END IF;
END $$;

ANALYZE;

COMMIT;
