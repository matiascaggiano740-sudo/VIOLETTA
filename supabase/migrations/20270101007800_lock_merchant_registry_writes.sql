-- Merchant and group mutations use the SECURITY DEFINER owner-validated RPCs.
-- Keep authenticated member reads via RLS, revoke direct REST writes.
revoke all on table public.merchants, public.merchant_groups from anon, authenticated;
grant select on table public.merchants, public.merchant_groups to authenticated;
grant all on table public.merchants, public.merchant_groups to service_role;
