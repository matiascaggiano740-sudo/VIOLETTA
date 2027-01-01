create or replace function public.get_violetta_notification_recipients(p_merchant_id uuid)
returns table(user_id uuid,receive_product_requests boolean,receive_product_archives boolean,receive_sale_voids boolean,receive_shift_closures boolean)
language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner'])then raise exception 'owner required';end if;
 return query select m.user_id,coalesce(n.receive_product_requests,true),coalesce(n.receive_product_archives,true),coalesce(n.receive_sale_voids,true),coalesce(n.receive_shift_closures,true)from public.merchant_memberships m left join public.merchant_notification_recipients n on n.merchant_id=m.merchant_id and n.user_id=m.user_id where m.merchant_id=p_merchant_id and m.active and m.role in('owner','manager');
end;$$;
revoke all on function public.get_violetta_notification_recipients(uuid)from public,anon;grant execute on function public.get_violetta_notification_recipients(uuid)to authenticated;
