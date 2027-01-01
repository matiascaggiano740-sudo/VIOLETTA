-- Keep support tables behind their existing participant/admin RLS policies.
-- App conversations are created/read directly; messages are created through validated RPCs.
revoke all on table public.merchant_support_threads, public.merchant_support_messages,
 public.violetta_support_conversations, public.violetta_support_messages from anon, authenticated;
grant select,insert on table public.merchant_support_threads, public.merchant_support_messages to authenticated;
grant select,insert on table public.violetta_support_conversations to authenticated;
grant select on table public.violetta_support_messages to authenticated;
grant all on table public.merchant_support_threads, public.merchant_support_messages,
 public.violetta_support_conversations, public.violetta_support_messages to service_role;
