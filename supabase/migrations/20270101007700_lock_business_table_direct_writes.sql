-- All business writes go through audited RPCs; REST reads remain scoped by RLS.
do $$
declare r text;
 tables text[]:=array[
  'merchant_memberships','merchant_products','merchant_sales','merchant_cash_shifts',
  'merchant_expenses','merchant_cash_closures','merchant_product_events',
  'merchant_sale_void_events','merchant_shift_schedules','merchant_invitations'
 ];
begin
 foreach r in array tables loop
  if to_regclass('public.'||r) is not null then
   execute format('revoke all on table public.%I from anon, authenticated',r);
   execute format('grant select on table public.%I to authenticated',r);
   execute format('grant all on table public.%I to service_role',r);
  end if;
 end loop;
end $$;
-- Invitation creation currently uses a direct owner-only upsert; retain only those verbs.
grant insert,update on table public.merchant_invitations to authenticated;
-- Employees permitted to record shared expenses can read the shared ledger as well.
drop policy if exists merchant_expenses_owner_manager_read on public.merchant_expenses;
create policy merchant_expenses_authorized_read on public.merchant_expenses for select to authenticated using(
 private.has_merchant_role(merchant_id,array['owner','manager'])
 or public.violetta_has_permission(merchant_id,(select auth.uid()),'can_record_expense')
);
-- A shared drawer's close report is visible to active members of that merchant.
drop policy if exists closures_select_owner_manager_or_creator on public.merchant_cash_closures;
create policy closures_select_members on public.merchant_cash_closures for select to authenticated using(
 private.has_merchant_role(merchant_id,array['owner','manager','employee'])
);
