create or replace function public.set_violetta_member(p_merchant_id uuid,p_user_id uuid,p_display_name text,p_role text,p_active boolean)
returns boolean language plpgsql security invoker set search_path = ''
as $$
begin
  if not private.has_merchant_role(p_merchant_id,array['owner']) then raise exception 'only the owner can manage profiles'; end if;
  if p_role not in ('manager','employee') then raise exception 'invalid role'; end if;
  if length(trim(coalesce(p_display_name,''))) not between 1 and 120 then raise exception 'invalid display name'; end if;
  update public.merchant_memberships set display_name=trim(p_display_name),role=p_role,active=p_active
  where merchant_id=p_merchant_id and user_id=p_user_id and role in ('manager','employee');
  return found;
end;
$$;
revoke all on function public.set_violetta_member(uuid,uuid,text,text,boolean) from public, anon;
grant execute on function public.set_violetta_member(uuid,uuid,text,text,boolean) to authenticated;

drop policy sales_insert_active_staff on public.merchant_sales;
create policy sales_insert_active_staff on public.merchant_sales for insert to authenticated
with check(created_by=(select auth.uid()) and private.has_merchant_role(merchant_id,array['manager','employee']));

drop policy closures_insert_owner_manager on public.merchant_cash_closures;
create policy closures_insert_owner_manager on public.merchant_cash_closures for insert to authenticated
with check(created_by=(select auth.uid()) and private.has_merchant_role(merchant_id,array['owner','manager']));
