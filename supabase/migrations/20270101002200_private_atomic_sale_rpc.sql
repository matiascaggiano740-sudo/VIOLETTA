create or replace function private.record_violetta_sale(p_merchant_id uuid,p_payment_method text,p_discount_percent numeric,p_items jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare v_user uuid := (select auth.uid()); v_item record; v_name text; v_code text; v_price numeric; v_qty integer; v_total numeric := 0; v_snapshot jsonb := '[]'::jsonb; v_sale_id uuid;
begin
  if v_user is null or not private.has_merchant_role(p_merchant_id,array['manager','employee']) then raise exception 'manager or employee required'; end if;
  if length(trim(coalesce(p_payment_method,''))) not between 1 and 60 then raise exception 'invalid payment method'; end if;
  if p_discount_percent is null or p_discount_percent<0 or p_discount_percent>100 then raise exception 'invalid discount'; end if;
  if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'sale needs products'; end if;
  for v_item in select product_id,sum(quantity)::integer as quantity from jsonb_to_recordset(p_items) as x(product_id uuid,quantity integer) group by product_id order by product_id loop
    v_qty:=v_item.quantity;
    if v_qty<1 or v_qty>10000 then raise exception 'invalid quantity'; end if;
    update public.merchant_products set stock=stock-v_qty,updated_at=now()
      where id=v_item.product_id and merchant_id=p_merchant_id and stock>=v_qty
      returning name,code,price into v_name,v_code,v_price;
    if not found then raise exception 'product missing or insufficient stock'; end if;
    v_total:=v_total+v_price*v_qty;
    v_snapshot:=v_snapshot||jsonb_build_array(jsonb_build_object('product_id',v_item.product_id,'name',v_name,'code',v_code,'quantity',v_qty,'unit_price',v_price));
  end loop;
  v_total:=round(v_total*(1-p_discount_percent/100),2);
  if v_total<=0 then raise exception 'sale total must be positive'; end if;
  insert into public.merchant_sales(merchant_id,created_by,total,payment_method,receipt_type,items)
    values(p_merchant_id,v_user,v_total,trim(p_payment_method),'commercial',v_snapshot) returning id into v_sale_id;
  return jsonb_build_object('id',v_sale_id,'total',v_total,'items',v_snapshot,'created_by',v_user);
end;
$$;
revoke all on function private.record_violetta_sale(uuid,text,numeric,jsonb) from public,anon;
grant execute on function private.record_violetta_sale(uuid,text,numeric,jsonb) to authenticated;
create or replace function public.record_violetta_sale(p_merchant_id uuid,p_payment_method text,p_discount_percent numeric,p_items jsonb)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.record_violetta_sale(p_merchant_id,p_payment_method,p_discount_percent,p_items); $$;
revoke all on function public.record_violetta_sale(uuid,text,numeric,jsonb) from public,anon;
grant execute on function public.record_violetta_sale(uuid,text,numeric,jsonb) to authenticated;
