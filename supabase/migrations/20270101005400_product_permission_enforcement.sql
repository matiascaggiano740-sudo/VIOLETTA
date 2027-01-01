create or replace function public.request_violetta_product(p_merchant_id uuid,p_name text,p_price numeric,p_stock integer,p_code text,p_authorization_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());pid uuid;h text;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 70 or p_price is null or p_price<0 or p_stock is null or p_stock<0 then raise exception 'invalid product';end if;
 if not private.has_merchant_role(p_merchant_id,array['owner','manager'])then
  if not public.violetta_has_permission(p_merchant_id,u,'can_add_product')then raise exception 'product creation not permitted';end if;
  select product_code_hash into h from public.merchant_security_settings where merchant_id=p_merchant_id;
  if h is null or p_authorization_code is null or extensions.crypt(p_authorization_code,h)<>h then raise exception 'invalid product code';end if;
 else h:=null;end if;
 insert into public.merchant_products(merchant_id,name,price,stock,code,minimum_stock,created_by)values(p_merchant_id,trim(p_name),p_price,p_stock,nullif(trim(coalesce(p_code,'')),''),0,u)returning id into pid;
 if h is not null then
  insert into public.merchant_product_events(merchant_id,product_id,actor_id,event_type,reason)values(p_merchant_id,pid,u,'product_added','Alta autorizada');
  if coalesce((select notify_product_requests from public.merchant_security_settings where merchant_id=p_merchant_id),true)then insert into public.merchant_user_notifications(merchant_id,user_id,event_type,title,body,reference_id)
   select p_merchant_id,m.user_id,'product_request','Producto agregado',trim(p_name)||' · alta autorizada',pid from public.merchant_memberships m where m.merchant_id=p_merchant_id and m.active and m.role in ('owner','manager')and coalesce((select n.receive_product_requests from public.merchant_notification_recipients n where n.merchant_id=p_merchant_id and n.user_id=m.user_id),true);end if;
 end if;return pid;
end;$$;
revoke all on function public.request_violetta_product(uuid,text,numeric,integer,text,text) from public,anon;grant execute on function public.request_violetta_product(uuid,text,numeric,integer,text,text) to authenticated;

create or replace function public.update_violetta_product(p_merchant_id uuid,p_product_id uuid,p_name text,p_price numeric,p_code text,p_stock_delta integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());p public.merchant_products;can_price boolean;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;
 if not public.violetta_has_permission(p_merchant_id,u,'can_edit_product')then raise exception 'product edit permission required';end if;
 can_price:=public.violetta_has_permission(p_merchant_id,u,'can_edit_price');
 if p_price is not null and not can_price then raise exception 'price edit permission required';end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 70 or p_stock_delta is null or abs(p_stock_delta)>100000 then raise exception 'invalid product update';end if;
 update public.merchant_products set name=trim(p_name),price=case when can_price and p_price is not null then p_price else price end,code=nullif(trim(coalesce(p_code,'')),''),stock=stock+p_stock_delta,updated_at=now()where id=p_product_id and merchant_id=p_merchant_id and is_active and stock+p_stock_delta>=0 returning * into p;
 if not found then raise exception 'product missing or invalid stock';end if;
 if can_price and p_price is not null then insert into public.merchant_product_events(merchant_id,product_id,actor_id,event_type,reason)values(p_merchant_id,p_product_id,u,'product_price_changed','Precio actualizado');end if;
 return jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'code',p.code,'stock',p.stock,'is_active',p.is_active);
end;$$;
revoke all on function public.update_violetta_product(uuid,uuid,text,numeric,text,integer) from public,anon;grant execute on function public.update_violetta_product(uuid,uuid,text,numeric,text,integer) to authenticated;
