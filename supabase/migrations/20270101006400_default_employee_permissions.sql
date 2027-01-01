insert into public.merchant_member_permissions(merchant_id,user_id,can_add_product,can_edit_product,can_edit_price,can_archive_product,can_record_expense,can_request_sale_void,updated_at)
select m.merchant_id,m.user_id,false,false,false,false,false,true,now() from public.merchant_memberships m where m.active and m.role='employee'
on conflict(merchant_id,user_id)do nothing;

create or replace function public.set_violetta_member(p_merchant_id uuid,p_user_id uuid,p_display_name text,p_role text,p_active boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=(select auth.uid());old_role text;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner'])then raise exception 'owner required';end if;
 if p_role not in('employee','manager')or length(trim(coalesce(p_display_name,'')))not between 1 and 120 then raise exception 'invalid member fields';end if;
 select role into old_role from public.merchant_memberships where merchant_id=p_merchant_id and user_id=p_user_id and role<>'owner';if not found then raise exception 'member not found';end if;
 update public.merchant_memberships set role=p_role,display_name=trim(p_display_name),active=coalesce(p_active,false)where merchant_id=p_merchant_id and user_id=p_user_id and role<>'owner';
 if p_role='employee'then insert into public.merchant_member_permissions(merchant_id,user_id,can_add_product,can_edit_product,can_edit_price,can_archive_product,can_record_expense,can_request_sale_void,updated_by,updated_at)values(p_merchant_id,p_user_id,false,false,false,false,false,true,u,now())on conflict(merchant_id,user_id)do nothing;else delete from public.merchant_member_permissions where merchant_id=p_merchant_id and user_id=p_user_id;end if;
 return true;
end;$$;
revoke all on function public.set_violetta_member(uuid,uuid,text,text,boolean)from public,anon;grant execute on function public.set_violetta_member(uuid,uuid,text,text,boolean)to authenticated;
