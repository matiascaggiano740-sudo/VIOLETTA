create or replace function public.adjust_violetta_stock(p_merchant_id uuid,p_product_id uuid,p_delta integer)
returns integer language plpgsql security definer set search_path='' as $$
declare u uuid:=(select auth.uid());v integer;
begin
 if u is null or not public.violetta_has_permission(p_merchant_id,u,'can_edit_product')then raise exception 'product edit permission required';end if;
 if p_delta is null or abs(p_delta)>100000 then raise exception 'invalid stock delta';end if;
 update public.merchant_products set stock=stock+p_delta,updated_at=now()where id=p_product_id and merchant_id=p_merchant_id and is_active and stock+p_delta>=0 returning stock into v;
 if not found then raise exception 'product missing or invalid stock';end if;return v;
end;$$;
revoke all on function public.adjust_violetta_stock(uuid,uuid,integer)from public,anon;grant execute on function public.adjust_violetta_stock(uuid,uuid,integer)to authenticated;
