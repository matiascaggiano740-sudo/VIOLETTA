create or replace function public.record_violetta_expense(p_merchant_id uuid,p_shift_ref text,p_client_ref text,p_amount numeric,p_payment_method text,p_payment_kind text,p_category text,p_description text,p_occurred_at timestamptz default now())
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); expense_id uuid;
begin
 if u is null or not public.violetta_has_permission(p_merchant_id,u,'can_record_expense') then raise exception 'expense permission required'; end if;
 if p_payment_kind not in ('cash','non_cash') then raise exception 'invalid payment kind'; end if;
 if length(trim(coalesce(p_shift_ref,''))) not between 1 and 120 or length(trim(coalesce(p_client_ref,''))) not between 1 and 120 then raise exception 'invalid reference'; end if;
 if p_amount is null or p_amount<=0 or p_amount>999999999999.99 then raise exception 'invalid amount'; end if;
 if length(trim(coalesce(p_payment_method,''))) not between 1 and 60 or length(trim(coalesce(p_category,''))) not between 1 and 60 or length(trim(coalesce(p_description,''))) not between 1 and 240 then raise exception 'invalid expense details'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 if not exists(select 1 from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open') then raise exception 'open shift required'; end if;
 insert into public.merchant_expenses(merchant_id,created_by,shift_ref,client_ref,amount,payment_method,payment_kind,category,description,occurred_at) values(p_merchant_id,u,trim(p_shift_ref),trim(p_client_ref),round(p_amount,2),trim(p_payment_method),p_payment_kind,trim(p_category),trim(p_description),coalesce(p_occurred_at,now())) on conflict(merchant_id,client_ref) do nothing returning id into expense_id;
 if expense_id is null then select id into expense_id from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref); end if; return expense_id;
end; $$;
revoke all on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz) from public,anon;
grant execute on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz) to authenticated;

create or replace function public.update_violetta_product(p_merchant_id uuid,p_product_id uuid,p_name text,p_price numeric,p_code text,p_stock_delta integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); p public.merchant_products;
begin
 if u is null or not public.violetta_has_permission(p_merchant_id,u,'can_edit_product') then raise exception 'product edit permission required'; end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 70 or p_stock_delta is null or abs(p_stock_delta)>100000 then raise exception 'invalid product update'; end if;
 if not public.violetta_has_permission(p_merchant_id,u,'can_edit_price') and p_price is not null then raise exception 'price edit permission required'; end if;
 update public.merchant_products set name=trim(p_name),price=case when public.violetta_has_permission(p_merchant_id,u,'can_edit_price') then p_price else price end,code=nullif(trim(coalesce(p_code,'')),''),stock=stock+p_stock_delta,updated_at=now() where id=p_product_id and merchant_id=p_merchant_id and is_active and stock+p_stock_delta>=0 returning * into p;
 if not found then raise exception 'product not found or invalid stock'; end if;
 if public.violetta_has_permission(p_merchant_id,u,'can_edit_price') and p_price is not null then insert into public.merchant_product_events(merchant_id,product_id,actor_id,event_type,reason) values(p_merchant_id,p_product_id,u,'product_price_changed','Precio actualizado'); end if;
 return jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'code',p.code,'stock',p.stock,'is_active',p.is_active);
end; $$;
revoke all on function public.update_violetta_product(uuid,uuid,text,numeric,text,integer) from public,anon;
grant execute on function public.update_violetta_product(uuid,uuid,text,numeric,text,integer) to authenticated;

create or replace function public.get_violetta_member_permissions(p_merchant_id uuid)
returns table(user_id uuid,can_add_product boolean,can_edit_product boolean,can_edit_price boolean,can_archive_product boolean,can_record_expense boolean,can_request_sale_void boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner']) then raise exception 'owner required'; end if;
 return query select m.user_id,coalesce(p.can_add_product,false),coalesce(p.can_edit_product,false),coalesce(p.can_edit_price,false),coalesce(p.can_archive_product,false),coalesce(p.can_record_expense,false),coalesce(p.can_request_sale_void,true) from public.merchant_memberships m left join public.merchant_member_permissions p on p.merchant_id=m.merchant_id and p.user_id=m.user_id where m.merchant_id=p_merchant_id and m.active and m.role='employee';
end; $$;
revoke all on function public.get_violetta_member_permissions(uuid) from public,anon;
grant execute on function public.get_violetta_member_permissions(uuid) to authenticated;

create or replace function public.mark_violetta_notification_read(p_notification_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $$
begin update public.merchant_user_notifications set read_at=coalesce(read_at,now()) where id=p_notification_id and user_id=(select auth.uid()); return found; end; $$;
revoke all on function public.mark_violetta_notification_read(uuid) from public,anon;
grant execute on function public.mark_violetta_notification_read(uuid) to authenticated;
