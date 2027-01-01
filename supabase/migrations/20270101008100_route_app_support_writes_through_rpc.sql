-- The app already starts conversations and sends messages through validated RPCs.
-- Disallow direct PostgREST inserts to avoid bypassing participant/status/expiry checks.
revoke insert on table public.violetta_support_conversations, public.violetta_support_messages from authenticated;
