drop policy closures_insert_active_staff on public.merchant_cash_closures;
create policy closures_insert_owner_manager on public.merchant_cash_closures
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and private.has_merchant_role(merchant_id, array['owner','manager'])
);
