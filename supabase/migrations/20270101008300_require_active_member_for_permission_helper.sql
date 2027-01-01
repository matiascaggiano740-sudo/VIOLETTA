-- Permission flags are not authorization by themselves: require an active
-- membership before honoring any per-member permission row.
create or replace function public.violetta_has_permission(
 p_merchant_id uuid,p_user_id uuid,p_permission text
) returns boolean
language sql stable security definer set search_path=''
as $$
 select case
  when (select auth.uid()) is null or p_user_id is distinct from (select auth.uid()) then false
  when not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then false
  when private.has_merchant_role(p_merchant_id,array['owner','manager']) then true
  else coalesce((
   select case p_permission
    when 'can_add_product' then x.can_add_product
    when 'can_edit_product' then x.can_edit_product
    when 'can_edit_price' then x.can_edit_price
    when 'can_archive_product' then x.can_archive_product
    when 'can_record_expense' then x.can_record_expense
    when 'can_request_sale_void' then x.can_request_sale_void
    else false
   end
   from public.merchant_member_permissions x
   where x.merchant_id=p_merchant_id and x.user_id=(select auth.uid())
  ),case p_permission when 'can_request_sale_void' then true else false end)
 end;
$$;
revoke all on function public.violetta_has_permission(uuid,uuid,text) from public,anon;
grant execute on function public.violetta_has_permission(uuid,uuid,text) to authenticated,service_role;
