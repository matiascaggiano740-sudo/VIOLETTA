create or replace function public.get_violetta_cash_shift_detail(p_merchant_id uuid,p_shift_ref text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare u uuid:=(select auth.uid());s public.merchant_cash_shifts;result jsonb;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref);if not found then raise exception 'shift not found';end if;
 if s.status='open' and not exists(select 1 from public.merchant_cash_shifts x where x.id=s.id and x.status='open')then raise exception 'open shift not found';end if;
 select jsonb_build_object('shift_ref',s.client_ref,'shift_type',s.shift_type,'opening_cash',s.opening_cash,'opened_at',s.opened_at,'status',s.status,'created_by',s.created_by,'sales',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sold_at',m.sold_at,'total',m.total,'payment_method',m.payment_method,'payment_kind',m.payment_kind,'status',m.status,'created_by',m.created_by,'items',m.items,'void_reason',m.void_reason,'voided_at',m.voided_at,'voided_by',m.voided_by)order by m.sold_at)from public.merchant_sales m where m.merchant_id=p_merchant_id and m.shift_ref=s.client_ref),'[]'::jsonb),'expenses',coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'occurred_at',e.occurred_at,'amount',e.amount,'payment_method',e.payment_method,'payment_kind',e.payment_kind,'category',e.category,'description',e.description,'created_by',e.created_by)order by e.occurred_at)from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref),'[]'::jsonb))into result;
 return result;
end;$$;
revoke all on function public.get_violetta_cash_shift_detail(uuid,text)from public,anon;grant execute on function public.get_violetta_cash_shift_detail(uuid,text)to authenticated;
