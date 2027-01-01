create or replace function public.void_violetta_sale(p_merchant_id uuid,p_sale_id uuid,p_reason text,p_authorization_code text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());h text;s public.merchant_sales;it jsonb;existing_event uuid;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;
 if not public.violetta_has_permission(p_merchant_id,u,'can_request_sale_void')then raise exception 'void permission required';end if;
 if length(trim(coalesce(p_reason,''))) not between 1 and 240 then raise exception 'reason required';end if;
 select void_code_hash into h from public.merchant_security_settings where merchant_id=p_merchant_id;
 if h is null or p_authorization_code is null or extensions.crypt(p_authorization_code,h)<>h then raise exception 'invalid void code';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 select * into s from public.merchant_sales where id=p_sale_id and merchant_id=p_merchant_id for update;
 if not found then raise exception 'sale not found';end if;
 select id into existing_event from public.merchant_sale_void_events where merchant_id=p_merchant_id and sale_id=s.id;
 if existing_event is not null or s.status='voided' then raise exception 'sale already voided';end if;
 for it in select value from jsonb_array_elements(s.items)loop if it?'product_id' and it->>'product_id' is not null then update public.merchant_products set stock=stock+(it->>'quantity')::integer,updated_at=now()where id=(it->>'product_id')::uuid and merchant_id=p_merchant_id;end if;end loop;
 update public.merchant_sales set status='voided',voided_at=now(),voided_by=u,void_reason=trim(p_reason)where id=s.id;
 insert into public.merchant_sale_void_events(merchant_id,sale_id,actor_id,reason)values(p_merchant_id,s.id,u,trim(p_reason));
 if coalesce((select notify_sale_voids from public.merchant_security_settings where merchant_id=p_merchant_id),true)then insert into public.merchant_user_notifications(merchant_id,user_id,event_type,title,body,reference_id)select p_merchant_id,m.user_id,'sale_voided','Venta anulada',to_char(s.total,'FM999999999990D00')||' · '||trim(p_reason),s.id from public.merchant_memberships m where m.merchant_id=p_merchant_id and m.active and m.role in ('owner','manager')and m.user_id<>u and coalesce((select n.receive_sale_voids from public.merchant_notification_recipients n where n.merchant_id=p_merchant_id and n.user_id=m.user_id),true);end if;
 return true;
end;$$;
revoke all on function public.void_violetta_sale(uuid,uuid,text,text) from public,anon;grant execute on function public.void_violetta_sale(uuid,uuid,text,text) to authenticated;
