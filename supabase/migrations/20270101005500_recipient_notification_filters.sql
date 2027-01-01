-- Replace old notification-generating RPCs so each owner/manager's per-event
-- recipient preference is respected, including separate product and void codes.
create or replace function public.archive_violetta_product(p_merchant_id uuid,p_product_id uuid,p_reason text,p_authorization_code text default null)
returns boolean language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());h text;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;
 if not private.has_merchant_role(p_merchant_id,array['owner','manager'])then
  if not public.violetta_has_permission(p_merchant_id,u,'can_archive_product')then raise exception 'archive permission required';end if;
  select product_code_hash into h from public.merchant_security_settings where merchant_id=p_merchant_id;
  if h is null or p_authorization_code is null or extensions.crypt(p_authorization_code,h)<>h then raise exception 'invalid product code';end if;
 end if;
 if length(trim(coalesce(p_reason,''))) not between 1 and 240 then raise exception 'reason required';end if;
 update public.merchant_products set is_active=false,archived_at=now(),archived_by=u,updated_at=now()where id=p_product_id and merchant_id=p_merchant_id and is_active;
 if not found then raise exception 'active product not found';end if;
 insert into public.merchant_product_events(merchant_id,product_id,actor_id,event_type,reason)values(p_merchant_id,p_product_id,u,'archived',trim(p_reason));
 if private.has_merchant_role(p_merchant_id,array['manager'])and coalesce((select notify_product_archives from public.merchant_security_settings where merchant_id=p_merchant_id),true)then
  insert into public.merchant_user_notifications(merchant_id,user_id,event_type,title,body,reference_id)
  select p_merchant_id,m.user_id,'product_archived','Producto dado de baja',p_product_id::text||' · '||trim(p_reason),p_product_id from public.merchant_memberships m where m.merchant_id=p_merchant_id and m.active and m.role='owner'and coalesce((select n.receive_product_archives from public.merchant_notification_recipients n where n.merchant_id=p_merchant_id and n.user_id=m.user_id),true);
 end if;return true;
end;$$;
revoke all on function public.archive_violetta_product(uuid,uuid,text,text) from public,anon;grant execute on function public.archive_violetta_product(uuid,uuid,text,text) to authenticated;
