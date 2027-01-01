create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create or replace function private.has_merchant_role(p_merchant_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.merchant_memberships m
    where m.merchant_id = p_merchant_id
      and m.user_id = (select auth.uid())
      and m.active
      and m.role = any(p_roles)
  );
$$;
revoke all on function private.has_merchant_role(uuid, text[]) from public, anon;
grant execute on function private.has_merchant_role(uuid, text[]) to authenticated;

-- Remove the helper from the REST-exposed public schema after replacing every policy.
drop policy merchants_select_members on public.merchants;
drop policy memberships_select_self_or_managers on public.merchant_memberships;
drop policy memberships_insert_by_owner on public.merchant_memberships;
drop policy memberships_update_by_owner on public.merchant_memberships;
drop policy memberships_delete_by_owner on public.merchant_memberships;
drop policy sales_insert_active_staff on public.merchant_sales;
drop policy sales_select_owner_manager_or_creator on public.merchant_sales;
drop policy closures_insert_active_staff on public.merchant_cash_closures;
drop policy closures_select_owner_manager_or_creator on public.merchant_cash_closures;

drop function public.has_merchant_role(uuid, text[]);

create policy merchants_select_members on public.merchants
for select to authenticated
using (private.has_merchant_role(id, array['owner','manager','employee']));

create policy memberships_select_self_or_managers on public.merchant_memberships
for select to authenticated
using (user_id = (select auth.uid()) or private.has_merchant_role(merchant_id, array['owner','manager']));

create policy memberships_insert_by_owner on public.merchant_memberships
for insert to authenticated
with check (
  role in ('manager','employee')
  and created_by = (select auth.uid())
  and private.has_merchant_role(merchant_id, array['owner'])
);

create policy memberships_update_by_owner on public.merchant_memberships
for update to authenticated
using (role in ('manager','employee') and private.has_merchant_role(merchant_id, array['owner']))
with check (role in ('manager','employee') and private.has_merchant_role(merchant_id, array['owner']));

create policy memberships_delete_by_owner on public.merchant_memberships
for delete to authenticated
using (role in ('manager','employee') and private.has_merchant_role(merchant_id, array['owner']));

create policy sales_insert_employees_only on public.merchant_sales
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and private.has_merchant_role(merchant_id, array['employee'])
);

create policy sales_select_owner_manager_or_creator on public.merchant_sales
for select to authenticated
using (
  private.has_merchant_role(merchant_id, array['owner','manager'])
  or created_by = (select auth.uid())
);

create policy closures_insert_active_staff on public.merchant_cash_closures
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and private.has_merchant_role(merchant_id, array['owner','manager','employee'])
);

create policy closures_select_owner_manager_or_creator on public.merchant_cash_closures
for select to authenticated
using (
  private.has_merchant_role(merchant_id, array['owner','manager'])
  or created_by = (select auth.uid())
);

revoke insert, update, delete on public.merchant_memberships from authenticated;
grant insert (merchant_id, user_id, display_name, role, created_by) on public.merchant_memberships to authenticated;
grant update (display_name, role, active) on public.merchant_memberships to authenticated;
grant delete on public.merchant_memberships to authenticated;

create index if not exists merchants_created_by_idx on public.merchants(created_by);
create index if not exists merchant_memberships_created_by_idx on public.merchant_memberships(created_by);
create index if not exists merchant_sales_created_by_idx on public.merchant_sales(created_by);
create index if not exists merchant_cash_closures_created_by_idx on public.merchant_cash_closures(created_by);
