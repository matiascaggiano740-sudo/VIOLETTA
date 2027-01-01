revoke all on table public.merchant_product_events from anon,authenticated;
grant select on table public.merchant_product_events to authenticated;
grant all on table public.merchant_product_events to service_role;
